package com.dailygram.reminder

internal data class ReminderSettingsIntentSpec(
    val action: String,
    val dataUri: String? = null,
    val extras: Map<String, String> = emptyMap(),
)

internal object ReminderSettingsIntents {
    private const val EXTRA_APP_PACKAGE = "android.provider.extra.APP_PACKAGE"
    private const val EXTRA_CHANNEL_ID = "android.provider.extra.CHANNEL_ID"

    fun appNotifications(packageName: String) = ReminderSettingsIntentSpec(
        action = "android.settings.APP_NOTIFICATION_SETTINGS",
        extras = mapOf(EXTRA_APP_PACKAGE to packageName),
    )

    fun reminderChannel(packageName: String) = ReminderSettingsIntentSpec(
        action = "android.settings.CHANNEL_NOTIFICATION_SETTINGS",
        extras = mapOf(
            EXTRA_APP_PACKAGE to packageName,
            EXTRA_CHANNEL_ID to ReminderTestNotificationIdentity.channelId,
        ),
    )

    fun exactAlarms(packageName: String) = ReminderSettingsIntentSpec(
        action = "android.settings.REQUEST_SCHEDULE_EXACT_ALARM",
        dataUri = "package:$packageName",
    )

    fun batteryOptimization() = ReminderSettingsIntentSpec(
        action = "android.settings.IGNORE_BATTERY_OPTIMIZATION_SETTINGS",
    )
}

internal object ReminderTestNotificationIdentity {
    const val action = "com.dailygram.reminder.TEST_NOTIFICATION"
    const val dataUri = "dailygram://reminder-test/v1"
    const val requestCode = 0x44544754
    const val notificationId = 44_001
    const val notificationTag = "dailygram-reminder-test-v1"
    const val delayMillis = 10_000L
    const val channelId = "habit_reminders_v1"
}

internal enum class ReminderNotificationPermissionStatus(val code: String) {
    ALLOWED("allowed"),
    DENIED("denied"),
    PERMANENTLY_DENIED("permanentlyDenied"),
}

internal object ReminderNotificationPermissionResolver {
    fun resolve(
        sdkInt: Int,
        granted: Boolean,
        requestedBefore: Boolean,
        shouldShowRationale: Boolean,
    ): ReminderNotificationPermissionStatus = when {
        sdkInt < 33 || granted -> ReminderNotificationPermissionStatus.ALLOWED
        requestedBefore && !shouldShowRationale ->
            ReminderNotificationPermissionStatus.PERMANENTLY_DENIED
        else -> ReminderNotificationPermissionStatus.DENIED
    }
}

internal object ReminderSettingsMethodArguments {
    fun accepts(arguments: Any?): Boolean = arguments == null
}
