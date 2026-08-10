package com.dailygram.reminder.receiver

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri

internal class SystemEventRetryScheduler(context: Context) {
    private val applicationContext = context.applicationContext
    private val alarmManager = applicationContext.getSystemService(AlarmManager::class.java)

    fun schedule(event: SystemEvent, nowUtc: Long) {
        require(nowUtc >= 0) { "nowUtc" }
        alarmManager.setAndAllowWhileIdle(
            AlarmManager.RTC_WAKEUP,
            Math.addExact(nowUtc, RETRY_DELAY_MILLIS),
            requireNotNull(pendingIntent(event, 0)),
        )
    }

    fun cancel(event: SystemEvent) {
        val pendingIntent = pendingIntent(event, PendingIntent.FLAG_NO_CREATE) ?: return
        alarmManager.cancel(pendingIntent)
        pendingIntent.cancel()
    }

    internal fun intentFor(event: SystemEvent): Intent = Intent(RETRY_ACTION).apply {
        setClass(applicationContext, ReminderSystemEventRetryReceiver::class.java)
        data = Uri.parse("$RETRY_URI_PREFIX/${event.code}")
    }

    private fun pendingIntent(event: SystemEvent, additionalFlags: Int): PendingIntent? =
        PendingIntent.getBroadcast(
            applicationContext,
            event.requestCode,
            intentFor(event),
            PendingIntent.FLAG_IMMUTABLE or additionalFlags or
                if (additionalFlags and PendingIntent.FLAG_NO_CREATE == 0) {
                    PendingIntent.FLAG_UPDATE_CURRENT
                } else {
                    0
                },
        )

    companion object {
        internal const val RETRY_DELAY_MILLIS = 2_000L
        internal const val RETRY_ACTION = "com.dailygram.reminder.SYSTEM_EVENT_RETRY"
        internal const val RETRY_URI_PREFIX = "dailygram://system-event-retry"
    }
}
