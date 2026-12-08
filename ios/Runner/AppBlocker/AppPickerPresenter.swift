import FamilyControls
import SwiftUI
import UIKit

/// Shows Apple's app picker (FamilyActivityPicker). iOS does not let apps list other
/// installed apps, so this replaces Android's installed-apps screen. The user can also
/// pick whole categories (e.g. "Games") and websites.
final class AppPickerPresenter {

    enum PresentError: Error { case noWindow }

    /// Calls [completion] exactly once: the new selection on Save, nil on Cancel.
    func present(
        initial: FamilyActivitySelection,
        completion: @escaping (FamilyActivitySelection?) -> Void
    ) throws {
        guard let presenter = Self.topViewController() else { throw PresentError.noWindow }

        var hosting: UIHostingController<AppPickerView>?
        let view = AppPickerView(
            selection: initial,
            onSave: { selection in hosting?.dismiss(animated: true) { completion(selection) } },
            onCancel: { hosting?.dismiss(animated: true) { completion(nil) } }
        )
        let controller = UIHostingController(rootView: view)
        // A swipe-down dismissal would skip both callbacks and leave Flutter waiting.
        controller.isModalInPresentation = true
        hosting = controller
        presenter.present(controller, animated: true)
    }

    private static func topViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        var top = scene?.windows.first { $0.isKeyWindow }?.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }
}

struct AppPickerView: View {
    @State var selection: FamilyActivitySelection
    let onSave: (FamilyActivitySelection) -> Void
    let onCancel: () -> Void

    var body: some View {
        NavigationView {
            FamilyActivityPicker(selection: $selection)
                .navigationTitle("Choose what to block")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel", action: onCancel)
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") { onSave(selection) }
                    }
                }
        }
        .navigationViewStyle(.stack)
    }
}
