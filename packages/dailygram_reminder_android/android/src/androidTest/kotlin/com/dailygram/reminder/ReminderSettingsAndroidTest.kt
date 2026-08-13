package com.dailygram.reminder

import android.app.Activity
import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Intent
import android.os.SystemClock
import android.test.InstrumentationTestCase
import com.dailygram.reminder.notification.ReminderNotificationChannels
import com.dailygram.reminder.receiver.ReminderTestNotificationReceiver
import com.dailygram.reminder.storage.DatabaseContract
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry

class ReminderSettingsAndroidTest : InstrumentationTestCase() {
    fun test01SettingsIntentsMatchClosedSpecs() {
        val context = instrumentation.targetContext

        val app = ReminderSettingsAndroidGateway.intentFor(
            context,
            ReminderSettingsIntents.appNotifications(context.packageName),
        )
        assertEquals("android.settings.APP_NOTIFICATION_SETTINGS", app.action)
        assertNull(app.data)
        assertEquals(context.packageName, app.getStringExtra("android.provider.extra.APP_PACKAGE"))
        assertEquals(setOf("android.provider.extra.APP_PACKAGE"), app.extras?.keySet())

        val channel = ReminderSettingsAndroidGateway.intentFor(
            context,
            ReminderSettingsIntents.reminderChannel(context.packageName),
        )
        assertEquals("android.settings.CHANNEL_NOTIFICATION_SETTINGS", channel.action)
        assertEquals(context.packageName, channel.getStringExtra("android.provider.extra.APP_PACKAGE"))
        assertEquals(
            ReminderNotificationChannels.CHANNEL_ID,
            channel.getStringExtra("android.provider.extra.CHANNEL_ID"),
        )

        val exact = ReminderSettingsAndroidGateway.intentFor(
            context,
            ReminderSettingsIntents.exactAlarms(context.packageName),
        )
        assertEquals("android.settings.REQUEST_SCHEDULE_EXACT_ALARM", exact.action)
        assertEquals("package:${context.packageName}", exact.dataString)
        assertNull(exact.extras)

        val battery = ReminderSettingsAndroidGateway.intentFor(
            context,
            ReminderSettingsIntents.batteryOptimization(),
        )
        assertEquals("android.settings.IGNORE_BATTERY_OPTIMIZATION_SETTINGS", battery.action)
        assertNull(battery.data)
        assertNull(battery.extras)
    }

    fun test02TestNotificationIdentityIsExplicitImmutableAndSingleton() {
        val context = instrumentation.targetContext
        val scheduler = ReminderTestNotificationScheduler(context)

        val intent = scheduler.intentForTestNotification()
        assertEquals(ReminderTestNotificationIdentity.action, intent.action)
        assertEquals(ReminderTestNotificationIdentity.dataUri, intent.dataString)
        assertEquals(
            ComponentName(context, ReminderTestNotificationReceiver::class.java),
            intent.component,
        )
        assertNull(intent.extras)

        val first = scheduler.pendingIntent(PendingIntent.FLAG_UPDATE_CURRENT)
        val second = scheduler.pendingIntent(PendingIntent.FLAG_UPDATE_CURRENT)
        assertEquals(first, second)
        assertNotNull(scheduler.pendingIntent(PendingIntent.FLAG_NO_CREATE))
        scheduler.cancel()
        assertNull(scheduler.pendingIntent(PendingIntent.FLAG_NO_CREATE))
    }

