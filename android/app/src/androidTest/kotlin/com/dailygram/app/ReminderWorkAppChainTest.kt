package com.dailygram.app

import android.app.Activity
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Intent
import android.database.sqlite.SQLiteDatabase
import android.net.Uri
import android.os.Bundle
import android.test.InstrumentationTestCase
import androidx.work.WorkManager
import com.dailygram.reminder.storage.DatabaseContract
import com.dailygram.reminder.storage.ReminderDatabaseGateway
import com.dailygram.reminder.work.ReminderWorkEnqueuer
import dev.fluttercommunity.workmanager.SharedPreferenceHelper
import dev.fluttercommunity.workmanager.TaskDebugInfo
import dev.fluttercommunity.workmanager.TaskResult
import dev.fluttercommunity.workmanager.WorkmanagerDebug
import dev.fluttercommunity.workmanager.pigeon.TaskStatus
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.TimeUnit

@Suppress("DEPRECATION")
class ReminderWorkAppChainTest : InstrumentationTestCase() {
    private val targetContext get() = instrumentation.targetContext
    private val databaseFile get() =
        DatabaseContract.databaseFile(targetContext)
    private var activity: Activity? = null
    private val workerEvents = CopyOnWriteArrayList<String>()
    private var fixturePrepared = false

    override fun setUp() {
        super.setUp()
        prepareFixtureIfAuthorized()
    }

    private fun prepareFixtureIfAuthorized() {
        if (!fixtureSetupAuthorized()) return
        setupInvocationCount++
        fixturePrepared = true
        val workManager = WorkManager.getInstance(targetContext)
        workManager.cancelAllWork().result.get(5, TimeUnit.SECONDS)
        cancelSystemRetryAlarms()
        awaitCondition("existing BackgroundWorker did not stop") {
            allBackgroundWork().all { it.state.isFinished }
        }
        workManager.pruneWork().result.get(5, TimeUnit.SECONDS)
        databaseFile.parentFile?.mkdirs()
        listOf(
            databaseFile,
            java.io.File("${databaseFile.path}-wal"),
            java.io.File("${databaseFile.path}-shm"),
            java.io.File("${databaseFile.path}-journal"),
        ).forEach { file ->
            check(!file.exists() || file.delete()) { "Unable to reset ${file.name}" }
        }
        instrumentation.context.assets.open("schema_v3.sqlite").use { input ->
            databaseFile.outputStream().use(input::copyTo)
        }
        resetReminderState()
        WorkmanagerDebug.setCurrent(object : WorkmanagerDebug() {
            override fun onTaskStatusUpdate(
                context: android.content.Context,
                taskInfo: TaskDebugInfo,
                status: TaskStatus,
                result: TaskResult?,
            ) {
                workerEvents += "$status task=${taskInfo.taskName} " +
                    "input=${taskInfo.inputData} result=$result"
            }

            override fun onExceptionEncountered(
                context: android.content.Context,
                taskInfo: TaskDebugInfo?,
                exception: Throwable,
            ) {
                workerEvents += "exception task=$taskInfo error=$exception"
            }
        })
    }

    override fun tearDown() {
        try {
            if (fixturePrepared || hostPhase() == "assert") {
                WorkManager.getInstance(targetContext)
                    .cancelUniqueWork(ReminderWorkEnqueuer.UNIQUE_WORK_NAME)
                    .result.get(5, TimeUnit.SECONDS)
                activity?.finish()
                WorkmanagerDebug.setCurrent(object : WorkmanagerDebug() {})
            }
        } finally {
            super.tearDown()
        }
    }

    fun testTwoNativeGenerationsConvergeThroughRealHeadlessBackgroundWorkerAndDartDispatcher() {
        if (hostPhase() != CHAIN_PHASE) return
        runTwoGenerationChain(closeActivityBeforeEnqueue = true)
    }

    fun testTwoNativeGenerationsConvergeWhileMainActivityIsActive() {
        if (hostPhase() != CHAIN_PHASE) return
        runTwoGenerationChain(closeActivityBeforeEnqueue = false)
    }

    fun testDefaultRunDoesNotInvokeWorkChainFixtureSetup() {
        if (hostPhase() != null) return
        setupInvocationCount = 0
        prepareFixtureIfAuthorized()
        assertEquals(0, setupInvocationCount)
    }

