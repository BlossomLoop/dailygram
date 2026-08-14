package com.dailygram.reminder.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetHost
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.database.sqlite.SQLiteDatabaseLockedException
import com.dailygram.reminder.storage.DailygramSqliteDatabase as SQLiteDatabase
import android.test.InstrumentationTestCase
import android.os.SystemClock
import com.dailygram.reminder.storage.DatabaseContract
import com.dailygram.reminder.getReceiverInfoCompat
import com.dailygram.reminder.withAppWidgetBindPermissionCompat
import java.io.File
import java.io.FileInputStream
import java.time.Instant
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger
import java.util.concurrent.atomic.AtomicReference
import org.json.JSONArray

@Suppress("DEPRECATION")
class WidgetRefreshCoordinatorTest : InstrumentationTestCase() {
    private val targetContext get() = instrumentation.targetContext
    private val databaseFile get() = DatabaseContract.databaseFile(targetContext)

    override fun setUp() {
        super.setUp()
        deleteDatabaseAndSidecars()
        clearDiagnostics()
        installFixture()
    }

    override fun tearDown() {
        try {
            WidgetRefreshRetryScheduler(targetContext).cancel()
            WidgetDayRolloverScheduler(targetContext).cancel()
            clearDiagnostics()
            deleteDatabaseAndSidecars()
        } finally {
            super.tearDown()
        }
    }

    fun testBatchSnapshotUsesOneConnectionAndDeduplicatesSharedProjections() {
        insertSecondActiveHabit()
        val gateway = WidgetDatabaseGateway(targetContext)
        gateway.upsertBinding(501, WidgetKind.TODAY_LIST, null, WidgetSizeClass.MEDIUM, NOW)
        gateway.upsertBinding(502, WidgetKind.TODAY_LIST, null, WidgetSizeClass.LARGE, NOW + 1)
        gateway.upsertBinding(
            503,
            WidgetKind.SINGLE_HABIT,
            "fixture-habit",
            WidgetSizeClass.MEDIUM,
            NOW + 2,
        )
        gateway.upsertBinding(
            504,
            WidgetKind.SINGLE_HABIT,
            "fixture-habit-2",
            WidgetSizeClass.LARGE,
            NOW + 3,
        )
        val databaseIdentities = mutableSetOf<Int>()
        val operations = mutableListOf<String>()
        val observed = WidgetDatabaseGateway(targetContext) { operation, database ->
            operations += operation
            databaseIdentities += System.identityHashCode(database)
        }

        val result = observed.readRefreshSnapshot(
            liveKinds = mapOf(
                501 to WidgetKind.TODAY_LIST,
                502 to WidgetKind.TODAY_LIST,
                503 to WidgetKind.SINGLE_HABIT,
                504 to WidgetKind.SINGLE_HABIT,
            ),
            nowUtcMillis = NOW,
            timezoneId = "UTC",
        )

        assertTrue(result.toString(), result is WidgetRefreshSnapshotResult.Success)
        result as WidgetRefreshSnapshotResult.Success
        assertEquals(setOf(501, 502, 503, 504), result.projections.keys)
        assertEquals(1, databaseIdentities.size)
        assertEquals(
            listOf(
                "read_widget_refresh_bindings",
                "read_widget_refresh_rollover_setting",
                "read_widget_refresh_today_habits",
                "read_widget_refresh_today_schedule_versions",
                "read_widget_refresh_today_pauses",
                "read_widget_refresh_today_records",
                "read_widget_refresh_reminder_configs",
                "read_widget_refresh_reminder_times",
                "read_widget_refresh_week_records_batch",
                "read_widget_refresh_week_schedule_versions_batch",
                "read_widget_refresh_week_pauses_batch",
            ),
            operations,
        )
    }

    fun testBatchSnapshotUsesOneReadTransactionAcrossAllQueries() {
        val gateway = WidgetDatabaseGateway(targetContext)
        gateway.upsertBinding(505, WidgetKind.TODAY_LIST, null, WidgetSizeClass.MEDIUM, NOW)
        var changedAfterSnapshotStarted = false
        val observed = WidgetDatabaseGateway(targetContext) { operation, _ ->
            if (operation == "read_widget_refresh_rollover_setting" &&
                !changedAfterSnapshotStarted
            ) {
                changedAfterSnapshotStarted = true
                SQLiteDatabase.openDatabase(
                    databaseFile.path,
                    null,
                    SQLiteDatabase.OPEN_READWRITE,
                ).use { database ->
                    database.execSQL(
                        "UPDATE app_settings SET value_json = '360' " +
                            "WHERE key = 'rollover_minute'",
                    )
                }
            }
        }

        val result = observed.readRefreshSnapshot(
            liveKinds = mapOf(505 to WidgetKind.TODAY_LIST),
            nowUtcMillis = NOW,
            timezoneId = "UTC",
        )

        assertTrue(result is WidgetRefreshSnapshotResult.Success)
        result as WidgetRefreshSnapshotResult.Success
        assertTrue(changedAfterSnapshotStarted)
        assertEquals(0L, result.rolloverMinute)
    }

