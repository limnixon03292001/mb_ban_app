package com.example.app_1_ban_app.apps

import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.Drawable
import android.os.Build
import java.io.ByteArrayOutputStream

/**
 * Lists apps that have a launcher icon, i.e. apps a user can actually open.
 *
 * Package visibility (Android 11+): the manifest declares a <queries> entry for
 * MAIN/LAUNCHER intents, so this works without QUERY_ALL_PACKAGES.
 */
class InstalledAppsProvider(context: Context) {

    private val appContext = context.applicationContext
    private val packageManager: PackageManager = appContext.packageManager

    /** Slow (decodes icons). Call off the main thread. */
    fun getLaunchableApps(): List<Map<String, Any>> {
        val launcherIntent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val activities = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.queryIntentActivities(launcherIntent, PackageManager.ResolveInfoFlags.of(0))
        } else {
            @Suppress("DEPRECATION")
            packageManager.queryIntentActivities(launcherIntent, 0)
        }

        return activities
            .map { it.activityInfo.applicationInfo }
            .distinctBy { it.packageName }
            .filter { it.packageName != appContext.packageName }
            .map(::describe)
    }

    /**
     * Name and icon of specific (selected) apps, sorted by name. An app that was
     * uninstalled meanwhile is still listed, with its package name and no icon.
     * Slow (decodes icons). Call off the main thread.
     */
    fun describeApps(packageNames: Collection<String>): List<Map<String, Any?>> =
        packageNames
            .map { packageName ->
                try {
                    val appInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        packageManager.getApplicationInfo(
                            packageName,
                            PackageManager.ApplicationInfoFlags.of(0),
                        )
                    } else {
                        @Suppress("DEPRECATION")
                        packageManager.getApplicationInfo(packageName, 0)
                    }
                    describe(appInfo)
                } catch (e: PackageManager.NameNotFoundException) {
                    mapOf(
                        "packageName" to packageName,
                        "label" to packageName,
                        "icon" to null,
                        "isSystemApp" to false,
                    )
                }
            }
            .sortedBy { (it["label"] as String).lowercase() }

    private fun describe(appInfo: ApplicationInfo): Map<String, Any> = mapOf(
        "packageName" to appInfo.packageName,
        "label" to packageManager.getApplicationLabel(appInfo).toString(),
        "icon" to drawableToPng(packageManager.getApplicationIcon(appInfo)),
        "isSystemApp" to isSystemApp(appInfo),
    )

    private fun isSystemApp(appInfo: ApplicationInfo): Boolean =
        appInfo.flags and (ApplicationInfo.FLAG_SYSTEM or ApplicationInfo.FLAG_UPDATED_SYSTEM_APP) != 0

    private fun drawableToPng(drawable: Drawable): ByteArray {
        val bitmap = Bitmap.createBitmap(ICON_SIZE_PX, ICON_SIZE_PX, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        drawable.setBounds(0, 0, ICON_SIZE_PX, ICON_SIZE_PX)
        drawable.draw(canvas)
        return ByteArrayOutputStream().use { stream ->
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, stream)
            bitmap.recycle()
            stream.toByteArray()
        }
    }

    private companion object {
        const val ICON_SIZE_PX = 96
    }
}
