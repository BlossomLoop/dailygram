package com.dailygram.reminder.receiver

import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.dailygram.reminder.ReminderTestNotificationIdentity
import com.dailygram.reminder.notification.ReminderNotificationChannels

class ReminderTestNotificationReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (!isTrusted(context, intent)) return
        val applicationContext = context.applicationContext
        val channels = ReminderNotificationChannels(applicationContext)
        channels.ensureCreated()
        if (!channels.isEnabled()) return
        val manager = applicationContext.getSystemService(NotificationManager::class.java)
        if (!manager.areNotificationsEnabled()) return
        val notification = Notification.Builder(
            applicationContext,
            ReminderNotificationChannels.CHANNEL_ID,
        )
            .setSmallIcon(applicationContext.applicationInfo.icon)
            .setContentTitle(TEST_TITLE)
            .setContentText(TEST_BODY)
            .setCategory(ReminderNotificationChannels.NOTIFICATION_CATEGORY)
            .setAutoCancel(true)
            .setContentIntent(contentIntent(applicationContext))
            .build()
        manager.notify(
            ReminderTestNotificationIdentity.notificationTag,
            ReminderTestNotificationIdentity.notificationId,
            notification,
        )
    }

    private fun isTrusted(context: Context, intent: Intent?): Boolean =
        intent?.action == ReminderTestNotificationIdentity.action &&
            intent.dataString == ReminderTestNotificationIdentity.dataUri &&
            intent.component?.packageName == context.packageName &&
            intent.component?.className == javaClass.name &&
            hasOnlySystemAlarmCount(intent) &&
            intent.categories.isNullOrEmpty()

    private fun hasOnlySystemAlarmCount(intent: Intent): Boolean {
        val extras = intent.extras ?: return true
        if (extras.isEmpty) return true
        return extras.keySet() == setOf(Intent.EXTRA_ALARM_COUNT) &&
            intent.getIntExtra(Intent.EXTRA_ALARM_COUNT, 0) > 0
    }

    private fun contentIntent(context: Context): PendingIntent =
        PendingIntent.getActivity(
            context,
            ReminderTestNotificationIdentity.requestCode,
            Intent(Intent.ACTION_MAIN).apply {
                setClassName(context.packageName, "${context.packageName}.MainActivity")
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    private companion object {
        const val TEST_TITLE = "测试提醒"
        const val TEST_BODY = "提醒功能工作正常"
    }
}
