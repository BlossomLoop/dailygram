package com.dailygram.reminder.widget

import android.app.PendingIntent
import com.dailygram.reminder.storage.DailygramSqliteDatabase as SQLiteDatabase
import android.database.SQLException
import android.database.sqlite.SQLiteDatabaseLockedException
import android.content.ComponentName
import android.content.Intent
import android.os.SystemClock
import android.test.InstrumentationTestCase
import com.dailygram.reminder.getReceiverInfoCompat
import com.dailygram.reminder.storage.DatabaseContract
import com.dailygram.reminder.storage.DatabaseLockService
import com.dailygram.reminder.work.ReminderWorkEnqueuer
import dev.fluttercommunity.workmanager.WorkManagerWrapper
import java.io.File
import java.time.ZoneId
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Future
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.TimeUnit

@Suppress("DEPRECATION")
class WidgetActionReceiverTest : InstrumentationTestCase() {
    private val targetContext get() = instrumentation.targetContext
    private val databaseFile get() = DatabaseContract.databaseFile(targetContext)

    override fun setUp() {
        super.setUp()
        deleteDatabaseAndSidecars()
        installFixture("schema_v3.sqlite")
        installRecordFixture()
    }

    override fun tearDown() {
        deleteDatabaseAndSidecars()
        super.tearDown()
    }

    fun testWriterAppliesFourRecordTypesAndKeepsAllRecordReadsAndWritesInOneTransaction() {
        val operations = mutableListOf<Pair<String, Boolean>>()
        val enqueued = mutableListOf<Long>()
        val writer = WidgetRecordWriter(
            context = targetContext,
            queryObserver = { operation, database ->
                if (operation != "read_rollover_setting" &&
                    operation != "read_widget_requested_generation"
                ) {
                    operations += operation to database.inTransaction()
                }
            },
            enqueueGeneration = enqueued::add,
            refresh = {},
        )

        assertEquals(WidgetRecordWriteCode.APPLIED, writer.write(request("boolean", "op-b", WidgetRecordAction.TOGGLE)).code)
        assertEquals(WidgetRecordWriteCode.APPLIED, writer.write(request("count", "op-c", WidgetRecordAction.INCREMENT)).code)
        assertEquals(WidgetRecordWriteCode.APPLIED, writer.write(request("number", "op-n", WidgetRecordAction.INCREMENT)).code)
        assertEquals(WidgetRecordWriteCode.APPLIED, writer.write(request("duration", "op-d", WidgetRecordAction.INCREMENT)).code)

        assertRecord("boolean", 1_000L, true)
        assertRecord("count", 1_000L, false)
        assertRecord("number", 250L, true)
        assertRecord("duration", 300_000L, false)
        val generationBeforeToggleOff = queryLong(
            "SELECT requested_generation FROM reminder_runtime_state WHERE singleton_id = 1",
        )
        assertEquals(
            WidgetRecordWriteCode.APPLIED,
            writer.write(request("boolean", "op-b-off", WidgetRecordAction.TOGGLE)).code,
        )
        assertRecord("boolean", 0L, false)
        assertEquals(
            generationBeforeToggleOff + 1L,
            queryLong("SELECT requested_generation FROM reminder_runtime_state WHERE singleton_id = 1"),
        )
        assertEquals(5L, queryLong("SELECT COUNT(*) FROM habit_record_operations"))
        assertEquals(5, enqueued.size)
        val expectedOneWrite = listOf(
            "register_record_operation",
            "read_widget_record_operation",
            "read_widget_record_habit",
            "read_widget_record_schedule",
            "read_widget_record_pause",
            "read_widget_record_current",
            "read_widget_record_generation",
            "upsert_habit_record",
        )
        assertEquals(expectedOneWrite, operations.take(expectedOneWrite.size).map { it.first })
        assertTrue(operations.all { it.second })
    }

    fun testDuplicateReplaysLatestGenerationButNeverChangesRecordAndIdentityDriftRollsBack() {
        val enqueued = mutableListOf<Long>()
        val writer = WidgetRecordWriter(
            context = targetContext,
            enqueueGeneration = enqueued::add,
            refresh = {},
        )
        val original = request("count", "same-operation", WidgetRecordAction.INCREMENT)

        assertEquals(WidgetRecordWriteCode.APPLIED, writer.write(original).code)
        exec("UPDATE reminder_runtime_state SET requested_generation = requested_generation + 1 WHERE singleton_id = 1")
        assertEquals(WidgetRecordWriteCode.DUPLICATE, writer.write(original.copy(nowUtc = NOW_UTC + 2_000L)).code)
        assertEquals(1_000L, recordValue("count"))
        assertEquals(2, enqueued.size)
        assertTrue(enqueued.last() > enqueued.first())

        val drifted = original.copy(
            identity = original.identity.copy(habitId = "number"),
            nowUtc = NOW_UTC + 3_000L,
        )
        assertEquals(WidgetRecordWriteCode.PERMANENT_FAILURE, writer.write(drifted).code)
        assertEquals(0L, recordValue("number"))
        assertEquals(1L, queryLong("SELECT COUNT(*) FROM habit_record_operations"))
    }

