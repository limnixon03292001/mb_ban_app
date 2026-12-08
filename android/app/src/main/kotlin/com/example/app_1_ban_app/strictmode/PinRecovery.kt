package com.example.app_1_ban_app.strictmode

import android.content.Context

/**
 * Recovery for a forgotten parent PIN: confirm the phone's screen lock, wait, then
 * confirm it again to turn Strict mode off.
 *
 * The delay matters because on a child's phone the child usually knows the screen
 * lock. With a 24-hour wait (shown on the Strict mode card, cancellable by anyone)
 * a quick bypass is useless and a parent will notice a pending reset.
 *
 * The clock cannot be moved forward to skip the wait: date & time settings are inside
 * Settings, which Strict mode blocks.
 */
class PinRecovery(context: Context) {

    private val prefs =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    /** 24 hours in every build. Still sent to Flutter, which shows it in its texts. */
    val delayMillis: Long = DELAY_MS

    /** When the PIN may be reset, or 0 when no reset was requested. */
    val availableAtMillis: Long
        get() = prefs.getLong(KEY_AVAILABLE_AT, 0L)

    val isPending: Boolean
        get() = availableAtMillis > 0L

    fun isReady(now: Long = System.currentTimeMillis()): Boolean =
        isPending && now >= availableAtMillis

    fun request(now: Long = System.currentTimeMillis()) {
        prefs.edit().putLong(KEY_AVAILABLE_AT, now + delayMillis).apply()
    }

    fun cancel() {
        prefs.edit().remove(KEY_AVAILABLE_AT).apply()
    }

    private companion object {
        const val PREFS_NAME = "pin_recovery"
        const val KEY_AVAILABLE_AT = "available_at"
        const val DELAY_MS = 24 * 60 * 60 * 1000L
    }
}