    fun testBatchSnapshotKeepsFiveHundredDistinctActiveAndSingleHabitsInOneBatch() {
        insertAdditionalActiveHabits(499)
        val habitIds = listOf("fixture-habit") +
            (0 until 499).map { "overflow-habit-$it" }
        insertSingleBindings(habitIds)
        val operations = mutableListOf<String>()
        val gateway = WidgetDatabaseGateway(targetContext) { operation, _ ->
            operations += operation
        }
        val liveKinds = linkedMapOf(900 to WidgetKind.TODAY_LIST).apply {
            habitIds.forEachIndexed { index, _ ->
                put(1_000 + index, WidgetKind.SINGLE_HABIT)
            }
        }

        val result = gateway.readRefreshSnapshot(liveKinds, NOW, "UTC")

        assertTrue(result is WidgetRefreshSnapshotResult.Success)
        result as WidgetRefreshSnapshotResult.Success
        assertEquals(501, result.projections.size)
        val today = result.projections.getValue(900) as WidgetProjectionResult.Today
        assertEquals(500L, today.projection.total)
        assertEquals(
            500,
            result.projections.values.count { it is WidgetProjectionResult.SingleHabit },
        )
        listOf(
            "read_widget_refresh_week_records_batch",
            "read_widget_refresh_week_schedule_versions_batch",
            "read_widget_refresh_week_pauses_batch",
        ).forEach { operation -> assertEquals(operation, 1, operations.count { it == operation }) }
    }

    fun testRefreshHabitIdsJsonRejectsWrongShapeDuplicatesAndOverflow() {
        assertEquals(
            listOf("alpha", "beta"),
            WidgetRefreshHabitIdsJson.decodeForTests("[\"alpha\",\"beta\"]"),
        )
        assertEquals(
            500,
            WidgetRefreshHabitIdsJson.decodeForTests(
                JSONArray((0 until 500).map { "habit-$it" }).toString(),
            ).size,
        )
        listOf(
            "[]",
            "[\"alpha\",\"alpha\"]",
            "[\"alpha\",1]",
            "{\"values\":[\"alpha\"],\"extra\":true}",
            JSONArray((0..500).map { "habit-$it" }).toString(),
        ).forEach { raw ->
            assertTrue(raw, runCatching { WidgetRefreshHabitIdsJson.decodeForTests(raw) }.isFailure)
        }
    }

    fun testSystemParserAcceptsOnlyFrozenActionSpecificShapes() {
        val userHandle = "android.intent.extra.user_handle"
        val accepted = listOf(
            Intent(Intent.ACTION_BOOT_COMPLETED).putExtra(userHandle, 0) to
                WidgetSystemEvent.BOOT,
            Intent(Intent.ACTION_MY_PACKAGE_REPLACED).putExtra(userHandle, 0) to
                WidgetSystemEvent.PACKAGE_REPLACED,
            Intent(Intent.ACTION_TIME_CHANGED) to WidgetSystemEvent.TIME_CHANGED,
            Intent(Intent.ACTION_TIMEZONE_CHANGED).putExtra(
                Intent.EXTRA_TIMEZONE,
                "Asia/Shanghai",
            ) to WidgetSystemEvent.TIMEZONE_CHANGED,
        )
        accepted.forEach { (intent, event) ->
            assertEquals(event, WidgetSystemEventReceiver.parseIntent(intent))
        }
        assertNull(WidgetSystemEventReceiver.parseIntent(Intent(Intent.ACTION_TIMEZONE_CHANGED)))
        assertNull(
            WidgetSystemEventReceiver.parseIntent(
                Intent(Intent.ACTION_BOOT_COMPLETED).putExtra("unexpected", true),
            ),
        )
        assertNull(
            WidgetSystemEventReceiver.parseIntent(
                Intent(Intent.ACTION_TIME_CHANGED).setData(
                    android.net.Uri.parse("dailygram://unexpected"),
                ),
            ),
        )
    }

    fun testGlobalRetryUsesOneStrictExplicitAlarmIdentityAcrossAttempts() {
        val scheduler = WidgetRefreshRetryScheduler(targetContext)
        val first = scheduler.intentFor(1)
        val third = scheduler.intentFor(3)
        assertEquals(first.action, third.action)
        assertEquals(first.component, third.component)
        assertEquals(first.data, third.data)
        assertEquals(targetContext.packageName, first.`package`)
        assertEquals(
            ComponentName(targetContext, WidgetRefreshRetryReceiver::class.java),
            first.component,
        )
        assertEquals(1, WidgetRefreshRetryReceiver.parseIntent(targetContext, first))
        assertEquals(3, WidgetRefreshRetryReceiver.parseIntent(targetContext, third))
        assertNull(
            WidgetRefreshRetryReceiver.parseIntent(
                targetContext,
                Intent(first).putExtra("unexpected", true),
            ),
        )

        assertTrue(scheduler.schedule(1))
        assertTrue(scheduler.schedule(3))
        assertNotNull(
            PendingIntent.getBroadcast(
                targetContext,
                WidgetRefreshRetryScheduler.REQUEST_CODE,
                third,
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
            ),
        )
    }

