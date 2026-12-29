//
//  GetLicenseDict.swift
//  PartyUI
//
//  Created by lunginspector on 2/14/26.
//

import Foundation

public func getLicenseDict() -> [String : String] {
    var licenseDict: [String : String] = [:]
    let fm = FileManager.default
    let bundleURL = Bundle.main.bundleURL

    if let enumerator = fm.enumerator(at: bundleURL,
                                      includingPropertiesForKeys: [.isRegularFileKey],
                                      options: [.skipsHiddenFiles]) {
        for case let url as URL in enumerator {
            let ext = url.pathExtension.lowercased()
            guard ext == "txt" || ext == "md" else { continue }
            let fileName = url.deletingPathExtension().lastPathComponent
            let upper = fileName.uppercased()
            guard upper.hasPrefix("LICENSE") || upper.hasPrefix("NOTICE") else { continue }
            if let licenseText = try? String(contentsOf: url, encoding: .utf8), !licenseText.isEmpty {
                licenseDict[fileName] = licenseText
            }
        }
    }
    return licenseDict
}