    fun testOverflowAndIneligibleHabitsRollbackReceiptAndRecord() {
        insertRecord("count", Long.MAX_VALUE, false)
        var refreshes = 0
        val writer = WidgetRecordWriter(
            targetContext,
            enqueueGeneration = {},
            refresh = { refreshes++ },
        )

        assertEquals(
            WidgetRecordWriteCode.PERMANENT_FAILURE,
            writer.write(request("count", "overflow", WidgetRecordAction.INCREMENT)).code,
        )
        assertEquals(Long.MAX_VALUE, recordValue("count"))
        assertEquals(0, refreshes)
        assertEquals(0L, queryLong("SELECT COUNT(*) FROM habit_record_operations WHERE operation_id = 'overflow'"))

        exec("UPDATE habits SET status = 'archived' WHERE id = 'number'")
        assertEquals(
            WidgetRecordWriteCode.INELIGIBLE,
            writer.write(request("number", "archived", WidgetRecordAction.INCREMENT)).code,
        )
        assertEquals(1, refreshes)
        assertEquals(0L, recordValue("number"))
        assertEquals(0L, queryLong("SELECT COUNT(*) FROM habit_record_operations WHERE operation_id = 'archived'"))
    }

    fun testGenerationOverflowAndNonIntegerGenerationRollbackReceiptAndRecord() {
        val writer = WidgetRecordWriter(targetContext, enqueueGeneration = {}, refresh = {})
        exec(
            "UPDATE reminder_runtime_state SET requested_generation = ${Long.MAX_VALUE} " +
                "WHERE singleton_id = 1",
        )

        assertEquals(
            WidgetRecordWriteCode.PERMANENT_FAILURE,
            writer.write(request("duration", "generation-overflow", WidgetRecordAction.INCREMENT)).code,
        )
        assertEquals(0L, queryLong("SELECT COUNT(*) FROM habit_record_operations"))
        assertEquals(0L, queryLong("SELECT COUNT(*) FROM habit_records"))
        assertEquals("integer", queryString("SELECT typeof(requested_generation) FROM reminder_runtime_state"))
        assertEquals(
            Long.MAX_VALUE,
            queryLong("SELECT requested_generation FROM reminder_runtime_state WHERE singleton_id = 1"),
        )

        exec("UPDATE reminder_runtime_state SET requested_generation = 1.5 WHERE singleton_id = 1")
        assertEquals(
            WidgetRecordWriteCode.PERMANENT_FAILURE,
            writer.write(request("number", "generation-real", WidgetRecordAction.INCREMENT)).code,
        )
        assertEquals(0L, queryLong("SELECT COUNT(*) FROM habit_record_operations"))
        assertEquals(0L, queryLong("SELECT COUNT(*) FROM habit_records"))
        assertEquals("real", queryString("SELECT typeof(requested_generation) FROM reminder_runtime_state"))
    }

    fun testBusinessDateDriftOnlyRefreshesWithoutReceiptOrRecord() {
        var refreshes = 0
        val writer = WidgetRecordWriter(
            context = targetContext,
            enqueueGeneration = { fail("stale action must not enqueue") },
            refresh = { refreshes++ },
        )
        val stale = request("count", "stale-date", WidgetRecordAction.INCREMENT).copy(
            identity = request("count", "stale-date", WidgetRecordAction.INCREMENT).identity.copy(
                businessDate = "2026-08-10",
            ),
        )

        assertEquals(WidgetRecordWriteCode.STALE_BUSINESS_DATE, writer.write(stale).code)
        assertEquals(1, refreshes)
        assertEquals(0L, queryLong("SELECT COUNT(*) FROM habit_record_operations"))
        assertEquals(0L, queryLong("SELECT COUNT(*) FROM habit_records"))
    }

    fun testReceiverRecomputesBusinessDateAfterTimezoneChangeAndWallClockRollback() {
        var refreshes = 0
        val identity = request("count", "rendered-trigger", WidgetRecordAction.INCREMENT).identity
        val renderedIntent = actionIntent(identity, identity.dataUri)
        val writer = WidgetRecordWriter(
            context = targetContext,
            enqueueGeneration = { fail("stale action must not enqueue") },
            refresh = { refreshes++ },
        )

        val afterTimezoneChange = WidgetActionReceiver.parseIntent(
            targetContext,
            renderedIntent,
            NOW_UTC,
            "America/Los_Angeles",
        )
        assertEquals(
            WidgetRecordWriteCode.STALE_BUSINESS_DATE,
            writer.write(requireNotNull(afterTimezoneChange).request).code,
        )
        val afterClockRollback = WidgetActionReceiver.parseIntent(
            targetContext,
            renderedIntent,
            NOW_UTC - 1L,
            "UTC",
        )
        assertEquals(
            WidgetRecordWriteCode.STALE_BUSINESS_DATE,
            writer.write(requireNotNull(afterClockRollback).request).code,
        )

        assertEquals(2, refreshes)
        assertEquals(0L, queryLong("SELECT COUNT(*) FROM habit_record_operations"))
        assertEquals(0L, queryLong("SELECT COUNT(*) FROM habit_records"))
    }