    fun testDayRolloverUsesOneFixedPrivateAlarmAndDstSafeNextBoundary() {
        val scheduler = WidgetDayRolloverScheduler(targetContext)
        val springNow = Instant.parse("2026-03-08T06:30:00Z").toEpochMilli()
        val springBoundary = scheduler.nextTriggerAtUtc(
            nowUtc = springNow,
            timezoneId = "America/New_York",
            rolloverMinute = 150L,
        )
        assertEquals(
            Instant.parse("2026-03-08T07:00:00Z").toEpochMilli(),
            springBoundary,
        )
        assertTrue(scheduler.schedule(springNow, "America/New_York", 150L))
        val intent = scheduler.intent()
        val firstPendingIntent = PendingIntent.getBroadcast(
            targetContext,
            WidgetDayRolloverScheduler.REQUEST_CODE,
            intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
        )
        assertNotNull(firstPendingIntent)
        assertTrue(
            scheduler.schedule(
                Instant.parse("2026-03-08T08:00:00Z").toEpochMilli(),
                "America/New_York",
                150L,
            ),
        )
        assertEquals(
            ComponentName(targetContext, WidgetDayRolloverReceiver::class.java),
            intent.component,
        )
        assertEquals(targetContext.packageName, intent.`package`)
        assertTrue(WidgetDayRolloverReceiver.accepts(targetContext, intent))
        assertFalse(
            WidgetDayRolloverReceiver.accepts(
                targetContext,
                Intent(intent).putExtra("unexpected", true),
            ),
        )
        assertEquals(
            firstPendingIntent,
            PendingIntent.getBroadcast(
                targetContext,
                WidgetDayRolloverScheduler.REQUEST_CODE,
                intent,
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
            ),
        )

        val fallBackNow = Instant.parse("2026-11-01T05:45:00Z").toEpochMilli()
        assertEquals(
            Instant.parse("2026-11-01T06:30:00Z").toEpochMilli(),
            scheduler.nextTriggerAtUtc(
                nowUtc = fallBackNow,
                timezoneId = "America/New_York",
                rolloverMinute = 90L,
            ),
        )
    }

    fun testInFlightRequestsCompleteByGenerationAndFinishExactlyOnce() {
        val tasks = mutableListOf<Runnable>()
        var refreshes = 0
        val completions = mutableListOf<Pair<Int, WidgetRefreshResultCode>>()
        val finishes = mutableListOf<Int>()
        lateinit var merger: WidgetRefreshRequestMerger<Int>
        merger = WidgetRefreshRequestMerger(
            execute = { tasks += it },
            refresh = { request ->
                refreshes++
                if (request == 1) {
                    merger.request(
                        payload = 2,
                        complete = { completions += 2 to it },
                        finish = { finishes += 2 },
                    )
                }
                WidgetRefreshResultCode.SUCCESS
            },
            rejected = { WidgetRefreshResultCode.DATABASE_BUSY },
        )

        merger.request(
            1,
            complete = { completions += 1 to it },
            finish = { finishes += 1 },
        )

        assertEquals(1, tasks.size)
        tasks.removeAt(0).run()
        assertEquals(listOf(1), finishes)
        assertEquals(1, tasks.size)
        tasks.removeAt(0).run()
        assertEquals(2, refreshes)
        assertEquals(setOf(1, 2), completions.map { it.first }.toSet())
        assertTrue(completions.all { it.second == WidgetRefreshResultCode.SUCCESS })
        assertEquals(listOf(1, 2), finishes)
    }

    fun testInFlightRequestCallbacksAreHardBoundedAndOverflowFinishesImmediately() {
        val tasks = mutableListOf<Runnable>()
        val finishes = mutableListOf<Int>()
        val completions = mutableListOf<Pair<Int, WidgetRefreshResultCode>>()
        val merger = WidgetRefreshRequestMerger<Int>(
            execute = { tasks += it },
            refresh = { WidgetRefreshResultCode.SUCCESS },
            rejected = { WidgetRefreshResultCode.DATABASE_BUSY },
            maxPendingCallbacks = 2,
        )

        (1..3).forEach { request ->
            merger.request(
                request,
                complete = { completions += request to it },
                finish = { finishes += request },
            )
        }

        assertEquals(2, merger.pendingCallbackCountForTests())
        assertEquals(listOf(3), finishes)
        assertEquals(listOf(3 to WidgetRefreshResultCode.DATABASE_BUSY), completions)
        tasks.single().run()
        assertEquals(listOf(1, 2, 3), finishes.sorted())
    }

