//
//  LicenseView.swift
//  PartyUI
//
//  Created by lunginspector on 2/14/26.
//

import SwiftUI

public struct LicenseView: View {
    @State var licenseDict: [String : String] = [:]
    public init() {}

    public var body: some View {
        List {
            if licenseDict.isEmpty {
                Text("No license files were found in this build.")
                    .foregroundColor(.secondary)
            }
            ForEach(licenseDict.keys.sorted(), id: \.self) { name in
                if let text = licenseDict[name] {
                    NavigationLink(destination: LicenseDetailsView(name: licenseTitle(for: name), licenseText: text)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(licenseTitle(for: name))
                            Text(name)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
        }
        .kxThemedList()
        .navigationTitle("Licenses")
        .onAppear {
            licenseDict = getLicenseDict()
        }
    }

    private func licenseTitle(for key: String) -> String {
        let parts = key.split(separator: "_").map(String.init)
        guard parts.count > 1 else { return key }
        let kind = parts[0].uppercased() == "NOTICE" ? "Notice" : "License"
        let owner = parts.dropFirst().joined(separator: " ")
        return "\(owner) - \(kind)"
    }
}

public struct LicenseDetailsView: View {
    var name: String
    var licenseText: String

    public init(name: String, licenseText: String) {
        self.name = name
        self.licenseText = licenseText
    }

    public var body: some View {
        List {
            Section(header: HeaderLabel(text: name, icon: "person.text.rectangle")) {
                Text(licenseText)
                    .font(.system(.subheadline, design: .monospaced))
                    .textSelection(.enabled)
                    .contextMenu {
                        Button(action: {
                            UIPasteboard.general.string = licenseText
                        }) {
                            Label("Copy to Clipboard", systemImage: "doc.on.doc")
                        }
                    }
            }
        }
        .kxThemedList()
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
