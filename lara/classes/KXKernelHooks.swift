//
//  KXKernelHooks.swift
//  lara
//
//  Installs KXKernelFile.hooks for the Tweaks pages: directory listing,
//  reading, writing and ownership change through lara's kernel VFS layer.
//  The hooks use the C kernel layer directly (vfs_listdir / vfs_read /
//  vfs_overwritefile / apfs_own), so they are safe to call from any thread.
//

import Foundation
import Darwin
import TweaksKit

nonisolated enum KXKernelHooks {
    static func install() {
        KXKernelFile.hooks = KXKernelFile.Hooks(
            isReady: { vfs_isready() && ds_is_ready() },
            list: { path in kernelList(path) },
            read: { path, maxSize in kernelRead(path, maxSize: maxSize) },
            write: { path, data in kernelWrite(path, data: data) },
            own: { path, uid, gid in kernelOwn(path, uid: uid, gid: gid) }
        )
    }

    private static func kernelList(_ path: String) -> [(name: String, isDir: Bool)]? {
        var ptr: UnsafeMutablePointer<vfs_entry_t>?
        var count: Int32 = 0
        let r = path.withCString { vfs_listdir($0, &ptr, &count) }
        guard r == 0, let entries = ptr else { return nil }
        defer { vfs_freelisting(entries) }
        var items: [(name: String, isDir: Bool)] = []
        for i in 0..<Int(count) {
            let e = entries[i]
            let name = withUnsafePointer(to: e.name) { p in
                p.withMemoryRebound(to: CChar.self, capacity: 256) { String(cString: $0) }
            }
            items.append((name, e.d_type == 4))
        }
        return items
    }

    private static func kernelRead(_ path: String, maxSize: Int) -> Data? {
        let size = path.withCString { vfs_filesize($0) }
        guard size >= 0, size <= Int64(maxSize) else { return nil }
        if size == 0 { return Data() }
        var bytes = [UInt8](repeating: 0, count: Int(size))
        let n = path.withCString { vfs_read($0, &bytes, Int(size), 0) }
        guard n > 0 else { return nil }
        return Data(bytes.prefix(Int(n)))
    }

    private static func kernelWrite(_ path: String, data: Data) -> Bool {
        // Plain write first: after the ownership loan the file is owned by this
        // process, and KernelX's sandbox escape lets the app open it.
        let fd = path.withCString { open($0, O_WRONLY | O_TRUNC) }
        if fd >= 0 {
            var ok = data.isEmpty
            if !data.isEmpty {
                data.withUnsafeBytes { raw in
                    guard let base = raw.baseAddress else { return }
                    var offset = 0
                    ok = true
                    while offset < raw.count {
                        let n = write(fd, base.advanced(by: offset), raw.count - offset)
                        if n <= 0 { ok = false; break }
                        offset += n
                    }
                }
            }
            let synced = fsync(fd) == 0
            _ = close(fd)
            if ok && synced { return true }
        }
        // Kernel fallback: same-size-or-smaller overwrite through vfs_overwritefile.
        let tmp = NSTemporaryDirectory() + "kx_vfs_\(arc4random()).bin"
        do { try data.write(to: URL(fileURLWithPath: tmp)) } catch { return false }
        defer { try? FileManager.default.removeItem(atPath: tmp) }
        let r = path.withCString { dst in tmp.withCString { src in vfs_overwritefile(dst, src) } }
        return r == 0
    }

    private static func kernelOwn(_ path: String, uid: UInt32, gid: UInt32) -> Bool {
        let r = path.withCString { apfs_own($0, uid_t(uid), gid_t(gid)) }
        return r == 0
    }
}
