package com.dailygram.reminder.receiver

import android.app.Notification
import android.app.NotificationManager
import android.Manifest
import android.content.ContentValues
import android.content.pm.PackageManager
import android.database.SQLException
import com.dailygram.reminder.storage.DailygramSqliteDatabase as SQLiteDatabase
import android.test.InstrumentationTestCase
import android.os.Build
import com.dailygram.reminder.notification.ReminderNotificationFactory
import com.dailygram.reminder.notification.ReminderNotificationChannels
import com.dailygram.reminder.scheduler.AlarmIdentity
import com.dailygram.reminder.scheduler.AlarmScheduleMode
import com.dailygram.reminder.scheduler.AndroidAlarmGateway
import com.dailygram.reminder.scheduler.ReminderCapabilities
import com.dailygram.reminder.scheduler.ReminderScheduleRequest
import com.dailygram.reminder.storage.DatabaseContract
import com.dailygram.reminder.storage.ReminderDatabaseGateway
import com.dailygram.reminder.storage.ReminderProjection
import com.dailygram.reminder.storage.DatabaseLockService
import com.dailygram.reminder.getReceiverInfoCompat
import java.io.File
import java.time.LocalDate
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

@Suppress("DEPRECATION")
class ReminderAlarmReceiverTest : InstrumentationTestCase() {
    private val targetContext get() = instrumentation.targetContext
    private val databaseFile get() = DatabaseContract.databaseFile(targetContext)
    private val delivered = mutableListOf<ReminderProjection>()
    private var notificationPermissionAtSetUp = false

    override fun setUp() {
        super.setUp()
        notificationPermissionAtSetUp = notificationPermissionGranted()
        cleanFixedTestArtifacts()
        deleteDatabaseAndSidecars()
        installFixture()
        delivered.clear()
    }

    override fun tearDown() {
        try {
            cleanFixedTestArtifacts()
            deleteDatabaseAndSidecars()
            assertEquals(notificationPermissionAtSetUp, notificationPermissionGranted())
        } finally {
            super.tearDown()
        }
    }

