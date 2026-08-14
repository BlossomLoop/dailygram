package com.dailygram.reminder.receiver

import android.app.AlarmManager
import android.content.ComponentName
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import com.dailygram.reminder.storage.DailygramSqliteDatabase as SQLiteDatabase
import android.test.InstrumentationTestCase
import com.dailygram.reminder.getReceiverInfoCompat
import com.dailygram.reminder.queryBroadcastReceiversCompat
import com.dailygram.reminder.storage.DatabaseContract
import com.dailygram.reminder.storage.ReminderContractException
import com.dailygram.reminder.storage.ReminderDatabaseErrorCode
import com.dailygram.reminder.storage.ReminderDatabaseException
import com.dailygram.reminder.storage.ReminderDatabaseGateway
import com.dailygram.reminder.storage.ReminderProjectionIdentity
import com.dailygram.reminder.storage.SystemRecoveryEvent
import com.dailygram.reminder.work.ReminderWorkEnqueuer
import dev.fluttercommunity.workmanager.pigeon.BackoffPolicy
import dev.fluttercommunity.workmanager.pigeon.ExistingWorkPolicy
import dev.fluttercommunity.workmanager.pigeon.OneOffTaskRequest
import java.io.File
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.atomic.AtomicLong

@Suppress("DEPRECATION")
class ReminderSystemEventReceiverTest : InstrumentationTestCase() {
    private val systemUserHandleExtra = "android.intent.extra.user_handle"
    private val targetContext get() = instrumentation.targetContext
    private val databaseFile get() =
        DatabaseContract.databaseFile(targetContext)

    override fun setUp() {
        super.setUp()
        cleanArtifacts()
        installFixture()
    }

    override fun tearDown() {
        try {
            ReminderSystemEventReceiver.operationsFactory = null
            cleanArtifacts()
        } finally {
            super.tearDown()
        }
    }

    fun test01WorkEnqueuerRejectsNegativeGeneration() {
        assertFailsWith<IllegalArgumentException> {
            ReminderWorkEnqueuer(targetContext).enqueue(-1)
        }
    }

    fun test02WorkEnqueuerBuildsTheLockedPigeonRequest() {
        var captured: OneOffTaskRequest? = null

        ReminderWorkEnqueuer { request -> captured = request }.enqueue(17)

        val request = checkNotNull(captured)
        assertEquals("dailygram-reminder-reconcile", request.uniqueName)
        assertEquals("dailygram.reminder.reconcile.v1", request.taskName)
        assertEquals(mapOf("generation" to 17L), request.inputData)
        assertEquals(ExistingWorkPolicy.UPDATE, request.existingWorkPolicy)
        assertEquals(BackoffPolicy.EXPONENTIAL, request.backoffPolicy?.backoffPolicy)
        assertEquals(30_000L, request.backoffPolicy?.backoffDelayMillis)
        assertEquals(1L, request.initialDelaySeconds)
        assertNull(request.constraints)
        assertNull(request.tag)
        assertNull(request.outOfQuotaPolicy)
        assertNull(request.foregroundServiceConfig)
    }