    fun testAsyncRequestDeadlineFinishesOnceAndLateRoundCannotRedeliver() {
        val refreshEntered = CountDownLatch(1)
        val releaseRefresh = CountDownLatch(1)
        val deadlineDelivered = CountDownLatch(1)
        val completionCount = AtomicInteger()
        val finishCount = AtomicInteger()
        val rejectedCount = AtomicInteger()
        val result = AtomicReference<WidgetRefreshResultCode>()
        val merger = WidgetRefreshRequestMerger<Int>(
            execute = { runnable -> Thread(runnable, "widget-refresh-deadline-test").start() },
            refresh = {
                refreshEntered.countDown()
                assertTrue(releaseRefresh.await(5, TimeUnit.SECONDS))
                WidgetRefreshResultCode.SUCCESS
            },
            rejected = {
                rejectedCount.incrementAndGet()
                WidgetRefreshResultCode.DATABASE_BUSY
            },
            callbackDeadlineMillis = 100L,
        )

        merger.request(
            payload = 1,
            complete = { code ->
                result.set(code)
                completionCount.incrementAndGet()
            },
            finish = {
                finishCount.incrementAndGet()
                deadlineDelivered.countDown()
            },
        )

        assertTrue(refreshEntered.await(2, TimeUnit.SECONDS))
        assertTrue(deadlineDelivered.await(2, TimeUnit.SECONDS))
        assertEquals(WidgetRefreshResultCode.DATABASE_BUSY, result.get())
        assertEquals(1, completionCount.get())
        assertEquals(1, finishCount.get())
        assertEquals(1, rejectedCount.get())
        assertEquals(0, merger.pendingCallbackCountForTests())

        releaseRefresh.countDown()
        SystemClock.sleep(200L)
        assertEquals(1, completionCount.get())
        assertEquals(1, finishCount.get())
        assertEquals(1, rejectedCount.get())
    }

    fun testExhaustedAsyncDeadlineCannotCancelRetryRequiredByAnotherCallback() {
        val scheduler = WidgetRefreshRetryScheduler(targetContext)
        scheduler.cancel()
        val refreshEntered = CountDownLatch(1)
        val releaseRefresh = CountDownLatch(1)
        val finished = CountDownLatch(2)
        val merger = WidgetRefreshRequestMerger<Int>(
            execute = { runnable -> Thread(runnable, "widget-refresh-mixed-attempt-test").start() },
            refresh = {
                refreshEntered.countDown()
                assertTrue(releaseRefresh.await(5, TimeUnit.SECONDS))
                WidgetRefreshResultCode.SUCCESS
            },
            rejected = { attempt ->
                scheduler.scheduleAfterFailure(attempt)
                WidgetRefreshResultCode.DATABASE_BUSY
            },
            callbackDeadlineMillis = 100L,
        )

        merger.request(0, complete = {}, finish = finished::countDown)
        assertTrue(refreshEntered.await(2, TimeUnit.SECONDS))
        merger.request(WidgetRefreshRetryScheduler.MAX_ATTEMPTS, {}, finished::countDown)

        assertTrue(finished.await(2, TimeUnit.SECONDS))
        assertNotNull(
            PendingIntent.getBroadcast(
                targetContext,
                WidgetRefreshRetryScheduler.REQUEST_CODE,
                scheduler.intentFor(1),
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
            ),
        )
        releaseRefresh.countDown()
    }

    fun testOlderSuccessfulRoundCannotCancelNewerTimedOutCallbackRetry() {
        val scheduler = WidgetRefreshRetryScheduler(targetContext)
        scheduler.cancel()
        val refreshEntered = CountDownLatch(1)
        val releaseRefresh = CountDownLatch(1)
        val olderFinished = CountDownLatch(1)
        val newerFinished = CountDownLatch(1)
        val deadlineIndex = AtomicInteger()
        val merger = WidgetRefreshRequestMerger<Int>(
            execute = { runnable -> Thread(runnable, "widget-refresh-generation-test").start() },
            refresh = {
                val ownedGeneration = scheduler.captureGeneration()
                refreshEntered.countDown()
                assertTrue(releaseRefresh.await(5, TimeUnit.SECONDS))
                scheduler.cancelIfGeneration(ownedGeneration)
                WidgetRefreshResultCode.SUCCESS
            },
            rejected = {
                scheduler.scheduleAfterFailure(0)
                WidgetRefreshResultCode.DATABASE_BUSY
            },
            callbackDeadlineMillis = 100L,
            scheduleDeadline = { task, delayMillis ->
                val cancelled = AtomicBoolean(false)
                if (deadlineIndex.incrementAndGet() > 1) {
                    Thread(
                        {
                            SystemClock.sleep(delayMillis)
                            if (!cancelled.get()) task.run()
                        },
                        "widget-refresh-newer-deadline-test",
                    ).start()
                }
                WidgetRefreshDeadline { cancelled.set(true) }
            },
        )

        merger.request(0, complete = {}, finish = olderFinished::countDown)
        assertTrue(refreshEntered.await(2, TimeUnit.SECONDS))
        merger.request(0, complete = {}, finish = newerFinished::countDown)

        assertTrue(newerFinished.await(2, TimeUnit.SECONDS))
        releaseRefresh.countDown()
        assertTrue(olderFinished.await(2, TimeUnit.SECONDS))
        assertNotNull(
            PendingIntent.getBroadcast(
                targetContext,
                WidgetRefreshRetryScheduler.REQUEST_CODE,
                scheduler.intentFor(1),
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
            ),
        )
    }