    fun testPausedUnscheduledAndStaleOperandActionsRollbackReceipt() {
        var refreshes = 0
        val writer = WidgetRecordWriter(
            targetContext,
            enqueueGeneration = {},
            refresh = { refreshes++ },
        )
        exec(
            "INSERT INTO habit_pauses (id,habit_id,starts_on,ends_on,created_at_utc) " +
                "VALUES ('pause-count','count','$BUSINESS_DATE',NULL,0)",
        )
        assertEquals(
            WidgetRecordWriteCode.INELIGIBLE,
            writer.write(request("count", "paused", WidgetRecordAction.INCREMENT)).code,
        )
        assertEquals(1, refreshes)
        exec("DELETE FROM habit_pauses")

        exec(
            "UPDATE habit_schedule_versions SET weekdays_mask = 1, weekly_target_days = 1 " +
                "WHERE habit_id = 'count'",
        )
        assertEquals(
            WidgetRecordWriteCode.INELIGIBLE,
            writer.write(request("count", "unscheduled", WidgetRecordAction.INCREMENT)).code,
        )
        assertEquals(2, refreshes)
        exec(
            "UPDATE habit_schedule_versions SET weekdays_mask = 127, weekly_target_days = 7 " +
                "WHERE habit_id = 'count'",
        )

        val staleOperand = request("number", "stale-operand", WidgetRecordAction.INCREMENT).let {
            it.copy(identity = it.identity.copy(operandMilli = 200L))
        }
        assertEquals(WidgetRecordWriteCode.INELIGIBLE, writer.write(staleOperand).code)
        assertEquals(3, refreshes)
        assertEquals(0L, queryLong("SELECT COUNT(*) FROM habit_record_operations"))
        assertEquals(0L, queryLong("SELECT COUNT(*) FROM habit_records"))
    }

    fun testSchemaCorruptAndBusyFailuresAreClassifiedWithoutWriting() {
        val transactionBusy = WidgetRecordWriter(
            context = targetContext,
            queryObserver = { operation, _ ->
                if (operation == "register_record_operation") {
                    throw SQLiteDatabaseLockedException("injected transaction busy")
                }
            },
            enqueueGeneration = {},
            refresh = {},
        )
        assertEquals(
            WidgetRecordWriteCode.RETRYABLE_FAILURE,
            transactionBusy.write(request("count", "busy", WidgetRecordAction.INCREMENT)).code,
        )
        assertEquals(0L, queryLong("SELECT COUNT(*) FROM habit_record_operations"))
        assertEquals(0L, queryLong("SELECT COUNT(*) FROM habit_records"))

        val postCommitBusy = WidgetRecordWriter(
            context = targetContext,
            queryObserver = { operation, _ ->
                if (operation == "read_widget_requested_generation") {
                    throw SQLiteDatabaseLockedException("injected postcommit busy")
                }
            },
            enqueueGeneration = { fail("postcommit generation read must fail before enqueue") },
            refresh = {},
        )
        assertEquals(
            WidgetRecordWriteCode.RETRYABLE_FAILURE,
            postCommitBusy.write(
                request("count", "postcommit-busy", WidgetRecordAction.INCREMENT),
            ).code,
        )
        assertEquals(1_000L, recordValue("count"))
        assertEquals(
            1L,
            queryLong(
                "SELECT COUNT(*) FROM habit_record_operations " +
                    "WHERE operation_id = 'postcommit-busy'",
            ),
        )

        exec("PRAGMA user_version = 2")
        assertEquals(
            WidgetRecordWriteCode.PERMANENT_FAILURE,
            WidgetRecordWriter(targetContext, enqueueGeneration = {}, refresh = {})
                .write(request("count", "schema", WidgetRecordAction.INCREMENT)).code,
        )
        exec("PRAGMA user_version = 3")

        databaseFile.outputStream().use { it.write(byteArrayOf(1, 2, 3, 4)) }
        assertEquals(
            WidgetRecordWriteCode.PERMANENT_FAILURE,
            WidgetRecordWriter(targetContext, enqueueGeneration = {}, refresh = {})
                .write(request("count", "corrupt", WidgetRecordAction.INCREMENT)).code,
        )
    }

