package com.dailygram.reminder.notification

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context

class ReminderNotificationChannels(context: Context) {
    private val notificationManager =
        context.getSystemService(NotificationManager::class.java)

    fun ensureCreated() {
        val channel = NotificationChannel(
            CHANNEL_ID,
            CHANNEL_NAME,
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            description = CHANNEL_DESCRIPTION
        }
        notificationManager.createNotificationChannel(channel)
    }

    fun isEnabled(): Boolean =
        notificationManager.getNotificationChannel(CHANNEL_ID)?.let {
            it.importance != NotificationManager.IMPORTANCE_NONE
        } ?: false

    companion object {
        const val CHANNEL_ID = "habit_reminders_v1"
        const val NOTIFICATION_CATEGORY = Notification.CATEGORY_REMINDER
        private const val CHANNEL_NAME = "Habit reminders"
        private const val CHANNEL_DESCRIPTION = "Habit and anniversary reminders"
    }
}
