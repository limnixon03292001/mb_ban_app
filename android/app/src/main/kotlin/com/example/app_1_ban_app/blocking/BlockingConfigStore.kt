package com.example.app_1_ban_app.blocking

import android.content.Context
import android.content.SharedPreferences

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

    var blockedPackages: Set<String>
        // getStringSet returns an instance that must not be modified, so copy it.
        get() = preferences.getStringSet(KEY_BLOCKED_PACKAGES, emptySet())?.toSet() ?: emptySet()
        set(value) = preferences.edit().putStringSet(KEY_BLOCKED_PACKAGES, value.toSet()).apply()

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
        private const val KEY_BLOCK_COUNT = "block_count"
        private const val KEY_LAST_BLOCKED_PACKAGE = "last_blocked_package"
        private const val KEY_LAST_BLOCKED_AT = "last_blocked_at"
    }
}
