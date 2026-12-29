// WSStatusBarFeature.swift — Tweaks/PartialRestore26
//
// Status Bar overrides through the PartialRestore26 engine
// (pairing file + VPN tunnel, no kernel read/write). The payload is
// the same StatusBarOverrides.archive the direct route writes,
// delivered to HomeDomain (Library/SpringBoard/). iOS 27+ only: the
// archive is the iOS 27 format. The device does NOT reboot at the
// end — the menu tells the user to restart the iPhone manually.

import Foundation

struct WSStatusBarFeature: WSFeature {
    let options: WTStatusBarOptions

    let id = "status-bar"
    let displayName = "Status Bar"
    let isRisky = false
    let effectDescription =
        "Writes the Status Bar override archive (carrier name, service badge, signal bars, network label, clock text, battery value, Wi-Fi bars, icon hides) through a partial restore. Restart the iPhone manually afterwards."

    static let domain = "HomeDomain"
    static let relativePath = "Library/SpringBoard/StatusBarOverrides.archive"

    var touchedPaths: [(domain: String, relativePath: String)] {
        [(Self.domain, Self.relativePath)]
    }

    func payloads(currentFiles: [String: Data], ios27: Bool) throws -> [WSTweakPayload] {
        guard let data = WTStatusBarFacet.data(from: options), !data.isEmpty else {
            throw WSError("Could not build StatusBarOverrides.archive — nothing was sent.")
        }
        return [WSTweakPayload(domain: Self.domain,
                               relativePath: Self.relativePath,
                               contents: data,
                               owner: nil)]
    }
}
