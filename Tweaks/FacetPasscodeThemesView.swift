//  FacetPasscodeThemesView.swift
//  Tweaks
//
//  Passcode Themes, ported from Facet by huamidev (huami1314/Facet,
//  Sources/App/LockScreenTool.swift + KeypadThemeStore.swift, GPL-3.0).
//  Imports a .passthm / ZIP key set, checks the native TelephonyUI
//  keypad cache, and writes the ten digit images through the kernel file
//  layer with backup, verify and rollback.
//

import SwiftUI
import UniformTypeIdentifiers
import UIKit

struct FacetPasscodeThemesView: View {
    @EnvironmentObject private var lang: WTLangStore
    @State private var digits: [Data] = []
    @State private var themeName = ""
    @State private var snapshot: KeypadThemeStore.Snapshot?
    @State private var checkError: String?
    @State private var checking = true
    @State private var busy = false
    @State private var busyTitle = ""
    @State private var feedback: String?
    @State private var hasSavedArtwork = false
    @State private var showImporter = false
    @State private var confirmApply = false
    @State private var confirmRestore = false
    @State private var importing = false

    private var canApply: Bool {
        digits.count == 10 && snapshot?.canApply == true && !checking && !busy && !importing
    }

    var body: some View {
        Form {
            importSection
            previewSection
            systemSection
            backupSection
            restoreSection
        }
        .navigationTitle(lang.tr("Passcode Themes"))
        .navigationBarTitleDisplayMode(.inline)
        .disabled(busy)
        .onAppear { refresh() }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.item],
            allowsMultipleSelection: false
        ) { result in
            handleImport(result)
        }
        .confirmationDialog(
            lang.tr("Apply this passcode theme?"),
            isPresented: $confirmApply,
            titleVisibility: .visible
        ) {
            Button(lang.tr("Apply")) { applyTheme() }
            Button(lang.tr("Cancel"), role: .cancel) {}
        } message: {
            Text(lang.tr("KernelX will save the existing key artwork, replace it with the imported images, and read the files back to verify the write."))
        }
        .confirmationDialog(
            lang.tr("Restore original passcode theme?"),
            isPresented: $confirmRestore,
            titleVisibility: .visible
        ) {
            Button(lang.tr("Restore"), role: .destructive) { restoreTheme() }
            Button(lang.tr("Cancel"), role: .cancel) {}
        } message: {
            Text(lang.tr("The saved original key artwork is written back and verified."))
        }
        .alert(lang.tr("Passcode Themes"), isPresented: Binding(
            get: { feedback != nil },
            set: { if !$0 { feedback = nil } }
        )) {
            Button("OK", role: .cancel) { feedback = nil }
        } message: {
            Text(feedback ?? "")
        }
        .overlay {
            if busy {
                VStack(spacing: 10) {
                    ProgressView()
                    Text(busyTitle).font(.subheadline.weight(.medium))
                }
                .padding(18)
                .frame(maxWidth: 300, alignment: .leading)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
    }

    // MARK: - Sections

    private var importSection: some View {
        Section {
            Button {
                showImporter = true
            } label: {
                Label(importing ? lang.tr("Reading selected theme…")
                                : lang.tr("Import .passthm / ZIP File"),
                      systemImage: "square.and.arrow.down")
            }
            .disabled(importing)
        } header: {
            Text(lang.tr("Import Theme"))
        } footer: {
            Text(lang.tr("Choose a .passthm or ZIP with one PNG or JPG image for each digit 0–9."))
        }
    }

    private var previewSection: some View {
        Section {
            if digits.count == 10 {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 12) {
                    ForEach(0..<10, id: \.self) { digit in
                        FacetPasscodeKeyThumbnail(data: digits[digit], digit: digit)
                    }
                }
                .padding(.vertical, 4)
                if !themeName.isEmpty {
                    Text(themeName).font(.caption).foregroundStyle(.secondary)
                }
                Button(role: .destructive) {
                    digits = []
                    themeName = ""
                } label: {
                    Label(lang.tr("Remove Imported Theme"), systemImage: "xmark.circle")
                }
                Button {
                    confirmApply = true
                } label: {
                    Label(lang.tr("Apply Passcode Theme"), systemImage: "checkmark.circle")
                }
                .disabled(!canApply)
            } else {
                Text(lang.tr("No theme imported yet. Import a .passthm or ZIP file to preview the ten keys."))
                    .font(.footnote).foregroundStyle(.secondary)
            }
        } header: {
            Text(lang.tr("Current Theme"))
        }
    }

    private var systemSection: some View {
        Section {
            if checking {
                HStack(spacing: 10) {
                    ProgressView()
                    Text(lang.tr("Preparing system keypad…")).font(.footnote)
                }
            } else if let checkError {
                VStack(alignment: .leading, spacing: 5) {
                    Label(lang.tr("System keypad check failed"), systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red)
                    Text(checkError).font(.footnote).textSelection(.enabled)
                }
                Button {
                    refresh()
                } label: {
                    Label(lang.tr("Retry"), systemImage: "arrow.clockwise")
                }
            } else if let snapshot, snapshot.canApply {
                Label(lang.tr("System keypad ready"), systemImage: "checkmark.circle.fill")
                    .font(.footnote).foregroundStyle(.green)
                Text(String(format: lang.tr("%d key files found in %d cache folders."),
                            snapshot.targetCount, snapshot.directories.count))
                    .font(.caption).foregroundStyle(.secondary)
            } else if let snapshot, !snapshot.issues.isEmpty {
                Text(snapshot.issues.joined(separator: "\n"))
                    .font(.footnote).foregroundStyle(.secondary)
            }
        } header: {
            Text(lang.tr("System Keypad"))
        } footer: {
            Text(lang.tr("Open the passcode keypad once on this iPhone, then tap Retry if no key files are found."))
        }
    }

    private var backupSection: some View {
        Section {
            LabeledContent(lang.tr("Saved Key Artwork"),
                           value: hasSavedArtwork ? lang.tr("Available") : lang.tr("Not created yet"))
        } header: {
            Text(lang.tr("Backup"))
        } footer: {
            Text(lang.tr("The saved artwork is the state before the first apply. Later changes keep that saved copy."))
        }
    }

    private var restoreSection: some View {
        Section {
            Button(role: .destructive) {
                confirmRestore = true
            } label: {
                Label(lang.tr("Restore original passcode theme"), systemImage: "arrow.uturn.backward")
            }
            .disabled(!hasSavedArtwork || busy)
        }
    }

    // MARK: - Actions

    private func refresh() {
        checking = true
        checkError = nil
        hasSavedArtwork = KeypadThemeStore.shared.hasBackup
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let snap = try KeypadThemeStore.shared.inspect()
                DispatchQueue.main.async {
                    snapshot = snap
                    hasSavedArtwork = KeypadThemeStore.shared.hasBackup
                    checking = false
                }
            } catch {
                DispatchQueue.main.async {
                    checkError = PasscodeThemeErrorText.message(error)
                    checking = false
                }
            }
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            feedback = error.localizedDescription
        case .success(let urls):
            guard let url = urls.first else { return }
            importing = true
            let scoped = url.startAccessingSecurityScopedResource()
            let tmp = FileManager.default.temporaryDirectory
                .appendingPathComponent("facet_import_\(UUID().uuidString).passthm")
            let name = url.deletingPathExtension().lastPathComponent
            DispatchQueue.global(qos: .userInitiated).async {
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                do {
                    let data = try Data(contentsOf: url)
                    try data.write(to: tmp, options: .atomic)
                } catch {
                    DispatchQueue.main.async {
                        importing = false
                        feedback = error.localizedDescription
                    }
                    return
                }
                let inspected = PasscodeThemeReader.inspect(url: tmp)
                try? FileManager.default.removeItem(at: tmp)
                DispatchQueue.main.async {
                    importing = false
                    guard let raw = inspected?.rawData else {
                        feedback = lang.tr("Failed to read the theme — invalid or unsupported format.")
                        return
                    }
                    let ordered = (0...9).map { raw[String($0)] ?? Data() }
                    guard ordered.count == 10, ordered.allSatisfy({ !$0.isEmpty }) else {
                        feedback = lang.tr("Choose a ZIP or .passthm with one image per digit, 0–9.")
                        return
                    }
                    digits = ordered
                    themeName = name
                }
            }
        }
    }

    private func applyTheme() {
        guard canApply else { return }
        busy = true
        busyTitle = lang.tr("Applying passcode theme…")
        let images = digits
        DispatchQueue.global(qos: .userInitiated).async {
            var message: String
            do {
                let report = try KeypadThemeStore.shared.apply(digits: images)
                message = String(format: lang.tr("Passcode theme applied. %d files written and verified. Lock your iPhone to see it. If it does not show, restart your iPhone manually."), report.fileCount)
            } catch {
                message = PasscodeThemeErrorText.message(error)
            }
            DispatchQueue.main.async {
                hasSavedArtwork = KeypadThemeStore.shared.hasBackup
                busy = false
                feedback = message
            }
        }
    }

    private func restoreTheme() {
        busy = true
        busyTitle = lang.tr("Restoring original theme…")
        DispatchQueue.global(qos: .userInitiated).async {
            var message: String
            do {
                let report = try KeypadThemeStore.shared.restore()
                message = String(format: lang.tr("Original passcode theme restored. %d files written and verified."), report.fileCount)
            } catch {
                message = PasscodeThemeErrorText.message(error)
            }
            DispatchQueue.main.async {
                hasSavedArtwork = KeypadThemeStore.shared.hasBackup
                busy = false
                feedback = message
            }
        }
    }
}

private struct FacetPasscodeKeyThumbnail: View {
    let data: Data
    let digit: Int

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                Color(white: 0.45)
                if let image = UIImage(data: data) {
                    Image(uiImage: image).resizable().scaledToFit()
                } else {
                    Image(systemName: "exclamationmark.triangle").foregroundStyle(.secondary)
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 56)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            Text(String(digit))
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
