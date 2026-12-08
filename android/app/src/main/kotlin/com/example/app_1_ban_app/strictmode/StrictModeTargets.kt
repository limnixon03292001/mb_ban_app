package com.example.app_1_ban_app.strictmode

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ResolveInfo
import android.net.Uri
import android.os.Build
import android.provider.Settings

/**
 * The system apps Strict mode must guard.
 *
 * @property blockedApps blocked completely while Strict mode is on: the screens used to
 *   switch protection off (Settings, Accessibility settings, our App info page with
 *   "Force stop"), Android's standard uninstall dialog, and every other app with an
 *   icon that can uninstall apps by itself (e.g. Play Store, OEM app stores).
 * @property launchers home-screen apps. They cannot be blocked (they are the home
 *   screen), but some (e.g. OnePlus/ColorOS) uninstall apps from the icon's long-press
 *   menu, so the service guards long-presses on our icon instead.
 */
data class StrictModeTargets(val blockedApps: Set<String>, val launchers: Set<String>) {

    companion object {
        /**
         * Package names come from intents and permissions, not hard-coded names,
         * because phone makers ship these screens in different packages. The
         * manifest's <queries> make them visible on Android 11+.
         */
        fun resolve(context: Context): StrictModeTargets {
            val pm = context.packageManager
            val launchers = resolveLaunchers(context)
            val ownPackage = Uri.fromParts("package", context.packageName, null)
            val removalScreens = listOf(
                Intent(Settings.ACTION_SETTINGS),
                Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS),
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, ownPackage),
                Intent(Intent.ACTION_DELETE, ownPackage),
            ).mapNotNull { resolveActivity(pm, it)?.activityInfo?.packageName }

            val blocked = (removalScreens + resolveAppsThatCanUninstall(context))
                .filterNot { isIgnored(context, it) || it in launchers }
                .toSet()
            return StrictModeTargets(blockedApps = blocked, launchers = launchers)
        }

        /**
         * Apps with a launcher icon that hold DELETE_PACKAGES, a system-only
         * permission that lets an app uninstall others without Android's uninstall
         * dialog (e.g. Play Store "Manage apps", OPPO App Market).
         */
        private fun resolveAppsThatCanUninstall(context: Context): List<String> {
            val pm = context.packageManager
            val launchable = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
            return queryActivities(pm, launchable)
                .map { it.activityInfo.packageName }
                .distinct()
                .filter {
                    pm.checkPermission(DELETE_PACKAGES, it) == PackageManager.PERMISSION_GRANTED
                }
        }

        /** Every installed home app, not only the default one: the user can switch launchers. */
        private fun resolveLaunchers(context: Context): Set<String> {
            val home = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
            val settings = resolveActivity(context.packageManager, Intent(Settings.ACTION_SETTINGS))
                ?.activityInfo?.packageName
            return queryActivities(context.packageManager, home)
                .map { it.activityInfo.packageName }
                // Settings registers a HOME fallback too; it is blocked fully instead.
                .filterNot { isIgnored(context, it) || it == settings }
                .toSet()
        }

        private const val DELETE_PACKAGES = "android.permission.DELETE_PACKAGES"

        // "android" is the system chooser, returned when several apps match.
        private fun isIgnored(context: Context, packageName: String) =
            packageName == "android" || packageName == context.packageName

        private fun resolveActivity(pm: PackageManager, intent: Intent): ResolveInfo? =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                pm.resolveActivity(
                    intent,
                    PackageManager.ResolveInfoFlags.of(PackageManager.MATCH_DEFAULT_ONLY.toLong()),
                )
            } else {
                @Suppress("DEPRECATION")
                pm.resolveActivity(intent, PackageManager.MATCH_DEFAULT_ONLY)
            }

        private fun queryActivities(pm: PackageManager, intent: Intent): List<ResolveInfo> =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                pm.queryIntentActivities(intent, PackageManager.ResolveInfoFlags.of(0))
            } else {
                @Suppress("DEPRECATION")
                pm.queryIntentActivities(intent, 0)
            }
    }
}