    fun test03ParserAcceptsOnlyFiveClosedSystemActions() {
        val accepted = listOf(
            Intent(Intent.ACTION_BOOT_COMPLETED)
                .putExtra(systemUserHandleExtra, 0) to SystemEvent.BOOT,
            Intent(Intent.ACTION_MY_PACKAGE_REPLACED)
                .putExtra(systemUserHandleExtra, 0) to SystemEvent.PACKAGE_REPLACED,
            Intent(Intent.ACTION_TIME_CHANGED) to SystemEvent.TIME_CHANGED,
            Intent(Intent.ACTION_TIMEZONE_CHANGED)
                .putExtra(Intent.EXTRA_TIMEZONE, "Asia/Shanghai") to SystemEvent.TIMEZONE_CHANGED,
            Intent(AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED) to
                SystemEvent.EXACT_ALARM_PERMISSION_CHANGED,
        )

        accepted.forEach { (intent, expected) ->
            assertEquals(expected, ReminderSystemEventReceiver.parseIntent(intent))
        }
        assertNull(ReminderSystemEventReceiver.parseIntent(Intent(Intent.ACTION_TIMEZONE_CHANGED)))
        assertNull(
            ReminderSystemEventReceiver.parseIntent(
                Intent(Intent.ACTION_TIMEZONE_CHANGED)
                    .putExtra(Intent.EXTRA_TIMEZONE, ""),
            ),
        )
        assertNull(ReminderSystemEventReceiver.parseIntent(Intent("dailygram.arbitrary")))
        assertNull(
            ReminderSystemEventReceiver.parseIntent(
                Intent(Intent.ACTION_BOOT_COMPLETED).putExtra("unexpected", true),
            ),
        )
        assertNull(
            ReminderSystemEventReceiver.parseIntent(
                Intent(Intent.ACTION_MY_PACKAGE_REPLACED)
                    .putExtra(systemUserHandleExtra, -1),
            ),
        )
        assertNull(
            ReminderSystemEventReceiver.parseIntent(
                Intent(Intent.ACTION_MY_PACKAGE_REPLACED)
                    .putExtra(systemUserHandleExtra, "0"),
            ),
        )
        assertNull(
            ReminderSystemEventReceiver.parseIntent(
                Intent(Intent.ACTION_MY_PACKAGE_REPLACED)
                    .putExtra(systemUserHandleExtra, 0)
                    .putExtra("unexpected", true),
            ),
        )
        assertNull(
            ReminderSystemEventReceiver.parseIntent(
                Intent(Intent.ACTION_BOOT_COMPLETED).setData(
                    android.net.Uri.parse("dailygram://unexpected"),
                ),
            ),
        )
    }

    fun test04RetryIntentIsExplicitClosedAndAcceptedOnlyInThatShape() {
        val scheduler = SystemEventRetryScheduler(targetContext)
        val retry = scheduler.intentFor(SystemEvent.TIME_CHANGED)

        assertEquals("com.dailygram.reminder.SYSTEM_EVENT_RETRY", retry.action)
        assertEquals(targetContext.packageName, retry.component?.packageName)
        assertEquals(ReminderSystemEventRetryReceiver::class.java.name, retry.component?.className)
        assertEquals("dailygram://system-event-retry/time", retry.dataString)
        assertNull(retry.extras)
        assertNull(ReminderSystemEventReceiver.parseIntent(retry))
        assertEquals(SystemEvent.TIME_CHANGED, ReminderSystemEventRetryReceiver.parseIntent(retry))
        assertNull(ReminderSystemEventRetryReceiver.parseIntent(Intent(retry).putExtra("x", 1)))
        assertNull(
            ReminderSystemEventRetryReceiver.parseIntent(
                Intent(retry).setComponent(ComponentName(targetContext, String::class.java)),
            ),
        )
        assertNull(
            ReminderSystemEventRetryReceiver.parseIntent(
                Intent(retry).setAction("dailygram.arbitrary"),
            ),
        )
        assertNull(
            ReminderSystemEventRetryReceiver.parseIntent(
                Intent(retry).setData(android.net.Uri.parse("dailygram://system-event-retry/unknown")),
            ),
        )
    }

