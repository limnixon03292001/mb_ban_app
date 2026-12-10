import FamilyControls
import Foundation

/// Persists the blocking configuration (the iOS twin of Android's BlockingConfigStore).
///
/// The selection holds opaque tokens from Apple's app picker: iOS never tells us which
/// apps they are, only lets us shield them (and show them in Apple's own views).
final class BlockingConfigStore {

    private let defaults = UserDefaults.standard

    var isProtectionEnabled: Bool {
        get { defaults.bool(forKey: Keys.protectionEnabled) }
        set { defaults.set(newValue, forKey: Keys.protectionEnabled) }
    }

    var isStrictModeEnabled: Bool {
        get { defaults.bool(forKey: Keys.strictModeEnabled) }
        set { defaults.set(newValue, forKey: Keys.strictModeEnabled) }
    }

    /// The first-launch introduction and setup guide were finished (or skipped).
    var isOnboardingCompleted: Bool {
        get { defaults.bool(forKey: Keys.onboardingCompleted) }
        set { defaults.set(newValue, forKey: Keys.onboardingCompleted) }
    }

    var selection: FamilyActivitySelection {
        get {
            guard let data = defaults.data(forKey: Keys.selection) else {
                return FamilyActivitySelection()
            }
            do {
                return try JSONDecoder().decode(FamilyActivitySelection.self, from: data)
            } catch {
                NSLog("AppBlocker: could not read saved selection: \(error)")
                return FamilyActivitySelection()
            }
        }
        set {
            do {
                defaults.set(try JSONEncoder().encode(newValue), forKey: Keys.selection)
            } catch {
                NSLog("AppBlocker: could not save selection: \(error)")
            }
        }
    }

    /// Apps + categories (e.g. "Games") + websites chosen in the picker.
    var selectedItemCount: Int {
        let current = selection
        return current.applicationTokens.count + current.categoryTokens.count +
            current.webDomainTokens.count
    }

    private enum Keys {
        static let protectionEnabled = "protection_enabled"
        static let strictModeEnabled = "strict_mode_enabled"
        static let selection = "family_activity_selection"
        static let onboardingCompleted = "onboarding_completed"
    }
}
