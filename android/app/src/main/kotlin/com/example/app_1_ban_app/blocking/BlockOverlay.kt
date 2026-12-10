package com.example.app_1_ban_app.blocking

import android.accessibilityservice.AccessibilityService
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.content.res.ColorStateList
import android.graphics.Color
import android.graphics.Insets
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.Drawable
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.RippleDrawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.ViewOutlineProvider
import android.view.WindowInsets
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import com.example.app_1_ban_app.R
import com.example.app_1_ban_app.strictmode.ParentPin
import org.json.JSONObject

/**
 * The block screen, in the app’s plum style: the app’s icon with a lock badge,
 * "<App> is closed for now.", a plain explanation, a random encouraging quote, "Go to home screen" and, while a
 * parent PIN is active (Strict mode and Usage access on), "I’m a parent: enter PIN".
 *
 * The PIN path has its own keypad (no keyboard: the window never takes focus) and then
 * asks how long the app may stay open; [onParentUnlock] does the rest.
 *
 * Drawn as a TYPE_ACCESSIBILITY_OVERLAY window, natively, because it must appear
 * while the Flutter engine is not running. Only an enabled accessibility service may
 * add this window type, and it needs no SYSTEM_ALERT_WINDOW permission.
 */
class BlockOverlay(
    private val service: AccessibilityService,
    /**
     * Whether a parent may open blocked apps with the PIN: only in Strict mode (the PIN is
     * only kept current there) and with Usage access (to close the app again on time).
     */
    private val canParentUnlock: () -> Boolean,
    private val onDismissed: () -> Unit,
    private val onParentUnlock: (packageName: String, minutes: Int) -> Unit,
) {
    private val windowManager = service.getSystemService(WindowManager::class.java)
    private val mainHandler = Handler(Looper.getMainLooper())
    private val quotes = BreakQuotes(service)
    private val parentPin = ParentPin(service)

    // The app's own fonts (bundled with the Flutter assets); system fonts as fallback.
    private val headingFont by lazy { font("BricolageGrotesque", 700, Typeface.DEFAULT_BOLD) }
    private val bodyFont by lazy { font("Figtree", 500, Typeface.DEFAULT) }
    private val strongFont by lazy { font("Figtree", 600, Typeface.DEFAULT_BOLD) }

    /** Packages in the app's game catalog, so the text can say "game" instead of "app". */
    private val catalogGames: Set<String> by lazy { loadCatalogGames() }

    private enum class Page { BLOCKED, PIN, DURATION }

    private class Views(
        val root: View,
        val pages: Map<Page, View>,
        val icon: ImageView,
        val title: TextView,
        val detail: TextView,
        val quote: TextView,
        val quoteBox: View,
        val parentLink: TextView,
        val pinDots: TextView,
        val pinMessage: TextView,
        val keypad: ViewGroup,
        val durationTitle: TextView,
    )

    private var views: Views? = null
    private var label = ""
    private val enteredPin = StringBuilder()
    private var verifying = false

    /** Package the overlay is currently shown for, or null when hidden. */
    var shownForPackage: String? = null
        private set

    /**
     * [label] overrides the name shown, e.g. our own name when guarding the launcher.
     * [message] replaces the reason's detail line, e.g. with the app's schedule.
     */
    fun show(
        packageName: String,
        reason: BlockReason,
        label: String = resolveAppLabel(packageName),
        message: String? = null,
    ) {
        var v = views
        val isNew = v == null
        if (v == null) {
            v = buildViews()
            try {
                windowManager.addView(v.root, buildLayoutParams())
                views = v
            } catch (e: RuntimeException) {
                // Do not fail silently: without the overlay we still send the user Home.
                Log.e(TAG, "Could not add block overlay", e)
                return
            }
        }
        // One launch often sends several window events; keep the page (and quote) the
        // child is looking at unless this is a different app.
        val isOtherApp = packageName != shownForPackage
        this.label = label
        // Strict mode guards system screens; show our own icon there, not theirs.
        val iconPackage = if (reason.isForChild) packageName else service.packageName
        v.icon.setImageDrawable(loadIcon(iconPackage))
        v.title.text = reason.title(label)
        v.detail.showText(message ?: reason.detail(nounFor(packageName)))
        if (isNew || isOtherApp) {
            val quote = if (reason.isForChild) quotes.next() else null
            v.quote.text = quote?.let { "“$it”" }
            v.quoteBox.visibility = if (quote == null) View.GONE else View.VISIBLE
            showPage(Page.BLOCKED)
        }
        val canUnlock = reason.isForChild && canParentUnlock() && parentPin.isSet &&
            service.packageManager.getLaunchIntentForPackage(packageName) != null
        v.parentLink.visibility = if (canUnlock) View.VISIBLE else View.GONE
        if (!canUnlock) showPage(Page.BLOCKED)
        shownForPackage = packageName
    }

    fun hide() {
        val v = views ?: return
        try {
            windowManager.removeView(v.root)
        } catch (e: IllegalArgumentException) {
            Log.w(TAG, "Overlay was already removed", e)
        }
        views = null
        shownForPackage = null
        enteredPin.clear()
        verifying = false
    }

    // ---- Pages -------------------------------------------------------------------

    private fun showPage(page: Page) {
        val v = views ?: return
        v.pages.forEach { (p, view) -> view.visibility = if (p == page) View.VISIBLE else View.GONE }
        if (page == Page.PIN) {
            enteredPin.clear()
            v.pinMessage.showText(null)
            updatePinDots()
        }
        if (page == Page.DURATION) v.durationTitle.text = "Let $label open for…"
    }

    private fun onKey(digit: Char) {
        if (verifying || enteredPin.length >= MAX_PIN_LENGTH) return
        enteredPin.append(digit)
        views?.pinMessage?.showText(null)
        updatePinDots()
    }

    private fun onDelete() {
        if (verifying || enteredPin.isEmpty()) return
        enteredPin.setLength(enteredPin.length - 1)
        updatePinDots()
    }

    private fun updatePinDots() {
        val v = views ?: return
        v.pinDots.text = if (enteredPin.isEmpty()) {
            "Enter PIN"
        } else {
            "●".repeat(enteredPin.length).toCharArray().joinToString(" ")
        }
        v.pinDots.setTextColor(if (enteredPin.isEmpty()) MUTED else Color.WHITE)
        v.pinDots.setTextSize(TypedValue.COMPLEX_UNIT_SP, if (enteredPin.isEmpty()) 18f else 22f)
        v.pinDots.contentDescription = "${enteredPin.length} digits entered"
    }

    /** PBKDF2 takes a moment, so it runs off the main thread. */
    private fun onSubmit() {
        if (verifying) return
        val v = views ?: return
        if (enteredPin.length < MIN_PIN_LENGTH) {
            v.pinMessage.showText("The PIN has at least $MIN_PIN_LENGTH digits.")
            return
        }
        verifying = true
        val pin = enteredPin.toString()
        val forPackage = shownForPackage
        Thread {
            val result = parentPin.verify(pin)
            mainHandler.post {
                verifying = false
                if (views !== v || shownForPackage != forPackage) return@post
                enteredPin.clear()
                updatePinDots()
                when (result) {
                    ParentPin.VerifyResult.Correct -> showPage(Page.DURATION)
                    is ParentPin.VerifyResult.Wrong -> v.pinMessage.showText(
                        "That PIN isn’t right. ${result.attemptsLeft} " +
                            (if (result.attemptsLeft == 1) "try" else "tries") + " left.",
                    )
                    is ParentPin.VerifyResult.LockedOut -> v.pinMessage.showText(
                        "Too many tries. Wait ${result.secondsLeft} seconds, then try again.",
                    )
                }
            }
        }.start()
    }

    private fun onDurationChosen(minutes: Int) {
        val packageName = shownForPackage ?: return
        hide()
        onParentUnlock(packageName, minutes)
    }

    private fun goHome() {
        hide()
        onDismissed()
    }

    // ---- Layout ------------------------------------------------------------------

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

    private fun buildViews(): Views {
        // Blocked page.
        val title = text(30f, Color.WHITE, headingFont).apply {
            setLineSpacing(0f, 1.05f)
            letterSpacing = -0.01f
        }
        val detail = text(17f, BODY, bodyFont).apply { setLineSpacing(0f, 1.35f) }
        val quote = text(16f, QUOTE, bodyFont).apply { setLineSpacing(0f, 1.35f) }
        val quoteBox = LinearLayout(service).apply {
            orientation = LinearLayout.HORIZONTAL
            addView(
                View(service).apply { background = rounded(QUOTE_BAR, dp(2).toFloat()) },
                LinearLayout.LayoutParams(dp(3), ViewGroup.LayoutParams.MATCH_PARENT),
            )
            addView(
                quote,
                LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
                    .apply { marginStart = dp(14) },
            )
        }
        val icon = ImageView(service)
        val blockedContent = column().apply {
            addView(iconWithLock(icon))
            addView(title, matchWidth(top = 28))
            addView(detail, matchWidth(top = 16))
            addView(quoteBox, matchWidth(top = 28))
        }
        val parentLink = link("I’m a parent: enter PIN") { showPage(Page.PIN) }
        val blockedPage = page(
            blockedContent,
            primaryButton("Go to home screen") { goHome() },
            parentLink,
        )

        // PIN page.
        val pinDots = text(18f, MUTED, strongFont).apply {
            gravity = Gravity.CENTER
            minHeight = dp(40)
        }
        val pinMessage = text(15f, WARNING, bodyFont).apply { gravity = Gravity.CENTER }
        val keypad = keypad()
        val pinContent = column().apply {
            addView(text(26f, Color.WHITE, headingFont).apply { text = "Parent PIN" })
            addView(
                text(17f, BODY, bodyFont).apply {
                    text = "Enter your PIN to let this open for a while."
                    setLineSpacing(0f, 1.3f)
                },
                matchWidth(top = 8),
            )
            addView(pinDots, matchWidth(top = 28))
            addView(pinMessage, matchWidth(top = 4))
            addView(
                keypad,
                LinearLayout.LayoutParams(keypadWidth(), ViewGroup.LayoutParams.WRAP_CONTENT)
                    .apply {
                        topMargin = dp(20)
                        gravity = Gravity.CENTER_HORIZONTAL
                    },
            )
        }
        val pinPage = page(pinContent, null, link("Cancel") { showPage(Page.BLOCKED) })

        // How long it may stay open.
        val durationTitle = text(26f, Color.WHITE, headingFont).apply {
            setLineSpacing(0f, 1.05f)
        }
        val durationContent = column().apply {
            addView(durationTitle, matchWidth())
            addView(
                text(17f, BODY, bodyFont).apply {
                    text = "It closes again after that. Its usual rules stay the same."
                    setLineSpacing(0f, 1.3f)
                },
                matchWidth(top = 8),
            )
            UNLOCK_CHOICES.forEachIndexed { i, (minutes, name) ->
                addView(
                    secondaryButton(name) { onDurationChosen(minutes) },
                    matchWidth(top = if (i == 0) 28 else 12),
                )
            }
        }
        val durationPage = page(durationContent, null, link("Cancel") { goHome() })

        val pages = mapOf(
            Page.BLOCKED to blockedPage,
            Page.PIN to pinPage,
            Page.DURATION to durationPage,
        )
        val root = FrameLayout(service).apply {
            setBackgroundColor(BACKGROUND)
            pages.values.forEach { addView(it, FrameLayout.LayoutParams(MATCH, MATCH)) }
            padForSystemBars()
        }
        return Views(
            root = root,
            pages = pages,
            icon = icon,
            title = title,
            detail = detail,
            quote = quote,
            quoteBox = quoteBox,
            parentLink = parentLink,
            pinDots = pinDots,
            pinMessage = pinMessage,
            keypad = keypad,
            durationTitle = durationTitle,
        )
    }

    /**
     * A full-screen page: [content] centred vertically and scrollable (large fonts,
     * small screens), with the actions kept at the bottom.
     */
    private fun page(content: View, button: View?, link: View): View {
        val scroll = ScrollView(service).apply {
            isFillViewport = true
            isVerticalScrollBarEnabled = false
            addView(
                FrameLayout(service).apply {
                    addView(
                        content,
                        FrameLayout.LayoutParams(MATCH, WRAP, Gravity.CENTER_VERTICAL),
                    )
                },
                FrameLayout.LayoutParams(MATCH, WRAP),
            )
        }
        val actions = LinearLayout(service).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(SIDE), dp(8), dp(SIDE), dp(28))
            button?.let { addView(it, matchWidth()) }
            addView(link, matchWidth(top = if (button == null) 0 else 8))
        }
        return LinearLayout(service).apply {
            orientation = LinearLayout.VERTICAL
            addView(scroll, LinearLayout.LayoutParams(MATCH, 0, 1f))
            addView(actions, LinearLayout.LayoutParams(MATCH, WRAP))
        }
    }

    private fun column() = LinearLayout(service).apply {
        orientation = LinearLayout.VERTICAL
        setPadding(dp(SIDE), dp(32), dp(SIDE), dp(24))
    }

    /** The blocked app's own icon on a rounded tile, with a mint lock badge at its corner. */
    private fun iconWithLock(icon: ImageView): View {
        icon.apply {
            background = rounded(TILE, dp(26).toFloat())
            outlineProvider = ViewOutlineProvider.BACKGROUND
            clipToOutline = true
            scaleType = ImageView.ScaleType.CENTER_CROP
        }
        val badge = ImageView(service).apply {
            setImageResource(R.drawable.ic_block_lock)
            imageTintList = ColorStateList.valueOf(BACKGROUND)
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(LOCK)
                setStroke(dp(4), BACKGROUND) // cuts the badge out of the icon
            }
            val inset = dp(9)
            setPadding(inset, inset, inset, inset)
        }
        return FrameLayout(service).apply {
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
            addView(icon, FrameLayout.LayoutParams(dp(88), dp(88)))
            addView(badge, FrameLayout.LayoutParams(dp(40), dp(40), Gravity.BOTTOM or Gravity.END))
            layoutParams = LinearLayout.LayoutParams(dp(104), dp(104))
        }
    }

    private fun loadIcon(packageName: String): Drawable = try {
        service.packageManager.getApplicationIcon(packageName)
    } catch (e: PackageManager.NameNotFoundException) {
        service.packageManager.defaultActivityIcon
    }

    /** 1–9, then delete, 0, OK. */
    private fun keypad(): ViewGroup {
        val rows = listOf("123", "456", "789", "<0>")
        return LinearLayout(service).apply {
            orientation = LinearLayout.VERTICAL
            rows.forEach { row ->
                val line = LinearLayout(service).apply { orientation = LinearLayout.HORIZONTAL }
                row.forEach { key ->
                    val button = when (key) {
                        '<' -> keyButton("⌫", TILE, Color.WHITE, "Delete") { onDelete() }
                        '>' -> keyButton("OK", Color.WHITE, BACKGROUND, "OK") { onSubmit() }
                        else -> keyButton(key.toString(), TILE, Color.WHITE, null) { onKey(key) }
                    }
                    line.addView(
                        button,
                        LinearLayout.LayoutParams(0, dp(60), 1f).apply {
                            setMargins(dp(5), dp(5), dp(5), dp(5))
                        },
                    )
                }
                addView(line, LinearLayout.LayoutParams(MATCH, WRAP))
            }
        }
    }

    private fun keypadWidth(): Int {
        val metrics = service.resources.displayMetrics
        val available = metrics.widthPixels - dp(SIDE) * 2
        return minOf(available, dp(320))
    }

    private fun keyButton(
        label: String,
        fill: Int,
        ink: Int,
        description: String?,
        onTap: () -> Unit,
    ) = text(22f, ink, strongFont).apply {
        text = label
        gravity = Gravity.CENTER
        background = pressable(fill, dp(18).toFloat())
        description?.let { contentDescription = it }
        isClickable = true
        setOnClickListener { onTap() }
    }

    private fun primaryButton(label: String, onTap: () -> Unit) =
        text(17f, BACKGROUND, strongFont).apply {
            text = label
            gravity = Gravity.CENTER
            minHeight = dp(56)
            setPadding(dp(16), dp(12), dp(16), dp(12))
            background = pressable(Color.WHITE, dp(20).toFloat())
            isClickable = true
            setOnClickListener { onTap() }
        }

    private fun secondaryButton(label: String, onTap: () -> Unit) =
        text(17f, Color.WHITE, strongFont).apply {
            text = label
            gravity = Gravity.CENTER
            minHeight = dp(56)
            setPadding(dp(16), dp(12), dp(16), dp(12))
            background = pressable(TILE, dp(20).toFloat())
            isClickable = true
            setOnClickListener { onTap() }
        }

    private fun link(label: String, onTap: () -> Unit) = text(16f, LINK, strongFont).apply {
        text = label
        gravity = Gravity.CENTER
        minHeight = dp(48)
        background = pressable(Color.TRANSPARENT, dp(16).toFloat())
        isClickable = true
        setOnClickListener { onTap() }
    }

    /**
     * Pads the page out of the status and navigation bars (the window is edge to edge).
     * Accessibility overlays may not be sent insets, so they are also read up front.
     */
    private fun View.padForSystemBars() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val bars = windowManager.currentWindowMetrics.windowInsets.getInsets(
                WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout(),
            )
            setPadding(bars.left, bars.top, bars.right, bars.bottom)
        }
        setOnApplyWindowInsetsListener { view, insets ->
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val bars = insets.getInsets(
                    WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout(),
                )
                // Empty insets here would undo the padding read up front.
                if (bars != Insets.NONE) {
                    view.setPadding(bars.left, bars.top, bars.right, bars.bottom)
                }
            } else {
                @Suppress("DEPRECATION")
                view.setPadding(
                    insets.systemWindowInsetLeft,
                    insets.systemWindowInsetTop,
                    insets.systemWindowInsetRight,
                    insets.systemWindowInsetBottom,
                )
            }
            insets
        }
    }

    // ---- Helpers -----------------------------------------------------------------

    private fun TextView.showText(value: String?) {
        text = value
        visibility = if (value.isNullOrEmpty()) View.GONE else View.VISIBLE
    }

    private fun text(sizeSp: Float, color: Int, font: Typeface) = TextView(service).apply {
        setTextColor(color)
        setTextSize(TypedValue.COMPLEX_UNIT_SP, sizeSp)
        gravity = Gravity.START
        typeface = font
    }

    private fun rounded(color: Int, radius: Float) = GradientDrawable().apply {
        setColor(color)
        cornerRadius = radius
    }

    /** A rounded fill with touch feedback. */
    private fun pressable(color: Int, radius: Float): Drawable {
        val ripple = if (color == Color.WHITE) PRESS_ON_LIGHT else PRESS_ON_DARK
        return RippleDrawable(
            ColorStateList.valueOf(ripple),
            rounded(color, radius),
            rounded(Color.WHITE, radius),
        )
    }

    private fun matchWidth(top: Int = 0) = LinearLayout.LayoutParams(MATCH, WRAP).apply {
        topMargin = dp(top)
    }

    /**
     * A bundled variable font at [weight]. Flutter packs app assets under
     * "flutter_assets/" in the APK. Variable weights need Android 8+.
     */
    private fun font(family: String, weight: Int, fallback: Typeface): Typeface {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return fallback
        return try {
            Typeface.Builder(service.assets, "flutter_assets/assets/fonts/$family.ttf")
                .setFontVariationSettings("'wght' $weight")
                .build() ?: fallback
        } catch (e: RuntimeException) {
            Log.w(TAG, "Font $family not available", e)
            fallback
        }
    }

    /** "game" for apps in the game catalog or that call themselves games, else "app". */
    private fun nounFor(packageName: String): String {
        if (packageName in catalogGames) return "game"
        val info = try {
            service.packageManager.getApplicationInfo(packageName, 0)
        } catch (e: PackageManager.NameNotFoundException) {
            return "app"
        }
        @Suppress("DEPRECATION")
        val flaggedGame = info.flags and ApplicationInfo.FLAG_IS_GAME != 0
        val categoryGame = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            info.category == ApplicationInfo.CATEGORY_GAME
        return if (flaggedGame || categoryGame) "game" else "app"
    }

    private fun loadCatalogGames(): Set<String> = try {
        val json = service.assets.open("flutter_assets/assets/game_catalog.json")
            .bufferedReader().use { it.readText() }
        val games = JSONObject(json).getJSONArray("games")
        buildSet {
            for (i in 0 until games.length()) {
                val packages = games.getJSONObject(i).optJSONArray("android") ?: continue
                for (j in 0 until packages.length()) add(packages.getString(j))
            }
        }
    } catch (e: Exception) {
        Log.w(TAG, "Game catalog not readable", e)
        emptySet()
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
        const val MATCH = ViewGroup.LayoutParams.MATCH_PARENT
        const val WRAP = ViewGroup.LayoutParams.WRAP_CONTENT
        const val SIDE = 32 // dp, left and right page margin
        const val MIN_PIN_LENGTH = 4
        const val MAX_PIN_LENGTH = 8

        /** How long a parent can let a blocked app open, in minutes. */
        val UNLOCK_CHOICES = listOf(
            2 to "2 minutes", // TEMPORARY, for testing. Remove before sharing the app.
            15 to "15 minutes",
            30 to "30 minutes",
            60 to "1 hour",
        )

        // Plain Talk colours (lib/core/ui/app_tokens.dart), for a dark plum screen.
        val BACKGROUND = Color.rgb(0x3B, 0x22, 0x66) // plum
        val TILE = Color.rgb(0x4E, 0x35, 0x80) // lock tile, keys
        val LOCK = Color.rgb(0xB4, 0xEC, 0xD0) // mint lock
        val BODY = Color.rgb(0xE8, 0xE0, 0xF5) // explanation text
        val QUOTE = Color.rgb(0xCF, 0xC3, 0xE8) // quote text
        val QUOTE_BAR = Color.rgb(0x8F, 0xE0, 0xBA) // mint bar beside the quote
        val LINK = Color.rgb(0xD9, 0xC8, 0xFF) // text links
        val MUTED = Color.rgb(0xA8, 0x9C, 0xC4) // "Enter PIN" placeholder
        val WARNING = Color.rgb(0xFF, 0xD5, 0x8A) // wrong PIN
        val PRESS_ON_DARK = Color.argb(0x33, 0xFF, 0xFF, 0xFF)
        val PRESS_ON_LIGHT = Color.argb(0x26, 0x3B, 0x22, 0x66)
    }
}