    fun test05ManifestExportsOnlyTheProtectedFiveActionReceiver() {
        val info = targetContext.packageManager.getReceiverInfoCompat(
            ComponentName(targetContext, ReminderSystemEventReceiver::class.java),
            PackageManager.GET_RESOLVED_FILTER,
        )
        assertTrue(info.exported)
        assertFalse(info.directBootAware)
        val retryInfo = targetContext.packageManager.getReceiverInfoCompat(
            ComponentName(targetContext, ReminderSystemEventRetryReceiver::class.java),
        )
        assertFalse(retryInfo.exported)
        assertFalse(retryInfo.directBootAware)
        val actions = mutableSetOf<String>()
        val query = targetContext.packageManager.queryBroadcastReceiversCompat(
            Intent(Intent.ACTION_BOOT_COMPLETED).setPackage(targetContext.packageName),
            PackageManager.GET_RESOLVED_FILTER,
        )
        query.single { it.activityInfo.name == ReminderSystemEventReceiver::class.java.name }
            .filter.actionsIterator().forEachRemaining(actions::add)
        assertEquals(
            setOf(
                Intent.ACTION_BOOT_COMPLETED,
                Intent.ACTION_MY_PACKAGE_REPLACED,
                Intent.ACTION_TIME_CHANGED,
                Intent.ACTION_TIMEZONE_CHANGED,
                AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED,
            ),
            actions,
        )
        val permissions = targetContext.packageManager.getPackageInfo(
            targetContext.packageName,
            PackageManager.GET_PERMISSIONS,
        ).requestedPermissions?.toSet().orEmpty()
        assertTrue("android.permission.RECEIVE_BOOT_COMPLETED" in permissions)
        assertFalse("android.permission.INTERNET" in permissions)
        assertFalse("android.permission.USE_EXACT_ALARM" in permissions)
    }

    fun test06NonBootEventsCommitThenEnqueueWithClosedMappings() {
        val recorded = mutableListOf<SystemRecoveryEvent>()
        var packageAdvances = 0
        val enqueued = mutableListOf<Long>()
        val cancelled = mutableListOf<SystemEvent>()
        var generation = 40L
        val processor = ReminderSystemEventProcessor(
            SystemEventOperations(
                readFuture = { emptyList() },
                restoreAlarm = {},
                recordRecovery = { event, failed, _ ->
                    assertTrue(failed.isEmpty())
                    recorded += event
                    ++generation
                },
                advanceGeneration = {
                    packageAdvances += 1
                    ++generation
                },
                enqueue = enqueued::add,
                scheduleRetry = { _, _ -> fail("unexpected retry") },
                cancelRetry = cancelled::add,
            ),
        )

        listOf(
            SystemEvent.TIME_CHANGED,
            SystemEvent.TIMEZONE_CHANGED,
            SystemEvent.EXACT_ALARM_PERMISSION_CHANGED,
            SystemEvent.PACKAGE_REPLACED,
        ).forEach { event ->
            assertEquals(SystemEventProcessingCode.ENQUEUED, processor.process(event, 1_000L))
        }

        assertEquals(
            listOf(
                SystemRecoveryEvent.TIME_CHANGED,
                SystemRecoveryEvent.TIMEZONE_CHANGED,
                SystemRecoveryEvent.EXACT_ALARM_PERMISSION_CHANGED,
            ),
            recorded,
        )
        assertEquals(1, packageAdvances)
        assertEquals(listOf(41L, 42L, 43L, 44L), enqueued)
        assertEquals(
            listOf(
                SystemEvent.TIME_CHANGED,
                SystemEvent.TIMEZONE_CHANGED,
                SystemEvent.EXACT_ALARM_PERMISSION_CHANGED,
                SystemEvent.PACKAGE_REPLACED,
            ),
            cancelled,
        )
    }

