package com.example.app_1_ban_app.blocking

import android.accessibilityservice.AccessibilityService
import android.content.SharedPreferences
import android.os.SystemClock
import android.util.Log
import android.view.accessibility.AccessibilityEvent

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
 */
class AppBlockerAccessibilityService : AccessibilityService() {

    private lateinit var configStore: BlockingConfigStore
    private lateinit var overlay: BlockOverlay

    @Volatile
    private var protectionEnabled = false

    @Volatile
    private var blockedPackages: Set<String> = emptySet()

    private var lastRecordedPackage: String? = null
    private var lastRecordedAtMillis = 0L

    // Kept as a field: SharedPreferences only holds a weak reference to listeners.
    private val configListener =
        SharedPreferences.OnSharedPreferenceChangeListener { _, key ->
            if (key == BlockingConfigStore.KEY_PROTECTION_ENABLED ||
                key == BlockingConfigStore.KEY_BLOCKED_PACKAGES
            ) {
                reloadConfig()
            }
        }

    override fun onServiceConnected() {
        super.onServiceConnected()
        configStore = BlockingConfigStore(this)
        overlay = BlockOverlay(this) { performGlobalAction(GLOBAL_ACTION_HOME) }
        configStore.preferences.registerOnSharedPreferenceChangeListener(configListener)
        reloadConfig()
        isRunning = true
        Log.i(TAG, "Service connected. enabled=$protectionEnabled blocked=$blockedPackages")
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event?.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) return
        val packageName = event.packageName?.toString() ?: return

        // The event filter already limits delivery to blocked packages; this check
        // is the authoritative one (e.g. events queued before a config change).
        if (!protectionEnabled || packageName !in blockedPackages) return

        Log.i(TAG, "Blocked app in foreground: $packageName (class=${event.className})")
        blockApp(packageName)
    }

    private fun blockApp(packageName: String) {
        overlay.show(packageName)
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

    private fun reloadConfig() {
        protectionEnabled = configStore.isProtectionEnabled
        blockedPackages = configStore.blockedPackages
        applyEventFilter()

        val shownFor = overlay.shownForPackage
        if (shownFor != null && (!protectionEnabled || shownFor !in blockedPackages)) {
            overlay.hide()
        }
        Log.i(TAG, "Config reloaded. enabled=$protectionEnabled blocked=$blockedPackages")
    }

    /**
     * Privacy minimisation: only subscribe to window events of blocked apps, and to
     * no events at all while protection is off. A null package list means "all
     * packages", so an empty selection must switch event delivery off instead.
     */
    private fun applyEventFilter() {
        val info = serviceInfo ?: return
        if (protectionEnabled && blockedPackages.isNotEmpty()) {
            info.eventTypes = AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED
            info.packageNames = blockedPackages.toTypedArray()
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
        if (::configStore.isInitialized) {
            configStore.preferences.unregisterOnSharedPreferenceChangeListener(configListener)
        }
        if (::overlay.isInitialized) overlay.hide()
        Log.i(TAG, "Service destroyed")
        super.onDestroy()
    }

    companion object {
        private const val TAG = "AppBlockerService"
        private const val RECORD_DEBOUNCE_MS = 2_000L

        /**
         * True while the system has this service connected in our process. It can
         * differ from "enabled in Settings", e.g. after a force-stop or a crash.
         */
        @Volatile
        var isRunning: Boolean = false
            private set
    }
}
