package com.dailygram.reminder

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import com.dailygram.reminder.notification.AndroidReminderCapabilitySource
import com.dailygram.reminder.receiver.ReminderTestNotificationReceiver

internal enum class ReminderTestNotificationScheduleCode {
    SCHEDULED,
    PERMISSION_BLOCKED,
    APP_BLOCKED,
    CHANNEL_BLOCKED,
    PLATFORM_FAILURE,
}

internal class ReminderTestNotificationScheduler(
    context: Context,
    private val elapsedRealtime: () -> Long = SystemClock::elapsedRealtime,
) {
    private val applicationContext = context.applicationContext
    private val alarmManager = applicationContext.getSystemService(AlarmManager::class.java)

    internal var lastScheduledElapsedRealtime: Long = -1L
        private set

    fun schedule(): ReminderTestNotificationScheduleCode {
        val capabilities = try {
            AndroidReminderCapabilitySource(applicationContext).read()
        } catch (_: RuntimeException) {
            return ReminderTestNotificationScheduleCode.PLATFORM_FAILURE
        }
        if (!capabilities.runtimePermissionGranted) {
            return ReminderTestNotificationScheduleCode.PERMISSION_BLOCKED
        }
        if (!capabilities.appNotificationsEnabled) {
            return ReminderTestNotificationScheduleCode.APP_BLOCKED
        }
        if (!capabilities.channelEnabled) {
            return ReminderTestNotificationScheduleCode.CHANNEL_BLOCKED
        }
        return try {
            val triggerAt = elapsedRealtime() + ReminderTestNotificationIdentity.delayMillis
            alarmManager.setAndAllowWhileIdle(
                AlarmManager.ELAPSED_REALTIME_WAKEUP,
                triggerAt,
                requireNotNull(pendingIntent(PendingIntent.FLAG_UPDATE_CURRENT)),
            )
            scheduleInProcess(triggerAt)
            lastScheduledElapsedRealtime = triggerAt
            ReminderTestNotificationScheduleCode.SCHEDULED
        } catch (_: RuntimeException) {
            ReminderTestNotificationScheduleCode.PLATFORM_FAILURE
        }
    }

    fun cancel() {
        cancelInProcess()
        val existing = pendingIntent(PendingIntent.FLAG_NO_CREATE) ?: return
        alarmManager.cancel(existing)
        existing.cancel()
    }

    fun intentForTestNotification(): Intent =
        Intent(
            ReminderTestNotificationIdentity.action,
            Uri.parse(ReminderTestNotificationIdentity.dataUri),
            applicationContext,
            ReminderTestNotificationReceiver::class.java,
        )

    fun pendingIntent(lookupFlag: Int): PendingIntent? {
        val flags = PendingIntent.FLAG_IMMUTABLE or
            PendingIntent.FLAG_ONE_SHOT or
            lookupFlag
        return PendingIntent.getBroadcast(
            applicationContext,
            ReminderTestNotificationIdentity.requestCode,
            intentForTestNotification(),
            flags,
        )
    }

    private fun scheduleInProcess(triggerAt: Long) {
        lateinit var delivery: Runnable
        delivery = Runnable {
            try {
                pendingIntent(PendingIntent.FLAG_NO_CREATE)?.send()
            } catch (_: PendingIntent.CanceledException) {
                // AlarmManager consumed the same one-shot token first.
            } finally {
                synchronized(inProcessLock) {
                    if (inProcessDelivery === delivery) inProcessDelivery = null
                }
            }
        }
        synchronized(inProcessLock) {
            inProcessDelivery?.let(mainHandler::removeCallbacks)
            inProcessDelivery = delivery
            mainHandler.postDelayed(delivery, maxOf(0L, triggerAt - elapsedRealtime()))
        }
    }

    private fun cancelInProcess() {
        synchronized(inProcessLock) {
            inProcessDelivery?.let(mainHandler::removeCallbacks)
            inProcessDelivery = null
        }
    }

    private companion object {
        val mainHandler = Handler(Looper.getMainLooper())
        val inProcessLock = Any()
        var inProcessDelivery: Runnable? = null
    }
}
