package com.dailygram.reminder.widget

import java.time.DateTimeException
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter

internal object WidgetBusinessDate {
    fun resolve(
        nowUtcMillis: Long,
        timezoneId: String,
        rolloverMinute: Long,
    ): String {
        require(timezoneId.isNotBlank())
        require(rolloverMinute in 0L..1439L)
        try {
            val local = Instant.ofEpochMilli(nowUtcMillis).atZone(ZoneId.of(timezoneId))
            val minuteOfDay = local.hour * 60L + local.minute
            val date = if (minuteOfDay < rolloverMinute) {
                local.toLocalDate().minusDays(1)
            } else {
                local.toLocalDate()
            }
            require(date.year in 1..9999)
            return DateTimeFormatter.ISO_LOCAL_DATE.format(date)
        } catch (error: DateTimeException) {
            throw IllegalArgumentException("Invalid business-date input.", error)
        } catch (error: ArithmeticException) {
            throw IllegalArgumentException("Invalid business-date input.", error)
        }
    }
}
