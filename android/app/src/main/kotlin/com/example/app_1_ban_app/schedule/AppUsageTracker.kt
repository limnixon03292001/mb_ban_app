package com.example.app_1_ban_app.schedule

import android.Manifest
import android.app.AppOpsManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.Process
import java.util.Calendar

/**
 * Today's screen time per app, from the system's usage history (UsageStatsManager).
 *
 * Needs "Usage access", a special permission the user grants in Settings. The system
 * records app switches even while our app is closed and across reboots, so this is
 * more reliable than counting time ourselves from accessibility events.
 */
class AppUsageTracker(context: Context) {

    private val appContext = context.applicationContext
    private val usageStats = appContext.getSystemService(UsageStatsManager::class.java)
    private val appOps = appContext.getSystemService(AppOpsManager::class.java)

    class Snapshot(
        /** Foreground time since local midnight, per package. */
        val usedTodayMillis: Map<String, Long>,
        /** The app the user is in right now, if any. */
        val foregroundPackage: String?,
    )

    fun hasAccess(): Boolean {
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            appOps.unsafeCheckOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                appContext.packageName,
            )
        } else {
            @Suppress("DEPRECATION")
            appOps.checkOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                appContext.packageName,
            )
        }
        return if (mode == AppOpsManager.MODE_DEFAULT) {
            appContext.checkSelfPermission(Manifest.permission.PACKAGE_USAGE_STATS) ==
                PackageManager.PERMISSION_GRANTED
        } else {
            mode == AppOpsManager.MODE_ALLOWED
        }
    }

    /** Null without Usage access (or while the phone is still locked after a reboot). */
    fun snapshot(nowMillis: Long = System.currentTimeMillis()): Snapshot? {
        if (!hasAccess()) return null
        val dayStart = startOfDay(nowMillis)
        // Look back before midnight to see apps that were already open at midnight.
        val events = usageStats.queryEvents(dayStart - LOOKBACK_MS, nowMillis) ?: return null

        val openActivities = HashMap<String, MutableSet<String>>()
        val openSince = HashMap<String, Long>()
        val used = HashMap<String, Long>()

        fun close(pkg: String, atMillis: Long) {
            openActivities.remove(pkg)
            val since = maxOf(openSince.remove(pkg) ?: return, dayStart)
            if (atMillis > since) used[pkg] = (used[pkg] ?: 0L) + (atMillis - since)
        }

        val event = UsageEvents.Event()
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            val pkg = event.packageName ?: continue
            val activity = event.className.orEmpty()
            when (event.eventType) {
                ACTIVITY_RESUMED -> {
                    val open = openActivities.getOrPut(pkg) { mutableSetOf() }
                    if (open.isEmpty()) openSince[pkg] = event.timeStamp
                    open += activity
                }
                ACTIVITY_PAUSED -> {
                    val open = openActivities[pkg]
                    if (open != null && open.remove(activity) && open.isEmpty()) {
                        close(pkg, event.timeStamp)
                    }
                }
                // No pause events are written when the phone shuts down.
                DEVICE_SHUTDOWN, DEVICE_STARTUP ->
                    openSince.keys.toList().forEach { close(it, event.timeStamp) }
            }
        }
        val foreground = openSince.maxByOrNull { it.value }?.key
        openSince.keys.toList().forEach { close(it, nowMillis) }
        return Snapshot(used, foreground)
    }

    private fun startOfDay(millis: Long): Long = Calendar.getInstance().apply {
        timeInMillis = millis
        set(Calendar.HOUR_OF_DAY, 0)
        set(Calendar.MINUTE, 0)
        set(Calendar.SECOND, 0)
        set(Calendar.MILLISECOND, 0)
    }.timeInMillis

    private companion object {
        // UsageEvents.Event values. Named ACTIVITY_* from API 29; the same numbers were
        // MOVE_TO_FOREGROUND/BACKGROUND before. Shutdown/startup are only written on 28+.
        const val ACTIVITY_RESUMED = 1
        const val ACTIVITY_PAUSED = 2
        const val DEVICE_SHUTDOWN = 26
        const val DEVICE_STARTUP = 27
        const val LOOKBACK_MS = 6 * 60 * 60 * 1000L
    }
}
