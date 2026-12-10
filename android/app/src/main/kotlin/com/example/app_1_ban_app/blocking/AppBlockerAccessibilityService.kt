package com.example.app_1_ban_app.blocking

import android.accessibilityservice.AccessibilityService
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.SharedPreferences
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import android.view.accessibility.AccessibilityEvent
import com.example.app_1_ban_app.schedule.AllowedEnd
import com.example.app_1_ban_app.schedule.AppRule
import com.example.app_1_ban_app.schedule.AppUsageTracker
import com.example.app_1_ban_app.schedule.ClockFormat
import com.example.app_1_ban_app.schedule.RuleDecision
import com.example.app_1_ban_app.schedule.RuleEvaluator
import com.example.app_1_ban_app.strictmode.StrictModeTargets
import com.example.app_1_ban_app.subscription.TrialReminder
import kotlin.math.abs

/**
 * Detects when a blocked app comes to the foreground and blocks it.
 *
 * Detection: TYPE_WINDOW_STATE_CHANGED events fire when an activity window of
 * any app becomes active (launcher icon, recents, deep link, notification).
 * The service is bound by the system, not by our activity, so it keeps working
 * while the Flutter UI is closed and is rebound automatically after a reboot.
 *
 * Blocking: show a full-screen TYPE_ACCESSIBILITY_OVERLAY window (no
 * SYSTEM_ALERT_WINDOW permission needed) and send the blocked app to the
 * background with GLOBAL_ACTION_HOME. Neither step is a background activity
 * launch, so Android's background-activity-start restrictions do not apply.
 *
 * Schedules and time limits: a selected app with an [AppRule] is let through while
 * its rule allows it. A timer then re-checks the foreground app (via Usage access) at
 * the moment its allowed time can end, so an app that is already open gets closed.
 *
 * Strict mode: additionally blocks the system screens used to switch this service
 * off, force-stop us or uninstall us (see [StrictModeTargets]).
 */
class AppBlockerAccessibilityService : AccessibilityService() {

    private lateinit var configStore: BlockingConfigStore
    private lateinit var overlay: BlockOverlay
    private lateinit var usageTracker: AppUsageTracker
    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile
    private var appRules: Map<String, AppRule> = emptyMap()

    /**
     * Apps known to be allowed until a wall-clock time, so the usage history is not
     * queried on every window event. Only touched on the main thread.
     */
    private val allowedUntil = HashMap<String, RuleDecision.Allowed>()

    /**
     * Apps a parent opened from the block screen with the PIN, and until when (wall
     * clock). Kept in memory only: if the service restarts, the apps close again.
     * Unblocking the app or pausing blocking ends it (see reloadConfig).
     * Only touched on the main thread.
     */
    private val parentUnlocks = HashMap<String, Long>()
    private val recheckRunnable = Runnable { recheckForegroundApp() }

    private lateinit var warningBanner: TimeWarningBanner
    private lateinit var warningNotifier: TimeWarningNotifier

    /** The app, end time and warning (5 or 1 min before) of the last "closes soon". */
    private var warnedPackage: String? = null
    private var warnedForEndMillis = 0L
    private var warnedAtMillisBeforeEnd = 0L