    fun testAllCoordinatorEntryPointsShareOneSerialExecutionBoundary() {
        val firstEntered = CountDownLatch(1)
        val releaseFirst = CountDownLatch(1)
        val secondEntered = CountDownLatch(1)
        val first = WidgetRefreshCoordinator(
            targetContext,
            WidgetDatabaseGateway(targetContext) { operation, _ ->
                if (operation == "read_widget_refresh_bindings") {
                    firstEntered.countDown()
                    assertTrue(releaseFirst.await(5, TimeUnit.SECONDS))
                }
            },
        )
        val second = WidgetRefreshCoordinator(
            targetContext,
            WidgetDatabaseGateway(targetContext) { operation, _ ->
                if (operation == "read_widget_refresh_bindings") secondEntered.countDown()
            },
        )
        val firstThread = Thread { first.refreshNow(NOW, "UTC") }
        val secondThread = Thread { second.refreshNow(NOW + 1, "UTC") }

        firstThread.start()
        assertTrue(firstEntered.await(5, TimeUnit.SECONDS))
        secondThread.start()
        assertFalse(secondEntered.await(250, TimeUnit.MILLISECONDS))
        releaseFirst.countDown()
        firstThread.join(5_000L)
        secondThread.join(5_000L)
        assertFalse(firstThread.isAlive)
        assertFalse(secondThread.isAlive)
        assertEquals(0L, secondEntered.count)
    }

    fun testBlockingAwaitHasDeadlineAndLateRoundCannotChangeReturnedResult() {
        val started = CountDownLatch(1)
        val release = CountDownLatch(1)
        val finished = CountDownLatch(1)
        var rejections = 0

        val result = WidgetRefreshCoordinator.runSerialForTests(
            timeoutMillis = 100L,
            rejected = {
                rejections++
                WidgetRefreshResultCode.DATABASE_BUSY
            },
        ) {
            started.countDown()
            release.await(5, TimeUnit.SECONDS)
            finished.countDown()
            WidgetRefreshResultCode.SUCCESS
        }

        assertEquals(0L, started.count)
        assertEquals(WidgetRefreshResultCode.DATABASE_BUSY, result)
        assertEquals(1, rejections)
        assertEquals(1L, finished.count)
        release.countDown()
        assertTrue(finished.await(5, TimeUnit.SECONDS))
        assertEquals(WidgetRefreshResultCode.DATABASE_BUSY, result)
        assertEquals(1, rejections)
    }

    fun testSuccessfulRefreshCancelsDayAlarmWhenNoWidgetsAreLive() {
        val scheduler = WidgetDayRolloverScheduler(targetContext)
        assertTrue(scheduler.schedule(NOW, "UTC", 240L))
        assertNotNull(
            PendingIntent.getBroadcast(
                targetContext,
                WidgetDayRolloverScheduler.REQUEST_CODE,
                scheduler.intent(),
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
            ),
        )

        assertEquals(
            WidgetRefreshResultCode.SUCCESS,
            WidgetRefreshCoordinator(targetContext).refreshNow(NOW, "UTC"),
        )
        assertNull(
            PendingIntent.getBroadcast(
                targetContext,
                WidgetDayRolloverScheduler.REQUEST_CODE,
                scheduler.intent(),
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
            ),
        )
    }

    fun testGlobalCoordinatorClosesFailuresAndPreservesDatabaseBytes() {
        val busy = WidgetRefreshCoordinator(
            targetContext,
            WidgetDatabaseGateway(targetContext) { operation, _ ->
                if (operation == "read_widget_refresh_bindings") {
                    throw SQLiteDatabaseLockedException("injected global busy")
                }
            },
        ).refreshNow(NOW, "UTC")
        assertEquals(WidgetRefreshResultCode.DATABASE_BUSY, busy)
        assertEquals(WidgetRefreshResultCode.DATABASE_BUSY, WidgetDiagnosticsStore(targetContext).read().lastResult)

        listOf(
            "future_schema.sqlite" to WidgetRefreshResultCode.UPGRADE_REQUIRED,
            null to WidgetRefreshResultCode.ERROR,
        ).forEach { (fixture, expected) ->
            deleteDatabaseAndSidecars()
            if (fixture == null) {
                databaseFile.parentFile?.mkdirs()
                databaseFile.writeBytes("corrupt-main-database".toByteArray())
            } else {
                targetContext.assets.open(fixture).use { input ->
                    databaseFile.outputStream().use(input::copyTo)
                }
            }
            val before = databaseFile.readBytes()
            val result = WidgetRefreshCoordinator(targetContext).refreshNow(NOW, "UTC")
            assertEquals(fixture, expected, result)
            assertTrue(fixture, before.contentEquals(databaseFile.readBytes()))
        }

        deleteDatabaseAndSidecars()
        assertEquals(
            WidgetRefreshResultCode.DATABASE_MISSING,
            WidgetRefreshCoordinator(targetContext).refreshNow(NOW, "UTC"),
        )
        assertFalse(databaseFile.exists())
    }

