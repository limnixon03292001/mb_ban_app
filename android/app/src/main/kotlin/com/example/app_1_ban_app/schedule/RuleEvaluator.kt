package com.example.app_1_ban_app.schedule

import com.example.app_1_ban_app.blocking.BlockReason
import java.util.Calendar
import java.util.Locale

sealed interface RuleDecision {
    /**
     * Allowed now. Nothing can change that before [recheckAtMillis] (wall clock). [end]
     * says what happens then, if the app is used without a break.
     */
    data class Allowed(val recheckAtMillis: Long, val end: AllowedEnd) : RuleDecision

    /** Blocked; [message] is shown on the blocked screen. */
    data class Blocked(val reason: BlockReason, val message: String) : RuleDecision
}

enum class AllowedEnd {
    /** Today's time limit runs out. */
    LIMIT,

    /** The allowed hours (or the allowed day) end. */
    HOURS,

    /** Only a recheck at midnight: the next day continues without a break. */
    NONE,
}

/** Decides whether a selected app may be used right now, in the phone's local time. */
object RuleEvaluator {

    /**
     * [usedTodayMillis] is today's foreground time of the app, or null when it is unknown
     * (no Usage access). It only matters for rules with a daily limit.
     */
    fun evaluate(rule: AppRule, nowMillis: Long, usedTodayMillis: Long?): RuleDecision {
        if (rule.isAlwaysBlocked) {
            return RuleDecision.Blocked(BlockReason.BLOCKED_APP, BlockReason.BLOCKED_APP.message)
        }
        val now = calendarAt(nowMillis)
        val today = isoDay(now)
        val minuteOfDay = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)
        val insideSchedule = today in rule.allowedDays &&
            minuteOfDay >= rule.windowStartMinute && minuteOfDay < rule.windowEndMinute
        if (!insideSchedule) {
            return RuleDecision.Blocked(
                BlockReason.SCHEDULE,
                "Allowed ${describeSchedule(rule)}.\n${nextStart(rule, nowMillis, fromToday = true)}",
            )
        }

        val windowEnd = atMinuteOfDay(nowMillis, dayOffset = 0, minute = rule.windowEndMinute)
        val limitMinutes = rule.limitFor(today)
        if (limitMinutes != null) {
            // Fail closed: a limit that cannot be measured must not mean "unlimited".
            if (usedTodayMillis == null) {
                return RuleDecision.Blocked(
                    BlockReason.NO_USAGE_ACCESS,
                    BlockReason.NO_USAGE_ACCESS.message,
                )
            }
            val leftMillis = limitMinutes * 60_000L - usedTodayMillis
            if (leftMillis <= 0) {
                return RuleDecision.Blocked(
                    BlockReason.TIME_LIMIT,
                    "The daily limit of ${formatMinutes(limitMinutes)} is used up.\n" +
                        nextStart(rule, nowMillis, fromToday = false),
                )
            }
            // Usage only grows while the app is open, so this is the earliest it can run out.
            val limitEnd = nowMillis + leftMillis
            if (limitEnd < windowEnd) return RuleDecision.Allowed(limitEnd, AllowedEnd.LIMIT)
        }
        val tomorrow = today % 7 + 1
        val continuesAtMidnight = rule.windowEndMinute == AppRule.MINUTES_PER_DAY &&
            rule.windowStartMinute == 0 && tomorrow in rule.allowedDays
        return RuleDecision.Allowed(
            windowEnd,
            if (continuesAtMidnight) AllowedEnd.NONE else AllowedEnd.HOURS,
        )
    }

    /** "Available again tomorrow at 10:00." */
    private fun nextStart(rule: AppRule, nowMillis: Long, fromToday: Boolean): String {
        for (offset in (if (fromToday) 0 else 1)..7) {
            val startAt = atMinuteOfDay(nowMillis, offset, rule.windowStartMinute)
            val day = isoDay(calendarAt(startAt))
            if (day !in rule.allowedDays || startAt <= nowMillis) continue
            val dayText = when (offset) {
                0 -> "today"
                1 -> "tomorrow"
                else -> "on ${DAY_NAMES[day - 1]}"
            }
            return if (rule.startMinute == null) {
                "Available again $dayText."
            } else {
                "Available again $dayText at ${formatClock(rule.windowStartMinute)}."
            }
        }
        return ""
    }

    /** "every day, 10:00–18:00", "Mon–Fri, all day". */
    private fun describeSchedule(rule: AppRule): String {
        val days = when (rule.allowedDays) {
            ALL_DAYS -> "every day"
            WEEKDAYS -> "Mon–Fri"
            WEEKEND -> "weekends"
            else -> rule.allowedDays.sorted().joinToString(", ") { DAY_NAMES[it - 1].take(3) }
        }
        val hours = if (rule.startMinute == null) {
            "all day"
        } else {
            "${formatClock(rule.windowStartMinute)}–${formatClock(rule.windowEndMinute)}"
        }
        return "$days, $hours"
    }

    private fun formatClock(minute: Int) =
        String.format(Locale.ROOT, "%02d:%02d", minute / 60, minute % 60)

    private fun formatMinutes(minutes: Int): String = when {
        minutes < 60 -> "$minutes min"
        minutes % 60 == 0 -> "${minutes / 60} h"
        else -> "${minutes / 60} h ${minutes % 60} min"
    }

    private fun calendarAt(millis: Long) = Calendar.getInstance().apply { timeInMillis = millis }

    /** 1 = Monday ... 7 = Sunday (Calendar uses 1 = Sunday). */
    private fun isoDay(calendar: Calendar) = (calendar.get(Calendar.DAY_OF_WEEK) + 5) % 7 + 1

    /** Wall-clock time [minute] after midnight, [dayOffset] days after the day of [baseMillis]. */
    private fun atMinuteOfDay(baseMillis: Long, dayOffset: Int, minute: Int): Long =
        calendarAt(baseMillis).apply {
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            add(Calendar.DAY_OF_YEAR, dayOffset)
            // Set (not add) hours and minutes, so daylight-saving days still use wall time.
            if (minute >= AppRule.MINUTES_PER_DAY) {
                add(Calendar.DAY_OF_YEAR, 1)
            } else {
                set(Calendar.HOUR_OF_DAY, minute / 60)
                set(Calendar.MINUTE, minute % 60)
            }
        }.timeInMillis

    private val DAY_NAMES =
        listOf("Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday")
    private val ALL_DAYS = (1..7).toSet()
    private val WEEKDAYS = (1..5).toSet()
    private val WEEKEND = setOf(6, 7)
}
