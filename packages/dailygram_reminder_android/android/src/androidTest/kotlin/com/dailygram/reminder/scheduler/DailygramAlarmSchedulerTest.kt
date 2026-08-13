package com.dailygram.reminder.scheduler

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.pm.PackageManager
import android.os.Build
import android.os.SystemClock
import android.test.InstrumentationTestCase
import com.dailygram.reminder.notification.AndroidReminderCapabilitySource
import com.dailygram.reminder.notification.ReminderNotificationChannels
import com.dailygram.reminder.receiver.PermissionIsolatingInstrumentationTestRunner
import java.io.FileInputStream

class DailygramAlarmSchedulerTest : InstrumentationTestCase() {
    fun test01FixedChannelAndClosedManifestPermissions() {
        val context = instrumentation.targetContext
        val channels = ReminderNotificationChannels(context)
        channels.ensureCreated()

        val manager = context.getSystemService(NotificationManager::class.java)
        assertEquals("habit_reminders_v1", ReminderNotificationChannels.CHANNEL_ID)
        assertEquals(
            Notification.CATEGORY_REMINDER,
            ReminderNotificationChannels.NOTIFICATION_CATEGORY,
        )
        val channel = manager.getNotificationChannel(ReminderNotificationChannels.CHANNEL_ID)
        assertNotNull(channel)
        assertEquals(NotificationManager.IMPORTANCE_DEFAULT, channel.importance)
        assertEquals("Habit and anniversary reminders", channel.description)

        val info = context.packageManager.getPackageInfo(
            context.packageName,
            PackageManager.GET_PERMISSIONS,
        )
        val permissions = info.requestedPermissions?.toSet().orEmpty()
        assertTrue(permissions.contains("android.permission.POST_NOTIFICATIONS"))
        assertTrue(permissions.contains("android.permission.SCHEDULE_EXACT_ALARM"))
        assertFalse(permissions.contains("android.permission.INTERNET"))
        assertFalse(permissions.contains("android.permission.USE_EXACT_ALARM"))
    }

    fun test02ExistingChannelImportanceIsNeverRaised() {
        val context = instrumentation.targetContext
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.deleteNotificationChannel(ReminderNotificationChannels.CHANNEL_ID)
        manager.createNotificationChannel(
            NotificationChannel(
                ReminderNotificationChannels.CHANNEL_ID,
                "User controlled",
                NotificationManager.IMPORTANCE_LOW,
            ),
        )

        ReminderNotificationChannels(context).ensureCreated()

        val existing = manager.getNotificationChannel(ReminderNotificationChannels.CHANNEL_ID)
        assertEquals(NotificationManager.IMPORTANCE_LOW, existing.importance)
        manager.deleteNotificationChannel(ReminderNotificationChannels.CHANNEL_ID)
    }

    fun test03CapabilitySourceMatchesAllFourSystemFacts() {
        val context = instrumentation.targetContext
        val manager = context.getSystemService(NotificationManager::class.java)
        val alarmManager = context.getSystemService(AlarmManager::class.java)
        manager.deleteNotificationChannel(ReminderNotificationChannels.CHANNEL_ID)

        val capabilities = AndroidReminderCapabilitySource(context).read()

        assertEquals(
            Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
                context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED,
            capabilities.runtimePermissionGranted,
        )
        assertEquals(manager.areNotificationsEnabled(), capabilities.appNotificationsEnabled)
        assertEquals(
            manager.getNotificationChannel(ReminderNotificationChannels.CHANNEL_ID).importance !=
                NotificationManager.IMPORTANCE_NONE,
            capabilities.channelEnabled,
        )
        assertEquals(
            Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarmManager.canScheduleExactAlarms(),
            capabilities.exactSchedulingAvailable,
        )
    }

    fun test04PendingIntentFlagsAreImmutableAndOnlyUpdateOnCreate() {
        val createFlags = AndroidAlarmGateway.pendingIntentFlags(0)
        assertTrue(createFlags and PendingIntent.FLAG_IMMUTABLE != 0)
        assertTrue(createFlags and PendingIntent.FLAG_UPDATE_CURRENT != 0)
        val lookupFlags = AndroidAlarmGateway.pendingIntentFlags(PendingIntent.FLAG_NO_CREATE)
        assertTrue(lookupFlags and PendingIntent.FLAG_IMMUTABLE != 0)
        assertTrue(lookupFlags and PendingIntent.FLAG_NO_CREATE != 0)
        assertEquals(0, lookupFlags and PendingIntent.FLAG_UPDATE_CURRENT)
    }

