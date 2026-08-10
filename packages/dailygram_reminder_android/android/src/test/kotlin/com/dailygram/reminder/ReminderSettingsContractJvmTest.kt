package com.dailygram.reminder

import io.flutter.plugin.common.MethodChannel

object ReminderSettingsContractJvmTest {
    @JvmStatic
    fun main(args: Array<String>) {
        systemSettingsIntentSpecsAreClosed()
        testNotificationIdentityIsFixedAndIndependent()
        notificationPermissionStatusIsClosed()
        notificationPermissionRequestLifecycleIsSingleCompletion()
        settingsMethodArgumentsAreClosed()
    }

    private fun systemSettingsIntentSpecsAreClosed() {
        val packageName = "com.dailygram.app"
        val app = ReminderSettingsIntents.appNotifications(packageName)
        check(app.action == "android.settings.APP_NOTIFICATION_SETTINGS")
        check(app.dataUri == null)
        check(app.extras == mapOf("android.provider.extra.APP_PACKAGE" to packageName))

        val channel = ReminderSettingsIntents.reminderChannel(packageName)
        check(channel.action == "android.settings.CHANNEL_NOTIFICATION_SETTINGS")
        check(channel.dataUri == null)
        check(
            channel.extras == mapOf(
                "android.provider.extra.APP_PACKAGE" to packageName,
                "android.provider.extra.CHANNEL_ID" to "habit_reminders_v1",
            ),
        )

        val exact = ReminderSettingsIntents.exactAlarms(packageName)
        check(exact.action == "android.settings.REQUEST_SCHEDULE_EXACT_ALARM")
        check(exact.dataUri == "package:$packageName")
        check(exact.extras.isEmpty())

        val battery = ReminderSettingsIntents.batteryOptimization()
        check(battery.action == "android.settings.IGNORE_BATTERY_OPTIMIZATION_SETTINGS")
        check(battery.dataUri == null)
        check(battery.extras.isEmpty())

        listOf(app, channel, exact, battery).forEach { spec ->
            check(spec.extras.keys.none { it in setOf("route", "raw", "permission") })
        }
    }

    private fun testNotificationIdentityIsFixedAndIndependent() {
        check(ReminderTestNotificationIdentity.action == "com.dailygram.reminder.TEST_NOTIFICATION")
        check(ReminderTestNotificationIdentity.dataUri == "dailygram://reminder-test/v1")
        check(ReminderTestNotificationIdentity.requestCode == 0x44544754)
        check(ReminderTestNotificationIdentity.notificationId == 44_001)
        check(ReminderTestNotificationIdentity.notificationTag == "dailygram-reminder-test-v1")
        check(ReminderTestNotificationIdentity.delayMillis == 10_000L)
        check(ReminderTestNotificationIdentity.channelId == "habit_reminders_v1")
        check(ReminderTestNotificationIdentity.action != "com.dailygram.reminder.ALARM")
        check(ReminderTestNotificationIdentity.notificationId != 0)
    }

    private fun notificationPermissionStatusIsClosed() {
        check(
            ReminderNotificationPermissionResolver.resolve(
                sdkInt = 32,
                granted = false,
                requestedBefore = false,
                shouldShowRationale = false,
            ) == ReminderNotificationPermissionStatus.ALLOWED,
        )
        check(
            ReminderNotificationPermissionResolver.resolve(
                sdkInt = 36,
                granted = true,
                requestedBefore = true,
                shouldShowRationale = false,
            ) == ReminderNotificationPermissionStatus.ALLOWED,
        )
        check(
            ReminderNotificationPermissionResolver.resolve(
                sdkInt = 36,
                granted = false,
                requestedBefore = false,
                shouldShowRationale = false,
            ) == ReminderNotificationPermissionStatus.DENIED,
        )
        check(
            ReminderNotificationPermissionResolver.resolve(
                sdkInt = 36,
                granted = false,
                requestedBefore = true,
                shouldShowRationale = true,
            ) == ReminderNotificationPermissionStatus.DENIED,
        )
        check(
            ReminderNotificationPermissionResolver.resolve(
                sdkInt = 36,
                granted = false,
                requestedBefore = true,
                shouldShowRationale = false,
            ) == ReminderNotificationPermissionStatus.PERMANENTLY_DENIED,
        )
    }

    private fun settingsMethodArgumentsAreClosed() {
        check(ReminderSettingsMethodArguments.accepts(null))
        check(!ReminderSettingsMethodArguments.accepts(emptyMap<String, Any?>()))
        check(!ReminderSettingsMethodArguments.accepts(mapOf("route" to "/settings")))
        check(!ReminderSettingsMethodArguments.accepts("raw"))
    }

    private fun notificationPermissionRequestLifecycleIsSingleCompletion() {
        val coordinator = ReminderPermissionRequestCoordinator()
        val first = RecordingResult()
        var starts = 0
        check(coordinator.start(first) { starts += 1 })
        check(starts == 1)

        val busy = RecordingResult()
        check(!coordinator.start(busy) { starts += 1 })
        check(busy.errorCodes == listOf("permission_request_busy"))
        check(starts == 1)

        check(coordinator.complete(ReminderNotificationPermissionStatus.ALLOWED))
        check(first.successCount == 1)
        check(!coordinator.complete(ReminderNotificationPermissionStatus.DENIED))
        check(first.successCount == 1)

        val detached = RecordingResult()
        check(coordinator.start(detached) { starts += 1 })
        coordinator.detach()
        coordinator.detach()
        check(detached.errorCodes == listOf("activity_detached"))

        val failed = RecordingResult()
        check(!coordinator.start(failed) { error("request failed") })
        check(failed.errorCodes == listOf("permission_request_failed"))
        check(!coordinator.hasPending)
    }

    private class RecordingResult : MethodChannel.Result {
        var successCount = 0
        val errorCodes = mutableListOf<String>()

        override fun success(result: Any?) {
            successCount += 1
        }

        override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
            errorCodes += errorCode
        }

        override fun notImplemented() = Unit
    }
}
