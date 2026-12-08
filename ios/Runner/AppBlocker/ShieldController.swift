import FamilyControls
import ManagedSettings

/// Applies or removes the block. iOS enforces it itself with its "shield" screen:
/// it works while our app is closed, after a restart, and with no flash of the app.
/// These settings persist until we change them; re-applying them is harmless.
final class ShieldController {

    private let store = ManagedSettingsStore()

    func apply(selection: FamilyActivitySelection, protectionEnabled: Bool) {
        guard protectionEnabled else {
            store.shield.applications = nil
            store.shield.applicationCategories = nil
            store.shield.webDomains = nil
            return
        }
        store.shield.applications =
            selection.applicationTokens.isEmpty ? nil : selection.applicationTokens
        store.shield.applicationCategories =
            selection.categoryTokens.isEmpty ? nil : .specific(selection.categoryTokens)
        store.shield.webDomains =
            selection.webDomainTokens.isEmpty ? nil : selection.webDomainTokens
    }
}
