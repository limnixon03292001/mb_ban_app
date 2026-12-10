package com.example.app_1_ban_app.blocking

import android.accessibilityservice.AccessibilityService
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.util.TypedValue
import android.view.Gravity
import android.view.WindowManager
import android.widget.TextView

/**
 * "Roblox closes in 5 min" shown at the top of the screen over the running app, so a
 * child can finish (or save) before the blocked screen appears.
 *
 * Like [BlockOverlay] it is a TYPE_ACCESSIBILITY_OVERLAY window (no extra permission),
 * but it lets every touch through and disappears by itself.
 */
class TimeWarningBanner(private val service: AccessibilityService) {

    private val windowManager = service.getSystemService(WindowManager::class.java)
    private val handler = Handler(Looper.getMainLooper())
    private val hideRunnable = Runnable { hide() }
    private var view: TextView? = null

    fun show(text: String) {
        val banner = view ?: createView().also { banner ->
            try {
                windowManager.addView(banner, layoutParams())
            } catch (e: RuntimeException) {
                Log.e(TAG, "Could not add the time warning", e)
                return
            }
            view = banner
        }
        banner.text = text
        handler.removeCallbacks(hideRunnable)
        handler.postDelayed(hideRunnable, VISIBLE_MS)
    }

    fun hide() {
        handler.removeCallbacks(hideRunnable)
        val banner = view ?: return
        try {
            windowManager.removeView(banner)
        } catch (e: IllegalArgumentException) {
            Log.w(TAG, "Time warning was already removed", e)
        }
        view = null
    }

    private fun createView() = TextView(service).apply {
        setTextColor(Color.WHITE)
        setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
        gravity = Gravity.CENTER
        setPadding(dp(20), dp(14), dp(20), dp(14))
        background = GradientDrawable().apply {
            // Meadow "ink": calm, and readable over any game.
            setColor(Color.rgb(0x1B, 0x24, 0x21))
            cornerRadius = dp(16).toFloat()
        }
    }

    private fun layoutParams() = WindowManager.LayoutParams(
        WindowManager.LayoutParams.WRAP_CONTENT,
        WindowManager.LayoutParams.WRAP_CONTENT,
        WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
        // Never takes focus or touches: the app underneath keeps working normally.
        WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
            WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE,
        PixelFormat.TRANSLUCENT,
    ).apply {
        gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
        y = dp(48)
    }

    private fun dp(value: Int): Int = TypedValue.applyDimension(
        TypedValue.COMPLEX_UNIT_DIP,
        value.toFloat(),
        service.resources.displayMetrics,
    ).toInt()

    private companion object {
        const val TAG = "TimeWarningBanner"
        const val VISIBLE_MS = 8_000L
    }
}
