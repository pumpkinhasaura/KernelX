//
//  FlagStorage.swift
//  KernelX
//
//  Reads and writes feature flag override plists in
//  /private/var/preferences/FeatureFlags/Domain.
//
//  All file reads and writes go through lara's kernel layer:
//  vfs_listdir/vfs_read for listing and reading, apfs_own (kernel write) for
//  directory ownership, and lara_overwritefile (vfs_overwritefile, kernel VM
//  write) for the override plist contents.
//
//  Adapted from FlagFlipper (RomashkaTea/ios-flagflipper, AGPL-3.0).
//

import Darwin
import Foundation

struct FlagStorageChange {
    let id: FlagID
    let enabled: Bool?
}

struct FlagStorageBatchResult {
    let changedFlags: Int
    let changedDomains: Int
}

enum FlagStorage {
    static let preferences = "/private/var/preferences"
    static let featureDirectory = "\(preferences)/FeatureFlags"
    static let domainDirectory = "\(featureDirectory)/Domain"
    private static let directories = [preferences, featureDirectory, domainDirectory]
    private static let maxFileSize = 1_048_576
    private static let fm = FileManager.default

    // MARK: ownership receipts

    private static var receiptDirectory: URL {
        fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("OwnershipReceipts", isDirectory: true)
    }

    private static func receipt(for path: String) throws -> URL {
        guard let index = directories.firstIndex(of: path) else {
            throw FlagError("Unapproved ownership target")
        }
        return receiptDirectory.appendingPathComponent("directory-\(index).plist")
    }

    static var hasOwnershipReceipts: Bool {
        directories.contains { path in
            guard let url = try? receipt(for: path) else { return false }
            return fm.fileExists(atPath: url.path)
        }
    }

    // MARK: kernel file access (lara vfs layer)

    private static func entries(_ path: String, mgr: laramgr) -> [(name: String, isDir: Bool)]? {
        guard mgr.vfsready else { return nil }
        return mgr.vfslistdir(path: path)
    }

    private static func isDirectory(_ path: String, mgr: laramgr) -> Bool {
        // Prefer lstat: it sees directories that the kernel ncache listing can miss.
        if (try? info(path, directory: true)) != nil { return true }
        if (try? info(path, directory: false)) != nil { return false }
        let parent = (path as NSString).deletingLastPathComponent
        let name = (path as NSString).lastPathComponent
        guard let list = entries(parent, mgr: mgr) else { return false }
        return list.contains { $0.name == name && $0.isDir }
    }

    private static func readFile(_ path: String, mgr: laramgr) throws -> Data? {
        guard mgr.vfsready else { throw FlagError("Kernel file access is not ready") }
        let parent = (path as NSString).deletingLastPathComponent
        let name = (path as NSString).lastPathComponent
        let listed = entries(parent, mgr: mgr)?.contains(where: { $0.name == name && !$0.isDir }) ?? false
        // Read the file directly instead of trusting the kernel file-size cache.
        // vnode size can be stale after a rename or kernel overwrite.
        if let data = mgr.vfsread(path: path, maxSize: maxFileSize + 1) {
            guard data.count <= maxFileSize else {
                throw FlagError("Feature flag plist has an unexpected size at \(path)")
            }
            return data
        }
        if listed {
            throw FlagError("Could not read \(path) through the kernel")
        }
        return nil
    }

    static func readOverrides(mgr: laramgr) throws -> [String: Data] {
        guard mgr.vfsready else { throw FlagError("Kernel file access is not ready") }
        guard let list = entries(domainDirectory, mgr: mgr) else { return [:] }
        var result: [String: Data] = [:]
        for entry in list where !entry.isDir && entry.name.hasSuffix(".plist") {
            let domain = String(entry.name.dropLast(6))
            guard FlagCatalog.validComponent(domain) else { continue }
            if let data = try readFile("\(domainDirectory)/\(entry.name)", mgr: mgr) {
                _ = try FlagCatalog.parseDomain(data)
                result[domain] = data
            }
        }
        return result
    }

    // MARK: ownership metadata

    private static func info(_ path: String, directory: Bool) throws -> stat? {
        var value = stat()
        if path.withCString({ lstat($0, &value) }) == 0 {
            let expected: mode_t = directory ? 0o040000 : 0o100000
            guard value.st_mode & 0o170000 == expected else {
                throw FlagError("Unexpected file type at \(path)")
            }
            return value
        }
        if errno == ENOENT { return nil }
        throw FlagError("Cannot inspect \(path): errno \(errno)")
    }

