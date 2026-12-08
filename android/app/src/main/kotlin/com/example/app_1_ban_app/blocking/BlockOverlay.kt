package com.example.app_1_ban_app.blocking

import android.accessibilityservice.AccessibilityService
import android.content.pm.PackageManager
import android.graphics.Color
import android.graphics.PixelFormat
import android.os.Build
import android.util.Log
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

/**
 * The "blocked screen", drawn as a TYPE_ACCESSIBILITY_OVERLAY window.
 *
 * It is native rather than Flutter because it must appear when the Flutter
 * engine is not running (our app closed). Only an enabled accessibility service
 * may add this window type, and it needs no SYSTEM_ALERT_WINDOW permission.
 */
class BlockOverlay(
    private val service: AccessibilityService,
    private val onDismissed: () -> Unit,
) {
    private val windowManager = service.getSystemService(WindowManager::class.java)

    private var rootView: View? = null
    private var titleView: TextView? = null
    private var appLabelView: TextView? = null
    private var messageView: TextView? = null

    /** Package the overlay is currently shown for, or null when hidden. */
    var shownForPackage: String? = null
        private set

    /**
     * [label] overrides the name shown, e.g. our own name when guarding the launcher.
     * [message] overrides the reason's default text, e.g. with the app's schedule.
     */
    fun show(
        packageName: String,
        reason: BlockReason,
        label: String = resolveAppLabel(packageName),
        message: String = reason.message,
    ) {
        if (rootView == null) {
            val view = buildView()
            try {
                windowManager.addView(view, buildLayoutParams())
                rootView = view
            } catch (e: RuntimeException) {
                // Do not fail silently: without the overlay we still send the user Home.
                Log.e(TAG, "Could not add block overlay", e)
                return
            }
        }
        titleView?.text = reason.title
        appLabelView?.text = label
        messageView?.text = message
        shownForPackage = packageName
    }

    fun hide() {
        val view = rootView ?: return
        try {
            windowManager.removeView(view)
        } catch (e: IllegalArgumentException) {
            Log.w(TAG, "Overlay was already removed", e)
        }
        rootView = null
        titleView = null
        appLabelView = null
        messageView = null
        shownForPackage = null
    }

    private fun buildLayoutParams() = WindowManager.LayoutParams(
        WindowManager.LayoutParams.MATCH_PARENT,
        WindowManager.LayoutParams.MATCH_PARENT,
        WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
        // Not focusable: key events go to the window underneath (the launcher after
        // GLOBAL_ACTION_HOME). The overlay still consumes all touches on it.
        WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
        PixelFormat.OPAQUE,
    ).apply {
        gravity = Gravity.CENTER
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            layoutInDisplayCutoutMode =
                WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
        }
    }

    private fun buildView(): View {
        val context = service
        val padding = dp(32)

        val title = TextView(context).apply {
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 28f)
            gravity = Gravity.CENTER
        }
        val appLabel = TextView(context).apply {
            setTextColor(Color.LTGRAY)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 20f)
            gravity = Gravity.CENTER
            setPadding(0, dp(16), 0, 0)
        }
        val message = TextView(context).apply {
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 18f)
            gravity = Gravity.CENTER
            setPadding(0, dp(16), 0, dp(32))
        }
        val closeButton = Button(context).apply {
            text = "Close"
            setOnClickListener {
                hide()
                onDismissed()
            }
        }
        titleView = title
        appLabelView = appLabel
        messageView = message

        return LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setBackgroundColor(Color.rgb(0x1C, 0x1B, 0x1F))
            setPadding(padding, padding, padding, padding)
            addView(title)
            addView(appLabel)
            addView(message)
            addView(closeButton)
        }
    }

    private fun resolveAppLabel(packageName: String): String = try {
        val pm = service.packageManager
        pm.getApplicationLabel(pm.getApplicationInfo(packageName, 0)).toString()
    } catch (e: PackageManager.NameNotFoundException) {
        packageName
    }

    private fun dp(value: Int): Int = TypedValue.applyDimension(
        TypedValue.COMPLEX_UNIT_DIP,
        value.toFloat(),
        service.resources.displayMetrics,
    ).toInt()

    private companion object {
        const val TAG = "BlockOverlay"
    }
}
