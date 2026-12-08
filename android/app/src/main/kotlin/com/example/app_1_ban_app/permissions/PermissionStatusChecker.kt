package com.example.app_1_ban_app.permissions

import android.accessibilityservice.AccessibilityServiceInfo
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import android.view.accessibility.AccessibilityManager
import com.example.app_1_ban_app.blocking.AppBlockerAccessibilityService

/** Reports permission state and opens the matching system settings screens. */
class PermissionStatusChecker(private val context: Context) {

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
                .setData(Uri.fromParts("package", context.packageName, null))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        )
    }
}
