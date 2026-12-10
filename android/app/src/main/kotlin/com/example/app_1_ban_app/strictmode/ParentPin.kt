package com.example.app_1_ban_app.strictmode

import android.content.Context
import android.util.Base64
import android.util.Log
import java.security.MessageDigest
import java.security.SecureRandom
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.PBEKeySpec

/**
 * The parent PIN that unlocks Strict mode.
 *
 * Only a salted PBKDF2 hash is stored. Wrong attempts are rate-limited so the PIN
 * cannot be guessed quickly through the UI. Prototype caveat: a 4-8 digit PIN can be
 * brute-forced offline by anyone who can read the app's private storage (root/adb
 * backup), so a production version should also use the Android Keystore.
 */
class ParentPin(context: Context) {

    private val prefs =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    sealed interface VerifyResult {
        data object Correct : VerifyResult
        data class Wrong(val attemptsLeft: Int) : VerifyResult
        data class LockedOut(val secondsLeft: Long) : VerifyResult
    }

    /**
     * Stores a new PIN. [ownerEmail] is the parent account's email: a forgotten PIN
     * can only be reset with a code sent to that address. Null keeps the current
     * owner (resetting the PIN doesn't change who owns it).
     */
    fun set(pin: String, ownerEmail: String? = null) {
        require(isValidFormat(pin)) { "The PIN must be 4 to 8 digits." }
        val salt = ByteArray(SALT_BYTES).also { SecureRandom().nextBytes(it) }
        val editor = prefs.edit()
        if (ownerEmail != null) editor.putString(KEY_OWNER_EMAIL, ownerEmail.lowercase())
        editor
            .putString(KEY_SALT, encode(salt))
            .putString(KEY_HASH, encode(hash(pin, salt)))
            .putInt(KEY_FAILED_ATTEMPTS, 0)
            .putLong(KEY_LOCKED_UNTIL, 0L)
            .apply()
    }

    /** The parent account (email) that set the PIN, lower case; null for older PINs. */
    val ownerEmail: String?
        get() = prefs.getString(KEY_OWNER_EMAIL, null)

    /** False until a parent has set a PIN. */
    val isSet: Boolean
        get() = prefs.contains(KEY_HASH) && prefs.contains(KEY_SALT)

    fun verify(pin: String): VerifyResult {
        val now = System.currentTimeMillis()
        val lockedUntil = prefs.getLong(KEY_LOCKED_UNTIL, 0L)
        if (now < lockedUntil) {
            return VerifyResult.LockedOut(secondsLeft = (lockedUntil - now + 999) / 1000)
        }

        val salt = prefs.getString(KEY_SALT, null)?.let(::decode)
        val expected = prefs.getString(KEY_HASH, null)?.let(::decode)
        if (salt == null || expected == null) {
            // Strict mode cannot be enabled without setting a PIN, so this only happens
            // if storage was corrupted. Fail open rather than lock the user out for good.
            Log.w(TAG, "No PIN stored; allowing unlock")
            return VerifyResult.Correct
        }

        if (MessageDigest.isEqual(hash(pin, salt), expected)) {
            prefs.edit().putInt(KEY_FAILED_ATTEMPTS, 0).apply()
            return VerifyResult.Correct
        }

        val failed = prefs.getInt(KEY_FAILED_ATTEMPTS, 0) + 1
        if (failed >= MAX_ATTEMPTS) {
            prefs.edit()
                .putInt(KEY_FAILED_ATTEMPTS, 0)
                .putLong(KEY_LOCKED_UNTIL, now + LOCKOUT_MS)
                .apply()
            return VerifyResult.LockedOut(secondsLeft = LOCKOUT_MS / 1000)
        }
        prefs.edit().putInt(KEY_FAILED_ATTEMPTS, failed).apply()
        return VerifyResult.Wrong(attemptsLeft = MAX_ATTEMPTS - failed)
    }

    private fun hash(pin: String, salt: ByteArray): ByteArray =
        SecretKeyFactory.getInstance("PBKDF2WithHmacSHA1")
            .generateSecret(PBEKeySpec(pin.toCharArray(), salt, ITERATIONS, KEY_BITS))
            .encoded

    private fun encode(bytes: ByteArray) = Base64.encodeToString(bytes, Base64.NO_WRAP)

    private fun decode(text: String) = Base64.decode(text, Base64.NO_WRAP)

    companion object {
        private const val TAG = "ParentPin"
        private const val PREFS_NAME = "parent_pin"
        private const val KEY_SALT = "salt"
        private const val KEY_HASH = "hash"
        private const val KEY_FAILED_ATTEMPTS = "failed_attempts"
        private const val KEY_LOCKED_UNTIL = "locked_until"
        private const val KEY_OWNER_EMAIL = "owner_email"

        private const val SALT_BYTES = 16
        private const val ITERATIONS = 10_000
        private const val KEY_BITS = 256
        const val MAX_ATTEMPTS = 5
        const val LOCKOUT_MS = 60_000L

        private val PIN_FORMAT = Regex("^[0-9]{4,8}$")

        fun isValidFormat(pin: String) = PIN_FORMAT.matches(pin)
    }
}