    fun testReceiverStrictlyParsesOrdinaryCollectionAndRetryShapes() {
        val request = request("number", "parse-operation", WidgetRecordAction.INCREMENT)
        val ordinary = actionIntent(request.identity, request.identity.dataUri)
        val collection = actionIntent(request.identity, request.identity.dataUri)

        assertEquals(request.identity, WidgetActionReceiver.parseIntent(targetContext, ordinary, NOW_UTC, "UTC")?.request?.identity)
        assertEquals(request.identity, WidgetActionReceiver.parseIntent(targetContext, collection, NOW_UTC, "UTC")?.request?.identity)

        val obsoleteTemplateUri =
            "dailygram://widget-record-template/${request.identity.providerClassName}/" +
                "${request.identity.platformWidgetId}/${request.identity.recordAction.databaseValue}"
        assertNull(
            WidgetActionReceiver.parseIntent(
                targetContext,
                actionIntent(request.identity, obsoleteTemplateUri),
                NOW_UTC,
                "UTC",
            ),
        )

        val invalid = listOf(
            Intent(ordinary).setAction("unknown.action"),
            Intent(ordinary).setPackage("other.package"),
            Intent(ordinary).setComponent(ComponentName(targetContext, javaClass)),
            Intent(ordinary).setData(android.net.Uri.parse(ordinary.dataString + "/drift")),
            Intent(ordinary).putExtra("unknown", "field"),
            Intent(ordinary).putExtra(WidgetActionIdentity.EXTRA_OPERAND_MILLI, 250),
            Intent(ordinary).putExtra(WidgetActionIdentity.EXTRA_HABIT_ID, "count"),
        )
        invalid.forEachIndexed { index, intent ->
            assertNull("invalid strict action $index", WidgetActionReceiver.parseIntent(targetContext, intent, NOW_UTC, "UTC"))
        }

        val retryScheduler = WidgetActionRetryScheduler(targetContext)
        val retryIntent = retryScheduler.intentFor(request, retryAttempt = 2)
        val retry = WidgetActionReceiver.parseIntent(
            targetContext,
            retryIntent,
            NOW_UTC + 1_000L,
            "Asia/Tokyo",
        )
        assertEquals(
            request.copy(nowUtc = NOW_UTC + 1_000L, timezoneId = "Asia/Tokyo"),
            retry?.request,
        )
        assertEquals(2, retry?.retryAttempt)
        assertEquals(WidgetActionRetryScheduler.RETRY_ACTION, retryIntent.action)
        assertFalse(retryIntent.extras!!.containsKey("dailygram.widget.retry.timezone_id"))
        assertFalse(retryIntent.dataString!!.contains("UTC"))
    }

    fun testRetryRejectsEveryClosedFieldDrift() {
        val request = request("number", "retry-drift", WidgetRecordAction.INCREMENT)
        val retryIntent = WidgetActionRetryScheduler(targetContext).intentFor(request, 2)
        val invalid = listOf(
            Intent(retryIntent).putExtra(
                WidgetActionIdentity.EXTRA_PROVIDER_CLASS,
                WidgetActionIdentity.SINGLE_PROVIDER_CLASS_NAME,
            ),
            Intent(retryIntent).putExtra(WidgetActionIdentity.EXTRA_WIDGET_ID, 102),
            Intent(retryIntent).putExtra(WidgetActionIdentity.EXTRA_HABIT_ID, "duration"),
            Intent(retryIntent).putExtra(WidgetActionIdentity.EXTRA_BUSINESS_DATE, "2026-08-10"),
            Intent(retryIntent).putExtra(WidgetActionIdentity.EXTRA_RECORD_ACTION, "toggle"),
            Intent(retryIntent).putExtra(WidgetActionIdentity.EXTRA_OPERATION_ID, "other-operation"),
            Intent(retryIntent).putExtra(WidgetActionIdentity.EXTRA_OPERAND_MILLI, 500L),
            Intent(retryIntent).putExtra(
                WidgetActionRetryScheduler.EXTRA_APPLIED_AT_UTC,
                request.appliedAtUtc + 1L,
            ),
            Intent(retryIntent).putExtra(
                WidgetActionRetryScheduler.EXTRA_RETRY_ATTEMPT,
                1,
            ),
            Intent(retryIntent).setData(android.net.Uri.parse(retryIntent.dataString + "/drift")),
            Intent(retryIntent).putExtra(WidgetActionIdentity.EXTRA_OPERAND_MILLI, 500),
            Intent(retryIntent).apply {
                removeExtra(WidgetActionIdentity.EXTRA_OPERATION_ID)
            },
            Intent(retryIntent).putExtra("dailygram.widget.retry.unknown", true),
        )
        invalid.forEachIndexed { index, intent ->
            assertNull(
                "invalid retry field $index",
                WidgetActionReceiver.parseIntent(targetContext, intent, NOW_UTC, "UTC"),
            )
        }
    }

    fun testRetryIdentityKeepsOneTokenWhenOperandAndAppliedAtChange() {
        val scheduler = WidgetActionRetryScheduler(targetContext)
        val first = request("number", "stable-retry-operation", WidgetRecordAction.INCREMENT)
        val updated = first.copy(
            identity = first.identity.copy(operandMilli = 500L),
            appliedAtUtc = first.appliedAtUtc + 1L,
        )

        assertEquals(
            WidgetActionRetryScheduler.retryDataUri(first),
            WidgetActionRetryScheduler.retryDataUri(updated),
        )
        assertEquals(
            stableRequestCode(WidgetActionRetryScheduler.retryDataUri(first)),
            stableRequestCode(WidgetActionRetryScheduler.retryDataUri(updated)),
        )
        try {
            assertTrue(scheduler.schedule(first, 1))
            val firstToken = retryPendingIntent(first)
            assertTrue(scheduler.schedule(updated, 2))
            val updatedToken = retryPendingIntent(updated)
            assertNotNull(firstToken)
            assertEquals(firstToken, updatedToken)
        } finally {
            scheduler.cancel(updated)
        }
        assertNull(retryPendingIntent(first))
    }

