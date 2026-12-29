//
//  WarningSheetView.swift
//  KernelX
//

import SwiftUI

/// Shown once on first launch. The user must accept the risks before using KernelX.
struct KXWarningSheet: View {
    @AppStorage("hasAcknowledgedWarning") private var hasAcknowledgedWarning = false
    @State private var showCredits = false

    var body: some View {
        NavigationStack {
            Group {
                if showCredits {
                    creditsPage
                } else {
                    warningPage
                }
            }
            .navigationTitle(showCredits ? L("Credits") : L("Warning"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .interactiveDismissDisabled(true)
    }

    /// First-launch credits after the warning: the same list as the
    /// "Credits & licenses" section at the KernelX README.
    private var creditsPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(.pink)
                    Text(L("Credits"))
                        .font(.title2.weight(.bold))
                }
                .padding(.top, 8)

                Text(L("KernelX exists because of these people and projects. Thank you!"))
                    .font(.headline)

                Text(L("These are the credits from the top of the KernelX README. They made these tools."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 12) {
                    creditRow("KernelX", L("unified app (lara shell + bundled TweaksKit)."))
                    creditRow("Ping-2o", L("lara-f2 fork maintainer: signed remote offsets, profile verification, wide-VA/MTE pointer handling."))
                    creditRow("rooootdev", L("original lara developer."))
                    creditRow("0xjohnny and Revealer-team/Terminus", L("Terminus kernel R/W runtime (GPL-3.0)."))
                    creditRow("adnan120hz/WorkTweaks and other open-source tweak authors", L("Tweaks feature pages (TweaksKit)."))
                    creditRow("RomashkaTea", L("Feature Flags port from ios-flagflipper; Fluidity animation speed."))
                    creditRow("Cyanide / cyanide-ios (kolbicz, d1y)", L("ported tweak logic and UI."))
                    creditRow("Cylinder-Reborn / Cylinder", L("Ryan Nair (ryannair05), Reed Weichler (rweichler) and bundled script contributors; embedded Lua 5.5.1 (Lua.org, PUC-Rio)."))
                    creditRow("opa334", L("ChOma, XPF, Dopamine."))
                    creditRow("Alfie CG", L("libgrabkernel2."))
                    creditRow("Siguza", L("libkrw."))
                    creditRow("wh1te4ever", L("kernel-exploit helper and research."))
                    creditRow("0xjohnny, ecc521, forcequit, htrowii, weezerOSINT, Zword", L("Terminus ANE exploit, KASLR and RemoteCall research."))
                    creditRow("CVE-2026-132412", L("public decmpfs leak writeup (willenborg.dev/blog/missed-a-spot)."))
                    creditRow("ios-offsets-db", L("Ping-2o/ios-offsets-db and the lara-f2.pages.dev Worker/Pages edge. KernelX bundles a snapshot of the signed profiles for offline use."))
                    creditRow("LSNguyen", L("found the iCloud Drive Sync requirement for hotd0g Status Bar features."))
                }

                Text(L("Licenses: KernelX is under GNU AGPL-3.0. The Terminus runtime is GPL-3.0. WorkTweaks and the Feature Flags port are AGPL-3.0. The Cyanide ports are AGPL-3.0. Fluidity is GPL-3.0. Cylinder and embedded Lua 5.5.1 are MIT. Full list: Settings > About > Credits and CREDITS.md."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                hasAcknowledgedWarning = true
            } label: {
                Text(L("Continue"))
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(20)
        }
    }

    private func creditRow(_ name: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name)
                .font(.subheadline.weight(.semibold))
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var warningPage: some View {
        ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 34))
                            .foregroundStyle(.orange)
                        Text(L("Use at your own risk"))
                            .font(.title2.weight(.bold))
                    }
                    .padding(.top, 8)

                    Text(L("KernelX reads and writes kernel memory and changes system files. Wrong use can crash, bootloop, or corrupt your device."))

                    Text(L("By continuing you agree that:"))
                        .fontWeight(.semibold)

                    VStack(alignment: .leading, spacing: 12) {
                        warningRow("exclamationmark.triangle", L("You use KernelX only on devices you own or are allowed to test."))
                        warningRow("externaldrive.badge.xmark", L("You made a backup. KernelX can cause data loss and a full restore."))
                        warningRow("wifi.slash", L("KernelX needs a signed profile from a remote server. Unsupported devices or builds fail closed."))
                        warningRow("lock.shield", L("KernelX gives no warranty. The authors are not responsible for damage, data loss, or account bans."))
                        warningRow("slowmo", L("The Legacy F2 engine is slower, and can take a long time to finish."))
                        warningRow("arrow.clockwise", L("If a session wedges, reboot the device before you start again."))
                    }

                    Text(L("Do not use KernelX to bypass Apple services, unlock stolen devices, or break the law. Apple may void your warranty or restrict your account."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    Text(L("KernelX is free software under the GNU AGPL-3.0. It changes system memory only while it runs and does not keep changes after a reboot, except for files you edit with the tweaks."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    withAnimation { showCredits = true }
                } label: {
                    Text(L("I Understand"))
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding(20)
            }
        }

    private func warningRow(_ icon: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(.orange)
                .frame(width: 22)
            Text(text)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
