package com.example.app_1_ban_app.blocking

import android.content.Context
import android.content.SharedPreferences
import com.example.app_1_ban_app.schedule.AppRule

/**
 * Single source of truth for the blocking configuration.
 *
 * The config lives in native SharedPreferences (not a Flutter plugin) because the
 * accessibility service must read it while the Flutter engine is not running.
 * Flutter reads and writes it via the method channel.
 */
class BlockingConfigStore(context: Context) {

    val preferences: SharedPreferences =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    var isProtectionEnabled: Boolean
        get() = preferences.getBoolean(KEY_PROTECTION_ENABLED, false)
        set(value) = preferences.edit().putBoolean(KEY_PROTECTION_ENABLED, value).apply()

    /** The selected apps. Each is blocked except when its [appRules] entry allows it. */
    var blockedPackages: Set<String>
        // getStringSet returns an instance that must not be modified, so copy it.
        get() = preferences.getStringSet(KEY_BLOCKED_PACKAGES, emptySet())?.toSet() ?: emptySet()
        set(value) {
            // Rules of apps that are no longer selected are dropped with them.
            val rules = appRules.filterKeys { it in value }
            preferences.edit()
                .putStringSet(KEY_BLOCKED_PACKAGES, value.toSet())
                .putString(KEY_APP_RULES, AppRule.encodeAll(rules))
                .apply()
        }

    /** Schedules and time limits per selected app. Apps without one are always blocked. */
    val appRules: Map<String, AppRule>
        get() = AppRule.decodeAll(preferences.getString(KEY_APP_RULES, null))

    fun setAppRule(packageName: String, rule: AppRule) {
        val rules = appRules.toMutableMap()
        if (rule.isAlwaysBlocked) rules.remove(packageName) else rules[packageName] = rule
        preferences.edit().putString(KEY_APP_RULES, AppRule.encodeAll(rules)).apply()
    }

    /** Strict mode also locks Settings/uninstall and our own controls. Off via the parent PIN. */
    var isStrictModeEnabled: Boolean
        get() = preferences.getBoolean(KEY_STRICT_MODE_ENABLED, false)
        set(value) = preferences.edit().putBoolean(KEY_STRICT_MODE_ENABLED, value).apply()

    /** The first-launch introduction and setup guide were finished or skipped. */
    /**
     * Whether Premium is active, as last confirmed by the app (RevenueCat). Without it
     * at most [FREE_BLOCKED_APP_LIMIT] apps can be newly blocked, and app rules (times,
     * limits) are paused: those apps are simply always blocked. Rules are kept, so
     * they come back when Premium does.
     */
    var isPremiumActive: Boolean
        get() = preferences.getBoolean(KEY_PREMIUM_ACTIVE, false)
        set(value) = preferences.edit().putBoolean(KEY_PREMIUM_ACTIVE, value).apply()

    /** When the app's free trial ends (0: no trial). Set by the app from Firestore. */
    var trialEndsAtMillis: Long
        get() = preferences.getLong(KEY_TRIAL_ENDS_AT, 0L)
        set(value) = preferences.edit().putLong(KEY_TRIAL_ENDS_AT, value).apply()

    /**
     * Premium right now: paid, or the free trial is still running. The trial ends
     * by the phone's clock, so it ends on time offline and with the app closed.
     */
    fun hasPremium(now: Long = System.currentTimeMillis()): Boolean =
        isPremiumActive || isTrialActive(now)

    /**
     * Turning the clock back (to stretch the trial offline) ends it: the latest
     * time seen is remembered ([noteTime]), and the clock may not be far behind it.
     */
    fun isTrialActive(now: Long = System.currentTimeMillis()): Boolean {
        if (now >= trialEndsAtMillis) return false
        return now + CLOCK_TOLERANCE_MS >= preferences.getLong(KEY_LAST_SEEN, 0L)
    }

