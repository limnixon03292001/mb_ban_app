import CommonCrypto
import Foundation

/// The parent PIN that unlocks Strict mode (the iOS twin of Android's ParentPin).
///
/// Stores only a salted PBKDF2-SHA256 hash, and rate-limits wrong attempts.
/// Prototype caveat: kept in UserDefaults; a production version should use the Keychain.
final class ParentPin {

    enum VerifyResult {
        case correct
        case wrong(attemptsLeft: Int)
        case lockedOut(secondsLeft: Int)
    }

    static let maxAttempts = 5
    static let lockoutSeconds = 60

    static func isValidFormat(_ pin: String) -> Bool {
        pin.range(of: "^[0-9]{4,8}$", options: .regularExpression) != nil
    }

    private let defaults = UserDefaults.standard

    func set(_ pin: String) {
        let salt = Data((0..<16).map { _ in UInt8.random(in: .min ... .max) })
        defaults.set(salt, forKey: Keys.salt)
        defaults.set(hash(pin, salt: salt), forKey: Keys.hash)
        defaults.set(0, forKey: Keys.failedAttempts)
        defaults.set(0.0, forKey: Keys.lockedUntil)
    }

    func verify(_ pin: String) -> VerifyResult {
        let now = Date().timeIntervalSince1970
        let lockedUntil = defaults.double(forKey: Keys.lockedUntil)
        if now < lockedUntil {
            return .lockedOut(secondsLeft: Int((lockedUntil - now).rounded(.up)))
        }

        guard let salt = defaults.data(forKey: Keys.salt),
              let expected = defaults.data(forKey: Keys.hash) else {
            // Strict mode cannot be enabled without a PIN, so this means corrupted
            // storage. Fail open rather than lock the family out for good.
            NSLog("AppBlocker: no PIN stored; allowing unlock")
            return .correct
        }

        if constantTimeEquals(hash(pin, salt: salt), expected) {
            defaults.set(0, forKey: Keys.failedAttempts)
            return .correct
        }

        let failed = defaults.integer(forKey: Keys.failedAttempts) + 1
        if failed >= Self.maxAttempts {
            defaults.set(0, forKey: Keys.failedAttempts)
            defaults.set(now + Double(Self.lockoutSeconds), forKey: Keys.lockedUntil)
            return .lockedOut(secondsLeft: Self.lockoutSeconds)
        }
        defaults.set(failed, forKey: Keys.failedAttempts)
        return .wrong(attemptsLeft: Self.maxAttempts - failed)
    }

    private func hash(_ pin: String, salt: Data) -> Data {
        var derived = Data(count: 32)
        let derivedCount = derived.count
        let status = derived.withUnsafeMutableBytes { derivedBytes in
            salt.withUnsafeBytes { saltBytes in
                CCKeyDerivationPBKDF(
                    CCPBKDFAlgorithm(kCCPBKDF2),
                    pin, pin.utf8.count,
                    saltBytes.bindMemory(to: UInt8.self).baseAddress, salt.count,
                    CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                    100_000,
                    derivedBytes.bindMemory(to: UInt8.self).baseAddress, derivedCount
                )
            }
        }
        precondition(Int(status) == kCCSuccess, "PBKDF2 failed with status \(status)")
        return derived
    }

    private func constantTimeEquals(_ a: Data, _ b: Data) -> Bool {
        guard a.count == b.count else { return false }
        return zip(a, b).reduce(0) { $0 | ($1.0 ^ $1.1) } == 0
    }

    private enum Keys {
        static let salt = "parent_pin_salt"
        static let hash = "parent_pin_hash"
        static let failedAttempts = "parent_pin_failed_attempts"
        static let lockedUntil = "parent_pin_locked_until"
    }
}