    fun testDispatchFinishesExactlyOnceAndRoutesRetryOutcomes() {
        val parsed = WidgetActionTrigger(
            request = request("count", "dispatch", WidgetRecordAction.INCREMENT),
            retryAttempt = 0,
        )
        val retried = mutableListOf<Int>()
        var cancelled = 0
        var finished = 0
        WidgetActionReceiver.dispatch(
            trigger = parsed,
            execute = { runnable -> runnable.run() },
            write = { WidgetRecordWriteResult(WidgetRecordWriteCode.APPLIED, 1L) },
            scheduleRetry = { _, attempt -> retried += attempt; true },
            cancelRetry = { cancelled++ },
            finish = { finished++ },
        )
        assertEquals(1, cancelled)
        assertTrue(retried.isEmpty())
        assertEquals(1, finished)

        listOf(WidgetRecordWriteCode.RETRYABLE_FAILURE, WidgetRecordWriteCode.ENQUEUE_FAILED).forEach { code ->
            WidgetActionReceiver.dispatch(
                trigger = parsed,
                execute = { runnable -> runnable.run() },
                write = { WidgetRecordWriteResult(code) },
                scheduleRetry = { _, attempt -> retried += attempt; true },
                cancelRetry = { fail("retryable result must not cancel") },
                finish = { finished++ },
            )
        }
        assertEquals(listOf(1, 1), retried)
        assertEquals(3, finished)

        WidgetActionReceiver.dispatch(
            trigger = parsed,
            execute = { throw RejectedExecutionException("saturated") },
            write = { throw AssertionError("rejected task must not write") },
            scheduleRetry = { _, attempt -> retried += attempt; true },
            cancelRetry = { fail("rejected task must not cancel") },
            finish = { finished++ },
        )
        assertEquals(listOf(1, 1, 1), retried)
        assertEquals(4, finished)

        WidgetActionReceiver.dispatch(
            trigger = parsed,
            execute = { throw IllegalStateException("executor shutdown") },
            write = { throw AssertionError("failed submission must not write") },
            scheduleRetry = { _, attempt -> retried += attempt; true },
            cancelRetry = { fail("failed submission must not cancel") },
            finish = { finished++ },
        )
        assertEquals(listOf(1, 1, 1, 1), retried)
        assertEquals(5, finished)

        listOf(
            WidgetRecordWriteCode.STALE_BUSINESS_DATE,
            WidgetRecordWriteCode.INELIGIBLE,
            WidgetRecordWriteCode.PERMANENT_FAILURE,
        ).forEach { code ->
            WidgetActionReceiver.dispatch(
                trigger = parsed,
                execute = { runnable -> runnable.run() },
                write = { WidgetRecordWriteResult(code) },
                scheduleRetry = { _, _ -> fail("terminal result must not retry"); false },
                cancelRetry = { cancelled++ },
                finish = { finished++ },
            )
        }
        assertEquals(4, cancelled)
        assertEquals(8, finished)

        WidgetActionReceiver.dispatch(
            trigger = parsed.copy(retryAttempt = WidgetActionRetryScheduler.MAX_RETRY_ATTEMPTS),
            execute = { runnable -> runnable.run() },
            write = { WidgetRecordWriteResult(WidgetRecordWriteCode.RETRYABLE_FAILURE) },
            scheduleRetry = { _, attempt ->
                assertEquals(WidgetActionRetryScheduler.MAX_RETRY_ATTEMPTS + 1, attempt)
                false
            },
            cancelRetry = { cancelled++ },
            finish = { finished++ },
        )
        assertEquals(5, cancelled)
        assertEquals(9, finished)
    }

    fun testManifestReceiverIsPrivateAndExecutorHasNoQueue() {
        val component = ComponentName(targetContext, WidgetActionIdentity.RECEIVER_CLASS_NAME)
        val receiver = targetContext.packageManager.getReceiverInfoCompat(
            component,
            0,
        )
        assertFalse(receiver.exported)
        assertEquals(2, WidgetActionReceiver.executor.corePoolSize)
        assertEquals(2, WidgetActionReceiver.executor.maximumPoolSize)
        assertTrue(WidgetActionReceiver.executor.queue is java.util.concurrent.SynchronousQueue<*>)
    }

    fun testPostCommitEnqueueFailureDispatchesDuplicateReplayWithLatestGeneration() {
        val original = request("count", "enqueue-retry", WidgetRecordAction.INCREMENT)
        val scheduled = mutableListOf<WidgetRecordWriteRequest>()
        var finished = 0
        WidgetActionReceiver.dispatch(
            trigger = WidgetActionTrigger(original, retryAttempt = 0),
            execute = { runnable -> runnable.run() },
            write = {
                WidgetRecordWriter(
                    context = targetContext,
                    enqueueGeneration = { throw IllegalStateException("injected enqueue failure") },
                    refresh = {},
                ).write(original)
            },
            scheduleRetry = { request, _ -> scheduled += request; true },
            cancelRetry = { fail("enqueue failure must not cancel retry") },
            finish = { finished++ },
        )
        assertEquals(1, finished)
        assertEquals(listOf(original), scheduled)
        assertEquals(1_000L, recordValue("count"))
        assertEquals(1L, queryLong("SELECT COUNT(*) FROM habit_record_operations"))

        exec(
            "UPDATE reminder_runtime_state SET requested_generation = requested_generation + 1 " +
                "WHERE singleton_id = 1",
        )
        val expectedLatest = queryLong(
            "SELECT requested_generation FROM reminder_runtime_state WHERE singleton_id = 1",
        )
        val enqueued = mutableListOf<Long>()
        val replay = scheduled.single().copy(nowUtc = NOW_UTC + 1_000L)
        assertEquals(
            WidgetRecordWriteCode.DUPLICATE,
            WidgetRecordWriter(targetContext, enqueueGeneration = enqueued::add, refresh = {})
                .write(replay).code,
        )
        assertEquals(listOf(expectedLatest), enqueued)
        assertEquals(1_000L, recordValue("count"))
        assertEquals(1L, queryLong("SELECT COUNT(*) FROM habit_record_operations"))
    }