    fun test07BootRestoresAllFutureModesAndDemotesOnlyPlatformFailures() {
        insertProjection("ordinary", scheduledMode = "ordinary")
        insertProjection("exact", scheduledMode = "exact")
        insertAnniversaryProjection("anniversary", scheduledMode = "ordinary")
        val restored = mutableListOf<Pair<String, String>>()
        val enqueued = mutableListOf<Long>()
        val gateway = ReminderDatabaseGateway(targetContext)
        val processor = ReminderSystemEventProcessor(
            SystemEventOperations(
                readFuture = gateway::readSystemRecoveryFuture,
                restoreAlarm = { projection ->
                    restored += projection.id to projection.scheduledMode
                    if (projection.scheduledMode == "exact") {
                        throw SecurityException("closed exact failure")
                    }
                },
                recordRecovery = gateway::recordSystemRecovery,
                advanceGeneration = gateway::advanceSystemGeneration,
                enqueue = enqueued::add,
                scheduleRetry = { _, _ -> fail("unexpected retry") },
                cancelRetry = {},
            ),
        )

        assertEquals(SystemEventProcessingCode.ENQUEUED, processor.process(SystemEvent.BOOT, NOW))
        assertEquals(
            listOf(
                "anniversary" to "ordinary",
                "exact" to "exact",
                "ordinary" to "ordinary",
            ),
            restored.sortedBy { it.first },
        )
        assertEquals("scheduled", projectionValue("anniversary", "status"))
        assertEquals("scheduled", projectionValue("ordinary", "status"))
        assertEquals("ordinary", projectionValue("ordinary", "scheduled_mode"))
        assertEquals("planned", projectionValue("exact", "status"))
        assertNull(projectionValue("exact", "scheduled_mode"))
        assertEquals(listOf("boot", "1"), runtimeSnapshot())
        assertEquals(listOf(1L), enqueued)
    }

    fun test08InvalidFuturePayloadRejectsWholeBatchBeforeAnyPlatformCall() {
        insertProjection("valid", scheduledMode = "ordinary")
        insertProjection("invalid", scheduledMode = "exact")
        updateWithoutSchemaChecks("invalid", "payload", "{}")
        var platformCalls = 0
        var enqueues = 0
        var retries = 0
        val gateway = ReminderDatabaseGateway(targetContext)
        val processor = ReminderSystemEventProcessor(
            SystemEventOperations(
                readFuture = gateway::readSystemRecoveryFuture,
                restoreAlarm = { platformCalls += 1 },
                recordRecovery = gateway::recordSystemRecovery,
                advanceGeneration = gateway::advanceSystemGeneration,
                enqueue = { enqueues += 1 },
                scheduleRetry = { _, _ -> retries += 1 },
                cancelRetry = {},
            ),
        )

        assertEquals(
            SystemEventProcessingCode.PERMANENT_FAILURE,
            processor.process(SystemEvent.BOOT, NOW),
        )
        assertEquals(0, platformCalls)
        assertEquals(0, enqueues)
        assertEquals(0, retries)
        assertEquals("scheduled", projectionValue("valid", "status"))
        assertEquals(listOf(null, "0"), runtimeSnapshot())
    }

    fun test09BusyAndGenerationConflictRetryButCorruptAndFutureDoNot() {
        listOf(ReminderDatabaseErrorCode.DATABASE_BUSY, ReminderDatabaseErrorCode.GENERATION_CONFLICT)
            .forEach { errorCode ->
                val retried = mutableListOf<SystemEvent>()
                val processor = processorThrowing(
                    ReminderDatabaseException(errorCode),
                    retried,
                )
                assertEquals(
                    SystemEventProcessingCode.RETRY_SCHEDULED,
                    processor.process(SystemEvent.TIME_CHANGED, NOW),
                )
                assertEquals(listOf(SystemEvent.TIME_CHANGED), retried)
            }

        listOf<RuntimeException>(
            ReminderDatabaseException(ReminderDatabaseErrorCode.SCHEMA_CORRUPT),
            ReminderDatabaseException(ReminderDatabaseErrorCode.SCHEMA_INCOMPATIBLE),
            ReminderContractException(com.dailygram.reminder.storage.ContractViolationCode.INVALID_VALUE),
        ).forEach { failure ->
            val retried = mutableListOf<SystemEvent>()
            assertEquals(
                SystemEventProcessingCode.PERMANENT_FAILURE,
                processorThrowing(failure, retried).process(SystemEvent.TIME_CHANGED, NOW),
            )
            assertTrue(retried.isEmpty())
        }
    }

