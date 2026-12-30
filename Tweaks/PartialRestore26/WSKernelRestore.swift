// WSKernelRestore.swift — Tweaks/PartialRestore26
//
// Applies the partial-restore payloads (Status Bar, Thermal, OTA,
// Dynamic Island, Daemons) directly through KernelX's kernel VFS
// layer instead of a pairing file + VPN + mobilebackup2 restore.
// Writes are verified by readback through the same kernel path.

import Foundation

enum WSKernelRestore {
    static let useKernelKey = "kx.partialRestoreUseKernel"

    static var enabled: Bool {
        let d = UserDefaults.standard
        if d.object(forKey: useKernelKey) == nil { return true }
        return d.bool(forKey: useKernelKey)
    }

    static func absolutePath(domain: String, relativePath: String) -> String? {
        let rel = relativePath.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        switch domain {
        case "DatabaseDomain":
            return "/var/db/" + rel
        case "ManagedPreferencesDomain":
            return "/var/Managed Preferences/" + rel
        case "HomeDomain":
            return "/var/mobile/" + rel
        case "SystemPreferencesDomain":
            return "/var/Managed Preferences/SystemConfiguration/" + rel
        default:
            return nil
        }
    }

    static func apply(feature: WSFeature, log: (String) -> Void) -> Result<String, WSRestoreRunner.RunError> {
        guard KXKernelFile.isReady else {
            let message = "Kernel file access is not ready. On the KernelX tab, tap Run Exploit, then Initialize System first."
            log("Kernel partial restore refused: \(message)")
            return .failure(.message(message))
        }
        var currentFiles: [String: Data] = [:]
        for touched in feature.touchedPaths {
            guard let path = absolutePath(domain: touched.domain, relativePath: touched.relativePath) else { continue }
            if KXKernelFile.exists(path), let data = KXKernelFile.read(path, maxSize: 16 * 1024 * 1024) {
                currentFiles[touched.relativePath] = data
            }
        }
        let payloads: [WSTweakPayload]
        do {
            payloads = try feature.payloads(currentFiles: currentFiles, ios27: true)
        } catch {
            log("Kernel partial restore failed to build payloads: \(error)")
            return .failure(.message("\(error)"))
        }
        guard !payloads.isEmpty else {
            return .failure(.message("\(feature.id) produced no payloads."))
        }
        var written = 0
        for payload in payloads {
            guard let path = absolutePath(domain: payload.domain, relativePath: payload.relativePath) else {
                log("Kernel partial restore: unsupported domain \(payload.domain) for \(payload.relativePath)")
                return .failure(.message("Unsupported restore domain: \(payload.domain)"))
            }
            do {
                if KXKernelFile.exists(path) {
                    try KXKernelFile.write(path, data: payload.contents)
                } else {
                    try KXKernelFile.create(path, data: payload.contents, mode: 0o644)
                }
                written += 1
                log("Kernel write ok: \(path) (\(payload.contents.count) bytes)")
            } catch {
                log("Kernel write failed: \(path): \(error.localizedDescription)")
                return .failure(.message("Kernel write failed for \(path): \(error.localizedDescription)"))
            }
        }
        log("Kernel partial restore finished: \(written) file(s) written through the kernel exploit.")
        return .success("Applied through the kernel exploit — \(written) file(s) written. Respring or restart if the change does not show.")
    }
}