    fun testRealManifestReceiverRetriesCrossProcessBusyThroughPrivateAlarmExactlyOnce() {
        val identity = realtimeIdentity("count", "real-busy-retry")
        val generationBefore = queryLong(
            "SELECT requested_generation FROM reminder_runtime_state WHERE singleton_id = 1",
        )
        val marker = File(targetContext.filesDir, "database-lock-ready")
        marker.delete()
        var retryRequest: WidgetRecordWriteRequest? = null
        targetContext.startService(
            Intent(targetContext, DatabaseLockService::class.java)
                .setAction(DatabaseLockService.ACTION_ACQUIRE),
        )
        awaitCondition("cross-process database lock was not acquired") { marker.isFile }
        try {
            val sentAtUtc = System.currentTimeMillis()
            targetContext.sendBroadcast(actionIntent(identity, identity.dataUri))
            awaitCondition("production writer did not start the locked attempt", 2_000L) {
                WidgetActionReceiver.executor.activeCount > 0
            }
            awaitCondition("production writer did not finish the locked attempt", 4_000L) {
                WidgetActionReceiver.executor.activeCount == 0
            }
            assertEquals(
                0L,
                queryLong(
                    "SELECT COUNT(*) FROM habit_record_operations " +
                        "WHERE operation_id = 'real-busy-retry'",
                ),
            )
            retryRequest = awaitRetryRequest(identity, sentAtUtc)
            assertNotNull(retryPendingIntent(retryRequest))

            val lockReleaseRequestedAtUtc = System.currentTimeMillis()
            targetContext.startService(
                Intent(targetContext, DatabaseLockService::class.java)
                    .setAction(DatabaseLockService.ACTION_RELEASE),
            )
            awaitCondition("cross-process database lock was not released") { !marker.exists() }
            awaitCondition("private retry alarm did not converge after busy") {
                hasAppliedRecord(
                    operationId = "real-busy-retry",
                    habitId = "count",
                    businessDate = identity.businessDate,
                )
            }
            cancelReminderWorkAfterEnqueue()
            val appliedAtUtc = queryLong(
                "SELECT applied_at_utc FROM habit_record_operations " +
                    "WHERE operation_id = 'real-busy-retry'",
            )
            assertTrue(
                "retry must preserve the first attempt timestamp",
                appliedAtUtc in sentAtUtc..lockReleaseRequestedAtUtc,
            )
            assertTrue(
                queryLong(
                    "SELECT requested_generation FROM reminder_runtime_state WHERE singleton_id = 1",
                ) > generationBefore,
            )
            awaitCondition("successful retry did not cancel its private token") {
                retryPendingIntent(retryRequest) == null
            }
            assertEquals(
                1L,
                queryLong(
                    "SELECT COUNT(*) FROM habit_record_operations " +
                        "WHERE operation_id = 'real-busy-retry'",
                ),
            )
        } finally {
            targetContext.startService(
                Intent(targetContext, DatabaseLockService::class.java)
                    .setAction(DatabaseLockService.ACTION_RELEASE),
            )
            WidgetActionRetryScheduler(targetContext).cancel(
                retryRequest ?: retryCleanupRequest(identity),
            )
            cancelReminderWorkAfterEnqueue()
            awaitCondition("busy retry leaked a widget action worker", 5_000L) {
                WidgetActionReceiver.executor.activeCount == 0 &&
                    WidgetActionReceiver.executor.queue.isEmpty()
            }
        }
    }

