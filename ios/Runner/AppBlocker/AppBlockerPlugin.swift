import Flutter
import UIKit

/// iOS side of the "app_blocker/native" channel (the twin of Android's
/// AppBlockerChannelHandler). Only routes calls; the work happens in the other classes.
///
/// iOS differences, reflected in the Flutter UI:
/// - "pickApps" opens Apple's picker; there is no "getInstalledApps".
/// - "requestScreenTimeAccess" replaces Android's accessibility settings.
/// - iOS does not tell apps when its shield blocks something, so blockCount stays 0.
final class AppBlockerPlugin: NSObject, FlutterPlugin {

    private let store = BlockingConfigStore()
    private let shield = ShieldController()
    private let authorization = ScreenTimeAuthorization()
    private let parentPin = ParentPin()
    private let picker = AppPickerPresenter()

    static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "app_blocker/native",
            binaryMessenger: registrar.messenger()
        )
        let instance = AppBlockerPlugin()
        registrar.addMethodCallDelegate(instance, channel: channel)
        instance.applyShield()
    }

    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let arguments = call.arguments as? [String: Any]
        switch call.method {
        case "getBlockingConfig":
            result(configMap())

        case "setProtectionEnabled":
            if let error = strictModeError() { return result(error) }
            guard let enabled = arguments?["enabled"] as? Bool else {
                return result(Self.invalidArgument("enabled"))
            }
            store.isProtectionEnabled = enabled
            applyShield()
            result(configMap())

        case "pickApps":
            pickApps(result: result)

        case "getPermissionStatus":
            result(["screenTimeAuthorized": authorization.isApproved])

        case "requestScreenTimeAccess":
            Task { @MainActor [self] in
                do {
                    try await authorization.requestForChild()
                    applyShield()
                    result(["screenTimeAuthorized": authorization.isApproved])
                } catch {
                    result(FlutterError(
                        code: "AUTHORIZATION_FAILED",
                        message: authorization.describe(error),
                        details: nil
                    ))
                }
            }

        case "enableStrictMode":
            enableStrictMode(pin: arguments?["pin"] as? String, result: result)

        case "disableStrictMode":
            disableStrictMode(pin: arguments?["pin"] as? String ?? "", result: result)

        case "setOnboardingCompleted":
            guard let completed = arguments?["completed"] as? Bool else {
                return result(Self.invalidArgument("completed"))
            }
            store.isOnboardingCompleted = completed
            result(configMap())

        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func pickApps(result: @escaping FlutterResult) {
        if let error = strictModeError() { return result(error) }
        guard authorization.isApproved else {
            return result(FlutterError(
                code: "NOT_AUTHORIZED",
                message: "Allow Screen Time access first (Permissions).",
                details: nil
            ))
        }
        do {
            try picker.present(initial: store.selection) { [weak self] selection in
                guard let self else { return }
                if let selection {
                    self.store.selection = selection
                    self.applyShield()
                }
                result(self.configMap())
            }
        } catch {
            result(FlutterError(
                code: "PICKER_UNAVAILABLE",
                message: "Could not open the app picker: \(error)",
                details: nil
            ))
        }
    }

    private func enableStrictMode(pin: String?, result: FlutterResult) {
        guard let pin, ParentPin.isValidFormat(pin) else {
            return result(FlutterError(
                code: "INVALID_PIN", message: "The PIN must be 4 to 8 digits.", details: nil
            ))
        }
        // Without Screen Time access nothing is enforced; don't give a false sense of safety.
        guard authorization.isApproved else {
            return result(FlutterError(
                code: "NOT_AUTHORIZED",
                message: "Allow Screen Time access first (Permissions). " +
                    "Without it Strict mode cannot protect anything.",
                details: nil
            ))
        }
        parentPin.set(pin)
        store.isStrictModeEnabled = true
        store.isProtectionEnabled = true
        applyShield()
        result(configMap())
    }

    private func disableStrictMode(pin: String, result: FlutterResult) {
        switch parentPin.verify(pin) {
        case .correct:
            store.isStrictModeEnabled = false
            result(configMap())
        case .wrong(let attemptsLeft):
            result(FlutterError(
                code: "WRONG_PIN",
                message: "Wrong PIN. \(attemptsLeft) attempt(s) left before a " +
                    "\(ParentPin.lockoutSeconds)-second lockout.",
                details: nil
            ))
        case .lockedOut(let secondsLeft):
            result(FlutterError(
                code: "PIN_LOCKED",
                message: "Too many wrong attempts. Try again in \(secondsLeft) seconds.",
                details: nil
            ))
        }
    }

    /// Locked controls are enforced here too, not only by disabled widgets in Flutter.
    private func strictModeError() -> FlutterError? {
        guard store.isStrictModeEnabled else { return nil }
        return FlutterError(
            code: "STRICT_MODE_ACTIVE",
            message: "Unlock Strict mode with the parent PIN first.",
            details: nil
        )
    }

    private func applyShield() {
        shield.apply(selection: store.selection, protectionEnabled: store.isProtectionEnabled)
    }

    private func configMap() -> [String: Any] {
        [
            "protectionEnabled": store.isProtectionEnabled,
            "blockedPackages": [String](),
            "blockedAppCount": store.selectedItemCount,
            "strictModeEnabled": store.isStrictModeEnabled,
            "onboardingCompleted": store.isOnboardingCompleted,
            "blockCount": 0,
        ]
    }

    private static func invalidArgument(_ name: String) -> FlutterError {
        FlutterError(code: "INVALID_ARGUMENT", message: "'\(name)' is required", details: nil)
    }
}
