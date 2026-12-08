package com.example.app_1_ban_app.schedule

import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject

/**
 * When a selected app may be used. A selected app without a rule is always blocked.
 *
 * Days are ISO numbers (1 = Monday ... 7 = Sunday, like Dart's DateTime.weekday).
 * The allowed hours are [startMinute, endMinute) in minutes after midnight; null for
 * both means all day. [dailyLimits] caps the use per day, per weekday (a day without
 * an entry has no limit). Limits need Usage access.
 */
data class AppRule(
    val allowedDays: Set<Int>,
    val startMinute: Int? = null,
    val endMinute: Int? = null,
    val dailyLimits: Map<Int, Int> = emptyMap(),
) {
    /** No allowed day: blocked all the time (the behaviour before schedules existed). */
    val isAlwaysBlocked: Boolean get() = allowedDays.isEmpty()

    val hasTimeLimit: Boolean get() = !isAlwaysBlocked && dailyLimits.isNotEmpty()

    val windowStartMinute: Int get() = startMinute ?: 0
    val windowEndMinute: Int get() = endMinute ?: MINUTES_PER_DAY

    /** Minutes allowed on [isoDay], or null for no limit. */
    fun limitFor(isoDay: Int): Int? = dailyLimits[isoDay]

    private fun isValid(): Boolean {
        if (allowedDays.any { it !in 1..7 }) return false
        if ((startMinute == null) != (endMinute == null)) return false
        if (startMinute != null && endMinute != null) {
            if (startMinute !in 0 until MINUTES_PER_DAY) return false
            if (endMinute !in 1..MINUTES_PER_DAY || startMinute >= endMinute) return false
        }
        return dailyLimits.all { (day, minutes) -> day in 1..7 && minutes in 1..MINUTES_PER_DAY }
    }

    /** The shape Flutter sends and receives over the method channel. */
    fun toMap(): Map<String, Any?> = mapOf(
        "allowedDays" to allowedDays.sorted(),
        "startMinute" to startMinute,
        "endMinute" to endMinute,
        "dailyLimits" to dailyLimits,
    )

    private fun toJson(): JSONObject = JSONObject().apply {
        put("allowedDays", JSONArray(allowedDays.sorted()))
        startMinute?.let { put("startMinute", it) }
        endMinute?.let { put("endMinute", it) }
        put(
            "dailyLimits",
            JSONObject().apply { dailyLimits.forEach { (day, minutes) -> put("$day", minutes) } },
        )
    }

    companion object {
        const val MINUTES_PER_DAY = 24 * 60
        val ALWAYS_BLOCKED = AppRule(allowedDays = emptySet())

        /** Parses and validates a rule from Flutter; null when it is not valid. */
        fun fromMap(map: Map<*, *>): AppRule? {
            val days = (map["allowedDays"] as? List<*>)
                ?.map { (it as? Number)?.toInt() ?: return null }
                ?.toSet()
                ?: return null
            // Keys are ints from Flutter and strings from JSON.
            val limits = (map["dailyLimits"] as? Map<*, *>).orEmpty().entries.associate { (day, minutes) ->
                val dayNumber = day.toString().toIntOrNull() ?: return null
                dayNumber to ((minutes as? Number)?.toInt() ?: return null)
            }
            return AppRule(
                allowedDays = days,
                startMinute = (map["startMinute"] as? Number)?.toInt(),
                endMinute = (map["endMinute"] as? Number)?.toInt(),
                // Limits of days that aren't allowed anyway are meaningless.
                dailyLimits = limits.filterKeys { it in days },
            ).takeIf { it.isValid() }
        }

        /** Rules per package as stored in SharedPreferences. Unreadable data counts as no rules. */
        fun decodeAll(json: String?): Map<String, AppRule> {
            if (json.isNullOrEmpty()) return emptyMap()
            return try {
                val root = JSONObject(json)
                root.keys().asSequence()
                    .mapNotNull { pkg -> fromJson(root.getJSONObject(pkg))?.let { pkg to it } }
                    .toMap()
            } catch (e: JSONException) {
                // Fails closed: without rules every selected app is simply blocked.
                emptyMap()
            }
        }

        fun encodeAll(rules: Map<String, AppRule>): String =
            JSONObject().apply { rules.forEach { (pkg, rule) -> put(pkg, rule.toJson()) } }
                .toString()

        private fun fromJson(json: JSONObject): AppRule? {
            val daysJson = json.getJSONArray("allowedDays")
            val days = (0 until daysJson.length()).map { daysJson.getInt(it) }
            val limitsJson = json.optJSONObject("dailyLimits")
            val limits = limitsJson?.keys()?.asSequence()?.associateWith { limitsJson.getInt(it) }
                // Rules saved before per-day limits had one limit for every day.
                ?: json.intOrNull("dailyLimitMinutes")?.let { limit -> days.associate { "$it" to limit } }
                ?: emptyMap()
            return fromMap(
                mapOf(
                    "allowedDays" to days,
                    "startMinute" to json.intOrNull("startMinute"),
                    "endMinute" to json.intOrNull("endMinute"),
                    "dailyLimits" to limits,
                ),
            )
        }

        private fun JSONObject.intOrNull(key: String): Int? =
            if (has(key) && !isNull(key)) getInt(key) else null
    }
}
