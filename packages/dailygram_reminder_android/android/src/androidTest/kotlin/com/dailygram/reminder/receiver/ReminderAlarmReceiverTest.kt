package com.dailygram.reminder.receiver

import android.app.Notification
import android.app.NotificationManager
import android.content.ContentValues
import android.content.pm.PackageManager
import android.database.sqlite.SQLiteDatabase
import android.test.InstrumentationTestCase
import com.dailygram.reminder.notification.ReminderNotificationFactory
import com.dailygram.reminder.scheduler.AlarmIdentity
import com.dailygram.reminder.scheduler.AlarmScheduleMode
import com.dailygram.reminder.scheduler.AndroidAlarmGateway
import com.dailygram.reminder.scheduler.ReminderCapabilities
import com.dailygram.reminder.scheduler.ReminderScheduleRequest
import com.dailygram.reminder.storage.DatabaseContract
import com.dailygram.reminder.storage.ReminderDatabaseGateway
import com.dailygram.reminder.storage.ReminderProjection
import com.dailygram.reminder.storage.DatabaseLockService
import java.io.File

@Suppress("DEPRECATION")
class ReminderAlarmReceiverTest : InstrumentationTestCase() {
    private val targetContext get() = instrumentation.targetContext
    private val databaseFile get() = targetContext.getDatabasePath(DatabaseContract.DATABASE_FILE_NAME)
    private val delivered = mutableListOf<ReminderProjection>()

    override fun setUp() {
        super.setUp()
        deleteDatabaseAndSidecars()
        installFixture()
        delivered.clear()
    }

    override fun tearDown() {
        targetContext.getSystemService(NotificationManager::class.java).cancelAll()
        deleteDatabaseAndSidecars()
        super.tearDown()
    }

    fun test01ManifestReceiverIsPrivateAndNotificationUsesClosedSnapshot() {
        val receiverInfo = targetContext.packageManager.getReceiverInfo(
            android.content.ComponentName(targetContext, ReminderAlarmReceiver::class.java),
            PackageManager.ComponentInfoFlags.of(0),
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
            setOf("habitId", "payloadVersion", "stableId", "revision"),
            contentIntentSource.extras?.keySet(),
        )
        assertEquals("secret-habit", contentIntentSource.getStringExtra("habitId"))
        assertEquals("private", contentIntentSource.getStringExtra("stableId"))
        assertEquals(1, contentIntentSource.getIntExtra("payloadVersion", -1))
        assertEquals(1L, contentIntentSource.getLongExtra("revision", -1))
        assertFalse(contentIntentSource.hasExtra("route"))
        val contentIntent = factory.contentIntentFor(private)
        assertTrue(contentIntent.isImmutable)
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

    fun test06InvalidIntentAndInvalidCandidatePayloadFailBeforeTerminalWrites() {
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

    fun test07ExpiresAtNowIsStaleAndNeverDisplayed() {
        insertProjection(id = "expired", expiresAtUtc = NOW)

        assertEquals(ReceiverProcessingCode.NO_OP, process(intent("expired", expiresAtUtc = NOW)))
        assertEquals("suppressed", value("expired", "status"))
        assertEquals("stale", value("expired", "terminal_reason"))
        assertTrue(delivered.isEmpty())
    }

    fun test08SameHabitBusinessDayMergesByNewestThenStableIdAscending() {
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

    fun test09DifferentOwnerAndBusinessDateRemainIndependent() {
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

    fun test10NotificationManagerFailureDoesNotRollbackFiredClaim() {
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

    fun test11DatabaseBusyFailsClosedWithoutDisplay() {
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

    fun test12AnyMissingTerminalWriteRollsBackTheWholeClaim() {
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

    fun test13ContentPendingIntentsKeepCollidingHashesIsolated() {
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
            assertEquals("habit-a", firstSource.getStringExtra("habitId"))
            assertEquals(7L, firstSource.getLongExtra("revision", -1))
            assertEquals("dg1|BB", secondSource.getStringExtra("stableId"))
            assertEquals("habit-b", secondSource.getStringExtra("habitId"))
            assertEquals(7L, secondSource.getLongExtra("revision", -1))
        } finally {
            first.cancel()
            second.cancel()
        }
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
    ): android.content.Intent {
        val payload = payload(id, ownerId, revision, businessDate, "primary", "Exercise")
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

    private fun installFixture() {
        databaseFile.parentFile?.mkdirs()
        targetContext.assets.open("schema_v3.sqlite").use { input ->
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

    private fun deleteDatabaseAndSidecars() {
        targetContext.deleteDatabase(DatabaseContract.DATABASE_FILE_NAME)
        listOf("-wal", "-shm", "-journal").forEach { File(databaseFile.path + it).delete() }
    }

    private companion object {
        const val NOW = 2070003600000L
    }
}