    fun test01ManifestReceiverIsPrivateAndNotificationUsesClosedSnapshot() {
        val receiverInfo = targetContext.packageManager.getReceiverInfoCompat(
            android.content.ComponentName(targetContext, ReminderAlarmReceiver::class.java),
        )
        assertFalse(receiverInfo.exported)
        insertProjection(id = "named", habitName = "喝水")
        insertProjection(id = "private", ownerId = "secret-habit", habitName = null)
        insertProjection(id = "follow-up", kind = "follow_up", sequence = 1)
        val gateway = ReminderDatabaseGateway(targetContext)
        val named = gateway.readDue(NOW).single { it.id == "named" }
        val private = gateway.readDue(NOW).single { it.id == "private" }
        val followUp = gateway.readDue(NOW).single { it.id == "follow-up" }
        val factory = ReminderNotificationFactory(targetContext)

        val namedNotification = factory.create(named)
        val privateNotification = factory.create(private)
        val followUpNotification = factory.create(followUp)

        assertEquals("喝水", namedNotification.extras.getString(Notification.EXTRA_TITLE))
        assertEquals("该打卡了", namedNotification.extras.getString(Notification.EXTRA_TEXT))
        assertEquals("习惯提醒", privateNotification.extras.getString(Notification.EXTRA_TITLE))
        assertEquals("该打卡了", privateNotification.extras.getString(Notification.EXTRA_TEXT))
        assertEquals(
            "还没有完成，记得打卡",
            followUpNotification.extras.getString(Notification.EXTRA_TEXT),
        )
        assertFalse(privateNotification.extras.toString().contains("secret-habit"))
        assertEquals(Notification.CATEGORY_REMINDER, privateNotification.category)
        assertTrue(privateNotification.flags and Notification.FLAG_AUTO_CANCEL != 0)
        if (targetContext.applicationInfo.icon == 0) {
            assertNull(privateNotification.smallIcon)
        } else {
            assertEquals(targetContext.applicationInfo.icon, privateNotification.smallIcon.resId)
        }
        val contentIntentSource = factory.intentFor(private)
        assertEquals("${targetContext.packageName}.MainActivity", contentIntentSource.component?.className)
        assertEquals(
            setOf("ownerType", "ownerId", "payloadVersion", "stableId", "revision"),
            contentIntentSource.extras?.keySet(),
        )
        assertEquals("habit", contentIntentSource.getStringExtra("ownerType"))
        assertEquals("secret-habit", contentIntentSource.getStringExtra("ownerId"))
        assertEquals("private", contentIntentSource.getStringExtra("stableId"))
        assertEquals(1, contentIntentSource.getIntExtra("payloadVersion", -1))
        assertEquals(1L, contentIntentSource.getLongExtra("revision", -1))
        assertFalse(contentIntentSource.hasExtra("route"))
        val contentIntent = factory.contentIntentFor(private)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            assertTrue(contentIntent.isImmutable)
        }
    }

    fun test02ValidSingleDeliveryFiresExactlyOnce() {
        insertProjection(id = "single")

        assertEquals(ReceiverProcessingCode.DELIVERED, process(intent("single")))
        assertEquals(listOf("single"), delivered.map { it.id })
        assertEquals("fired", value("single", "status"))
        assertEquals(ReceiverProcessingCode.NO_OP, process(intent("single")))
        assertEquals(1, delivered.size)
    }

    fun test03OldRevisionCancelPendingAndMissingAreNoOps() {
        insertProjection(id = "revision", revision = 2)
        insertProjection(id = "cancel", status = "cancel_pending")

        assertEquals(ReceiverProcessingCode.NO_OP, process(intent("revision", revision = 1)))
        assertEquals(ReceiverProcessingCode.NO_OP, process(intent("cancel")))
        assertEquals(ReceiverProcessingCode.NO_OP, process(intent("missing")))
        assertTrue(delivered.isEmpty())
        assertEquals("scheduled", value("revision", "status"))
        assertEquals("cancel_pending", value("cancel", "status"))
    }

    fun test04PermissionAndAppBlockingUseExistingSingleSuppression() {
        insertProjection(id = "permission")
        insertProjection(id = "app")

        assertEquals(
            ReceiverProcessingCode.BLOCKED,
            process(intent("permission"), capabilities = capabilities(permission = false)),
        )
        assertEquals(
            ReceiverProcessingCode.BLOCKED,
            process(intent("app"), capabilities = capabilities(app = false)),
        )
        assertEquals("permission_blocked", value("permission", "terminal_reason"))
        assertEquals("permission_blocked", value("app", "terminal_reason"))
        assertTrue(delivered.isEmpty())
    }

    fun test05ChannelBlockingSuppressesOnlyTrigger() {
        insertProjection(id = "channel")
        insertProjection(id = "same-group", ownerId = "habit-channel")

        assertEquals(
            ReceiverProcessingCode.BLOCKED,
            process(intent("channel"), capabilities = capabilities(channel = false)),
        )
        assertEquals("channel_blocked", value("channel", "terminal_reason"))
        assertEquals("scheduled", value("same-group", "status"))
        assertTrue(delivered.isEmpty())
    }

    fun test06BlockedDeliveryRequiresExactDueTriggerSnapshotAndAppliedCas() {
        insertProjection(id = "blocked-valid")
        assertEquals(
            ReceiverProcessingCode.BLOCKED,
            process(intent("blocked-valid"), capabilities = capabilities(permission = false)),
        )
        assertEquals(
            ReceiverProcessingCode.NO_OP,
            process(intent("blocked-valid"), capabilities = capabilities(permission = false)),
        )

        insertProjection(id = "blocked-future", fireAtUtc = NOW + 10_000)
        insertProjection(id = "blocked-payload")
        insertProjection(id = "blocked-fire")
        insertProjection(id = "blocked-expires")
        insertProjection(id = "blocked-revision", revision = 2)
        insertProjection(id = "blocked-not-applied")
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READWRITE).use {
            it.execSQL(
                "CREATE TRIGGER ignore_blocked_write BEFORE UPDATE ON scheduled_notifications " +
                    "WHEN OLD.id = 'blocked-not-applied' BEGIN SELECT RAISE(IGNORE); END",
            )
        }
        val mismatchedPayload = payload(
            id = "blocked-payload",
            ownerId = "habit-blocked-payload",
            revision = 1,
            businessDate = "2035-08-05",
            kind = "primary",
            habitName = "Different snapshot",
        )
        val blockedCases = linkedMapOf(
            "blocked-future" to intent("blocked-future", fireAtUtc = NOW + 10_000),
            "blocked-payload" to intent(
                "blocked-payload",
                payloadJsonOverride = mismatchedPayload,
            ),
            "blocked-fire" to intent("blocked-fire", fireAtUtc = NOW - 2),
            "blocked-expires" to intent("blocked-expires", expiresAtUtc = NOW + 30_000),
            "blocked-revision" to intent("blocked-revision", revision = 1),
            "blocked-not-applied" to intent("blocked-not-applied"),
        )
        blockedCases.forEach { (id, blockedIntent) ->
            assertEquals(
                "$id must remain a no-op",
                ReceiverProcessingCode.NO_OP,
                process(blockedIntent, capabilities = capabilities(permission = false)),
            )
            assertEquals("$id must stay scheduled", "scheduled", value(id, "status"))
        }
        assertTrue(delivered.isEmpty())
    }

    fun test07InvalidIntentAndInvalidCandidatePayloadFailBeforeTerminalWrites() {
        insertProjection(id = "trigger")
        val invalidIntent = intent("trigger").apply { action = "arbitrary" }
        assertEquals(ReceiverProcessingCode.INVALID_INTENT, process(invalidIntent))
        assertEquals("scheduled", value("trigger", "status"))

        insertProjection(id = "bad", ownerId = "habit-trigger", payloadOverride = "{}")
        assertEquals(ReceiverProcessingCode.CONTRACT_FAILED, process(intent("trigger")))
        assertEquals("scheduled", value("trigger", "status"))
        assertEquals("scheduled", value("bad", "status"))
        assertTrue(delivered.isEmpty())
    }

    fun test08ExpiresAtNowIsStaleAndNeverDisplayed() {
        insertProjection(id = "expired", expiresAtUtc = NOW)

        assertEquals(ReceiverProcessingCode.NO_OP, process(intent("expired", expiresAtUtc = NOW)))
        assertEquals("suppressed", value("expired", "status"))
        assertEquals("stale", value("expired", "terminal_reason"))
        assertTrue(delivered.isEmpty())
    }

    fun test09SameHabitBusinessDayMergesByNewestThenStableIdAscending() {
        insertProjection(id = "later-b", fireAtUtc = NOW - 1)
        insertProjection(id = "later-a", ownerId = "habit-later-b", fireAtUtc = NOW - 1)
        insertProjection(id = "early", ownerId = "habit-later-b", fireAtUtc = NOW - 2)

        assertEquals(
            ReceiverProcessingCode.DELIVERED,
            process(
                intent(
                    "early",
                    ownerId = "habit-later-b",
                    fireAtUtc = NOW - 2,
                ),
            ),
        )
        assertEquals(listOf("later-a"), delivered.map { it.id })
        assertEquals("fired", value("later-a", "status"))
        assertEquals("superseded", value("later-b", "terminal_reason"))
        assertEquals("superseded", value("early", "terminal_reason"))
    }

    fun test10DifferentOwnerAndBusinessDateRemainIndependent() {
        insertProjection(id = "anchor")
        insertProjection(id = "other-owner", ownerId = "other")
        insertProjection(id = "other-date", businessDate = "2035-08-06")

        assertEquals(ReceiverProcessingCode.DELIVERED, process(intent("anchor")))
        assertEquals("fired", value("anchor", "status"))
        assertEquals("scheduled", value("other-owner", "status"))
        assertEquals("scheduled", value("other-date", "status"))

        assertEquals(
            ReceiverProcessingCode.DELIVERED,
            process(intent("other-owner", ownerId = "other")),
        )
        assertEquals(
            ReceiverProcessingCode.DELIVERED,
            process(intent("other-date", businessDate = "2035-08-06")),
        )
        assertEquals(listOf("anchor", "other-owner", "other-date"), delivered.map { it.id })
    }

    fun test11NotificationManagerFailureDoesNotRollbackFiredClaim() {
        insertProjection(id = "notify-fails")

        val result = ReminderAlarmReceiver.process(
            context = targetContext,
            intent = intent("notify-fails"),
            nowUtc = NOW,
            capabilitySource = { capabilities() },
            gateway = ReminderDatabaseGateway(targetContext),
            notificationPublisher = { throw IllegalStateException("closed test failure") },
        )

        assertEquals(ReceiverProcessingCode.NOTIFICATION_FAILED, result)
        assertEquals("fired", value("notify-fails", "status"))
    }

    fun test12DatabaseBusyFailsClosedWithoutDisplay() {
        insertProjection(id = "busy")
        ReminderDatabaseGateway(targetContext).verifyReady()
        val marker = File(targetContext.filesDir, "database-lock-ready")
        marker.delete()
        targetContext.startService(
            android.content.Intent(targetContext, DatabaseLockService::class.java)
                .setAction(DatabaseLockService.ACTION_ACQUIRE),
        )
        awaitMarker(marker, expectedExists = true)
        try {
            assertEquals(ReceiverProcessingCode.DATABASE_FAILED, process(intent("busy")))
        } finally {
            targetContext.startService(
                android.content.Intent(targetContext, DatabaseLockService::class.java)
                    .setAction(DatabaseLockService.ACTION_RELEASE),
            )
            awaitMarker(marker, expectedExists = false)
        }
        assertEquals("scheduled", value("busy", "status"))
        assertTrue(delivered.isEmpty())
    }

    fun test13AnyMissingTerminalWriteRollsBackTheWholeClaim() {
        insertProjection(id = "selected", fireAtUtc = NOW - 1)
        insertProjection(id = "suppressed", ownerId = "habit-selected", fireAtUtc = NOW - 2)
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READWRITE).use {
            it.execSQL(
                "CREATE TRIGGER ignore_receiver_write BEFORE UPDATE ON scheduled_notifications " +
                    "WHEN OLD.id = 'suppressed' BEGIN SELECT RAISE(IGNORE); END",
            )
        }

        assertEquals(
            ReceiverProcessingCode.DATABASE_FAILED,
            process(
                intent(
                    id = "suppressed",
                    ownerId = "habit-selected",
                    fireAtUtc = NOW - 2,
                ),
            ),
        )
        assertEquals("scheduled", value("selected", "status"))
        assertEquals("scheduled", value("suppressed", "status"))
        assertTrue(delivered.isEmpty())
    }

    fun test14ContentPendingIntentsKeepCollidingHashesIsolated() {
        insertProjection(id = "dg1|Aa", revision = 7, ownerId = "habit-a")
        insertProjection(id = "dg1|BB", revision = 7, ownerId = "habit-b")
        val projections = ReminderDatabaseGateway(targetContext).readDue(NOW).associateBy { it.id }
        val firstProjection = checkNotNull(projections["dg1|Aa"])
        val secondProjection = checkNotNull(projections["dg1|BB"])
        assertEquals(firstProjection.id.hashCode(), secondProjection.id.hashCode())
        val factory = ReminderNotificationFactory(targetContext)

        val firstSource = factory.intentFor(firstProjection)
        val secondSource = factory.intentFor(secondProjection)
        val first = factory.contentIntentFor(firstProjection)
        val second = factory.contentIntentFor(secondProjection)

        try {
            assertFalse(first == second)
            assertEquals("dailygram", firstSource.data?.scheme)
            assertEquals("reminder-open", firstSource.data?.authority)
            assertEquals(listOf("dg1|Aa", "7"), firstSource.data?.pathSegments)
            assertEquals("/dg1%7CAa/7", firstSource.data?.encodedPath)
            assertEquals(listOf("dg1|BB", "7"), secondSource.data?.pathSegments)
            assertEquals("/dg1%7CBB/7", secondSource.data?.encodedPath)
            assertEquals("dg1|Aa", firstSource.getStringExtra("stableId"))
            assertEquals("habit", firstSource.getStringExtra("ownerType"))
            assertEquals("habit-a", firstSource.getStringExtra("ownerId"))
            assertEquals(7L, firstSource.getLongExtra("revision", -1))
            assertEquals("dg1|BB", secondSource.getStringExtra("stableId"))
            assertEquals("habit", secondSource.getStringExtra("ownerType"))
            assertEquals("habit-b", secondSource.getStringExtra("ownerId"))
            assertEquals(7L, secondSource.getLongExtra("revision", -1))
        } finally {
            first.cancel()
            second.cancel()
        }
    }

    fun test15BusyWorkersImmediatelyRetryInsteadOfHoldingAcceptedPendingResult() {
        val nowUtc = System.currentTimeMillis()
        val id = "burst-overflow"
        val identity = AlarmIdentity(id, 1)
        val alarmGateway = AndroidAlarmGateway(targetContext)
        val notificationManager = targetContext.getSystemService(NotificationManager::class.java)
        val blocker = CountDownLatch(1)
        val workersStarted = CountDownLatch(2)
        try {
            assertNotificationPermissionProvisionedByRunner()
            ReminderNotificationChannels(targetContext).ensureCreated()
            insertProjection(
                id = id,
                fireAtUtc = nowUtc - 1_000,
                expiresAtUtc = nowUtc + 60_000,
            )
            repeat(2) {
                ReminderAlarmReceiver.executor.execute {
                    workersStarted.countDown()
                    blocker.await(30, TimeUnit.SECONDS)
                }
            }
            assertTrue("receiver workers did not start", workersStarted.await(5, TimeUnit.SECONDS))
            targetContext.sendBroadcast(
                intent(
                    id = id,
                    fireAtUtc = nowUtc - 1_000,
                    expiresAtUtc = nowUtc + 60_000,
                ).addFlags(android.content.Intent.FLAG_RECEIVER_FOREGROUND),
            )
            awaitCondition("busy receiver workers did not reschedule immediately", attempts = 50) {
                alarmGateway.exists(AlarmIdentity(id, 1))
            }
            assertTrue(
                "receiver must not retain an accepted delivery queue",
                ReminderAlarmReceiver.executor.queue.isEmpty(),
            )
            blocker.countDown()
            awaitCondition("receiver executor did not release every worker") {
                ReminderAlarmReceiver.executor.activeCount == 0 &&
                    ReminderAlarmReceiver.executor.queue.isEmpty()
            }
            awaitCondition("rescheduled overflow delivery did not converge") {
                value(id, "status") == "fired"
            }
        } finally {
            blocker.countDown()
            alarmGateway.cancel(identity)
            notificationManager.cancel(id, 0)
            notificationManager.deleteNotificationChannel(ReminderNotificationChannels.CHANNEL_ID)
            awaitCondition("receiver executor leaked a worker during cleanup") {
                ReminderAlarmReceiver.executor.activeCount == 0 &&
                    ReminderAlarmReceiver.executor.queue.isEmpty()
            }
            alarmGateway.cancel(identity)
            assertFalse(alarmGateway.exists(identity))
            awaitCondition("receiver cleanup left an active notification") {
                notificationManager.activeNotifications.none { it.tag == id }
            }
            assertNull(
                notificationManager.getNotificationChannel(
                    ReminderNotificationChannels.CHANNEL_ID,
                ),
            )
        }
    }

    fun test16RealAlarmManagerReachesManifestReceiverDatabaseAndActiveNotification() {
        assertNotificationPermissionProvisionedByRunner()
        val notificationManager = targetContext.getSystemService(NotificationManager::class.java)
        ReminderNotificationChannels(targetContext).ensureCreated()
        val nowUtc = System.currentTimeMillis()
        val fireAtUtc = nowUtc + 2_000
        val expiresAtUtc = nowUtc + 60_000
        val id = "real-alarm-chain"
        val ownerId = "habit-real-alarm-chain"
        insertProjection(
            id = id,
            ownerId = ownerId,
            habitName = "真实闹钟",
            fireAtUtc = fireAtUtc,
            expiresAtUtc = expiresAtUtc,
        )
        val request = ReminderScheduleRequest(
            id = id,
            revision = 1,
            fireAtUtcMillis = fireAtUtc,
            expiresAtUtcMillis = expiresAtUtc,
            payloadVersion = 1,
            payloadJson = payload(
                id,
                ownerId,
                1,
                "2035-08-05",
                "primary",
                "真实闹钟",
            ),
            preferredMode = AlarmScheduleMode.ORDINARY,
        )
        val identity = AlarmIdentity(id, 1)
        val alarmGateway = AndroidAlarmGateway(targetContext)
        try {
            alarmGateway.scheduleOrdinary(identity, request)
            awaitCondition("real AlarmManager delivery did not fire the database row") {
                valueWhenUnlocked(id, "status") == "fired"
            }
            awaitCondition("real AlarmManager delivery did not publish a notification") {
                notificationManager.activeNotifications.any { it.tag == id }
            }
            val active = notificationManager.activeNotifications.single { it.tag == id }
            assertEquals(Notification.CATEGORY_REMINDER, active.notification.category)
            assertEquals(
                "真实闹钟",
                active.notification.extras.getString(Notification.EXTRA_TITLE),
            )
            assertEquals(
                "该打卡了",
                active.notification.extras.getString(Notification.EXTRA_TEXT),
            )
            assertNotNull(active.notification.contentIntent)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                assertTrue(active.notification.contentIntent.isImmutable)
            }
            assertTrue(active.notification.contentIntent.isActivity)
        } finally {
            alarmGateway.cancel(identity)
            notificationManager.cancel(id, 0)
            notificationManager.deleteNotificationChannel(ReminderNotificationChannels.CHANNEL_ID)
            assertFalse(alarmGateway.exists(identity))
            awaitCondition("real AlarmManager notification cleanup did not settle") {
                notificationManager.activeNotifications.none { it.tag == id }
            }
            assertNull(
                notificationManager.getNotificationChannel(
                    ReminderNotificationChannels.CHANNEL_ID,
                ),
            )
        }
    }

    fun test17FixedArtifactCleanupRemovesAlarmsChannelAndActiveNotifications() {
        val notificationManager = targetContext.getSystemService(NotificationManager::class.java)
        val alarmGateway = AndroidAlarmGateway(targetContext)
        try {
            assertNotificationPermissionProvisionedByRunner()
            ReminderNotificationChannels(targetContext).ensureCreated()
            insertProjection(id = "setup-isolation-notification")
            ReminderNotificationFactory(targetContext).show(
                ReminderDatabaseGateway(targetContext).readDue(NOW)
                    .single { it.id == "setup-isolation-notification" },
            )
            fixedTestAlarmIdentities.forEach(::scheduleFutureTestAlarm)
            assertTrue(fixedTestAlarmIdentities.all(alarmGateway::exists))
            assertNotNull(
                notificationManager.getNotificationChannel(
                    ReminderNotificationChannels.CHANNEL_ID,
                ),
            )
            awaitCondition("fixture notification was not published") {
                notificationManager.activeNotifications.isNotEmpty()
            }

            cleanFixedTestArtifacts()

            assertTrue(fixedTestAlarmIdentities.none(alarmGateway::exists))
            assertNull(
                notificationManager.getNotificationChannel(
                    ReminderNotificationChannels.CHANNEL_ID,
                ),
            )
            awaitCondition("fixture notification cleanup did not settle") {
                notificationManager.activeNotifications.isEmpty()
            }
        } finally {
            fixedTestAlarmIdentities.forEach(alarmGateway::cancel)
            notificationManager.cancelAll()
            notificationManager.deleteNotificationChannel(ReminderNotificationChannels.CHANNEL_ID)
        }
    }

    fun test18AnniversaryV2UsesSnapshotContentAndClosedLaunchIdentity() {
        val occurrenceDate = LocalDate.now().plusDays(3).toString()
        insertAnniversaryProjection(
            id = "anniversary-notification",
            ownerId = "anniversary-1",
            name = "结婚纪念日",
            occurrenceDate = occurrenceDate,
        )

        assertEquals(
            ReceiverProcessingCode.DELIVERED,
            process(
                anniversaryIntent(
                    id = "anniversary-notification",
                    ownerId = "anniversary-1",
                    name = "结婚纪念日",
                    occurrenceDate = occurrenceDate,
                ),
            ),
        )
        val projection = delivered.single()
        val notification = ReminderNotificationFactory(targetContext).create(projection)
        val launchIntent = ReminderNotificationFactory(targetContext).intentFor(projection)

        assertEquals("fired", value("anniversary-notification", "status"))
        assertEquals("结婚纪念日", notification.extras.getString(Notification.EXTRA_TITLE))
        assertEquals("还有 3 天", notification.extras.getString(Notification.EXTRA_TEXT))
        assertEquals(
            setOf("ownerType", "ownerId", "payloadVersion", "stableId", "revision"),
            launchIntent.extras?.keySet(),
        )
        assertEquals("anniversary", launchIntent.getStringExtra("ownerType"))
        assertEquals("anniversary-1", launchIntent.getStringExtra("ownerId"))
        assertEquals(2, launchIntent.getIntExtra("payloadVersion", -1))
        assertFalse(launchIntent.hasExtra("route"))
    }

    private fun process(
        intent: android.content.Intent,
        capabilities: ReminderCapabilities = capabilities(),
    ): ReceiverProcessingCode = ReminderAlarmReceiver.process(
        context = targetContext,
        intent = intent,
        nowUtc = NOW,
        capabilitySource = { capabilities },
        gateway = ReminderDatabaseGateway(targetContext),
        notificationPublisher = { delivered += it },
    )

    private fun capabilities(
        permission: Boolean = true,
        app: Boolean = true,
        channel: Boolean = true,
    ) = ReminderCapabilities(
        runtimePermissionGranted = permission,
        appNotificationsEnabled = app,
        channelEnabled = channel,
        exactSchedulingAvailable = true,
    )

    private fun intent(
        id: String,
        revision: Long = 1,
        ownerId: String = "habit-$id",
        businessDate: String = "2035-08-05",
        fireAtUtc: Long = NOW - 1,
        expiresAtUtc: Long = NOW + 60_000,
        payloadJsonOverride: String? = null,
    ): android.content.Intent {
        val payload = payloadJsonOverride
            ?: payload(id, ownerId, revision, businessDate, "primary", "Exercise")
        val request = ReminderScheduleRequest(
            id = id,
            revision = revision,
            fireAtUtcMillis = fireAtUtc,
            expiresAtUtcMillis = expiresAtUtc,
            payloadVersion = 1,
            payloadJson = payload,
            preferredMode = AlarmScheduleMode.ORDINARY,
        )
        return AndroidAlarmGateway(targetContext).intentFor(AlarmIdentity(id, revision), request)
    }

    private fun anniversaryIntent(
        id: String,
        ownerId: String,
        name: String,
        occurrenceDate: String,
        revision: Long = 1,
    ): android.content.Intent {
        val request = ReminderScheduleRequest(
            id = id,
            revision = revision,
            fireAtUtcMillis = NOW - 1,
            expiresAtUtcMillis = NOW + 60_000,
            payloadVersion = 2,
            payloadJson = anniversaryPayload(ownerId, name, occurrenceDate, revision),
            preferredMode = AlarmScheduleMode.ORDINARY,
        )
        return AndroidAlarmGateway(targetContext).intentFor(AlarmIdentity(id, revision), request)
    }

    private fun installFixture() {
        databaseFile.parentFile?.mkdirs()
        targetContext.assets.open("schema_v5.sqlite").use { input ->
            databaseFile.outputStream().use(input::copyTo)
        }
    }

    private fun awaitMarker(marker: File, expectedExists: Boolean) {
        repeat(80) {
            if (marker.exists() == expectedExists) return
            Thread.sleep(50)
        }
        fail("Database lock service did not reach expected state: $expectedExists")
    }

    private fun awaitCondition(
        message: String,
        attempts: Int = 600,
        condition: () -> Boolean,
    ) {
        repeat(attempts) {
            if (condition()) return
            Thread.sleep(100)
        }
        fail(message)
    }

    private fun assertNotificationPermissionProvisionedByRunner() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            assertFalse(PermissionIsolatingInstrumentationTestRunner.permissionMutationOptedIn)
            assertEquals(0, PermissionIsolatingInstrumentationTestRunner.permissionMutationCount)
            return
        }
        assertTrue(
            "notification permission tests require the emulator-only runner opt-in",
            PermissionIsolatingInstrumentationTestRunner.permissionMutationOptedIn,
        )
        assertTrue(notificationPermissionGranted())
    }

    private fun notificationPermissionGranted(): Boolean =
        targetContext.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED

    private fun scheduleFutureTestAlarm(identity: AlarmIdentity) {
        val nowUtc = System.currentTimeMillis()
        val request = ReminderScheduleRequest(
            id = identity.stableId,
            revision = identity.revision,
            fireAtUtcMillis = nowUtc + 60_000,
            expiresAtUtcMillis = nowUtc + 120_000,
            payloadVersion = 1,
            payloadJson = "{}",
            preferredMode = AlarmScheduleMode.ORDINARY,
        )
        AndroidAlarmGateway(targetContext).scheduleOrdinary(identity, request)
    }

    private fun cleanFixedTestArtifacts() {
        val alarmGateway = AndroidAlarmGateway(targetContext)
        fixedTestAlarmIdentities.forEach(alarmGateway::cancel)
        targetContext.getSystemService(NotificationManager::class.java).apply {
            cancelAll()
            deleteNotificationChannel(ReminderNotificationChannels.CHANNEL_ID)
        }
    }

    private fun shell(command: String) {
        instrumentation.uiAutomation.executeShellCommand(command).close()
    }

    private fun insertProjection(
        id: String,
        revision: Long = 1,
        ownerId: String = "habit-$id",
        businessDate: String = "2035-08-05",
        fireAtUtc: Long = NOW - 1,
        expiresAtUtc: Long = NOW + 60_000,
        status: String = "scheduled",
        habitName: String? = "Exercise",
        kind: String = "primary",
        sequence: Int = if (kind == "primary") 0 else 1,
        payloadOverride: String? = null,
    ) {
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { database ->
            val values = ContentValues().apply {
                put("id", id)
                put("owner_type", "habit")
                put("owner_id", ownerId)
                put("source_time_id", "time-$id")
                put("business_date", businessDate)
                put("fire_at_utc", fireAtUtc)
                put("expires_at_utc", expiresAtUtc)
                put("kind", kind)
                put("sequence", sequence)
                put("status", status)
                put("schedule_revision", revision)
                putNull("terminal_reason")
                if (status == "scheduled") put("scheduled_mode", "ordinary") else putNull("scheduled_mode")
                put("payload_version", 1)
                put(
                    "payload",
                    payloadOverride ?: payload(id, ownerId, revision, businessDate, kind, habitName),
                )
                put("updated_at_utc", fireAtUtc)
            }
            check(database.insertOrThrow("scheduled_notifications", null, values) != -1L)
        }
    }

    private fun insertAnniversaryProjection(
        id: String,
        ownerId: String,
        name: String,
        occurrenceDate: String,
        revision: Long = 1,
    ) {
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { database ->
            val values = ContentValues().apply {
                put("id", id)
                put("owner_type", "anniversary")
                put("owner_id", ownerId)
                putNull("source_time_id")
                put("business_date", occurrenceDate)
                put("fire_at_utc", NOW - 1)
                put("expires_at_utc", NOW + 60_000)
                put("kind", "anniversary")
                put("sequence", 0)
                put("status", "scheduled")
                put("schedule_revision", revision)
                putNull("terminal_reason")
                put("scheduled_mode", "ordinary")
                put("payload_version", 2)
                put("payload", anniversaryPayload(ownerId, name, occurrenceDate, revision))
                put("updated_at_utc", NOW - 1)
            }
            check(database.insertOrThrow("scheduled_notifications", null, values) != -1L)
        }
    }

    private fun payload(
        id: String,
        ownerId: String,
        revision: Long,
        businessDate: String,
        kind: String,
        habitName: String?,
    ): String {
        val name = habitName?.let { "\"$it\"" } ?: "null"
        return """{"id":"$id","habit_id":"$ownerId","habit_name":$name,"kind":"$kind","business_date":"$businessDate","payload_version":1,"schedule_revision":$revision}"""
    }

    private fun anniversaryPayload(
        ownerId: String,
        name: String,
        occurrenceDate: String,
        revision: Long,
    ): String =
        """{"ownerType":"anniversary","ownerId":"$ownerId","name":"$name","occurrenceDate":"$occurrenceDate","payloadVersion":2,"scheduleRevision":$revision}"""

    private fun value(id: String, column: String): String? =
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READONLY).use { database ->
            database.query(
                "scheduled_notifications",
                arrayOf(column),
                "id = ?",
                arrayOf(id),
                null,
                null,
                null,
            ).use { cursor ->
                check(cursor.moveToFirst())
                if (cursor.isNull(0)) null else cursor.getString(0)
            }
        }

    private fun valueWhenUnlocked(id: String, column: String): String? = try {
        value(id, column)
    } catch (error: SQLException) {
        val detail = error.message.orEmpty().lowercase()
        if ("database is locked" in detail || "database table is locked" in detail ||
            "sqlite_busy" in detail || "sqlite_locked" in detail
        ) {
            null
        } else {
            throw error
        }
    }

    private fun deleteDatabaseAndSidecars() {
        databaseFile.delete()
        listOf("-wal", "-shm", "-journal").forEach { File(databaseFile.path + it).delete() }
    }

    private companion object {
        const val NOW = 2070003600000L
        val fixedTestAlarmIdentities = listOf(
            AlarmIdentity("burst-overflow", 1),
            AlarmIdentity("real-alarm-chain", 1),
        )
    }
}
