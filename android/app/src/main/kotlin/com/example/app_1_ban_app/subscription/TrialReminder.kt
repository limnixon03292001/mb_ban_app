package com.example.app_1_ban_app.subscription

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.Build
import android.util.Log
import com.example.app_1_ban_app.MainActivity
import com.example.app_1_ban_app.R

/**
 * "Your free trial ends tomorrow": one notification a day before the trial ends,
 * so a parent can cancel in Google Play in time (fewer surprise charges and refunds).
 *
 * The app decides when and what to say (it knows the trial from RevenueCat) and calls
 * [schedule], or [cancel] when there is no trial. The time and text are saved, because
 * alarms don't survive a restart of the phone: [rearm] sets it again (the blocking
 * service calls it when it starts, which it does after every restart).
 *
 * An inexact alarm is fine for a day-ahead reminder, and needs no special permission.
 */
class TrialReminder(context: Context) {

    private val context = context.applicationContext
    private val prefs = this.context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    private val alarms = this.context.getSystemService(AlarmManager::class.java)

    fun schedule(atMillis: Long, title: String, text: String) {
        prefs.edit()
            .putLong(KEY_AT, atMillis)
            .putString(KEY_TITLE, title)
            .putString(KEY_TEXT, text)
            .apply()
        arm(atMillis)
    }

    fun cancel() {
        prefs.edit().clear().apply()
        alarms.cancel(pendingIntent())
    }

    /** After a restart: set the saved reminder again, if it is still ahead. */
    fun rearm() {
        val at = prefs.getLong(KEY_AT, 0L)
        if (at > System.currentTimeMillis()) arm(at)
    }

    private fun arm(atMillis: Long) {
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, atMillis, pendingIntent())
        Log.i(TAG, "Trial reminder set for $atMillis")
    }

    private fun pendingIntent(): PendingIntent = PendingIntent.getBroadcast(
        context,
        REQUEST_CODE,
        Intent(context, TrialReminderReceiver::class.java),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    /** Called by [TrialReminderReceiver] when the alarm goes off. */
    internal fun show() {
        val title = prefs.getString(KEY_TITLE, null) ?: return
        val text = prefs.getString(KEY_TEXT, null) ?: return
        prefs.edit().clear().apply()

        val manager = context.getSystemService(NotificationManager::class.java)
        if (!manager.areNotificationsEnabled()) return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            manager.getNotificationChannel(CHANNEL_ID) == null
        ) {
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    "Subscription reminders",
                    NotificationManager.IMPORTANCE_DEFAULT,
                ).apply { description = "Before a free trial ends." },
            )
        }
        val open = PendingIntent.getActivity(
            context,
            REQUEST_CODE,
            Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        val notification = builder
            .setSmallIcon(R.drawable.ic_notification_timer)
            .setColor(PLUM)
            .setContentTitle(title)
            .setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(text))
            .setContentIntent(open)
            .setAutoCancel(true)
            .build()
        manager.notify(NOTIFICATION_ID, notification)
    }

    private companion object {
        const val TAG = "TrialReminder"
        const val PREFS_NAME = "trial_reminder"
        const val KEY_AT = "at"
        const val KEY_TITLE = "title"
        const val KEY_TEXT = "text"
        const val CHANNEL_ID = "subscription_reminders"
        const val REQUEST_CODE = 7301
        const val NOTIFICATION_ID = 0x7200_0001
        val PLUM = Color.rgb(0x3B, 0x22, 0x66)
    }
}

/** Receives the reminder alarm. Registered in the manifest, not exported. */
class TrialReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        TrialReminder(context).show()
    }
}
