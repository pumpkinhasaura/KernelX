//
//  HeaderLabel.swift
//  PartyUI
//
//  Created by lunginspector on 3/3/26.
//

import SwiftUI

public struct HeaderLabel: View {
    var text: String
    var icon: String
    @ObservedObject private var theme = AppTheme.shared
    
    public init(text: String, icon: String) {
        self.text = text
        self.icon = icon
    }
    
    public var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundStyle(theme.headerIconColor(for: text))
                .frame(width: width.headerIcon, alignment: .center)
            Text(L(text))
        }
    }
}