    /**
     * After the phone is unlocked the app on top resumes without a new window event,
     * and the recheck timer may have been delayed by deep sleep. Check it then.
     */
    private val unlockReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            mainHandler.postDelayed({ recheckForegroundApp() }, UNLOCK_RECHECK_DELAY_MS)
        }
    }

    @Volatile
    private var protectionEnabled = false

    @Volatile
    private var blockedPackages: Set<String> = emptySet()

    @Volatile
    private var strictModeEnabled = false

    /** Without Premium, app rules pause: selected apps are always blocked. */
    @Volatile
    private var premiumActive = false

    /** Settings, uninstall dialog, app stores on this device. Resolved once per connection. */
    private var strictModeTargets: Set<String> = emptySet()

    /** Home-screen apps; watched (not blocked) in Strict mode. See [handleLauncherEvent]. */
    private var launcherPackages: Set<String> = emptySet()

    private var ownLabel = ""
    private var isDebuggable = false
    private var lastLauncherGuardAtMillis = 0L

    private var lastRecordedPackage: String? = null
    private var lastRecordedAtMillis = 0L

    // Kept as a field: SharedPreferences only holds a weak reference to listeners.
    private val configListener =
        SharedPreferences.OnSharedPreferenceChangeListener { _, key ->
            if (key in CONFIG_KEYS) reloadConfig()
        }

    override fun onServiceConnected() {
        super.onServiceConnected()
        configStore = BlockingConfigStore(this)
        // Alarms are lost when the phone restarts; this service starts again after it.
        TrialReminder(this).rearm()
        overlay = BlockOverlay(
            service = this,
            // Usage access is what lets an unlocked app be closed again when its time ends.
            canParentUnlock = { strictModeEnabled && usageTracker.hasAccess() },
            onDismissed = { performGlobalAction(GLOBAL_ACTION_HOME) },
            onParentUnlock = ::unlockForParent,
        )
        usageTracker = AppUsageTracker(this)
        warningBanner = TimeWarningBanner(this)
        warningNotifier = TimeWarningNotifier(this)
        val unlockFilter = IntentFilter(Intent.ACTION_USER_PRESENT)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            // System broadcasts still arrive; other apps cannot send to this receiver.
            registerReceiver(unlockReceiver, unlockFilter, RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(unlockReceiver, unlockFilter)
        }
        val targets = StrictModeTargets.resolve(this)
        strictModeTargets = targets.blockedApps
        launcherPackages = targets.launchers
        if (strictModeTargets.isEmpty()) Log.w(TAG, "No Strict mode targets resolved")
        ownLabel = applicationInfo.loadLabel(packageManager).toString()
        isDebuggable = applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0
        configStore.preferences.registerOnSharedPreferenceChangeListener(configListener)
        reloadConfig()
        isRunning = true
        Log.i(
            TAG,
            "Service connected. strictModeTargets=$strictModeTargets launchers=$launcherPackages",
        )
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        val packageName = event?.packageName?.toString() ?: return

        // The event filter already limits delivery to watched packages; these checks
        // are the authoritative ones (e.g. events queued before a config change).
        if (!protectionEnabled) return
        if (strictModeEnabled && packageName in launcherPackages) {
            handleLauncherEvent(event, packageName)
            return
        }
        if (event.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) return

        val decision = if (packageName in blockedPackages) decide(packageName) else null
        when {
            decision is RuleDecision.Blocked ->
                blockApp(packageName, decision.reason, decision.message)
            // Strict mode wins even over an app's schedule (e.g. a selected app store).
            strictModeEnabled && packageName in strictModeTargets ->
                blockApp(packageName, BlockReason.STRICT_MODE)
            strictModeEnabled && isUninstallScreen(event, packageName) -> {
                Log.i(TAG, "Uninstall screen: class=${event.className}")
                blockApp(packageName, BlockReason.STRICT_MODE)
            }
            decision is RuleDecision.Allowed -> onAllowed(packageName, decision)
        }
    }

    /**
     * Applies the app's rule (no rule = always blocked). Allowed results are cached until
     * their recheck time; blocked results are not, so a block is never skipped.
     */
    private fun decide(
        packageName: String,
        snapshot: AppUsageTracker.Snapshot? = null,
    ): RuleDecision {
        val now = System.currentTimeMillis()
        allowedUntil[packageName]?.let { cached -> if (now < cached.recheckAtMillis) return cached }

        configStore.noteTime(now)
        // Premium: paid, or the free trial (which ends by itself, also offline).
        val onTrialOnly = !premiumActive && configStore.isTrialActive(now)
        val rule = (if (premiumActive || onTrialOnly) appRules[packageName] else null)
            ?: AppRule.ALWAYS_BLOCKED
        // The usage history is only read for rules with a daily limit.
        val usedToday = if (rule.hasTimeLimit) {
            (snapshot ?: usageTracker.snapshot(now))?.let { it.usedTodayMillis[packageName] ?: 0L }
        } else {
            0L
        }
        var decision = RuleEvaluator.evaluate(rule, now, usedToday)
        // Allowed only thanks to the trial: look again when the trial ends.
        val trialEnd = configStore.trialEndsAtMillis
        if (onTrialOnly && decision is RuleDecision.Allowed && decision.recheckAtMillis > trialEnd) {
            decision = decision.copy(recheckAtMillis = trialEnd)
        }
        val unlockedUntil = parentUnlocks[packageName]
        if (unlockedUntil != null && now >= unlockedUntil) parentUnlocks.remove(packageName)
        if (decision is RuleDecision.Blocked && unlockedUntil != null && now < unlockedUntil) {
            decision = RuleDecision.Allowed(unlockedUntil, AllowedEnd.HOURS)
        }
        if (decision is RuleDecision.Allowed) {
            allowedUntil[packageName] = decision
        } else {
            allowedUntil.remove(packageName)
        }
        return decision
    }

    /**
     * A parent entered the PIN on the block screen: let [packageName] open for
     * [minutes], then open it. Its warning and closing work as for any allowed time.
     * An accessibility service may start activities from the background.
     */
    private fun unlockForParent(packageName: String, minutes: Int) {
        parentUnlocks[packageName] = System.currentTimeMillis() + minutes * 60_000L
        allowedUntil.remove(packageName)
        Log.i(TAG, "Parent opened $packageName for $minutes min")
        val launch = packageManager.getLaunchIntentForPackage(packageName)
        if (launch == null) {
            Log.w(TAG, "No launch intent for $packageName")
            return
        }
        launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        try {
            startActivity(launch)
        } catch (e: RuntimeException) {
            Log.w(TAG, "Could not open $packageName", e)
        }
    }

    /**
     * An allowed app is in front. Warns at each of [WARNINGS_BEFORE_END_MS] (5 min,
     * then 1 min before its time ends), and checks again when the next warning, or
     * the end itself, is due.
     */
    private fun onAllowed(packageName: String, decision: RuleDecision.Allowed) {
        val endAt = decision.recheckAtMillis
        if (decision.end == AllowedEnd.NONE) {
            scheduleRecheckAt(endAt)
            return
        }
        val leftMillis = endAt - System.currentTimeMillis()
        // The latest warning whose time has come, e.g. 5 min when 3 min are left.
        val dueWarning = WARNINGS_BEFORE_END_MS.filter { leftMillis <= it }.minOrNull()
        if (dueWarning != null) warnOnce(packageName, decision, leftMillis, dueWarning)
        val nextWarning = WARNINGS_BEFORE_END_MS.filter { it < leftMillis }.maxOrNull()
        scheduleRecheckAt(if (nextWarning != null) endAt - nextWarning else endAt)
    }

    /**
     * Once per app, end time and warning, so repeated window events don't repeat it.
     * Shown as a banner over the app and, if allowed, as a notification.
     */
    private fun warnOnce(
        packageName: String,
        decision: RuleDecision.Allowed,
        leftMillis: Long,
        warning: Long,
    ) {
        val endAt = decision.recheckAtMillis
        if (packageName == warnedPackage && warning == warnedAtMillisBeforeEnd &&
            abs(endAt - warnedForEndMillis) < WARNING_DEDUP_MS
        ) {
            return
        }
        warnedPackage = packageName
        warnedForEndMillis = endAt
        warnedAtMillisBeforeEnd = warning

        val minutes = ((leftMillis + 59_999) / 60_000).coerceAtLeast(1)
        val title = "${appLabel(packageName)} closes in $minutes min"
        val detail = if (decision.end == AllowedEnd.LIMIT) {
            "Today’s time limit is almost used up."
        } else {
            "Allowed until ${ClockFormat.ofMillis(endAt)}."
        }
        Log.i(TAG, "Warning: $packageName closes in $minutes min (${decision.end})")
        warningBanner.show("$title.\n$detail")
        warningNotifier.show(
            packageName = packageName,
            title = title,
            text = detail,
            endAtMillis = endAt,
            // A schedule's end is a fixed time; a time limit pauses when the app is left.
            countDown = decision.end != AllowedEnd.LIMIT,
        )
    }

    /** One pending check at a time: the app opened most recently decides the time. */
    private fun scheduleRecheckAt(atMillis: Long) {
        val delay = (atMillis - System.currentTimeMillis()).coerceAtLeast(0L) + RECHECK_MARGIN_MS
        mainHandler.removeCallbacks(recheckRunnable)
        mainHandler.postDelayed(recheckRunnable, delay)
    }

    /**
     * Warns about, or closes, the foreground app when its allowed time ends soon or has
     * ended while it was open. Without Usage access the foreground app is unknown, so
     * this does nothing; such apps are only checked (and warned) when they are opened.
     */
    private fun recheckForegroundApp() {
        if (!protectionEnabled) return
        val snapshot = usageTracker.snapshot() ?: return
        val packageName = snapshot.foregroundPackage ?: return
        if (packageName !in blockedPackages) return
        allowedUntil.remove(packageName)
        when (val decision = decide(packageName, snapshot)) {
            is RuleDecision.Blocked -> blockApp(packageName, decision.reason, decision.message)
            is RuleDecision.Allowed -> onAllowed(packageName, decision)
        }
    }

    private fun appLabel(packageName: String): String = try {
        packageManager.getApplicationLabel(packageManager.getApplicationInfo(packageName, 0))
            .toString()
    } catch (e: PackageManager.NameNotFoundException) {
        packageName
    }

    private fun blockApp(
        packageName: String,
        reason: BlockReason,
        message: String? = null,
    ) {
        Log.i(TAG, "Blocking $packageName ($reason)")
        warningBanner.hide()
        warningNotifier.cancel(packageName)
        overlay.show(packageName, reason, message = message)
        // Move the blocked app to the background so it stops running in front.
        val wentHome = performGlobalAction(GLOBAL_ACTION_HOME)
        if (!wentHome) Log.w(TAG, "GLOBAL_ACTION_HOME failed; overlay still covers the app")

        // One launch often produces several window events (e.g. splash + main
        // activity); count it once. Blocking itself is never debounced.
        val now = SystemClock.elapsedRealtime()
        if (packageName != lastRecordedPackage || now - lastRecordedAtMillis > RECORD_DEBOUNCE_MS) {
            configStore.recordBlock(packageName)
        }
        lastRecordedPackage = packageName
        lastRecordedAtMillis = now
    }

    /**
     * Some launchers (e.g. OnePlus/ColorOS) uninstall apps themselves from the icon's
     * long-press menu, so blocking the standard uninstall dialog is not enough. Every
     * launcher route to uninstall or App info starts with a long-press on our icon, so
     * Strict mode cancels that long-press: cover the screen, close the menu (Back) and
     * go Home before "Uninstall" can be tapped.
     *
     * Only the event's own text (the long-pressed icon's label) is checked. The service
     * still cannot read window content (canRetrieveWindowContent=false).
     */
    private fun handleLauncherEvent(event: AccessibilityEvent, launcherPackage: String) {
        val texts = buildList {
            event.text.forEach { add(it.toString()) }
            event.contentDescription?.let { add(it.toString()) }
        }
        if (isDebuggable) {
            Log.d(
                TAG,
                "Launcher event ${AccessibilityEvent.eventTypeToString(event.eventType)} " +
                    "class=${event.className} text=$texts",
            )
        }
        if (event.eventType != AccessibilityEvent.TYPE_VIEW_LONG_CLICKED) return
        if (texts.none { it.contains(ownLabel, ignoreCase = true) }) return

        val now = SystemClock.elapsedRealtime()
        if (now - lastLauncherGuardAtMillis < LAUNCHER_GUARD_DEBOUNCE_MS) return
        lastLauncherGuardAtMillis = now

        Log.i(TAG, "Long-press on our icon in $launcherPackage; closing launcher menu")
        overlay.show(launcherPackage, BlockReason.STRICT_MODE, label = ownLabel)
        performGlobalAction(GLOBAL_ACTION_BACK)
        performGlobalAction(GLOBAL_ACTION_HOME)
        configStore.recordBlock(packageName)
    }

    /**
     * Some system apps uninstall through a privileged system component, with their own
     * screen and no permission we can detect. E.g. OnePlus/ColorOS Phone Manager's
     * "...clear.appuninstall.AppCleanMainActivity" (the removal itself is done by a
     * system process). Strict mode therefore blocks any screen whose class name
     * mentions "uninstall". Only the class name is checked, never screen content.
     */
    private fun isUninstallScreen(event: AccessibilityEvent, packageName: String): Boolean {
        if (packageName == this.packageName) return false
        val className = event.className?.toString() ?: return false
        return className.contains("uninstall", ignoreCase = true)
    }

    private fun reloadConfig() {
        protectionEnabled = configStore.isProtectionEnabled
        blockedPackages = configStore.blockedPackages
        strictModeEnabled = configStore.isStrictModeEnabled
        premiumActive = configStore.isPremiumActive
        appRules = configStore.appRules
        allowedUntil.clear()
        // A parent's "allow for 15 minutes" ends when the game is unblocked or
        // blocking is paused: blocking it (or turning blocking on) again means now.
        if (protectionEnabled) {
            parentUnlocks.keys.retainAll(blockedPackages)
        } else {
            parentUnlocks.clear()
        }
        val watched = watchedPackages()
        applyEventFilter(watched)

        val shownFor = overlay.shownForPackage
        if (shownFor != null && shownFor !in watched) overlay.hide()
        Log.i(
            TAG,
            "Config reloaded. enabled=$protectionEnabled strict=$strictModeEnabled " +
                "premium=$premiumActive trialEnds=${configStore.trialEndsAtMillis} " +
                "blocked=$blockedPackages rules=$appRules",
        )
    }

    /** Every package whose windows must be blocked with the current config. */
    private fun watchedPackages(): Set<String> {
        if (!protectionEnabled) return emptySet()
        return if (strictModeEnabled) blockedPackages + strictModeTargets else blockedPackages
    }

    /**
     * Privacy minimisation: normally only subscribe to window events of blocked apps,
     * and to no events at all while there is nothing to block. A null package list
     * means "all packages", so an empty set must switch delivery off.
     *
     * Strict mode needs window events from all apps (to find uninstall screens by class
     * name, see [isUninstallScreen]) plus long-presses (launcher guard).
     */
    private fun applyEventFilter(watched: Set<String>) {
        val info = serviceInfo ?: return
        if (watched.isNotEmpty()) {
            val strict = protectionEnabled && strictModeEnabled
            info.eventTypes = if (strict) {
                AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED or
                    AccessibilityEvent.TYPE_VIEW_LONG_CLICKED
            } else {
                AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED
            }
            info.packageNames = if (strict) null else watched.toTypedArray()
        } else {
            info.eventTypes = 0
            info.packageNames = null
        }
        serviceInfo = info
    }

    override fun onInterrupt() {
        // Required override. This service gives no spoken/haptic feedback to interrupt.
    }

    override fun onDestroy() {
        isRunning = false
        mainHandler.removeCallbacksAndMessages(null)
        if (::configStore.isInitialized) {
            configStore.preferences.unregisterOnSharedPreferenceChangeListener(configListener)
            // Throws if onServiceConnected stopped before registering it.
            runCatching { unregisterReceiver(unlockReceiver) }
        }
        if (::overlay.isInitialized) overlay.hide()
        if (::warningBanner.isInitialized) warningBanner.hide()
        Log.i(TAG, "Service destroyed")
        super.onDestroy()
    }

    companion object {
        private const val TAG = "AppBlockerService"
        private const val RECORD_DEBOUNCE_MS = 2_000L
        private const val LAUNCHER_GUARD_DEBOUNCE_MS = 1_000L
        private const val RECHECK_MARGIN_MS = 500L
        private const val UNLOCK_RECHECK_DELAY_MS = 1_000L
        private val WARNINGS_BEFORE_END_MS = listOf(5 * 60_000L, 60_000L)
        private const val WARNING_DEDUP_MS = 60_000L

        private val CONFIG_KEYS = setOf(
            BlockingConfigStore.KEY_PROTECTION_ENABLED,
            BlockingConfigStore.KEY_BLOCKED_PACKAGES,
            BlockingConfigStore.KEY_STRICT_MODE_ENABLED,
            BlockingConfigStore.KEY_APP_RULES,
            BlockingConfigStore.KEY_PREMIUM_ACTIVE,
            BlockingConfigStore.KEY_TRIAL_ENDS_AT,
        )

        /**
         * True while the system has this service connected in our process. It can
         * differ from "enabled in Settings", e.g. after a force-stop or a crash.
         */
        @Volatile
        var isRunning: Boolean = false
            private set
    }
}