    fun test03ReceiverRejectsUntrustedIntentAndPublishesOnlyClosedTestNotification() {
        val context = instrumentation.targetContext
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.cancel(
            ReminderTestNotificationIdentity.notificationTag,
            ReminderTestNotificationIdentity.notificationId,
        )
        ReminderNotificationChannels(context).ensureCreated()
        val receiver = ReminderTestNotificationReceiver()

        receiver.onReceive(context, Intent(ReminderTestNotificationIdentity.action))
        assertFalse(activeTestNotification(manager))

        receiver.onReceive(
            context,
            ReminderTestNotificationScheduler(context).intentForTestNotification().apply {
                putExtra(Intent.EXTRA_ALARM_COUNT, 1)
            },
        )
        val deadline = SystemClock.elapsedRealtime() + 2_000L
        while (!activeTestNotification(manager) && SystemClock.elapsedRealtime() < deadline) {
            Thread.sleep(20L)
        }
        assertTrue(activeTestNotification(manager))
        val active = manager.activeNotifications.single {
            it.tag == ReminderTestNotificationIdentity.notificationTag &&
                it.id == ReminderTestNotificationIdentity.notificationId
        }
        assertEquals(Notification.CATEGORY_REMINDER, active.notification.category)
        assertEquals("测试提醒", active.notification.extras.getString(Notification.EXTRA_TITLE))
        assertEquals("提醒功能工作正常", active.notification.extras.getString(Notification.EXTRA_TEXT))
        manager.cancel(
            ReminderTestNotificationIdentity.notificationTag,
            ReminderTestNotificationIdentity.notificationId,
        )
    }

    fun test04RealTenSecondAlarmPublishesOneNotificationWithoutDatabaseInput() {
        val context = instrumentation.targetContext
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.cancel(
            ReminderTestNotificationIdentity.notificationTag,
            ReminderTestNotificationIdentity.notificationId,
        )
        ReminderNotificationChannels(context).ensureCreated()
        val scheduler = ReminderTestNotificationScheduler(context)
        val databaseArtifacts = databaseArtifacts(context)
        val databaseBefore = databaseArtifacts.associateWith { file ->
            if (file.exists()) file.readBytes() else null
        }
        val before = SystemClock.elapsedRealtime()

        assertEquals(ReminderTestNotificationScheduleCode.SCHEDULED, scheduler.schedule())
        assertEquals(ReminderTestNotificationScheduleCode.SCHEDULED, scheduler.schedule())
        assertTrue(scheduler.lastScheduledElapsedRealtime >= before + 9_000L)
        assertTrue(scheduler.lastScheduledElapsedRealtime <= before + 11_000L)

        val deadline = SystemClock.elapsedRealtime() + 15_000L
        while (!activeTestNotification(manager) && SystemClock.elapsedRealtime() < deadline) {
            Thread.sleep(100L)
        }
        assertTrue(activeTestNotification(manager))
        assertNull(scheduler.pendingIntent(PendingIntent.FLAG_NO_CREATE))
        val matches = manager.activeNotifications.count {
            it.tag == ReminderTestNotificationIdentity.notificationTag &&
                it.id == ReminderTestNotificationIdentity.notificationId
        }
        assertEquals(1, matches)
        databaseBefore.forEach { (file, bytes) ->
            if (bytes == null) {
                assertFalse("test reminder created ${file.name}", file.exists())
            } else {
                assertTrue(
                    "test reminder changed ${file.name}",
                    bytes.contentEquals(file.readBytes()),
                )
            }
        }
        manager.cancel(
            ReminderTestNotificationIdentity.notificationTag,
            ReminderTestNotificationIdentity.notificationId,
        )
        scheduler.cancel()
    }

    fun test05ManifestKeepsTestReceiverPrivate() {
        val context = instrumentation.targetContext
        val info = context.packageManager.getReceiverInfoCompat(
            ComponentName(context, ReminderTestNotificationReceiver::class.java),
        )
        assertFalse(info.exported)
    }

    fun test06ResolvedPermissionRequestCompletesExactlyOnce() {
        val context = instrumentation.targetContext
        val plugin = DailygramReminderPlugin()
        val recordingResult = RecordingResult()
        val method = DailygramReminderPlugin::class.java.getDeclaredMethod(
            "requestNotificationPermission",
            android.content.Context::class.java,
            MethodChannel.Result::class.java,
        ).apply { isAccessible = true }

        method.invoke(plugin, context, recordingResult)

        assertEquals(1, recordingResult.successCount)
        assertEquals(0, recordingResult.errorCount)
    }

