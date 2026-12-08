package com.example.app_1_ban_app.strictmode

import android.app.Activity
import android.app.KeyguardManager
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.os.Build
import android.os.CancellationSignal
import com.example.app_1_ban_app.blocking.BlockingConfigStore

/**
 * Asks the user to confirm the phone's own screen lock (PIN, pattern or password),
 * used to recover a forgotten parent PIN. Fingerprint/face are deliberately not
 * accepted: a child's fingerprint may be enrolled on the phone.
 *
 * Android 11+: the system BiometricPrompt with DEVICE_CREDENTIAL only.
 * Android 7-10: the KeyguardManager confirmation screen, which is part of Settings, so
 * Strict mode is told to let exactly that screen through while it is open.
 */
class DeviceCredentialVerifier(
    private val activity: Activity,
    private val configStore: BlockingConfigStore,
) {
    sealed interface Result {
        data object Confirmed : Result
        data class NotConfirmed(val message: String) : Result
    }

    private val keyguard = activity.getSystemService(KeyguardManager::class.java)
    private var pendingResult: ((Result) -> Unit)? = null

    /** Whether the phone has a PIN, pattern or password set. */
    val isDeviceSecure: Boolean
        get() = keyguard.isDeviceSecure

    fun verify(title: String, description: String, onResult: (Result) -> Unit) {
        if (!isDeviceSecure) {
            onResult(Result.NotConfirmed("This phone has no screen lock. Set one up first."))
            return
        }
        configStore.allowCredentialScreen(CREDENTIAL_SCREEN_WINDOW_MS)
        val finish = { result: Result ->
            configStore.allowCredentialScreen(0L)
            onResult(result)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            verifyWithBiometricPrompt(title, description, finish)
        } else {
            verifyWithKeyguardIntent(title, description, finish)
        }
    }

    private fun verifyWithBiometricPrompt(
        title: String,
        description: String,
        onResult: (Result) -> Unit,
    ) {
        val prompt = BiometricPrompt.Builder(activity)
            .setTitle(title)
            .setDescription(description)
            .setAllowedAuthenticators(BiometricManager.Authenticators.DEVICE_CREDENTIAL)
            .build()
        prompt.authenticate(
            CancellationSignal(),
            activity.mainExecutor,
            object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(
                    result: BiometricPrompt.AuthenticationResult?,
                ) = onResult(Result.Confirmed)

                // Called when the prompt closes without success (cancel, too many tries).
                // Single wrong attempts keep the prompt open and are not reported here.
                override fun onAuthenticationError(errorCode: Int, errString: CharSequence?) =
                    onResult(Result.NotConfirmed(errString?.toString() ?: "Not confirmed."))
            },
        )
    }

    private fun verifyWithKeyguardIntent(
        title: String,
        description: String,
        onResult: (Result) -> Unit,
    ) {
        @Suppress("DEPRECATION")
        val intent = keyguard.createConfirmDeviceCredentialIntent(title, description)
        if (intent == null) {
            onResult(Result.NotConfirmed("This phone has no screen lock. Set one up first."))
            return
        }
        pendingResult = onResult
        @Suppress("DEPRECATION")
        activity.startActivityForResult(intent, REQUEST_CODE)
    }

    /** Forwarded from MainActivity. Returns true if the result was ours. */
    fun onActivityResult(requestCode: Int, resultCode: Int): Boolean {
        if (requestCode != REQUEST_CODE) return false
        val callback = pendingResult ?: return true
        pendingResult = null
        callback(
            if (resultCode == Activity.RESULT_OK) {
                Result.Confirmed
            } else {
                Result.NotConfirmed("Screen lock was not confirmed.")
            },
        )
        return true
    }

    private companion object {
        const val REQUEST_CODE = 4711
        const val CREDENTIAL_SCREEN_WINDOW_MS = 2 * 60 * 1000L
    }
}
