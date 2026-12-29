//
//  ThemeView.swift
//  KernelX
//
//  Appearance customization for the KernelX shell: accent colour, page
//  background, section-header icon colour and the brand header.
//

import SwiftUI

struct ThemeView: View {
    @ObservedObject private var theme = AppTheme.shared

    var body: some View {
        List {
            Section {
                KXBrandHeader()
                    .listRowBackground(
                        LinearGradient(colors: theme.brandCardColors,
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
            } header: {
                HeaderLabel(text: "Preview", icon: "eye")
            }

            Section {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 66), spacing: 12)], spacing: 14) {
                    ForEach(KXAccentPreset.allCases) { preset in
                        Button {
                            theme.useCustomAccent = false
                            theme.accentPreset = preset
                        } label: {
                            VStack(spacing: 6) {
                                ZStack {
                                    Circle()
                                        .fill(preset.color)
                                        .frame(width: 38, height: 38)
                                    if !theme.useCustomAccent && theme.accentPreset == preset {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 15, weight: .bold))
                                            .foregroundStyle(.white)
                                    }
                                }
                                Text(preset.title)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)

                Toggle("Use custom accent", isOn: $theme.useCustomAccent)

                if theme.useCustomAccent {
                    ColorPicker("Custom colour", selection: $theme.customAccent, supportsOpacity: false)
                }
            } header: {
                HeaderLabel(text: "Accent Colour", icon: "paintpalette")
            }

            Section {
                ForEach(KXBackgroundStyle.allCases) { style in
                    Button {
                        theme.backgroundStyle = style
                    } label: {
                        HStack(spacing: 12) {
                            style.preview
                                .frame(width: 44, height: 60)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8)
                                        .stroke(Color.primary.opacity(0.15), lineWidth: 1)
                                )
                            VStack(alignment: .leading, spacing: 2) {
                                Text(style.title)
                                    .foregroundStyle(.primary)
                                Text(style.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.leading)
                            }
                            Spacer()
                            if theme.backgroundStyle == style {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(theme.accent)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                HeaderLabel(text: "Background", icon: "photo")
            }

            Section {
                Picker("Icon colour", selection: $theme.headerIconStyle) {
                    ForEach(KXHeaderIconStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }
                .pickerStyle(.segmented)
            } header: {
                HeaderLabel(text: "Section Headers", icon: "list.bullet.rectangle")
            }

            Section {
                Toggle("Show KernelX brand header", isOn: $theme.showBrandHeader)
            } header: {
                HeaderLabel(text: "Main Screen", icon: "house")
            }

            Section {
                Button("Reset to defaults") {
                    theme.reset()
                }
                .foregroundStyle(.red)
            }
        }
        .kxThemedList()
        .tint(theme.accent)
        .navigationTitle("Appearance")
        .navigationBarTitleDisplayMode(.inline)
    }
}
