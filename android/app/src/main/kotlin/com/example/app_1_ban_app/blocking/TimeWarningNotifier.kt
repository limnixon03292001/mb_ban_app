package com.example.app_1_ban_app.blocking

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.graphics.Color
import android.os.Build
import android.util.Log
import com.example.app_1_ban_app.R

/**
 * "Roblox closes in 5 min" as a notification, next to [TimeWarningBanner]: it stays in
 * the notification shade if the banner was missed. One per app, so the 1-minute warning
 * replaces the 5-minute one. It disappears when the app's time ends or it is blocked.
 *
 * Needs the notification permission on Android 13+; without it nothing is posted and
 * the banner alone warns.
 */
class TimeWarningNotifier(private val context: Context) {

    private val manager = context.getSystemService(NotificationManager::class.java)

    /**
     * [countDown] shows a live countdown to [endAtMillis]; only right for a fixed end
     * time (a schedule), not for a time limit, which pauses while the app is closed.
     */
    fun show(
        packageName: String,
        title: String,
        text: String,
        endAtMillis: Long,
        countDown: Boolean,
    ) {
        if (!manager.areNotificationsEnabled()) return
        try {
            ensureChannel()
            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
            }
            builder
                .setSmallIcon(R.drawable.ic_notification_timer)
                .setColor(PLUM)
                .setContentTitle(title)
                .setContentText(text)
                .setCategory(Notification.CATEGORY_REMINDER)
                .setAutoCancel(true)
            if (countDown && Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                builder.setWhen(endAtMillis)
                    .setShowWhen(true)
                    .setUsesChronometer(true)
                    .setChronometerCountDown(true)
            } else {
                builder.setShowWhen(false)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                // Gone by itself once the time is up (the block screen takes over).
                builder.setTimeoutAfter(
                    (endAtMillis - System.currentTimeMillis()).coerceAtLeast(1_000L),
                )
            }
            manager.notify(notificationId(packageName), builder.build())
        } catch (e: RuntimeException) {
            Log.w(TAG, "Could not post the time warning", e)
        }
    }

    fun cancel(packageName: String) {
        manager.cancel(notificationId(packageName))
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL_ID,
                "Time warnings",
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply {
                description = "Before a game closes because its time is up."
            },
        )
    }

    private fun notificationId(packageName: String) = ID_BASE + (packageName.hashCode() and 0xFFFF)

    private companion object {
        const val TAG = "TimeWarningNotifier"
        const val CHANNEL_ID = "time_warnings"
        const val ID_BASE = 0x7100_0000
        val PLUM = Color.rgb(0x3B, 0x22, 0x66)
    }
}