    private static func requiredDirectory(_ path: String) throws -> stat {
        guard let value = try info(path, directory: true) else {
            throw FlagError("Directory is missing: \(path)")
        }
        return value
    }

    // MARK: kernel ownership change

    private static func withDirectoryOwner<T>(_ path: String, mgr: laramgr, work: () throws -> T) throws -> T {
        let original = try requiredDirectory(path)
        if original.st_uid == getuid() { return try work() }
        var volume = statfs()
        guard path.withCString({ statfs($0, &volume) }) == 0,
              volume.f_flags & UInt32(MNT_RDONLY) == 0
        else { throw FlagError("Feature flag directory is read only: \(path)") }

        try fm.createDirectory(
            at: receiptDirectory, withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
        let receipt = try receipt(for: path)
        guard !fm.fileExists(atPath: receipt.path) else {
            throw FlagError("Repair the saved ownership receipt before writing")
        }
        let values: [String: NSNumber] = [
            "uid": NSNumber(value: original.st_uid),
            "gid": NSNumber(value: original.st_gid),
        ]
        try PropertyListSerialization.data(fromPropertyList: values, format: .binary, options: 0)
            .write(to: receipt, options: .atomic)

        guard mgr.apfsown(path: path, uid: getuid(), gid: getgid()) else {
            if let unchanged = try? requiredDirectory(path),
               unchanged.st_uid == original.st_uid, unchanged.st_gid == original.st_gid {
                try? fm.removeItem(at: receipt)
            }
            throw FlagError("Could not temporarily own \(path)")
        }

        let result: Result<T, Error>
        do { result = .success(try work()) } catch { result = .failure(error) }

        guard mgr.apfsown(path: path, uid: original.st_uid, gid: original.st_gid),
              let restored = try? requiredDirectory(path),
              restored.st_uid == original.st_uid, restored.st_gid == original.st_gid
        else { throw FlagError("Could not restore owner of \(path); receipt kept for repair") }
        try fm.removeItem(at: receipt)
        return try result.get()
    }

    static func repairOwnership(mgr: laramgr) throws {
        for path in directories {
            let receipt = try receipt(for: path)
            guard fm.fileExists(atPath: receipt.path) else { continue }
            let data = try Data(contentsOf: receipt)
            guard let values = try PropertyListSerialization.propertyList(from: data, format: nil)
                    as? [String: NSNumber],
                  let uid = values["uid"]?.uint32Value,
                  let gid = values["gid"]?.uint32Value
            else { throw FlagError("Invalid ownership receipt for \(path)") }
            _ = try requiredDirectory(path)
            guard mgr.apfsown(path: path, uid: uid, gid: gid),
                  let restored = try? requiredDirectory(path),
                  restored.st_uid == uid, restored.st_gid == gid
            else { throw FlagError("Could not repair owner of \(path)") }
            try fm.removeItem(at: receipt)
        }
    }

    private static func ensureDirectories(mgr: laramgr) throws {
        _ = try requiredDirectory(preferences)
        for (path, parent) in [
            (featureDirectory, preferences),
            (domainDirectory, featureDirectory),
        ] {
            if isDirectory(path, mgr: mgr) { continue }
            let parentInfo = try requiredDirectory(parent)
            try withDirectoryOwner(parent, mgr: mgr) {
                do {
                    try fm.createDirectory(
                        atPath: path, withIntermediateDirectories: false,
                        attributes: [.posixPermissions: 0o755])
                } catch {
                    let ns = error as NSError
                    // EEXIST: the directory can exist even when the kernel list misses it.
                    if ns.code == NSFileWriteFileExistsError {
                        if isDirectory(path, mgr: mgr) { return }
                        throw FlagError("A file with the same name exists at \(path). Move or remove it first.")
                    }
                    throw FlagError("Could not create \(path): \(error.localizedDescription)")
                }
                guard mgr.apfsown(path: path, uid: parentInfo.st_uid, gid: parentInfo.st_gid) else {
                    try? fm.removeItem(atPath: path)
                    throw FlagError("Could not set owner of new directory \(path)")
                }
            }
        }
    }

    // MARK: update

    static func update(_ id: FlagID, expected: Data?, enabled: Bool?, mgr: laramgr) throws {
        guard FlagCatalog.validComponent(id.domain), FlagCatalog.validFlagName(id.name) else {
            throw FlagError("Flag is not admitted")
        }
        guard mgr.dsready && mgr.vfsready else {
            throw FlagError("Kernel read and write is not ready. On the KernelX tab, tap Initialize System first.")
        }
        guard !hasOwnershipReceipts else {
            throw FlagError("Repair ownership before changing a flag")
        }
        let target = "\(domainDirectory)/\(id.domain).plist"
        let current = try readFile(target, mgr: mgr)
        guard current == expected else {
            throw FlagError("\(id.domain) changed since the last refresh; reload before editing")
        }
        var dictionary = try current.map(FlagCatalog.parseDomain) ?? [:]
        var fields = dictionary[id.name] ?? [:]
        if let existing = fields["Enabled"], FlagCatalog.bool(existing) == nil {
            throw FlagError("Existing Enabled value is not Boolean")
        }
        if FlagCatalog.bool(fields["Enabled"]) == enabled { return }
        if let enabled {
            fields["Enabled"] = enabled
        } else {
            fields.removeValue(forKey: "Enabled")
        }
        if fields.isEmpty { dictionary.removeValue(forKey: id.name) }
        else { dictionary[id.name] = fields }
        guard PropertyListSerialization.propertyList(dictionary, isValidFor: .binary) else {
            throw FlagError("Edited domain plist is invalid")
        }
        let staged = try PropertyListSerialization.data(
            fromPropertyList: dictionary, format: .binary, options: 0)
        guard staged.count <= maxFileSize else {
            throw FlagError("Edited domain plist is too large")
        }
        if staged == current { return }

        try ensureDirectories(mgr: mgr)
        let owner = try info(target, directory: false) ?? requiredDirectory(domainDirectory)
        let mode: mode_t = current == nil ? 0o644 : (owner.st_mode & 0o777)
        guard mode & 0o444 != 0 else {
            throw FlagError("Cannot verify a non-readable override file")
        }
        try withDirectoryOwner(domainDirectory, mgr: mgr) {
            guard try readFile(target, mgr: mgr) == current else {
                throw FlagError("\(id.domain) changed during the write")
            }
            let temporary = "\(domainDirectory)/.\(id.domain).\(UUID().uuidString).tmp"
            let fd = temporary.withCString { open($0, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600) }
            guard fd >= 0 else { throw FlagError("Could not create staging file: errno \(errno)") }
            defer { temporary.withCString { _ = unlink($0) } }
            var offset = 0
            let writeResult = staged.withUnsafeBytes { bytes -> Bool in
                guard let base = bytes.baseAddress else { return false }
                while offset < bytes.count {
                    let amount = write(fd, base.advanced(by: offset), bytes.count - offset)
                    if amount <= 0 { return false }
                    offset += amount
                }
                return true
            }
            guard writeResult, fchmod(fd, mode) == 0, fsync(fd) == 0 else {
                _ = close(fd)
                throw FlagError("Could not finish staging file: errno \(errno)")
            }
            guard close(fd) == 0 else { throw FlagError("Could not close staging file") }
            guard mgr.apfsown(path: temporary, uid: owner.st_uid, gid: owner.st_gid) else {
                throw FlagError("Could not preserve override file ownership")
            }
            guard temporary.withCString({ source in target.withCString { rename(source, $0) } }) == 0
            else { throw FlagError("Could not replace override file: errno \(errno)") }

            // Write the final contents through lara's kernel write (vfs_overwritefile).
            let kernelWrite = mgr.lara_overwritefile(target: target, data: staged, fallback_vfs: true)
            guard kernelWrite.ok else {
                throw FlagError("Kernel write failed: \(kernelWrite.message)")
            }
            let directoryFD = domainDirectory.withCString { open($0, O_RDONLY) }
            if directoryFD >= 0 { _ = fsync(directoryFD); _ = close(directoryFD) }
            guard let verify = try readFile(target, mgr: mgr), verify == staged else {
                throw FlagError("Override readback differs for \(id.domain)")
            }
        }
    }

    // Applies many flag changes (a preset) in one pass. Each touched domain
    // plist is read, edited, staged and replaced once through the same kernel
    // layer as update(_:expected:enabled:mgr:).
    static func updateMany(_ changes: [FlagStorageChange], mgr: laramgr) throws -> FlagStorageBatchResult {
        guard mgr.dsready && mgr.vfsready else {
            throw FlagError("Kernel read and write is not ready. On the KernelX tab, tap Initialize System first.")
        }
        guard !hasOwnershipReceipts else {
            throw FlagError("Repair ownership before changing a flag")
        }
        guard !changes.isEmpty else {
            return FlagStorageBatchResult(changedFlags: 0, changedDomains: 0)
        }
        for change in changes {
            guard FlagCatalog.validComponent(change.id.domain), FlagCatalog.validFlagName(change.id.name) else {
                throw FlagError("Flag is not admitted")
            }
        }

        var grouped: [String: [String: Bool?]] = [:]
        for change in changes {
            grouped[change.id.domain, default: [:]][change.id.name] = change.enabled
        }

        try ensureDirectories(mgr: mgr)
        var changedFlags = 0
        var changedDomains = 0

        try withDirectoryOwner(domainDirectory, mgr: mgr) {
            let directoryInfo = try requiredDirectory(domainDirectory)
            for (domain, entries) in grouped.sorted(by: { $0.key < $1.key }) {
                let target = "\(domainDirectory)/\(domain).plist"
                let current = try readFile(target, mgr: mgr)
                var dictionary = try current.map(FlagCatalog.parseDomain) ?? [:]
                var domainChanges = 0
                for (name, enabled) in entries.sorted(by: { $0.key < $1.key }) {
                    var fields = dictionary[name] ?? [:]
                    if let existing = fields["Enabled"], FlagCatalog.bool(existing) == nil {
                        throw FlagError("Existing Enabled value is not Boolean")
                    }
                    if let enabled {
                        if FlagCatalog.bool(fields["Enabled"]) == enabled { continue }
                        fields["Enabled"] = enabled
                    } else {
                        if fields["Enabled"] == nil { continue }
                        fields.removeValue(forKey: "Enabled")
                    }
                    if fields.isEmpty { dictionary.removeValue(forKey: name) }
                    else { dictionary[name] = fields }
                    domainChanges += 1
                }
                guard domainChanges > 0 else { continue }
                guard PropertyListSerialization.propertyList(dictionary, isValidFor: .binary) else {
                    throw FlagError("Edited domain plist is invalid")
                }
                let staged = try PropertyListSerialization.data(
                    fromPropertyList: dictionary, format: .binary, options: 0)
                guard staged.count <= maxFileSize else {
                    throw FlagError("Edited domain plist is too large")
                }
                guard staged != current else { continue }
                let owner = try info(target, directory: false) ?? directoryInfo
                let mode: mode_t = current == nil ? 0o644 : (owner.st_mode & 0o777)
                guard mode & 0o444 != 0 else {
                    throw FlagError("Cannot verify a non-readable override file")
                }
                guard try readFile(target, mgr: mgr) == current else {
                    throw FlagError("\(domain) changed during the write")
                }

                let temporary = "\(domainDirectory)/.\(domain).\(UUID().uuidString).tmp"
                let fd = temporary.withCString { open($0, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600) }
                guard fd >= 0 else { throw FlagError("Could not create staging file: errno \(errno)") }
                var offset = 0
                let writeResult = staged.withUnsafeBytes { bytes -> Bool in
                    guard let base = bytes.baseAddress else { return false }
                    while offset < bytes.count {
                        let amount = write(fd, base.advanced(by: offset), bytes.count - offset)
                        if amount <= 0 { return false }
                        offset += amount
                    }
                    return true
                }
                let finishResult = writeResult && fchmod(fd, mode) == 0 && fsync(fd) == 0
                let closeResult = close(fd) == 0
                guard finishResult, closeResult else {
                    temporary.withCString { _ = unlink($0) }
                    throw FlagError("Could not finish staging file: errno \(errno)")
                }
                guard mgr.apfsown(path: temporary, uid: owner.st_uid, gid: owner.st_gid) else {
                    temporary.withCString { _ = unlink($0) }
                    throw FlagError("Could not preserve override file ownership")
                }
                guard temporary.withCString({ source in target.withCString { rename(source, $0) } }) == 0 else {
                    temporary.withCString { _ = unlink($0) }
                    throw FlagError("Could not replace override file: errno \(errno)")
                }

                // Write the final contents through lara's kernel write (vfs_overwritefile).
                let kernelWrite = mgr.lara_overwritefile(target: target, data: staged, fallback_vfs: true)
                guard kernelWrite.ok else {
                    throw FlagError("Kernel write failed: \(kernelWrite.message)")
                }
                let directoryFD = domainDirectory.withCString { open($0, O_RDONLY) }
                if directoryFD >= 0 { _ = fsync(directoryFD); _ = close(directoryFD) }
                guard let verify = try readFile(target, mgr: mgr), verify == staged else {
                    throw FlagError("Override readback differs for \(domain)")
                }
                changedFlags += domainChanges
                changedDomains += 1
            }
        }
        return FlagStorageBatchResult(changedFlags: changedFlags, changedDomains: changedDomains)
    }
}
