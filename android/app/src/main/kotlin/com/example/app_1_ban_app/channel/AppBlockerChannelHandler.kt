package com.example.app_1_ban_app.channel

import android.app.Activity
import android.app.admin.DevicePolicyManager
import android.content.ActivityNotFoundException
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import com.example.app_1_ban_app.apps.InstalledAppsProvider
import com.example.app_1_ban_app.blocking.AppBlockerAccessibilityService
import com.example.app_1_ban_app.blocking.BlockingConfigStore
import com.example.app_1_ban_app.permissions.PermissionStatusChecker
import com.example.app_1_ban_app.schedule.AppRule
import com.example.app_1_ban_app.schedule.AppUsageTracker
import com.example.app_1_ban_app.strictmode.DeviceCredentialVerifier
import com.example.app_1_ban_app.strictmode.ParentPin
import com.example.app_1_ban_app.strictmode.PinRecovery
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/**
 * Bridge between Flutter and the native blocking components.
 * Only routes calls; the work happens in the dedicated classes.
 */
class AppBlockerChannelHandler(
    private val activity: Activity,
) : MethodChannel.MethodCallHandler {

    private val appContext = activity.applicationContext
    private val configStore = BlockingConfigStore(appContext)
    private val installedAppsProvider = InstalledAppsProvider(appContext)
    private val permissionChecker = PermissionStatusChecker(appContext)
    private val parentPin = ParentPin(appContext)
    private val pinRecovery = PinRecovery(appContext)
    private val credentialVerifier = DeviceCredentialVerifier(activity, configStore)
    private val usageTracker = AppUsageTracker(appContext)

    private val backgroundExecutor: ExecutorService = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    private var channel: MethodChannel? = null

    fun attach(messenger: BinaryMessenger) {
        channel = MethodChannel(messenger, CHANNEL_NAME).also { it.setMethodCallHandler(this) }
    }

    fun detach() {
        channel?.setMethodCallHandler(null)
        channel = null
        backgroundExecutor.shutdown()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "getInstalledApps" -> getInstalledApps(result)
                "getBlockingConfig" -> result.success(blockingConfig())
                "setBlockedPackages" -> {
                    if (rejectIfStrictMode(result)) return
                    val packages = call.argument<List<String>>("packages")
                        ?: return result.error("INVALID_ARGUMENT", "'packages' is required", null)
                    configStore.blockedPackages = packages.toSet()
                    result.success(blockingConfig())
                }
                "setProtectionEnabled" -> {
                    if (rejectIfStrictMode(result)) return
                    val enabled = call.argument<Boolean>("enabled")
                        ?: return result.error("INVALID_ARGUMENT", "'enabled' is required", null)
                    configStore.isProtectionEnabled = enabled
                    result.success(blockingConfig())
                }
                "enableStrictMode" -> enableStrictMode(call, result)
                "disableStrictMode" -> disableStrictMode(call, result)
                "openScreenLockSettings" -> {
                    openScreenLockSettings()
                    result.success(null)
                }
                "requestPinRecovery" -> requestPinRecovery(result)
                "cancelPinRecovery" -> {
                    // No PIN needed: cancelling only ever makes things stricter.
                    pinRecovery.cancel()
                    result.success(blockingConfig())
                }
                "completePinRecovery" -> completePinRecovery(result)
                "getAppRules" -> getAppRules(result)
                "setAppRule" -> setAppRule(call, result)
                "openUsageAccessSettings" -> {
                    permissionChecker.openUsageAccessSettings()
                    result.success(null)
                }
                "getPermissionStatus" -> result.success(permissionChecker.getStatus())
                "openAccessibilitySettings" -> {
                    permissionChecker.openAccessibilitySettings()
                    result.success(null)
                }
                "openAppDetailsSettings" -> {
                    permissionChecker.openAppDetailsSettings()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("NATIVE_ERROR", e.message ?: e.toString(), null)
        }
    }

    /** Locked controls are enforced here too, not only by disabled widgets in Flutter. */
    private fun rejectIfStrictMode(result: MethodChannel.Result): Boolean {
        if (!configStore.isStrictModeEnabled) return false
        result.error("STRICT_MODE_ACTIVE", "Unlock Strict mode with the parent PIN first.", null)
        return true
    }

    private fun enableStrictMode(call: MethodCall, result: MethodChannel.Result) {
        val pin = call.argument<String>("pin")
        if (pin == null || !ParentPin.isValidFormat(pin)) {
            result.error("INVALID_PIN", "The PIN must be 4 to 8 digits.", null)
            return
        }
        // Without the service nothing can be enforced; don't give a false sense of safety.
        if (!AppBlockerAccessibilityService.isRunning) {
            result.error(
                "SERVICE_NOT_RUNNING",
                "Turn on the accessibility service first (Permissions). " +
                    "Without it Strict mode cannot block anything.",
                null,
            )
            return
        }
        // The screen lock is the way back in if the parent PIN is forgotten. Settings
        // is blocked in Strict mode, so it cannot be removed afterwards.
        if (!credentialVerifier.isDeviceSecure) {
            result.error(
                "SCREEN_LOCK_REQUIRED",
                "Set up a screen lock (PIN, pattern or password) on this phone first. " +
                    "It is needed to recover a forgotten parent PIN.",
                null,
            )
            return
        }
        parentPin.set(pin)
        pinRecovery.cancel()
        configStore.enableStrictMode()
        result.success(blockingConfig())
    }

    private fun disableStrictMode(call: MethodCall, result: MethodChannel.Result) {
        val pin = call.argument<String>("pin").orEmpty()
        when (val verification = parentPin.verify(pin)) {
            ParentPin.VerifyResult.Correct -> {
                configStore.isStrictModeEnabled = false
                pinRecovery.cancel()
                result.success(blockingConfig())
            }
            is ParentPin.VerifyResult.Wrong -> result.error(
                "WRONG_PIN",
                "Wrong PIN. ${verification.attemptsLeft} attempt(s) left before a " +
                    "${ParentPin.LOCKOUT_MS / 1000}-second lockout.",
                null,
            )
            is ParentPin.VerifyResult.LockedOut -> result.error(
                "PIN_LOCKED",
                "Too many wrong attempts. Try again in ${verification.secondsLeft} seconds.",
                null,
            )
        }
    }

    /** Step 1 of PIN recovery: confirm the screen lock, then start the waiting period. */
    private fun requestPinRecovery(result: MethodChannel.Result) {
        if (!configStore.isStrictModeEnabled) {
            result.error("NOT_IN_STRICT_MODE", "Strict mode is not on.", null)
            return
        }
        if (pinRecovery.isPending) {
            // Don't restart (and so extend) a countdown that is already running.
            result.success(blockingConfig())
            return
        }
        credentialVerifier.verify(
            title = "Forgot the parent PIN?",
            description = "Enter this phone's screen lock. For safety, the PIN can be " +
                "reset ${formatDelay(pinRecovery.delayMillis)} later.",
        ) { verification ->
            when (verification) {
                DeviceCredentialVerifier.Result.Confirmed -> {
                    pinRecovery.request()
                    result.success(blockingConfig())
                }
                is DeviceCredentialVerifier.Result.NotConfirmed ->
                    result.error("NOT_CONFIRMED", verification.message, null)
            }
        }
    }

    /** Step 2: after the wait, confirm the screen lock again and turn Strict mode off. */
    private fun completePinRecovery(result: MethodChannel.Result) {
        if (!pinRecovery.isPending) {
            result.error("NO_RECOVERY", "No PIN reset was requested.", null)
            return
        }
        val remaining = pinRecovery.availableAtMillis - System.currentTimeMillis()
        if (remaining > 0) {
            result.error(
                "RECOVERY_NOT_READY",
                "The PIN can be reset in ${formatDelay(remaining)}.",
                null,
            )
            return
        }
        credentialVerifier.verify(
            title = "Reset the parent PIN",
            description = "Enter this phone's screen lock to turn Strict mode off.",
        ) { verification ->
            when (verification) {
                DeviceCredentialVerifier.Result.Confirmed -> {
                    configStore.isStrictModeEnabled = false
                    pinRecovery.cancel()
                    result.success(blockingConfig())
                }
                is DeviceCredentialVerifier.Result.NotConfirmed ->
                    result.error("NOT_CONFIRMED", verification.message, null)
            }
        }
    }

    private fun openScreenLockSettings() {
        try {
            activity.startActivity(Intent(DevicePolicyManager.ACTION_SET_NEW_PASSWORD))
        } catch (e: ActivityNotFoundException) {
            activity.startActivity(Intent(Settings.ACTION_SECURITY_SETTINGS))
        }
    }

    /** Forwarded from MainActivity (screen-lock confirmation on Android 7-10). */
    fun onActivityResult(requestCode: Int, resultCode: Int): Boolean =
        credentialVerifier.onActivityResult(requestCode, resultCode)

    private fun formatDelay(millis: Long): String {
        val minutes = (millis + 59_999) / 60_000
        return when {
            minutes >= 120 -> "${(minutes + 59) / 60} hours"
            minutes == 1L -> "1 minute"
            else -> "$minutes minutes"
        }
    }

    /** The selected apps with their rules and today's screen time (null without Usage access). */
    private fun getAppRules(result: MethodChannel.Result) {
        backgroundExecutor.execute {
            try {
                val rules = configStore.appRules
                val usage = usageTracker.snapshot()
                val apps = installedAppsProvider.describeApps(configStore.blockedPackages)
                    .map { app ->
                        val pkg = app["packageName"] as String
                        app + mapOf(
                            "rule" to (rules[pkg] ?: AppRule.ALWAYS_BLOCKED).toMap(),
                            "usedTodayMillis" to usage?.let { it.usedTodayMillis[pkg] ?: 0L },
                        )
                    }
                val response = mapOf(
                    "usageAccessGranted" to (usage != null),
                    "apps" to apps,
                )
                mainHandler.post { result.success(response) }
            } catch (e: Exception) {
                mainHandler.post { result.error("APP_RULES_ERROR", e.message ?: e.toString(), null) }
            }
        }
    }

    private fun setAppRule(call: MethodCall, result: MethodChannel.Result) {
        if (rejectIfStrictMode(result)) return
        val packageName = call.argument<String>("packageName")
            ?: return result.error("INVALID_ARGUMENT", "'packageName' is required", null)
        val rule = call.argument<Map<*, *>>("rule")?.let(AppRule::fromMap)
            ?: return result.error("INVALID_RULE", "This schedule is not valid.", null)
        if (packageName !in configStore.blockedPackages) {
            result.error("NOT_SELECTED", "Select this app under Blocked applications first.", null)
            return
        }
        configStore.setAppRule(packageName, rule)
        result.success(blockingConfig())
    }

    private fun getInstalledApps(result: MethodChannel.Result) {
        backgroundExecutor.execute {
            try {
                val apps = installedAppsProvider.getLaunchableApps()
                mainHandler.post { result.success(apps) }
            } catch (e: Exception) {
                mainHandler.post { result.error("INSTALLED_APPS_ERROR", e.message ?: e.toString(), null) }
            }
        }
    }

    private fun blockingConfig(): Map<String, Any?> = mapOf(
        "protectionEnabled" to configStore.isProtectionEnabled,
        "blockedPackages" to configStore.blockedPackages.toList(),
        "scheduledAppCount" to configStore.appRules.size,
        "strictModeEnabled" to configStore.isStrictModeEnabled,
        "deviceSecure" to credentialVerifier.isDeviceSecure,
        "pinRecoveryAvailableAtMillis" to pinRecovery.availableAtMillis,
        "pinRecoveryDelayMillis" to pinRecovery.delayMillis,
        "blockCount" to configStore.blockCount,
        "lastBlockedPackage" to configStore.lastBlockedPackage,
        "lastBlockedAtMillis" to configStore.lastBlockedAtMillis,
    )

    private companion object {
        const val CHANNEL_NAME = "app_blocker/native"
    }
}
