package com.example.app_1_ban_app.permissions

import android.accessibilityservice.AccessibilityServiceInfo
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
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
    )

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
}
