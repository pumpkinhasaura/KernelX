//
//  BundledProfiles.swift
//  lara
//
//  Offline profile pack: lara/other/BundledProfiles.bin holds every signed
//  offsets profile published by lara-f2-profiles.pages.dev, compressed with
//  raw DEFLATE. The app extracts only the profile for the current device into
//  the normal cache path, where the existing Ed25519 check verifies it.
//
//  Pack layout (little-endian):
//    bytes 0..7    magic "KXPROF1\n"
//    bytes 8..11   index length N (UInt32)
//    bytes 12..    index JSON: {"<machine>-<build>" (lowercase): [offset, compLen, rawLen]}
//    then          N bytes payload: raw DEFLATE blobs, offset relative to payload start
//

import Foundation
import Compression

enum BundledProfiles {
    private static let lock = NSLock()
    private static var loaded = false
    private static var index: [String: [Int]] = [:]
    private static var payload: Data?

    private static func ensureLoaded() {
        lock.lock()
        defer { lock.unlock() }
        if loaded { return }
        loaded = true
        guard let url = Bundle.main.url(forResource: "BundledProfiles", withExtension: "bin"),
              let data = try? Data(contentsOf: url, options: .mappedIfSafe),
              data.count > 12 else {
            print("[bundled] pack missing from app bundle")
            return
        }
        guard Array(data.prefix(8)) == Array("KXPROF1\n".utf8) else {
            print("[bundled] bad pack magic")
            return
        }
        let indexLen = Int(data[8]) | (Int(data[9]) << 8) | (Int(data[10]) << 16) | (Int(data[11]) << 24)
        let indexStart = 12
        guard indexLen > 0, indexStart + indexLen <= data.count else {
            print("[bundled] bad index length")
            return
        }
        let indexData = data.subdata(in: indexStart..<(indexStart + indexLen))
        guard let obj = try? JSONSerialization.jsonObject(with: indexData) as? [String: [Int]] else {
            print("[bundled] bad index json")
            return
        }
        index = obj
        payload = data
        print("[bundled] pack loaded profiles=\(obj.count)")
    }

    static func hasProfile(machine: String, build: String) -> Bool {
        ensureLoaded()
        return index[key(machine: machine, build: build)] != nil
    }

    static func debugCount() -> Int {
        ensureLoaded()
        return index.count
    }

    /// Signed profile bytes for the exact machine + build, or nil when the
    /// pack is missing, the device is not covered, or decompression fails.
    static func profile(machine: String, build: String) -> Data? {
        ensureLoaded()
        guard let data = payload, let entry = index[key(machine: machine, build: build)] else { return nil }
        guard entry.count == 3 else { return nil }
        let indexLen = Int(data[8]) | (Int(data[9]) << 8) | (Int(data[10]) << 16) | (Int(data[11]) << 24)
        let base = 12 + indexLen
        let offset = entry[0], compLen = entry[1], rawLen = entry[2]
        guard offset >= 0, compLen > 0, rawLen > 0,
              base + offset + compLen <= data.count else { return nil }
        let comp = data.subdata(in: (base + offset)..<(base + offset + compLen))
        return inflateRaw(comp, rawLen: rawLen)
    }

    private static func key(machine: String, build: String) -> String {
        return "\(machine)-\(build)".lowercased()
    }

    private static func inflateRaw(_ src: Data, rawLen: Int) -> Data? {
        var out = Data(count: rawLen)
        let n: Int = src.withUnsafeBytes { (sp: UnsafeRawBufferPointer) -> Int in
            guard let sp = sp.bindMemory(to: UInt8.self).baseAddress else { return 0 }
            return out.withUnsafeMutableBytes { (dp: UnsafeMutableRawBufferPointer) -> Int in
                guard let dp = dp.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_decode_buffer(dp, rawLen, sp, src.count, nil, COMPRESSION_ZLIB)
            }
        }
        guard n == rawLen else { return nil }
        return out
    }
}