    fun testSaturatedProductionExecutorRetriesManifestBroadcastWithoutQueueing() {
        val identity = realtimeIdentity("count", "real-saturated-retry")
        val releaseWorkers = CountDownLatch(1)
        val workersStarted = CountDownLatch(2)
        var retryRequest: WidgetRecordWriteRequest? = null
        try {
            repeat(2) {
                WidgetActionReceiver.executor.execute {
                    workersStarted.countDown()
                    releaseWorkers.await(15, TimeUnit.SECONDS)
                }
            }
            assertTrue(workersStarted.await(5, TimeUnit.SECONDS))
            val sentAtUtc = System.currentTimeMillis()
            targetContext.sendBroadcast(actionIntent(identity, identity.dataUri))
            retryRequest = awaitRetryRequest(identity, sentAtUtc)
            assertTrue(WidgetActionReceiver.executor.queue.isEmpty())
            assertNotNull(retryPendingIntent(retryRequest))

            releaseWorkers.countDown()
            awaitCondition("private retry alarm did not converge after executor saturation") {
                hasAppliedRecord(
                    operationId = "real-saturated-retry",
                    habitId = "count",
                    businessDate = identity.businessDate,
                )
            }
            cancelReminderWork()
            awaitCondition("saturation retry token was not cancelled") {
                retryPendingIntent(retryRequest) == null
            }
            assertEquals(1L, queryLong("SELECT COUNT(*) FROM habit_records"))
        } finally {
            releaseWorkers.countDown()
            WidgetActionRetryScheduler(targetContext).cancel(
                retryRequest ?: retryCleanupRequest(identity),
            )
            cancelReminderWork()
            awaitCondition("widget action executor leaked a worker") {
                WidgetActionReceiver.executor.activeCount == 0 &&
                    WidgetActionReceiver.executor.queue.isEmpty()
            }
        }
    }

    private fun request(
        habitId: String,
        operationId: String,
        action: WidgetRecordAction,
    ) = WidgetRecordWriteRequest(
        identity = WidgetActionIdentity(
            providerClassName = WidgetActionIdentity.TODAY_PROVIDER_CLASS_NAME,
            platformWidgetId = 101,
            habitId = habitId,
            businessDate = BUSINESS_DATE,
            recordAction = action,
            operandMilli = when (habitId) {
                "number" -> 250L
                "duration" -> 300_000L
                else -> 1_000L
            },
            operationId = operationId,
        ),
        appliedAtUtc = NOW_UTC,
        nowUtc = NOW_UTC,
        timezoneId = "UTC",
    )

    private fun retryCleanupRequest(identity: WidgetActionIdentity) = WidgetRecordWriteRequest(
        identity = identity,
        appliedAtUtc = 0L,
        nowUtc = 0L,
        timezoneId = "UTC",
    )

    private fun actionIntent(identity: WidgetActionIdentity, dataUri: String): Intent =
        Intent(WidgetActionIdentity.ACTION).apply {
            setPackage(targetContext.packageName)
            component = ComponentName(targetContext.packageName, identity.receiverClassName)
            data = android.net.Uri.parse(dataUri)
            identity.extraValues.forEach { (key, value) ->
                when (value) {
                    is String -> putExtra(key, value)
                    is Int -> putExtra(key, value)
                    is Long -> putExtra(key, value)
                    else -> fail("unsupported test extra")
                }
            }
        }

    private fun realtimeIdentity(habitId: String, operationId: String): WidgetActionIdentity {
        val nowUtc = System.currentTimeMillis()
        val timezoneId = ZoneId.systemDefault().id
        return WidgetActionIdentity(
            providerClassName = WidgetActionIdentity.TODAY_PROVIDER_CLASS_NAME,
            platformWidgetId = 101,
            habitId = habitId,
            businessDate = WidgetBusinessDate.resolve(nowUtc, timezoneId, 240L),
            recordAction = WidgetRecordAction.INCREMENT,
            operandMilli = 1_000L,
            operationId = operationId,
        )
    }

    private fun awaitRetryRequest(
        identity: WidgetActionIdentity,
        startedAtUtc: Long,
    ): WidgetRecordWriteRequest {
        var nextAppliedAtUtc = startedAtUtc
        var found: WidgetRecordWriteRequest? = null
        awaitCondition("private widget retry PendingIntent was not created") {
            val endUtc = System.currentTimeMillis()
            while (nextAppliedAtUtc <= endUtc && found == null) {
                val candidate = WidgetRecordWriteRequest(
                    identity = identity,
                    appliedAtUtc = nextAppliedAtUtc,
                    nowUtc = nextAppliedAtUtc,
                    timezoneId = ZoneId.systemDefault().id,
                )
                if (retryPendingIntent(candidate) != null) found = candidate
                nextAppliedAtUtc++
            }
            found != null
        }
        return requireNotNull(found)
    }