    fun test05AlarmBoundFixtureRequiresExactOptInAndEmulatorIdentity() {
        assertFalse(
            AlarmBoundFixtureAuthorization.isAuthorized(
                optIn = null,
                fingerprint = "google/sdk_gphone64_arm64/emu64a:16/test-keys",
                hardware = "ranchu",
                product = "sdk_gphone64_arm64",
            ),
        )
        assertFalse(
            AlarmBoundFixtureAuthorization.isAuthorized(
                optIn = "true",
                fingerprint = "vendor/physical/product:16/release-keys",
                hardware = "tensor",
                product = "komodo",
            ),
        )
        assertTrue(
            AlarmBoundFixtureAuthorization.isAuthorized(
                optIn = "true",
                fingerprint = "google/sdk_gphone64_arm64/emu64a:16/test-keys",
                hardware = "ranchu",
                product = "sdk_gphone64_arm64",
            ),
        )
    }

    fun test06PendingIntentUsesExplicitStableIdentityAndCancelsIdempotently() {
        if (!AlarmBoundFixtureAuthorization.isAuthorized(
                optIn = PermissionIsolatingInstrumentationTestRunner.arguments.getString(
                    "dailygram_alarm_bound_1000",
                ),
                fingerprint = Build.FINGERPRINT,
                hardware = Build.HARDWARE,
                product = Build.PRODUCT,
            )
        ) return
        val context = instrumentation.targetContext
        val gateway = AndroidAlarmGateway(context)
        val identity = AlarmIdentity(
            stableId = "dg1|habit/a b|2026-08-09|primary|0",
            revision = 7L,
        )
        val request = ReminderScheduleRequest(
            id = identity.stableId,
            revision = identity.revision,
            fireAtUtcMillis = System.currentTimeMillis() + 3_600_000L,
            expiresAtUtcMillis = System.currentTimeMillis() + 3_660_000L,
            payloadVersion = 1,
            payloadJson = "{}",
            preferredMode = AlarmScheduleMode.ORDINARY,
        )

        val intent = gateway.intentFor(identity, request)
        assertEquals(identity.action, intent.action)
        assertEquals(identity.dataUri, intent.dataString)
        assertEquals(context.packageName, intent.component?.packageName)
        assertEquals(identity.receiverClassName, intent.component?.className)
        assertEquals(identity.stableId, intent.getStringExtra(AndroidAlarmGateway.EXTRA_ID))
        assertEquals(identity.revision, intent.getLongExtra(AndroidAlarmGateway.EXTRA_REVISION, -1L))

        try {
            repeat(1_000) { gateway.scheduleOrdinary(identity, request) }
            assertTrue(gateway.exists(identity))
            assertNotNull(gateway.pendingIntent(identity, PendingIntent.FLAG_NO_CREATE))
            val alarmDump = shell("dumpsys alarm")
            val alarmTag = "tag=*walarm*:${identity.action}"
            val matchingAlarmLines = alarmDump.lineSequence()
                .filter { it.trim() == alarmTag }
                .toList()
            println(
                "ALARM_BOUND iterations=1000 matching_lines=${matchingAlarmLines.size} " +
                    "identity=${identity.dataUri}",
            )
            matchingAlarmLines.forEach { println("ALARM_BOUND_DUMPSYS $it") }
            assertTrue(matchingAlarmLines.toString(), matchingAlarmLines.size in 1..4)
        } finally {
            gateway.cancel(identity)
        }
        assertNull(gateway.pendingIntent(identity, PendingIntent.FLAG_NO_CREATE))
        assertFalse(gateway.cancel(identity))
    }

    private fun shell(command: String): String =
        instrumentation.uiAutomation.executeShellCommand(command).use { descriptor ->
            FileInputStream(descriptor.fileDescriptor).bufferedReader().use { it.readText() }
        }
}

internal object AlarmBoundFixtureAuthorization {
    fun isAuthorized(
        optIn: String?,
        fingerprint: String,
        hardware: String,
        product: String,
    ): Boolean {
        if (optIn != "true") return false
        val normalizedFingerprint = fingerprint.lowercase()
        val normalizedHardware = hardware.lowercase()
        val normalizedProduct = product.lowercase()
        return normalizedHardware in setOf("goldfish", "ranchu", "cuttlefish") &&
            (normalizedProduct.startsWith("sdk_") ||
                normalizedProduct.contains("emulator") ||
                normalizedProduct.contains("generic")) &&
            (normalizedFingerprint.contains("sdk_gphone") ||
                normalizedFingerprint.contains("emulator") ||
                normalizedFingerprint.startsWith("generic"))
    }
}
