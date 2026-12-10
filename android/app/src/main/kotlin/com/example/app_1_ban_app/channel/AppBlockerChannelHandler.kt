package com.example.app_1_ban_app.channel

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.os.Handler
import android.os.Looper
import com.example.app_1_ban_app.apps.InstalledAppsProvider
import com.example.app_1_ban_app.blocking.AppBlockerAccessibilityService
import com.example.app_1_ban_app.blocking.BlockingConfigStore
import com.example.app_1_ban_app.permissions.PermissionStatusChecker
import com.example.app_1_ban_app.schedule.AppRule
import com.example.app_1_ban_app.schedule.AppUsageTracker
import com.example.app_1_ban_app.strictmode.ParentPin
import com.example.app_1_ban_app.subscription.TrialReminder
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
    private val usageTracker = AppUsageTracker(appContext)
    private val trialReminder = TrialReminder(appContext)

    private val backgroundExecutor: ExecutorService = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    private var channel: MethodChannel? = null

    init {
        configStore.initOnboardingFlag()
    }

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
                    if (rejectIfOverFreeLimit(packages.toSet(), result)) return
                    configStore.blockedPackages = packages.toSet()
                    result.success(blockingConfig())
                }
                "setTrialReminder" -> {
                    // No time: no trial (any more), so no reminder.
                    val at = (call.argument<Number>("atMillis"))?.toLong()
                    val title = call.argument<String>("title")
                    val text = call.argument<String>("text")
                    if (at == null || title == null || text == null) {
                        trialReminder.cancel()
                    } else {
                        trialReminder.schedule(at, title, text)
                    }
                    result.success(null)
                }
                "setPremiumActive" -> {
                    // Not a parent setting (RevenueCat decides), so Strict mode allows it.
                    val active = call.argument<Boolean>("active")
                        ?: return result.error("INVALID_ARGUMENT", "'active' is required", null)
                    configStore.isPremiumActive = active
                    result.success(blockingConfig())
                }
                "setTrialEndsAt" -> {
                    // From Firestore; the blocking service ends the trial by itself.
                    configStore.trialEndsAtMillis =
                        call.argument<Number>("endsAtMillis")?.toLong() ?: 0L
                    configStore.noteTime()
                    result.success(blockingConfig())
                }
                "openUrl" -> {
                    val url = call.argument<String>("url")
                        ?: return result.error("INVALID_ARGUMENT", "'url' is required", null)
                    openUrl(url)
                    result.success(null)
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
                "resetParentPin" -> resetParentPin(call, result)
                "verifyParentPin" -> verifyParentPin(call, result)
                "setOnboardingCompleted" -> {
                    val completed = call.argument<Boolean>("completed")
                        ?: return result.error("INVALID_ARGUMENT", "'completed' is required", null)
                    configStore.isOnboardingCompleted = completed
                    result.success(blockingConfig())
                }
                "allowGameSuggestion" -> {
                    // Only hides a suggestion on Home; nothing is unblocked, so no PIN.
                    val packageName = call.argument<String>("packageName")
                        ?: return result.error("INVALID_ARGUMENT", "'packageName' is required", null)
                    configStore.allowedGameSuggestions = configStore.allowedGameSuggestions + packageName
                    result.success(blockingConfig())
                }
                "getAppRules" -> getAppRules(result)
                "setAppRule" -> setAppRule(call, result)
                "openUsageAccessSettings" -> {
                    permissionChecker.openUsageAccessSettings()
                    result.success(null)
                }
                "getPermissionStatus" -> result.success(permissionChecker.getStatus())
                "requestNotifications" -> {
                    permissionChecker.requestNotifications(activity)
                    result.success(null)
                }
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
        // A forgotten PIN is reset with a code emailed to the parent account.
        val ownerEmail = call.argument<String>("ownerEmail")?.trim()
        if (ownerEmail.isNullOrEmpty() || "@" !in ownerEmail) {
            result.error(
                "SIGN_IN_REQUIRED",
                "Sign in to your parent account first, so a forgotten PIN can be reset by email.",
                null,
            )
            return
        }
        parentPin.set(pin, ownerEmail)
        configStore.enableStrictMode()
        result.success(blockingConfig())
    }

    /**
     * A forgotten PIN: Flutter calls this only after the parent typed the account
     * password again. Strict mode stays on.
     */
    private fun resetParentPin(call: MethodCall, result: MethodChannel.Result) {
        val pin = call.argument<String>("pin")
        if (pin == null || !ParentPin.isValidFormat(pin)) {
            result.error("INVALID_PIN", "The PIN must be 4 to 8 digits.", null)
            return
        }
        if (!configStore.isStrictModeEnabled) {
            result.error("NOT_IN_STRICT_MODE", "Strict mode is not on.", null)
            return
        }
        parentPin.set(pin)
        result.success(blockingConfig())
    }

    private fun disableStrictMode(call: MethodCall, result: MethodChannel.Result) {
        if (!checkPin(call, result)) return
        configStore.isStrictModeEnabled = false
        result.success(blockingConfig())
    }

    /**
     * The parent PIN for an action outside this handler (signing out or deleting the
     * account while Strict mode is on). Strict mode stays on. Wrong attempts count
     * towards the same lockout as unlocking.
     */
    private fun verifyParentPin(call: MethodCall, result: MethodChannel.Result) {
        if (!configStore.isStrictModeEnabled) return result.success(blockingConfig())
        if (!checkPin(call, result)) return
        result.success(blockingConfig())
    }

    /** True for the right PIN; otherwise reports the error (wrong, locked out). */
    private fun checkPin(call: MethodCall, result: MethodChannel.Result): Boolean {
        val pin = call.argument<String>("pin").orEmpty()
        when (val verification = parentPin.verify(pin)) {
            ParentPin.VerifyResult.Correct -> return true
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
        return false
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
        if (!configStore.hasPremium() && !rule.isAlwaysBlocked) {
            result.error("PREMIUM_REQUIRED", "Set times and time limits need Premium.", null)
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

    /**
     * Without Premium, the blocked list may only grow up to the free limit. Shrinking
     * it is always allowed, so a parent over the limit (Premium ended) can still
     * unblock apps.
     */
    private fun rejectIfOverFreeLimit(packages: Set<String>, result: MethodChannel.Result): Boolean {
        if (configStore.hasPremium()) return false
        if (packages.size <= BlockingConfigStore.FREE_BLOCKED_APP_LIMIT) return false
        if (configStore.blockedPackages.containsAll(packages)) return false
        result.error(
            "PREMIUM_REQUIRED",
            "Blocking more than ${BlockingConfigStore.FREE_BLOCKED_APP_LIMIT} apps needs Premium.",
            null,
        )
        return true
    }

    private fun openUrl(url: String) {
        try {
            activity.startActivity(Intent(Intent.ACTION_VIEW, android.net.Uri.parse(url)))
        } catch (e: ActivityNotFoundException) {
            android.util.Log.w("AppBlockerChannel", "No app to open $url", e)
        }
    }

    private fun blockingConfig(): Map<String, Any?> = mapOf(
        "protectionEnabled" to configStore.isProtectionEnabled,
        "blockedPackages" to configStore.blockedPackages.toList(),
        "scheduledAppCount" to configStore.appRules.size,
        "strictModeEnabled" to configStore.isStrictModeEnabled,
        "pinOwnerEmail" to parentPin.ownerEmail,
        "premiumActive" to configStore.hasPremium(),
        "trialEndsAtMillis" to configStore.trialEndsAtMillis,
        "onboardingCompleted" to configStore.isOnboardingCompleted,
        "allowedGameSuggestions" to configStore.allowedGameSuggestions.toList(),
        "blockCount" to configStore.blockCount,
        "lastBlockedPackage" to configStore.lastBlockedPackage,
        "lastBlockedAtMillis" to configStore.lastBlockedAtMillis,
    )

    private companion object {
        const val CHANNEL_NAME = "app_blocker/native"
    }
}