    fun testGlobalCoordinatorSchedulesExactCleanupDebtWhenDeletedBindingIsBusy() {
        val gateway = WidgetDatabaseGateway(targetContext)
        gateway.upsertBinding(
            701,
            WidgetKind.SINGLE_HABIT,
            "fixture-habit",
            WidgetSizeClass.MEDIUM,
            NOW,
        )
        val identity = WidgetBindingDeleteIdentity(
            701,
            WidgetKind.SINGLE_HABIT,
            NOW + 1,
        )
        val busyGateway = WidgetDatabaseGateway(targetContext) { operation, _ ->
            if (operation == "delete_widget_binding") {
                throw SQLiteDatabaseLockedException("injected onDeleted cleanup busy")
            }
        }

        assertEquals(
            WidgetRefreshResultCode.SUCCESS,
            WidgetRefreshCoordinator(targetContext, busyGateway).refreshNow(NOW + 2, "UTC"),
        )
        assertTrue(WidgetBindingCleanupRetryScheduler(targetContext).isPending(identity))
        assertEquals(
            listOf(701),
            (gateway.readBindings() as WidgetBindingsResult.Success)
                .bindings.map { it.platformWidgetId },
        )

        assertEquals(WidgetBindingMutationResult.APPLIED, gateway.deleteBinding(identity))
        WidgetBindingCleanupRetryScheduler(targetContext).cancel(identity)
        assertEquals(
            WidgetRefreshResultCode.SUCCESS,
            WidgetRefreshCoordinator(targetContext).refreshNow(NOW + 3, "UTC"),
        )
        assertTrue((gateway.readBindings() as WidgetBindingsResult.Success).bindings.isEmpty())
    }

    fun testFutureSchemaRecoveryReconcilesLiveTodayBindingOnNextGlobalRefresh() {
        withBoundWidget(TodayWidgetProvider::class.java) { _, widgetId ->
            awaitDiagnostics { it.lastResult == WidgetRefreshResultCode.SUCCESS }
            deleteDatabaseAndSidecars()
            targetContext.assets.open("future_schema.sqlite").use { input ->
                databaseFile.outputStream().use(input::copyTo)
            }
            val futureBytes = databaseFile.readBytes()

            assertEquals(
                WidgetRefreshResultCode.UPGRADE_REQUIRED,
                WidgetRefreshCoordinator.refreshBlocking(targetContext),
            )
            assertTrue(futureBytes.contentEquals(databaseFile.readBytes()))

            deleteDatabaseAndSidecars()
            installFixture()
            assertEquals(
                WidgetRefreshResultCode.SUCCESS,
                WidgetRefreshCoordinator.refreshBlocking(targetContext),
            )
            val binding = (WidgetDatabaseGateway(targetContext).readBindings()
                as WidgetBindingsResult.Success).bindings.single()
            assertEquals(widgetId, binding.platformWidgetId)
            assertEquals(WidgetKind.TODAY_LIST, binding.kind)
            assertNull(binding.habitId)
        }
    }

    fun testOldCleanupIdentityCannotDeleteReusedLiveTodayBinding() {
        withBoundWidget(TodayWidgetProvider::class.java) { _, widgetId ->
            awaitDiagnostics { it.lastResult == WidgetRefreshResultCode.SUCCESS }
            val gateway = WidgetDatabaseGateway(targetContext)
            gateway.upsertBinding(
                widgetId,
                WidgetKind.SINGLE_HABIT,
                "fixture-habit",
                WidgetSizeClass.MEDIUM,
                NOW,
            )
            val oldBinding = (gateway.readBindings() as WidgetBindingsResult.Success).bindings
                .single { it.platformWidgetId == widgetId }
            val oldIdentity = WidgetBindingDeleteIdentity(
                widgetId,
                WidgetKind.SINGLE_HABIT,
                oldBinding.updatedAtUtc,
            )
            val busyGateway = WidgetDatabaseGateway(targetContext) { operation, _ ->
                if (operation == "delete_widget_binding") {
                    throw SQLiteDatabaseLockedException("injected reused-id cleanup busy")
                }
            }

            assertEquals(
                WidgetRefreshResultCode.DATABASE_BUSY,
                WidgetRefreshCoordinator(targetContext, busyGateway).refreshNow(NOW + 2, "UTC"),
            )
            assertTrue(WidgetBindingCleanupRetryScheduler(targetContext).isPending(oldIdentity))

            gateway.upsertBinding(
                widgetId,
                WidgetKind.TODAY_LIST,
                null,
                WidgetSizeClass.MEDIUM,
                NOW + 3,
            )
            assertEquals(WidgetBindingMutationResult.NOT_FOUND, gateway.deleteBinding(oldIdentity))
            WidgetBindingCleanupRetryScheduler(targetContext).cancel(oldIdentity)
            assertEquals(
                WidgetRefreshResultCode.SUCCESS,
                WidgetRefreshCoordinator(targetContext).refreshNow(NOW + 4, "UTC"),
            )
            val current = (gateway.readBindings() as WidgetBindingsResult.Success).bindings.single()
            assertEquals(widgetId, current.platformWidgetId)
            assertEquals(WidgetKind.TODAY_LIST, current.kind)
            assertTrue(current.updatedAtUtc > oldIdentity.updatedAtUtc)
        }
    }