    fun testPrepareDelayedSystemRetryForHostProcessDeath() {
        if (hostPhase() != "prepare") return
        activity = instrumentation.startActivitySync(
            Intent(targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        )
        awaitCondition("Workmanager callback was not initialized") {
            SharedPreferenceHelper.getCallbackHandle(targetContext) != -1L
        }
        awaitCondition("production database was not initialized") {
            runCatching { ReminderDatabaseGateway(targetContext).verifyReady() }.isSuccess
        }
        awaitCondition("bootstrap one-off did not settle") {
            currentWork().let { it.isNotEmpty() && it.all { info -> info.state.isFinished } }
        }
        val baseline = runtimeState()
        assertEquals(baseline.first, baseline.second)
        targetContext.getSharedPreferences(HOST_STATE_PREFERENCES, 0)
            .edit()
            .putLong(HOST_BASELINE_GENERATION, baseline.first)
            .commit()
        activity?.finish()
        instrumentation.waitForIdleSync()
        activity = null

        val intent = Intent(SYSTEM_RETRY_ACTION).apply {
            setClassName(
                targetContext,
                "com.dailygram.reminder.receiver.ReminderSystemEventRetryReceiver",
            )
            data = Uri.parse("dailygram://system-event-retry/time")
        }
        val pendingIntent = PendingIntent.getBroadcast(
            targetContext,
            TIME_CHANGED_RETRY_REQUEST_CODE,
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        targetContext.getSystemService(AlarmManager::class.java).setAndAllowWhileIdle(
            AlarmManager.RTC_WAKEUP,
            System.currentTimeMillis() + HOST_KILL_DELAY_MILLIS,
            pendingIntent,
        )
    }

    fun testAssertAlarmRevivedADeadProcessAndCompletedGeneration() {
        if (hostPhase() != "assert") return
        val baseline = targetContext.getSharedPreferences(HOST_STATE_PREFERENCES, 0)
            .getLong(HOST_BASELINE_GENERATION, -1L)
        assertTrue(baseline >= 0L)
        assertEquals(Triple(baseline + 1L, baseline + 1L, 0L), runtimeState())
        val work = currentWork()
        assertTrue(work.isNotEmpty())
        assertTrue(work.all { it.state == androidx.work.WorkInfo.State.SUCCEEDED })
    }

    private fun runTwoGenerationChain(closeActivityBeforeEnqueue: Boolean) {
        activity = instrumentation.startActivitySync(
            Intent(targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        )
        awaitCondition("Workmanager callback was not initialized") {
            SharedPreferenceHelper.getCallbackHandle(targetContext) != -1L
        }

        awaitCondition("bootstrap recovery work was not registered") {
            currentWork().isNotEmpty()
        }
        quiesceBootstrapWorkForChain()
        val baselineWorkIds = currentWork().map { it.id }.toSet()
        if (closeActivityBeforeEnqueue) {
            activity?.finish()
            instrumentation.waitForIdleSync()
            activity = null
            Thread.sleep(500)
        }
        val gateway = ReminderDatabaseGateway(targetContext)
        val enqueuer = ReminderWorkEnqueuer(targetContext)
        val firstGeneration = gateway.advanceSystemGeneration().also(enqueuer::enqueue)
        val secondGeneration = gateway.advanceSystemGeneration().also(enqueuer::enqueue)
        assertEquals(firstGeneration + 1L, secondGeneration)
        awaitCondition("native work requests were not persisted") {
            currentWork().count { it.id !in baselineWorkIds } >= 2
        }
        val scheduledWorkIds = currentWork()
            .filter { it.id !in baselineWorkIds }
            .map { it.id }
            .toSet()
        assertEquals(2, scheduledWorkIds.size)

        try {
            awaitCondition("real BackgroundWorker/Dart chain did not finish", 1200) {
                currentWork().filter { it.id in scheduledWorkIds }.let {
                    it.size == scheduledWorkIds.size && it.all { info -> info.state.isFinished }
                }
            }
        } catch (error: AssertionError) {
            fail(
                "${error.message}; runtime=${runtimeState()}; " +
                    "path=${databaseFile.canonicalPath}; length=${databaseFile.length()}; " +
                    "work=${currentWork()}; workerEvents=$workerEvents",
            )
        }
        val work = currentWork().filter { it.id in scheduledWorkIds }
        assertTrue(work.isNotEmpty())
        assertTrue(work.all { it.state == androidx.work.WorkInfo.State.SUCCEEDED })
        assertEquals(
            secondGeneration to secondGeneration,
            runtimeState().let { it.first to it.second },
        )
    }

    private fun currentWork() = WorkManager.getInstance(targetContext)
        .getWorkInfosForUniqueWork(ReminderWorkEnqueuer.UNIQUE_WORK_NAME)
        .get(5, TimeUnit.SECONDS)

    private fun allBackgroundWork() = WorkManager.getInstance(targetContext)
        .getWorkInfosByTag(BACKGROUND_WORKER_TAG)
        .get(5, TimeUnit.SECONDS)

    private fun quiesceBootstrapWorkForChain() {
        val workManager = WorkManager.getInstance(targetContext)
        listOf(
            ReminderWorkEnqueuer.UNIQUE_WORK_NAME,
            PERIODIC_UNIQUE_WORK_NAME,
        ).forEach { uniqueName ->
            workManager.cancelUniqueWork(uniqueName).result.get(5, TimeUnit.SECONDS)
        }
        awaitCondition("bootstrap reminder work did not stop") {
            allBackgroundWork().all { it.state.isFinished }
        }
        resetReminderState()
    }

    private fun cancelSystemRetryAlarms() {
        val alarmManager = targetContext.getSystemService(AlarmManager::class.java)
        listOf(
            7_101 to "boot",
            7_102 to "package",
            7_103 to "time",
            7_104 to "timezone",
            7_105 to "exact",
        ).forEach { (requestCode, eventCode) ->
            val intent = Intent(SYSTEM_RETRY_ACTION).apply {
                setClassName(
                    targetContext,
                    "com.dailygram.reminder.receiver.ReminderSystemEventRetryReceiver",
                )
                data = Uri.parse("dailygram://system-event-retry/$eventCode")
            }
            PendingIntent.getBroadcast(
                targetContext,
                requestCode,
                intent,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_NO_CREATE,
            )?.let { pendingIntent ->
                alarmManager.cancel(pendingIntent)
                pendingIntent.cancel()
            }
        }
    }

    private fun runtimeState(): Triple<Long, Long, Long> =
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { database ->
            database.enableWriteAheadLogging()
            database.rawQuery(
                "SELECT requested_generation, completed_generation, retry_count " +
                    "FROM reminder_runtime_state WHERE singleton_id = 1",
                null,
            ).use { cursor ->
                check(cursor.moveToFirst())
                Triple(cursor.getLong(0), cursor.getLong(1), cursor.getLong(2))
            }
        }

    private fun awaitCondition(
        message: String,
        attempts: Int = 200,
        condition: () -> Boolean,
    ) {
        repeat(attempts) {
            if (runCatching(condition).getOrDefault(false)) return
            Thread.sleep(50)
        }
        fail(message)
    }

    private fun resetReminderState() {
        SQLiteDatabase.openDatabase(
            databaseFile.path,
            null,
            SQLiteDatabase.OPEN_READWRITE,
        ).use { database ->
            database.beginTransaction()
            try {
                database.delete("notification_cancellation_debts", null, null)
                database.delete("scheduled_notifications", null, null)
                database.execSQL("UPDATE habit_reminder_configs SET enabled = 0")
                database.execSQL(
                    "UPDATE reminder_runtime_state SET " +
                        "requested_generation = 0, completed_generation = 0, retry_count = 0, " +
                        "scheduled_count = 0, capacity_waiting_count = 0, " +
                        "last_result = 'idle', last_error_code = NULL, " +
                        "last_recovery_event = NULL, last_recovery_at_utc = NULL " +
                        "WHERE singleton_id = 1",
                )
                database.setTransactionSuccessful()
            } finally {
                database.endTransaction()
            }
        }
        targetContext.getSharedPreferences(HOST_STATE_PREFERENCES, 0)
            .edit()
            .clear()
            .commit()
    }

    private fun hostPhase(): String? =
        DailyGramHostTestRunner.arguments.getString(HOST_PHASE_ARGUMENT)

    private fun fixtureSetupAuthorized(): Boolean = when (name) {
        "testTwoNativeGenerationsConvergeThroughRealHeadlessBackgroundWorkerAndDartDispatcher",
        "testTwoNativeGenerationsConvergeWhileMainActivityIsActive"
        -> hostPhase() == CHAIN_PHASE
        "testPrepareDelayedSystemRetryForHostProcessDeath" -> hostPhase() == "prepare"
        else -> false
    }

    private companion object {
        const val BACKGROUND_WORKER_TAG = "dev.fluttercommunity.workmanager.BackgroundWorker"
        const val PERIODIC_UNIQUE_WORK_NAME = "dailygram-reminder-reconcile-periodic"
        const val SYSTEM_RETRY_ACTION = "com.dailygram.reminder.SYSTEM_EVENT_RETRY"
        const val TIME_CHANGED_RETRY_REQUEST_CODE = 7_103
        const val HOST_KILL_DELAY_MILLIS = 10_000L
        const val HOST_PHASE_ARGUMENT = "dailygram_host_phase"
        const val CHAIN_PHASE = "chain"
        const val HOST_STATE_PREFERENCES = "dailygram_host_process_test"
        const val HOST_BASELINE_GENERATION = "baseline_generation"
        var setupInvocationCount = 0
    }
}

@Suppress("DEPRECATION")
class DailyGramHostTestRunner : android.test.InstrumentationTestRunner() {
    override fun onCreate(arguments: Bundle) {
        val effectiveArguments = Bundle(arguments)
        if (!effectiveArguments.containsKey("class")) {
            effectiveArguments.putString("class", DEFAULT_TEST_CLASSES)
        }
        Companion.arguments = Bundle(effectiveArguments)
        super.onCreate(effectiveArguments)
    }

    companion object {
        private val DEFAULT_TEST_CLASSES =
            listOf(
                "com.dailygram.app.AnniversaryLaunchHostFixtureTest",
                "com.dailygram.app.CalendarStatisticsHostFixtureTest",
                "com.dailygram.app.NotificationLaunchHostFixtureTest",
                "com.dailygram.app.ReminderWorkAppChainTest",
                "com.dailygram.app.WidgetAppChainTest",
            ).joinToString(",")
        var arguments = Bundle()
            private set
    }
}