    private fun retryPendingIntent(request: WidgetRecordWriteRequest?): PendingIntent? {
        request ?: return null
        val scheduler = WidgetActionRetryScheduler(targetContext)
        return PendingIntent.getBroadcast(
            targetContext,
            stableRequestCode(WidgetActionRetryScheduler.retryDataUri(request)),
            scheduler.intentFor(request, 1),
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun cancelReminderWork() {
        val wrapper = WorkManagerWrapper(targetContext)
        wrapper.javaClass.getMethod("cancelByUniqueName", String::class.java)
            .invoke(wrapper, ReminderWorkEnqueuer.UNIQUE_WORK_NAME)
    }

    private fun cancelReminderWorkAfterEnqueue() {
        val wrapper = WorkManagerWrapper(targetContext)
        awaitCondition("committed widget action did not enqueue reminder reconciliation", 2_000L) {
            runCatching {
                val future = wrapper.javaClass.getMethod(
                    "getWorkInfoByUniqueName",
                    String::class.java,
                ).invoke(wrapper, ReminderWorkEnqueuer.UNIQUE_WORK_NAME) as Future<*>
                val work = future.get(250L, TimeUnit.MILLISECONDS)
                (work as? List<*>)?.isNotEmpty() == true
            }.getOrDefault(false)
        }
        cancelReminderWork()
    }

    private fun awaitCondition(
        message: String,
        timeoutMillis: Long = 15_000L,
        condition: () -> Boolean,
    ) {
        val deadline = SystemClock.elapsedRealtime() + timeoutMillis
        do {
            if (condition()) return
            Thread.sleep(50L)
        } while (SystemClock.elapsedRealtime() < deadline)
        fail(message)
    }

    private fun installRecordFixture() {
        exec("DELETE FROM habit_record_operations")
        exec("DELETE FROM habit_records")
        exec("DELETE FROM habit_pauses")
        exec("DELETE FROM habit_schedule_versions")
        exec("DELETE FROM habits")
        exec("UPDATE app_settings SET value_json = '240' WHERE key = 'rollover_minute'")
        insertHabit("boolean", "boolean", 1_000L, 1_000L)
        insertHabit("count", "count", 2_000L, 1_000L)
        insertHabit("number", "number", 200L, 250L)
        insertHabit("duration", "duration", 600_000L, 300_000L)
    }

    private fun insertHabit(id: String, type: String, target: Long, step: Long) {
        exec(
            "INSERT INTO habits (id,name,record_type,unit,target_value_milli,widget_step_milli," +
                "color_token,sort_order,status,starts_on,created_at_utc,updated_at_utc) " +
                "VALUES ('$id','$id','$type','unit',$target,$step,'green',0,'active','2026-08-01',0,0)",
        )
        exec(
            "INSERT INTO habit_schedule_versions (id,habit_id,kind,weekdays_mask," +
                "weekly_target_days,daily_target_value_milli,effective_from,effective_until,created_at_utc) " +
                "VALUES ('schedule-$id','$id','weekdays',127,7,$target,'2026-08-01',NULL,0)",
        )
    }

    private fun insertRecord(habitId: String, value: Long, complete: Boolean) {
        exec(
            "INSERT INTO habit_records (habit_id,business_date,value_milli,is_complete,timezone_id," +
                "utc_offset_minutes,created_at_utc,updated_at_utc,write_source) VALUES " +
                "('$habitId','$BUSINESS_DATE',$value,${if (complete) 1 else 0},'UTC',0,0,0,'app')",
        )
    }

    private fun assertRecord(habitId: String, value: Long, complete: Boolean) {
        readable().use { database ->
            database.rawQuery(
                "SELECT value_milli,is_complete,write_source FROM habit_records " +
                    "WHERE habit_id=? AND business_date=?",
                arrayOf(habitId, BUSINESS_DATE),
            ).use { cursor ->
                assertTrue(cursor.moveToFirst())
                assertEquals(value, cursor.getLong(0))
                assertEquals(if (complete) 1L else 0L, cursor.getLong(1))
                assertEquals("widget", cursor.getString(2))
            }
        }
    }

    private fun recordValue(
        habitId: String,
        businessDate: String = BUSINESS_DATE,
    ): Long = readable().use { database ->
        database.rawQuery(
            "SELECT COALESCE((SELECT value_milli FROM habit_records WHERE habit_id=? AND business_date=?),0)",
            arrayOf(habitId, businessDate),
        ).use { cursor -> cursor.moveToFirst(); cursor.getLong(0) }
    }

    private fun hasAppliedRecord(
        operationId: String,
        habitId: String,
        businessDate: String,
    ): Boolean = try {
        queryLong(
            "SELECT COUNT(*) FROM habit_record_operations WHERE operation_id = '$operationId'",
        ) == 1L && recordValue(habitId, businessDate) == 1_000L
    } catch (error: SQLException) {
        val detail = error.message.orEmpty().lowercase()
        if ("database is locked" in detail || "database table is locked" in detail ||
            "sqlite_busy" in detail || "sqlite_locked" in detail
        ) {
            false
        } else {
            throw error
        }
    }

    private fun queryLong(sql: String): Long = readable().use { database ->
        database.rawQuery(sql, null).use { cursor -> cursor.moveToFirst(); cursor.getLong(0) }
    }

    private fun queryString(sql: String): String = readable().use { database ->
        database.rawQuery(sql, null).use { cursor -> cursor.moveToFirst(); cursor.getString(0) }
    }

    private fun exec(sql: String) {
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READWRITE).use {
            it.execSQL("PRAGMA foreign_keys = ON")
            it.execSQL(sql)
        }
    }

    private fun readable(): SQLiteDatabase =
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READONLY)

    private fun installFixture(name: String) {
        databaseFile.parentFile?.mkdirs()
        targetContext.assets.open(name).use { input -> databaseFile.outputStream().use(input::copyTo) }
    }

    private fun deleteDatabaseAndSidecars() {
        listOf("", "-journal", "-wal", "-shm").forEach { File(databaseFile.path + it).delete() }
    }

    companion object {
        private const val NOW_UTC = 1_786_420_800_000L
        private const val BUSINESS_DATE = "2026-08-11"
    }
}