    fun test10DispatchAlwaysFinishesExactlyOnceOnAcceptanceAndRejection() {
        listOf(false, true).forEach { reject ->
            var processCalls = 0
            var retryCalls = 0
            var finishCalls = 0
            ReminderSystemEventReceiver.dispatch(
                event = SystemEvent.TIME_CHANGED,
                nowUtc = NOW,
                execute = { task ->
                    if (reject) throw RejectedExecutionException("closed saturation")
                    task.run()
                },
                process = { processCalls += 1 },
                retry = { _, _ -> retryCalls += 1 },
                finish = { finishCalls += 1 },
            )
            assertEquals(if (reject) 0 else 1, processCalls)
            assertEquals(if (reject) 1 else 0, retryCalls)
            assertEquals(1, finishCalls)
        }
    }

    fun test10aCommittedGenerationEnqueueFailureSchedulesRetry() {
        val retried = mutableListOf<Pair<SystemEvent, Long>>()
        val cancelled = mutableListOf<SystemEvent>()
        val processor = ReminderSystemEventProcessor(
            SystemEventOperations(
                readFuture = { emptyList() },
                restoreAlarm = {},
                recordRecovery = { _, _, _ -> 7L },
                advanceGeneration = { 7L },
                enqueue = { throw IllegalStateException("closed enqueue failure") },
                scheduleRetry = { event, now -> retried += event to now },
                cancelRetry = cancelled::add,
            ),
        )

        assertEquals(
            SystemEventProcessingCode.RETRY_SCHEDULED,
            processor.process(SystemEvent.TIME_CHANGED, NOW),
        )
        assertTrue(cancelled.isEmpty())
        assertEquals(listOf(SystemEvent.TIME_CHANGED to NOW), retried)
    }

    fun test11RealAlarmManagerRetryReachesManifestReceiverAndEnqueuesWork() {
        val enqueuedGeneration = AtomicLong(-1L)
        ReminderSystemEventReceiver.operationsFactory = { context, retryScheduler ->
            val gateway = ReminderDatabaseGateway(context)
            SystemEventOperations(
                readFuture = gateway::readSystemRecoveryFuture,
                restoreAlarm = {},
                recordRecovery = gateway::recordSystemRecovery,
                advanceGeneration = gateway::advanceSystemGeneration,
                enqueue = enqueuedGeneration::set,
                scheduleRetry = retryScheduler::schedule,
                cancelRetry = retryScheduler::cancel,
            )
        }
        val scheduler = SystemEventRetryScheduler(targetContext)
        scheduler.schedule(SystemEvent.TIME_CHANGED, System.currentTimeMillis())

        awaitCondition("real retry alarm did not advance generation") {
            runtimeSnapshot()[1] == "1"
        }
        awaitCondition("real receiver did not enqueue committed generation") {
            enqueuedGeneration.get() == 1L
        }
        assertEquals("time_changed", runtimeSnapshot()[0])
    }

    private fun processorThrowing(
        failure: RuntimeException,
        retried: MutableList<SystemEvent>,
    ): ReminderSystemEventProcessor = ReminderSystemEventProcessor(
        SystemEventOperations(
            readFuture = { emptyList() },
            restoreAlarm = {},
            recordRecovery = { _, _, _ -> throw failure },
            advanceGeneration = { throw failure },
            enqueue = {},
            scheduleRetry = { event, _ -> retried += event },
            cancelRetry = {},
        ),
    )

    private fun installFixture() {
        databaseFile.parentFile?.mkdirs()
        targetContext.assets.open("schema_v5.sqlite").use { input ->
            databaseFile.outputStream().use(input::copyTo)
        }
    }