    fun testRefreshSnapshotAuthorityOverflowClosesErrorWithoutRetry() {
        withBoundWidget(TodayWidgetProvider::class.java) { _, _ ->
            awaitDiagnostics { it.lastResult == WidgetRefreshResultCode.SUCCESS }
            insertAdditionalActiveHabits(500)
            WidgetRefreshRetryScheduler(targetContext).cancel()

            assertEquals(
                WidgetRefreshResultCode.ERROR,
                WidgetRefreshCoordinator.refreshBlocking(targetContext),
            )
            assertEquals(
                WidgetRefreshResultCode.ERROR,
                WidgetDiagnosticsStore(targetContext).read().lastResult,
            )
            val retry = WidgetRefreshRetryScheduler(targetContext).intentFor(1)
            assertNull(
                PendingIntent.getBroadcast(
                    targetContext,
                    WidgetRefreshRetryScheduler.REQUEST_CODE,
                    retry,
                    PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
                ),
            )
        }
    }

    fun testProviderLifecycleRoutesThroughGlobalCoordinatorAndDiagnostics() {
        withBoundWidget(TodayWidgetProvider::class.java) { manager, widgetId ->
            val options = android.os.Bundle().apply {
                putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 300)
                putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 220)
            }
            manager.updateAppWidgetOptions(widgetId, options)
            awaitDiagnostics { snapshot ->
                snapshot.lastResult == WidgetRefreshResultCode.SUCCESS &&
                    snapshot.liveTodayCount == 1 &&
                    snapshot.configuredCount == 1
            }
        }
    }

    fun testManifestSystemReceiverAcceptsRealTimezoneActionAndReschedulesRollover() {
        assertManifestSystemActionRefreshesAndReschedules(
            "-a ${Intent.ACTION_TIMEZONE_CHANGED} " +
                "--es ${Intent.EXTRA_TIMEZONE} Asia/Shanghai",
        )
    }

    fun testManifestSystemReceiverAcceptsRealTimeActionAndReschedulesRollover() {
        assertManifestSystemActionRefreshesAndReschedules(
            "-a ${Intent.ACTION_TIME_CHANGED} " +
                "--ei android.intent.extra.TIME_PREF_24_HOUR_FORMAT 1",
        )
    }

    fun testManifestSystemReceiverAcceptsRealBootActionAndReschedulesRollover() {
        assertManifestSystemActionRefreshesAndReschedules(
            "-a ${Intent.ACTION_BOOT_COMPLETED} " +
                "--ei android.intent.extra.user_handle 0",
        )
    }

    private fun assertManifestSystemActionRefreshesAndReschedules(arguments: String) {
        val systemInfo = targetContext.packageManager.getReceiverInfoCompat(
            ComponentName(targetContext, WidgetSystemEventReceiver::class.java),
        )
        assertTrue(systemInfo.exported)
        val rolloverInfo = targetContext.packageManager.getReceiverInfoCompat(
            ComponentName(targetContext, WidgetDayRolloverReceiver::class.java),
        )
        assertFalse(rolloverInfo.exported)

        val component = "${targetContext.packageName}/${WidgetSystemEventReceiver::class.java.name}"
        withBoundWidget(TodayWidgetProvider::class.java) { _, _ ->
            clearDiagnostics()
            val command = "am broadcast -W $arguments -n $component"
            val output = instrumentation.uiAutomation.executeShellCommand(command)
                .use { descriptor ->
                    FileInputStream(descriptor.fileDescriptor).bufferedReader()
                        .use { it.readText() }
                }
            assertTrue(
                output,
                output.contains("Broadcasting: Intent") ||
                    output.contains("Broadcast completed"),
            )
            awaitDiagnostics { snapshot ->
                snapshot.lastResult == WidgetRefreshResultCode.SUCCESS &&
                    (snapshot.lastUpdatedAtUtc ?: 0L) > 0L
            }
            assertNotNull(
                PendingIntent.getBroadcast(
                    targetContext,
                    WidgetDayRolloverScheduler.REQUEST_CODE,
                    WidgetDayRolloverScheduler(targetContext).intent(),
                    PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
                ),
            )
        }
    }

    private fun installFixture() {
        databaseFile.parentFile?.mkdirs()
        targetContext.assets.open("schema_v5.sqlite").use { input ->
            databaseFile.outputStream().use(input::copyTo)
        }
        WidgetDatabaseGateway(targetContext).deleteBinding(
            WidgetBindingDeleteIdentity(
                1,
                WidgetKind.SINGLE_HABIT,
                1_767_225_600_000L,
            ),
        )
    }

    private fun insertSecondActiveHabit() {
        SQLiteDatabase.openDatabase(
            databaseFile.path,
            null,
            SQLiteDatabase.OPEN_READWRITE,
        ).use { database ->
            database.beginTransaction()
            try {
                database.execSQL(
                    "INSERT INTO habits " +
                        "(id,name,record_type,unit,target_value_milli,widget_step_milli," +
                        "color_token,sort_order,status,starts_on,created_at_utc,updated_at_utc) " +
                        "VALUES ('fixture-habit-2','Fixture habit 2','boolean','done',1000," +
                        "1000,'blue',2,'active','2026-01-01',?,?)",
                    arrayOf(NOW, NOW),
                )
                database.execSQL(
                    "INSERT INTO habit_schedule_versions " +
                        "(id,habit_id,kind,weekdays_mask,weekly_target_days," +
                        "daily_target_value_milli,effective_from,effective_until,created_at_utc) " +
                        "VALUES ('fixture-schedule-2','fixture-habit-2','weekdays',127,7," +
                        "1000,'2026-01-01',NULL,?)",
                    arrayOf(NOW),
                )
                database.setTransactionSuccessful()
            } finally {
                database.endTransaction()
            }
        }
    }

    private fun insertAdditionalActiveHabits(count: Int) {
        require(count >= 0)
        SQLiteDatabase.openDatabase(
            databaseFile.path,
            null,
            SQLiteDatabase.OPEN_READWRITE,
        ).use { database ->
            database.beginTransaction()
            try {
                repeat(count) { index ->
                    val habitId = "overflow-habit-$index"
                    database.execSQL(
                        "INSERT INTO habits " +
                            "(id,name,record_type,unit,target_value_milli,widget_step_milli," +
                            "color_token,sort_order,status,starts_on,created_at_utc,updated_at_utc) " +
                            "VALUES (?,?,'boolean','done',1000,1000,'blue',?,'active'," +
                            "'2026-01-01',?,?)",
                        arrayOf<Any>(habitId, habitId, index + 10, NOW, NOW),
                    )
                    database.execSQL(
                        "INSERT INTO habit_schedule_versions " +
                            "(id,habit_id,kind,weekdays_mask,weekly_target_days," +
                            "daily_target_value_milli,effective_from,effective_until," +
                            "created_at_utc) VALUES (?,?,'weekdays',127,7,1000," +
                            "'2026-01-01',NULL,?)",
                        arrayOf<Any>("overflow-schedule-$index", habitId, NOW),
                    )
                }
                database.setTransactionSuccessful()
            } finally {
                database.endTransaction()
            }
        }
    }

    private fun insertSingleBindings(habitIds: List<String>) {
        SQLiteDatabase.openDatabase(
            databaseFile.path,
            null,
            SQLiteDatabase.OPEN_READWRITE,
        ).use { database ->
            database.beginTransaction()
            try {
                habitIds.forEachIndexed { index, habitId ->
                    database.execSQL(
                        "INSERT INTO widget_bindings " +
                            "(platform_widget_id,kind,habit_id,size_class,updated_at_utc) " +
                            "VALUES (?,'single_habit',?,'medium',?)",
                        arrayOf<Any>(1_000 + index, habitId, NOW + index),
                    )
                }
                database.setTransactionSuccessful()
            } finally {
                database.endTransaction()
            }
        }
    }

    private fun deleteDatabaseAndSidecars() {
        listOf(databaseFile, File(databaseFile.path + "-wal"), File(databaseFile.path + "-shm"))
            .forEach { it.delete() }
    }

    private fun clearDiagnostics() {
        assertTrue(
            targetContext.getSharedPreferences(
                WidgetDiagnosticsStore.PREFERENCES_NAME,
                android.content.Context.MODE_PRIVATE,
            ).edit().clear().commit(),
        )
    }

    private fun withBoundWidget(
        providerClass: Class<*>,
        block: (AppWidgetManager, Int) -> Unit,
    ) {
        val manager = AppWidgetManager.getInstance(targetContext)
        val host = AppWidgetHost(targetContext, 0xD618)
        instrumentation.withAppWidgetBindPermissionCompat {
            val widgetId = host.allocateAppWidgetId()
            try {
                assertTrue(
                    manager.bindAppWidgetIdIfAllowed(
                        widgetId,
                        ComponentName(targetContext.packageName, providerClass.name),
                    ),
                )
                block(manager, widgetId)
            } finally {
                runCatching { host.deleteAppWidgetId(widgetId) }
                runCatching { host.deleteHost() }
            }
        }
    }

    private fun awaitDiagnostics(predicate: (WidgetDiagnosticsSnapshot) -> Boolean) {
        val deadline = SystemClock.elapsedRealtime() + 5_000L
        while (SystemClock.elapsedRealtime() < deadline) {
            if (predicate(WidgetDiagnosticsStore(targetContext).read())) return
            SystemClock.sleep(20L)
        }
        fail("widget diagnostics did not reach expected state")
    }

    private companion object {
        val NOW: Long = Instant.parse("2026-08-11T12:00:00Z").toEpochMilli()
    }
}
