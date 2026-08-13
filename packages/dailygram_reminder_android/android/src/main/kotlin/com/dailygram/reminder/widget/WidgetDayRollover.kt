package com.dailygram.reminder.widget

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import java.time.Instant
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.LocalTime
import java.time.ZoneId
import java.time.ZonedDateTime

internal class WidgetDayRolloverScheduler(context: Context) {
    private val applicationContext = context.applicationContext
    private val alarmManager = applicationContext.getSystemService(AlarmManager::class.java)

    fun schedule(nowUtc: Long, timezoneId: String, rolloverMinute: Long): Boolean = runCatching {
        val triggerAtUtc = nextTriggerAtUtc(nowUtc, timezoneId, rolloverMinute)
        val pendingIntent = PendingIntent.getBroadcast(
            applicationContext,
            REQUEST_CODE,
            intent(),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        alarmManager.setAndAllowWhileIdle(
            AlarmManager.RTC_WAKEUP,
            triggerAtUtc,
            pendingIntent,
        )
        true
    }.getOrDefault(false)

    fun cancel() {
        val pendingIntent = PendingIntent.getBroadcast(
            applicationContext,
            REQUEST_CODE,
            intent(),
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
        ) ?: return
        alarmManager.cancel(pendingIntent)
        pendingIntent.cancel()
    }

    internal fun nextTriggerAtUtc(
        nowUtc: Long,
        timezoneId: String,
        rolloverMinute: Long,
    ): Long {
        require(nowUtc >= 0L)
        require(rolloverMinute in 0L..1439L)
        val zone = ZoneId.of(timezoneId)
        val today = Instant.ofEpochMilli(nowUtc).atZone(zone).toLocalDate()
        val candidate = boundaries(today, zone, rolloverMinute)
            .asSequence()
            .map { it.toInstant().toEpochMilli() }
            .filter { it > nowUtc }
            .minOrNull()
            ?: boundaries(today.plusDays(1L), zone, rolloverMinute)
                .minOf { it.toInstant().toEpochMilli() }
        return candidate.also { require(it > nowUtc) }
    }

    internal fun intent(): Intent = Intent(ACTION).apply {
        setPackage(applicationContext.packageName)
        component = ComponentName(applicationContext, WidgetDayRolloverReceiver::class.java)
        data = Uri.parse(DATA_URI)
    }

    private fun boundaries(
        date: LocalDate,
        zone: ZoneId,
        rolloverMinute: Long,
    ): List<ZonedDateTime> {
        val local = LocalDateTime.of(
            date,
            LocalTime.of((rolloverMinute / 60L).toInt(), (rolloverMinute % 60L).toInt()),
        )
        val offsets = zone.rules.getValidOffsets(local)
        return if (offsets.isEmpty()) {
            listOf(zone.rules.getTransition(local).dateTimeAfter.atZone(zone))
        } else {
            offsets.map { offset -> ZonedDateTime.ofLocal(local, zone, offset) }
        }
    }

    companion object {
        const val ACTION = "com.dailygram.widget.DAY_ROLLOVER"
        const val REQUEST_CODE = 0xD619
        private const val DATA_URI = "dailygram://widget-day-rollover"
    }
}

class WidgetDayRolloverReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (!accepts(context, intent)) return
        val pendingResult = goAsync()
        WidgetRefreshCoordinator.request(context, finish = pendingResult::finish)
    }

    companion object {
        internal fun accepts(context: Context, intent: Intent): Boolean =
            intent.action == WidgetDayRolloverScheduler.ACTION &&
                intent.`package` == context.packageName &&
                intent.component == ComponentName(context, WidgetDayRolloverReceiver::class.java) &&
                intent.dataString == "dailygram://widget-day-rollover" &&
                intent.extras == null && intent.categories == null && intent.type == null &&
                intent.selector == null && intent.clipData == null
    }
}
