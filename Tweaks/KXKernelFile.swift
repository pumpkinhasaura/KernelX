//
//  KXKernelFile.swift
//  Tweaks
//
//  Kernel-backed file helper shared by Tweaks tweaks.
//
//  The host app (KernelX) installs `KXKernelFile.hooks` at launch. The hooks
//  use the lara kernel VFS layer: directory listing (vfs_listdir), reading
//  (vfs_read), writing (kernel overwrite) and ownership change (apfs_own).
//  Nothing here works before "Initialize System" (kernel VFS ready).
//
//  Every plist edit follows one pattern:
//    1. read the current plist through the kernel (merge base: other keys stay)
//    2. change only the tweak's keys in the dictionary
//    3. temporarily make this process the owner of the file (apfs_own)
//    4. write the plist back through the kernel write path
//    5. read it back and verify it matches
//    6. restore the original owner
//
//  A root-owned file is therefore not a blocker: ownership is loaned to the
//  app for the write and restored right after. A new file in a root-owned
//  folder uses the same loan on the folder, then gives the new file the
//  folder's original owner.
//

import Foundation
import Darwin

nonisolated public enum KXKernelFileError: Error, LocalizedError {
    case notReady
    case missing(String)
    case notPlist(String)
    case writeFailed(String)
    case verifyFailed(String)
    case ownershipFailed(String)

    public var errorDescription: String? {
        switch self {
        case .notReady:
            return "Kernel file access is not ready. On the KernelX tab, tap Initialize System first."
        case .missing(let path):
            return "File does not exist: \(path)"
        case .notPlist(let path):
            return "Not a plist dictionary: \(path)"
        case .writeFailed(let path):
            return "Kernel write failed: \(path)"
        case .verifyFailed(let path):
            return "Readback after write does not match: \(path)"
        case .ownershipFailed(let path):
            return "Could not change owner of \(path)"
        }
    }
}