    fun test07TestNotificationPendingIntentCanOnlyBeDeliveredOnce() {
        val context = instrumentation.targetContext
        val scheduler = ReminderTestNotificationScheduler(context)
        val manager = context.getSystemService(NotificationManager::class.java)
        val delivery = requireNotNull(
            scheduler.pendingIntent(PendingIntent.FLAG_UPDATE_CURRENT),
        )

        delivery.send()
        instrumentation.waitForIdleSync()

        try {
            delivery.send()
            fail("test notification PendingIntent must be one-shot")
        } catch (_: PendingIntent.CanceledException) {
            // The single system identity arbitrates Alarm and in-process delivery.
        } finally {
            scheduler.cancel()
            manager.cancel(
                ReminderTestNotificationIdentity.notificationTag,
                ReminderTestNotificationIdentity.notificationId,
            )
        }
    }

    fun test08ActivityAwareRegistersAndRemovesPermissionLifecycleListeners() {
        val plugin = DailygramReminderPlugin()
        val binding = RecordingActivityBinding()

        plugin.onAttachedToActivity(binding)

        assertSame(plugin, binding.permissionListener)
        assertSame(plugin, binding.newIntentListener)
        assertSame(plugin, binding.saveStateListener)

        plugin.onDetachedFromActivityForConfigChanges()

        assertNull(binding.permissionListener)
        assertNull(binding.newIntentListener)
        assertNull(binding.saveStateListener)
    }

    private fun activeTestNotification(manager: NotificationManager): Boolean =
        manager.activeNotifications.any {
            it.tag == ReminderTestNotificationIdentity.notificationTag &&
                it.id == ReminderTestNotificationIdentity.notificationId
        }

    private fun databaseArtifacts(context: android.content.Context) =
        DatabaseContract.databaseFile(context).let { database ->
            listOf(
                database,
                java.io.File("${database.path}-wal"),
                java.io.File("${database.path}-shm"),
                java.io.File("${database.path}-journal"),
            )
        }

    private class RecordingResult : MethodChannel.Result {
        var successCount = 0
        var errorCount = 0

        override fun success(result: Any?) {
            successCount += 1
        }

        override fun error(
            errorCode: String,
            errorMessage: String?,
            errorDetails: Any?,
        ) {
            errorCount += 1
        }

        override fun notImplemented() = Unit
    }

    private class RecordingActivityBinding : ActivityPluginBinding {
        private val testActivity = Activity()
        private val testLifecycle = Any()
        var permissionListener: PluginRegistry.RequestPermissionsResultListener? = null
        var newIntentListener: PluginRegistry.NewIntentListener? = null
        var saveStateListener: ActivityPluginBinding.OnSaveInstanceStateListener? = null

        override fun getActivity(): Activity = testActivity

        override fun getLifecycle(): Any = testLifecycle

        override fun addRequestPermissionsResultListener(
            listener: PluginRegistry.RequestPermissionsResultListener,
        ) {
            permissionListener = listener
        }

        override fun removeRequestPermissionsResultListener(
            listener: PluginRegistry.RequestPermissionsResultListener,
        ) {
            if (permissionListener === listener) permissionListener = null
        }

        override fun addOnNewIntentListener(
            listener: PluginRegistry.NewIntentListener,
        ) {
            newIntentListener = listener
        }

        override fun removeOnNewIntentListener(
            listener: PluginRegistry.NewIntentListener,
        ) {
            if (newIntentListener === listener) newIntentListener = null
        }

        override fun addOnSaveStateListener(
            listener: ActivityPluginBinding.OnSaveInstanceStateListener,
        ) {
            saveStateListener = listener
        }

        override fun removeOnSaveStateListener(
            listener: ActivityPluginBinding.OnSaveInstanceStateListener,
        ) {
            if (saveStateListener === listener) saveStateListener = null
        }

        override fun addActivityResultListener(
            listener: PluginRegistry.ActivityResultListener,
        ) = Unit

        override fun removeActivityResultListener(
            listener: PluginRegistry.ActivityResultListener,
        ) = Unit

        override fun addOnUserLeaveHintListener(
            listener: PluginRegistry.UserLeaveHintListener,
        ) = Unit

        override fun removeOnUserLeaveHintListener(
            listener: PluginRegistry.UserLeaveHintListener,
        ) = Unit

        override fun addOnWindowFocusChangedListener(
            listener: PluginRegistry.WindowFocusChangedListener,
        ) = Unit

        override fun removeOnWindowFocusChangedListener(
            listener: PluginRegistry.WindowFocusChangedListener,
        ) = Unit
    }
}
