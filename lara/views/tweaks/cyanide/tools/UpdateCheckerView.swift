//
//  UpdateCheckerView.swift
//  KernelX
//
//  Update checker UI.
//

import SwiftUI

struct UpdateCheckerView: View {
    @ObservedObject private var checker = UpdateCheckerLogic.shared
    @AppStorage("kx.update.autoCheckOnOpen") private var autoCheckOnOpen = true

    var body: some View {
        List {
            Section {
                LabeledContent("Current version", value: "v\(checker.currentVersion)")
                if let latest = checker.latestVersion {
                    LabeledContent("Latest release", value: "v\(latest)")
                }
                if checker.checking {
                    HStack {
                        Text("Checking...")
                        Spacer()
                        ProgressView()
                    }
                }
                if let status = checker.status, !status.isEmpty {
                    Text(L(status))
                        .font(.footnote)
                        .foregroundColor(checker.updateAvailable ? .orange : .secondary)
                }
            } header: {
                HeaderLabel(text: "Status", icon: "arrow.triangle.2.circlepath")
            } footer: {
                Text("Checks the public KernelX GitHub releases feed. KernelX also checks once on app launch, at most once every 24 hours.")
            }

            Section {
                Button {
                    checker.check(manual: true)
                } label: {
                    Label("Check for Updates", systemImage: "arrow.clockwise")
                }
                .disabled(checker.checking)
                if checker.updateAvailable {
                    if let urlString = checker.downloadURL, let url = URL(string: urlString) {
                        Link(destination: url) {
                            Label("Download KernelX.ipa", systemImage: "square.and.arrow.down")
                        }
                    }
                    if let urlString = checker.latestURL, let url = URL(string: urlString) {
                        Link(destination: url) {
                            Label("View Release", systemImage: "arrow.up.forward.app")
                        }
                    } else if let url = URL(string: UpdateCheckerLogic.releasesPage) {
                        Link(destination: url) {
                            Label("View Releases", systemImage: "arrow.up.forward.app")
                        }
                    }
                    Button {
                        checker.skipLatest()
                    } label: {
                        Label("Skip This Version", systemImage: "forward.end")
                    }
                    Button {
                        checker.snoozeLatest()
                    } label: {
                        Label("Remind Me Later", systemImage: "clock")
                    }
                }
            } header: {
                HeaderLabel(text: "Actions", icon: "wrench.and.screwdriver")
            } footer: {
                Text("Download the new KernelX.ipa in Safari, then install it with your signing or sideload tool.")
            }

            if let notes = checker.releaseNotes, !notes.isEmpty, checker.updateAvailable {
                Section {
                    Text(notes)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundColor(.secondary)
                        .textSelection(.enabled)
                } header: {
                    HeaderLabel(text: "Release Notes", icon: "doc.text")
                }
            }

            Section {
                Toggle("Auto-check when this screen opens", isOn: $autoCheckOnOpen)
            } header: {
                HeaderLabel(text: "Options", icon: "gearshape")
            } footer: {
                Text("KernelX checks for updates on app launch and throttles the check to once every 24 hours. Turn this off to stop automatic checks.")
            }
        }
        .navigationTitle("Update Checker")
        .onAppear {
            if autoCheckOnOpen {
                checker.checkIfNeeded()
            }
        }
    }
}
