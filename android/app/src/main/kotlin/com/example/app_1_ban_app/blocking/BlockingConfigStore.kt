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

    /** Strict mode is meaningless without protection, so turn both on in one write. */
    fun enableStrictMode() {
        preferences.edit()
            .putBoolean(KEY_STRICT_MODE_ENABLED, true)
            .putBoolean(KEY_PROTECTION_ENABLED, true)
            .apply()
    }

    /**
     * Lets the phone's screen-lock confirmation through Strict mode for [durationMs]
     * (0 = stop now). Used only while our PIN recovery asks for the screen lock; on some
     * Android versions that confirmation screen is part of the blocked Settings app.
     */
    fun allowCredentialScreen(durationMs: Long) {
        val until = if (durationMs > 0) System.currentTimeMillis() + durationMs else 0L
        preferences.edit().putLong(KEY_CREDENTIAL_SCREEN_UNTIL, until).apply()
    }

    val isCredentialScreenAllowed: Boolean
        get() = System.currentTimeMillis() < preferences.getLong(KEY_CREDENTIAL_SCREEN_UNTIL, 0L)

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
        private const val KEY_CREDENTIAL_SCREEN_UNTIL = "credential_screen_until"
        private const val KEY_BLOCK_COUNT = "block_count"
        private const val KEY_LAST_BLOCKED_PACKAGE = "last_blocked_package"
        private const val KEY_LAST_BLOCKED_AT = "last_blocked_at"
    }
}
