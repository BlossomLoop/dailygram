package com.dailygram.reminder.receiver

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import com.dailygram.reminder.scheduler.AlarmIdentity

internal class ReceiverRetryScheduler(context: Context) {
    private val applicationContext = context.applicationContext
    private val alarmManager = applicationContext.getSystemService(AlarmManager::class.java)

    fun schedule(intent: Intent, trigger: ReceiverTrigger, nowUtc: Long): Boolean {
        if (nowUtc < 0 || trigger.expiresAtUtc <= nowUtc + 1) return false
        val retryAtUtc = minOf(nowUtc + RETRY_DELAY_MILLIS, trigger.expiresAtUtc - 1)
        val retryIntent = Intent(intent).apply {
            setClassName(applicationContext.packageName, AlarmIdentity.RECEIVER_CLASS_NAME)
            action = AlarmIdentity.ACTION
        }
        val pendingIntent = PendingIntent.getBroadcast(
            applicationContext,
            0,
            retryIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        alarmManager.setAndAllowWhileIdle(
            AlarmManager.RTC_WAKEUP,
            retryAtUtc,
            pendingIntent,
        )
        return true
    }

    private companion object {
        const val RETRY_DELAY_MILLIS = 2_000L
    }
}
