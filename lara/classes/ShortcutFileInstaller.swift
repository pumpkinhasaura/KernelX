import UIKit

/// Installs the bundled, signed Restart.shortcut into the app's
/// Documents folder (visible in Files > On My iPhone > KernelX) and
/// shows the system Open In menu so the Shortcuts app can add it.
/// iOS 15+ only imports signed shortcuts and an app cannot sign one
/// itself, so the app ships the signed file instead of building one.
final class ShortcutFileInstaller: NSObject, UIDocumentInteractionControllerDelegate {
    static let shared = ShortcutFileInstaller()
    private var controller: UIDocumentInteractionController?

    /// Copies Restart.shortcut from the app bundle to Documents
    /// (replacing an old copy). Returns the Documents URL, or nil
    /// when the bundled file is missing.
    @discardableResult
    func installInDocuments() -> URL? {
        guard let source = Bundle.main.url(forResource: "Restart", withExtension: "shortcut") else {
            return nil
        }
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dest = docs.appendingPathComponent("Restart.shortcut")
        try? FileManager.default.removeItem(at: dest)
        do {
            try FileManager.default.copyItem(at: source, to: dest)
        } catch {
            return nil
        }
        return dest
    }

    /// Shows the system Open In menu for the file. Pick Shortcuts
    /// there, then "Add Shortcut" in the preview.
    func openInMenu(for url: URL) {
        guard let view = Self.topViewController()?.view else { return }
        let controller = UIDocumentInteractionController(url: url)
        controller.delegate = self
        self.controller = controller
        let bounds = view.bounds
        controller.presentOpenInMenu(
            from: CGRect(x: bounds.midX, y: bounds.midY, width: 0, height: 0),
            in: view,
            animated: true
        )
    }

    func documentInteractionControllerViewControllerForPreview(_ controller: UIDocumentInteractionController) -> UIViewController {
        Self.topViewController() ?? UIViewController()
    }

    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        guard var top = scene?.windows.first(where: { $0.isKeyWindow })?.rootViewController else {
            return nil
        }
        while let presented = top.presentedViewController {
            top = presented
        }
        return top
    }
}