    private fun insertProjection(id: String, scheduledMode: String) {
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READWRITE).use {
            val values = ContentValues().apply {
                put("id", id)
                put("owner_type", "habit")
                put("owner_id", "habit-$id")
                put("source_time_id", "time-$id")
                put("business_date", "2035-08-05")
                put("fire_at_utc", NOW + 60_000)
                put("expires_at_utc", NOW + 120_000)
                put("kind", "primary")
                put("sequence", 0)
                put("status", "scheduled")
                put("schedule_revision", 1)
                putNull("terminal_reason")
                put("scheduled_mode", scheduledMode)
                put("payload_version", 1)
                put("payload", payload(id))
                put("updated_at_utc", NOW)
            }
            check(it.insertOrThrow("scheduled_notifications", null, values) != -1L)
        }
    }

    private fun payload(id: String): String =
        """{"id":"$id","habit_id":"habit-$id","habit_name":"Exercise","kind":"primary","business_date":"2035-08-05","payload_version":1,"schedule_revision":1}"""

    private fun insertAnniversaryProjection(id: String, scheduledMode: String) {
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READWRITE).use {
            val values = ContentValues().apply {
                put("id", id)
                put("owner_type", "anniversary")
                put("owner_id", "anniversary-$id")
                putNull("source_time_id")
                put("business_date", "2035-08-05")
                put("fire_at_utc", NOW + 60_000)
                put("expires_at_utc", NOW + 120_000)
                put("kind", "anniversary")
                put("sequence", 0)
                put("status", "scheduled")
                put("schedule_revision", 1)
                putNull("terminal_reason")
                put("scheduled_mode", scheduledMode)
                put("payload_version", 2)
                put(
                    "payload",
                    """{"ownerType":"anniversary","ownerId":"anniversary-$id","name":"Birthday","occurrenceDate":"2035-08-05","payloadVersion":2,"scheduleRevision":1}""",
                )
                put("updated_at_utc", NOW)
            }
            check(it.insertOrThrow("scheduled_notifications", null, values) != -1L)
        }
    }

    private fun updateWithoutSchemaChecks(id: String, column: String, value: String) {
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READWRITE).use {
            it.execSQL("PRAGMA ignore_check_constraints = ON")
            check(it.update("scheduled_notifications", ContentValues().apply { put(column, value) }, "id = ?", arrayOf(id)) == 1)
        }
    }

    private fun projectionValue(id: String, column: String): String? =
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READONLY).use {
            it.query("scheduled_notifications", arrayOf(column), "id = ?", arrayOf(id), null, null, null).use { cursor ->
                check(cursor.moveToFirst())
                if (cursor.isNull(0)) null else cursor.getString(0)
            }
        }

    private fun runtimeSnapshot(): List<String?> =
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READONLY).use {
            it.query(
                "reminder_runtime_state",
                arrayOf("last_recovery_event", "requested_generation"),
                "singleton_id = 1",
                null,
                null,
                null,
                null,
            ).use { cursor ->
                check(cursor.moveToFirst())
                listOf(if (cursor.isNull(0)) null else cursor.getString(0), cursor.getString(1))
            }
        }

    private fun cleanArtifacts() {
        SystemEvent.entries.forEach { runCatching { SystemEventRetryScheduler(targetContext).cancel(it) } }
        databaseFile.delete()
        listOf("-wal", "-shm", "-journal").forEach { File(databaseFile.path + it).delete() }
    }

    private fun awaitCondition(message: String, attempts: Int = 100, condition: () -> Boolean) {
        repeat(attempts) {
            if (runCatching(condition).getOrDefault(false)) return
            Thread.sleep(50)
        }
        fail(message)
    }

    private companion object {
        const val NOW = 2_070_000_000_000L
    }

    private inline fun <reified T : Throwable> assertFailsWith(block: () -> Unit) {
        try {
            block()
            fail("Expected ${T::class.java.simpleName}")
        } catch (failure: Throwable) {
            if (failure !is T) throw failure
        }
    }
}
