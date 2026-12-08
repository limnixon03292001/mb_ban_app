import FamilyControls

/// Screen Time (FamilyControls) permission, in parent-controls-child mode.
///
/// `.child` authorization only works when this device is signed in with a child's
/// Apple Account in a Family Sharing group; a parent approves it with their Apple
/// Account. Once approved, the child cannot revoke Screen Time access or delete this
/// app without the parent.
struct ScreenTimeAuthorization {

    var isApproved: Bool {
        AuthorizationCenter.shared.authorizationStatus == .approved
    }

    func requestForChild() async throws {
        try await AuthorizationCenter.shared.requestAuthorization(for: .child)
    }

    /// User-facing explanation for a failed request, never a silent failure.
    func describe(_ error: Error) -> String {
        guard let familyError = error as? FamilyControlsError else {
            return error.localizedDescription
        }
        switch familyError {
        case .invalidAccountType:
            return "This device must be signed in with a child's Apple Account that " +
                "is in a Family Sharing group. Set this up in Settings > Family."
        case .authorizationCanceled:
            return "Screen Time access was not approved."
        case .networkError:
            return "No internet connection. Connect and try again."
        case .restricted:
            return "Screen Time access is restricted on this device."
        case .authorizationConflict:
            return "Another app already manages Screen Time on this device."
        case .unavailable:
            return "Screen Time is not available on this device."
        default:
            return familyError.localizedDescription
        }
    }
}
