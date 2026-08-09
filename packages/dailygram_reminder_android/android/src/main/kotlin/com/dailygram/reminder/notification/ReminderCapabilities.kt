package com.dailygram.reminder.notification

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import com.dailygram.reminder.scheduler.ReminderCapabilities

class AndroidReminderCapabilitySource(private val context: Context) {
    private val channels = ReminderNotificationChannels(context)

    fun read(): ReminderCapabilities {
        channels.ensureCreated()
        val notificationManager =
            context.getSystemService(NotificationManager::class.java)
        val alarmManager = context.getSystemService(AlarmManager::class.java)
        val runtimePermissionGranted =
            Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
                context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
        val exactSchedulingAvailable =
            Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
                alarmManager.canScheduleExactAlarms()
        return ReminderCapabilities(
            runtimePermissionGranted = runtimePermissionGranted,
            appNotificationsEnabled = notificationManager.areNotificationsEnabled(),
            channelEnabled = channels.isEnabled(),
            exactSchedulingAvailable = exactSchedulingAvailable,
        )
    }
}