nonisolated public enum KXKernelFile {
    /// Host hooks, installed once by the app at launch.
    public struct Hooks {
        public var isReady: () -> Bool
        public var list: (String) -> [(name: String, isDir: Bool)]?
        public var read: (String, Int) -> Data?
        public var write: (String, Data) -> Bool
        public var own: (String, UInt32, UInt32) -> Bool

        public init(
            isReady: @escaping () -> Bool,
            list: @escaping (String) -> [(name: String, isDir: Bool)]?,
            read: @escaping (String, Int) -> Data?,
            write: @escaping (String, Data) -> Bool,
            own: @escaping (String, UInt32, UInt32) -> Bool
        ) {
            self.isReady = isReady
            self.list = list
            self.read = read
            self.write = write
            self.own = own
        }
    }

    nonisolated(unsafe) public static var hooks: Hooks?

    /// True when the kernel VFS layer is up (exploit + Initialize System done).
    nonisolated public static var isReady: Bool {
        guard let hooks, hooks.isReady() else { return false }
        return true
    }

    // MARK: - Raw kernel access

    /// Directory listing through the kernel (`vfs_listdir`).
    nonisolated public static func list(_ path: String) -> [(name: String, isDir: Bool)]? {
        guard let hooks, hooks.isReady() else { return nil }
        return hooks.list(path)
    }

    /// File contents through the kernel (`vfs_read`).
    nonisolated public static func read(_ path: String, maxSize: Int = 4 * 1024 * 1024) -> Data? {
        guard let hooks, hooks.isReady() else { return nil }
        return hooks.read(path, maxSize)
    }

    /// True when `path` is a file in the kernel listing of its parent folder.
    nonisolated public static func exists(_ path: String) -> Bool {
        let parent = (path as NSString).deletingLastPathComponent
        let name = (path as NSString).lastPathComponent
        guard let entries = list(parent) else { return false }
        return entries.contains { $0.name == name && !$0.isDir }
    }

    // MARK: - Write with ownership loan

    /// Writes `data` to an existing file. If the file is not owned by this
    /// process, ownership is loaned to it for the write and restored after.
    nonisolated public static func write(_ path: String, data: Data) throws {
        guard let hooks, hooks.isReady() else { throw KXKernelFileError.notReady }
        guard fileStat(path) != nil else { throw KXKernelFileError.missing(path) }
        try withTemporaryOwner(path, hooks: hooks) {
            guard hooks.write(path, data) else { throw KXKernelFileError.writeFailed(path) }
            try verify(path, data: data, hooks: hooks)
        }
    }

    /// Creates a new file inside an existing folder. If the folder is not
    /// owned by this process, ownership is loaned to it for the creation, the
    /// new file gets the folder's original owner, and the folder owner is
    /// restored after. An existing file is written through `write`.
    nonisolated public static func create(_ path: String, data: Data, mode: mode_t = 0o644) throws {
        guard let hooks, hooks.isReady() else { throw KXKernelFileError.notReady }
        if fileStat(path) != nil {
            try write(path, data: data)
            return
        }
        let parent = (path as NSString).deletingLastPathComponent
        guard let parentStat = fileStat(parent),
              (parentStat.st_mode & 0o170000) == 0o040000 else {
            throw KXKernelFileError.missing(parent)
        }
        let myUID = UInt32(getuid()), myGID = UInt32(getgid())
        let loaned = parentStat.st_uid != myUID || parentStat.st_gid != myGID
        if loaned {
            guard hooks.own(parent, myUID, myGID), let after = fileStat(parent),
                  after.st_uid == myUID, after.st_gid == myGID else {
                throw KXKernelFileError.ownershipFailed(parent)
            }
        }
        var created = false
        var failure: Error?
        do {
            let fd = path.withCString { Darwin.open($0, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, mode) }
            guard fd >= 0 else { throw KXKernelFileError.writeFailed(path) }
            created = true
            let wrote = data.withUnsafeBytes { raw -> Bool in
                guard let base = raw.baseAddress else { return data.isEmpty }
                var offset = 0
                while offset < raw.count {
                    let n = Darwin.write(fd, base.advanced(by: offset), raw.count - offset)
                    if n <= 0 { return false }
                    offset += n
                }
                return true
            }
            let synced = fsync(fd) == 0
            _ = close(fd)
            guard wrote, synced else { throw KXKernelFileError.writeFailed(path) }
            guard hooks.own(path, parentStat.st_uid, parentStat.st_gid) else {
                throw KXKernelFileError.ownershipFailed(path)
            }
            try verify(path, data: data, hooks: hooks)
        } catch {
            failure = error
        }
        if loaned {
            let restored = hooks.own(parent, parentStat.st_uid, parentStat.st_gid)
            let back = fileStat(parent)
            if !restored || back?.st_uid != parentStat.st_uid || back?.st_gid != parentStat.st_gid {
                throw KXKernelFileError.ownershipFailed(parent)
            }
        }
        if let failure {
            if created { try? FileManager.default.removeItem(atPath: path) }
            throw failure
        }
    }

    // MARK: - Plist helpers (read, change, write)

    public struct PlistFile {
        public let path: String
        public let format: PropertyListSerialization.PropertyListFormat
        public let data: Data?
        public let dictionary: [String: Any]
    }

    /// Reads a plist (binary or XML) through the kernel. A missing file
    /// returns an empty dictionary when `create` is true, otherwise throws.
    nonisolated public static func readPlist(_ path: String, create: Bool = false) throws -> PlistFile {
        guard isReady else { throw KXKernelFileError.notReady }
        guard exists(path) else {
            if create {
                return PlistFile(path: path, format: .xml, data: nil, dictionary: [:])
            }
            throw KXKernelFileError.missing(path)
        }
        guard let raw = read(path) else { throw KXKernelFileError.missing(path) }
        if raw.isEmpty {
            return PlistFile(path: path, format: .xml, data: raw, dictionary: [:])
        }
        var fmt = PropertyListSerialization.PropertyListFormat.xml
        let object: Any
        do {
            object = try PropertyListSerialization.propertyList(from: raw, options: [], format: &fmt)
        } catch {
            throw KXKernelFileError.notPlist(path)
        }
        guard let dict = object as? [String: Any] else {
            throw KXKernelFileError.notPlist(path)
        }
        return PlistFile(path: path, format: fmt, data: raw, dictionary: dict)
    }

    /// Writes a plist dictionary back. Existing file: owner loan on the file.
    /// Missing file: allowed only when `create` is true (owner loan on the
    /// folder, new file gets the folder's owner).
    nonisolated public static func writePlist(_ path: String, dictionary: [String: Any],
                                              format: PropertyListSerialization.PropertyListFormat = .xml,
                                              create: Bool = false) throws {
        guard isReady else { throw KXKernelFileError.notReady }
        let data = try PropertyListSerialization.data(fromPropertyList: dictionary, format: format, options: 0)
        if fileStat(path) != nil {
            try write(path, data: data)
        } else if create {
            try KXKernelFile.create(path, data: data)
        } else {
            throw KXKernelFileError.missing(path)
        }
    }

    /// Read → change → write one plist. `change` gets the current dictionary
    /// (other keys kept) and edits only what the tweak needs. Returns true
    /// when the file was written, false when the edit changed nothing.
    /// `xml` picks the output format for a new file; an existing file keeps
    /// its own format (binary or XML).
    @discardableResult
    nonisolated public static func updatePlist(_ path: String, create: Bool = false,
                                               xml: Bool = false,
                                               _ change: (inout [String: Any]) throws -> Void) throws -> Bool {
        let file = try readPlist(path, create: create)
        var dict = file.dictionary
        try change(&dict)
        let format: PropertyListSerialization.PropertyListFormat
        if file.data == nil {
            format = xml ? .xml : .binary
        } else {
            format = file.format
        }
        let data = try PropertyListSerialization.data(fromPropertyList: dict, format: format, options: 0)
        if let old = file.data, old == data {
            return false
        }
        if file.data != nil {
            try write(path, data: data)
        } else {
            try KXKernelFile.create(path, data: data)
        }
        return true
    }

    // MARK: - Internals

    private nonisolated static func fileStat(_ path: String) -> stat? {
        var st = stat()
        guard lstat(path, &st) == 0 else { return nil }
        return st
    }

    private nonisolated static func withTemporaryOwner(_ path: String, hooks: Hooks, _ work: () throws -> Void) throws {
        guard let st = fileStat(path) else { throw KXKernelFileError.missing(path) }
        let myUID = UInt32(getuid()), myGID = UInt32(getgid())
        if st.st_uid == myUID && st.st_gid == myGID {
            try work()
            return
        }
        let originalUID = st.st_uid, originalGID = st.st_gid
        guard hooks.own(path, myUID, myGID), let owned = fileStat(path),
              owned.st_uid == myUID, owned.st_gid == myGID else {
            throw KXKernelFileError.ownershipFailed(path)
        }
        var thrown: Error?
        do {
            try work()
        } catch {
            thrown = error
        }
        let restored = hooks.own(path, originalUID, originalGID)
        let back = fileStat(path)
        guard restored, back?.st_uid == originalUID, back?.st_gid == originalGID else {
            if let thrown { throw thrown }
            throw KXKernelFileError.ownershipFailed(path)
        }
        if let thrown { throw thrown }
    }

    private nonisolated static func verify(_ path: String, data: Data, hooks: Hooks) throws {
        let limit = max(data.count * 2, 64 * 1024)
        guard let back = hooks.read(path, limit), back == data else {
            throw KXKernelFileError.verifyFailed(path)
        }
    }
}