    /** Remembers the latest time seen (at most one write a minute). */
    fun noteTime(now: Long = System.currentTimeMillis()) {
        if (now > preferences.getLong(KEY_LAST_SEEN, 0L) + 60_000L) {
            preferences.edit().putLong(KEY_LAST_SEEN, now).apply()
        }
    }

    var isOnboardingCompleted: Boolean
        get() = preferences.getBoolean(KEY_ONBOARDING_COMPLETED, false)
        set(value) = preferences.edit().putBoolean(KEY_ONBOARDING_COMPLETED, value).apply()

    /**
     * Run once when the app starts. Saves the onboarding flag the first time this
     * version runs: an install that was already set up before onboarding existed
     * counts as finished; a new one doesn't. Deciding only once means blocking a
     * game halfway through setup doesn't skip the rest of it after a restart.
     */
    fun initOnboardingFlag() {
        if (preferences.contains(KEY_ONBOARDING_COMPLETED)) return
        val olderInstall = preferences.contains(KEY_PROTECTION_ENABLED) ||
            preferences.contains(KEY_BLOCKED_PACKAGES)
        preferences.edit().putBoolean(KEY_ONBOARDING_COMPLETED, olderInstall).apply()
    }

    /** Found games the parent chose to allow ("Allow it"), so Home stops suggesting them. */
    var allowedGameSuggestions: Set<String>
        get() = preferences.getStringSet(KEY_ALLOWED_SUGGESTIONS, emptySet())?.toSet() ?: emptySet()
        set(value) = preferences.edit().putStringSet(KEY_ALLOWED_SUGGESTIONS, value.toSet()).apply()

    /** Strict mode is meaningless without protection, so turn both on in one write. */
    fun enableStrictMode() {
        preferences.edit()
            .putBoolean(KEY_STRICT_MODE_ENABLED, true)
            .putBoolean(KEY_PROTECTION_ENABLED, true)
            .apply()
    }

    val blockCount: Int
        get() = preferences.getInt(KEY_BLOCK_COUNT, 0)

    val lastBlockedPackage: String?
        get() = preferences.getString(KEY_LAST_BLOCKED_PACKAGE, null)

    val lastBlockedAtMillis: Long
        get() = preferences.getLong(KEY_LAST_BLOCKED_AT, 0L)

    /** Records a successful block so the result is visible in the UI during testing. */
    fun recordBlock(packageName: String) {
        preferences.edit()
            .putInt(KEY_BLOCK_COUNT, blockCount + 1)
            .putString(KEY_LAST_BLOCKED_PACKAGE, packageName)
            .putLong(KEY_LAST_BLOCKED_AT, System.currentTimeMillis())
            .apply()
    }

    companion object {
        private const val PREFS_NAME = "app_blocker_config"
        const val KEY_PROTECTION_ENABLED = "protection_enabled"
        const val KEY_BLOCKED_PACKAGES = "blocked_packages"
        const val KEY_STRICT_MODE_ENABLED = "strict_mode_enabled"
        const val KEY_APP_RULES = "app_rules"
        const val KEY_PREMIUM_ACTIVE = "premium_active"
        const val KEY_TRIAL_ENDS_AT = "trial_ends_at"
        private const val KEY_LAST_SEEN = "last_seen_millis"

        /** Clock changes smaller than this (time zones, corrections) are fine. */
        private const val CLOCK_TOLERANCE_MS = 2 * 60 * 60_000L

        /** Apps that can be blocked without Premium. */
        const val FREE_BLOCKED_APP_LIMIT = 2
        private const val KEY_ONBOARDING_COMPLETED = "onboarding_completed"
        private const val KEY_ALLOWED_SUGGESTIONS = "allowed_game_suggestions"
        private const val KEY_BLOCK_COUNT = "block_count"
        private const val KEY_LAST_BLOCKED_PACKAGE = "last_blocked_package"
        private const val KEY_LAST_BLOCKED_AT = "last_blocked_at"
    }
}
