package com.example.app_1_ban_app.schedule

import java.util.Calendar

/**
 * "6:05 PM": a 12-hour clock, the easiest for most parents and children to read.
 * The same format as the app's own screens (formatClock in duration_format.dart).
 */
object ClockFormat {

    /** [minuteOfDay] after midnight; 1440 (the end of the day) is "12:00 AM". */
    fun ofMinute(minuteOfDay: Int): String {
        val hour24 = (minuteOfDay / 60) % 24
        val minute = minuteOfDay % 60
        val hour12 = if (hour24 % 12 == 0) 12 else hour24 % 12
        val period = if (hour24 < 12) "AM" else "PM"
        return "$hour12:${minute.toString().padStart(2, '0')} $period"
    }

    /** The time of day of [millis], in the phone's time zone. */
    fun ofMillis(millis: Long): String {
        val calendar = Calendar.getInstance().apply { timeInMillis = millis }
        return ofMinute(calendar.get(Calendar.HOUR_OF_DAY) * 60 + calendar.get(Calendar.MINUTE))
    }
}
