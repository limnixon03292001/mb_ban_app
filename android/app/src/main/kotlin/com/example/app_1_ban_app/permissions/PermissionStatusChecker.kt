package com.example.app_1_ban_app.permissions

import android.Manifest
import android.accessibilityservice.AccessibilityServiceInfo
import android.app.Activity
import android.app.NotificationManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.view.accessibility.AccessibilityManager
import com.example.app_1_ban_app.blocking.AppBlockerAccessibilityService
import com.example.app_1_ban_app.schedule.AppUsageTracker

/** Reports permission state and opens the matching system settings screens. */
class PermissionStatusChecker(private val context: Context) {

    private val usageTracker = AppUsageTracker(context)

    /** Whether the user has switched our service on in Settings > Accessibility. */
    fun isAccessibilityServiceEnabled(): Boolean {
        val manager = context.getSystemService(AccessibilityManager::class.java)
        return manager
            .getEnabledAccessibilityServiceList(AccessibilityServiceInfo.FEEDBACK_ALL_MASK)
            .any { info ->
                val service = info.resolveInfo.serviceInfo
                service.packageName == context.packageName &&
                    service.name == AppBlockerAccessibilityService::class.java.name
            }
    }

    fun getStatus(): Map<String, Any> = mapOf(
        "accessibilityServiceEnabled" to isAccessibilityServiceEnabled(),
        "accessibilityServiceRunning" to AppBlockerAccessibilityService.isRunning,
        "usageAccessGranted" to usageTracker.hasAccess(),
        "notificationsAllowed" to areNotificationsAllowed(),
    )

    /** Covers both the Android 13+ permission and the app's switch in Settings. */
    fun areNotificationsAllowed(): Boolean =
        context.getSystemService(NotificationManager::class.java).areNotificationsEnabled()

    /**
     * For the time warnings. Android 13+ shows its own "Allow notifications?" dialog,
     * but only until it has been refused twice; after that, and on older versions
     * (where they are on unless switched off), the app's notification settings open.
     */
    fun requestNotifications(activity: Activity) {
        if (areNotificationsAllowed()) return
        val canAsk = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED &&
            requestPrefs.getInt(KEY_NOTIFICATION_ASKS, 0) < MAX_SYSTEM_ASKS
        if (canAsk) {
            requestPrefs.edit()
                .putInt(KEY_NOTIFICATION_ASKS, requestPrefs.getInt(KEY_NOTIFICATION_ASKS, 0) + 1)
                .apply()
            activity.requestPermissions(
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                REQUEST_NOTIFICATIONS,
            )
        } else {
            openNotificationSettings()
        }
    }

    private fun openNotificationSettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                context.startActivity(
                    Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                        .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                )
                return
            } catch (e: ActivityNotFoundException) {
                // Fall through to App info, which links to notifications everywhere.
            }
        }
        openAppDetailsSettings()
    }

    fun openAccessibilitySettings() {
        context.startActivity(
            Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        )
    }

    /** App info page, where "Allow restricted settings" lives for sideloaded apps (Android 13+). */
    fun openAppDetailsSettings() {
        context.startActivity(
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                .setData(packageUri())
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        )
    }

    /**
     * Usage access, needed for daily time limits. Many Android versions open our own
     * switch directly when given our package; others only have the list of apps.
     */
    fun openUsageAccessSettings() {
        val intent = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        try {
            context.startActivity(Intent(intent).setData(packageUri()))
        } catch (e: ActivityNotFoundException) {
            context.startActivity(intent)
        }
    }

    private fun packageUri(): Uri = Uri.fromParts("package", context.packageName, null)

    private val requestPrefs
        get() = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    private companion object {
        const val PREFS_NAME = "permission_requests"
        const val KEY_NOTIFICATION_ASKS = "notification_asks"

        /** Android stops showing its dialog after the second "Don't allow". */
        const val MAX_SYSTEM_ASKS = 2
        const val REQUEST_NOTIFICATIONS = 4711
    }
}
