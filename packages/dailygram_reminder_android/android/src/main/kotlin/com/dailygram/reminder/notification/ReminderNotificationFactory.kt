package com.dailygram.reminder.notification

import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import com.dailygram.reminder.storage.ReminderProjection

class ReminderNotificationFactory(private val context: Context) {
    private val notificationManager = context.getSystemService(NotificationManager::class.java)

    fun create(projection: ReminderProjection): Notification {
        val title = projection.payload.habitName ?: DEFAULT_TITLE
        val body = when (projection.kind) {
            "primary" -> PRIMARY_BODY
            "follow_up" -> FOLLOW_UP_BODY
            else -> throw IllegalArgumentException("unsupported_reminder_kind")
        }
        return Notification.Builder(context, ReminderNotificationChannels.CHANNEL_ID)
            .setSmallIcon(context.applicationInfo.icon)
            .setContentTitle(title)
            .setContentText(body)
            .setCategory(ReminderNotificationChannels.NOTIFICATION_CATEGORY)
            .setAutoCancel(true)
            .setContentIntent(contentIntentFor(projection))
            .build()
    }

    fun contentIntentFor(projection: ReminderProjection): PendingIntent {
        return PendingIntent.getActivity(
            context,
            0,
            intentFor(projection),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    fun intentFor(projection: ReminderProjection): Intent =
        Intent(ACTION_OPEN_REMINDER).apply {
            setClassName(context.packageName, "${context.packageName}.MainActivity")
            data = Uri.Builder()
                .scheme(CONTENT_URI_SCHEME)
                .authority(CONTENT_URI_AUTHORITY)
                .appendPath(projection.id)
                .appendPath(projection.scheduleRevision.toString())
                .build()
            putExtra(EXTRA_HABIT_ID, projection.payload.habitId)
            putExtra(EXTRA_PAYLOAD_VERSION, projection.payloadVersion)
            putExtra(EXTRA_STABLE_ID, projection.id)
            putExtra(EXTRA_REVISION, projection.scheduleRevision)
        }

    fun show(projection: ReminderProjection) {
        notificationManager.notify(projection.id, NOTIFICATION_ID, create(projection))
    }

    companion object {
        const val ACTION_OPEN_REMINDER = "com.dailygram.reminder.OPEN_REMINDER"
        const val EXTRA_HABIT_ID = "habitId"
        const val EXTRA_PAYLOAD_VERSION = "payloadVersion"
        const val EXTRA_STABLE_ID = "stableId"
        const val EXTRA_REVISION = "revision"
        private const val CONTENT_URI_SCHEME = "dailygram"
        private const val CONTENT_URI_AUTHORITY = "reminder-open"
        private const val DEFAULT_TITLE = "习惯提醒"
        private const val PRIMARY_BODY = "该打卡了"
        private const val FOLLOW_UP_BODY = "还没有完成，记得打卡"
        private const val NOTIFICATION_ID = 0
    }
}
