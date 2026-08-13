package com.dailygram.reminder.widget

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.SystemClock
import com.dailygram.reminder.R
import com.dailygram.reminder.storage.ReminderDatabaseErrorCode
import com.dailygram.reminder.storage.ReminderDatabaseException
import java.time.ZoneId
import java.util.concurrent.ArrayBlockingQueue
import java.util.concurrent.ExecutionException
import java.util.concurrent.FutureTask
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.ScheduledThreadPoolExecutor
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit
import java.util.concurrent.TimeoutException
import java.util.concurrent.atomic.AtomicBoolean

internal class WidgetRefreshCoordinator(
    private val context: Context,
    private val gateway: WidgetDatabaseGateway = WidgetDatabaseGateway(context.applicationContext),
) {
    private val applicationContext = context.applicationContext
    private val appWidgetManager = AppWidgetManager.getInstance(applicationContext)
    private val diagnostics = WidgetDiagnosticsStore(applicationContext)
    private var retryableFailure = false

    fun refreshNow(
        nowUtc: Long = System.currentTimeMillis(),
        timezoneId: String = ZoneId.systemDefault().id,
    ): WidgetRefreshResultCode = runSerial(
        rejected = { rejectRefresh(applicationContext, 0) },
    ) {
        executeSnapshot(nowUtc, timezoneId)
    }

    private fun executeSnapshot(
        nowUtc: Long,
        timezoneId: String,
    ): WidgetRefreshResultCode {
        retryableFailure = false
        val todayIds = appWidgetManager.getAppWidgetIds(
            ComponentName(applicationContext, TodayWidgetProvider::class.java),
        ).toSet()
        val singleIds = appWidgetManager.getAppWidgetIds(
            ComponentName(applicationContext, SingleHabitWidgetProvider::class.java),
        ).toSet()
        val liveKinds = LinkedHashMap<Int, WidgetKind>(todayIds.size + singleIds.size)
        todayIds.sorted().forEach { liveKinds[it] = WidgetKind.TODAY_LIST }
        singleIds.sorted().forEach { id ->
            if (liveKinds.put(id, WidgetKind.SINGLE_HABIT) != null) {
                return recordFailure(
                    WidgetRefreshResultCode.ERROR,
                    todayIds.size,
                    singleIds.size,
                    nowUtc,
                )
            }
        }
        val snapshot = gateway.readRefreshSnapshot(liveKinds, nowUtc, timezoneId)
        if (snapshot is WidgetRefreshSnapshotResult.Failure) {
            retryableFailure = snapshot.retryable
            val code = snapshot.reason.toRefreshCode()
            if (code != WidgetRefreshResultCode.DATABASE_BUSY) {
                renderFailure(liveKinds, snapshot.reason)
            }
            return recordFailure(code, todayIds.size, singleIds.size, nowUtc)
        }
        snapshot as WidgetRefreshSnapshotResult.Success
        val bindingById = snapshot.bindings.associateBy { it.platformWidgetId }.toMutableMap()
        val staleBindings = snapshot.bindings.filter { binding ->
            liveKinds[binding.platformWidgetId] != binding.kind
        }
        val cleanupScheduler = WidgetBindingCleanupRetryScheduler(applicationContext)
        staleBindings.forEach { binding ->
            WidgetProviderCoordinator.deleteBinding(
                gateway,
                WidgetBindingDeleteIdentity(
                    binding.platformWidgetId,
                    binding.kind,
                    binding.updatedAtUtc,
                ),
                cleanupScheduler::schedule,
            )
            bindingById.remove(binding.platformWidgetId)
        }

        val desiredSizes = liveKinds.mapValues { (id, _) ->
            appWidgetManager.getAppWidgetOptions(id).toSizeClass()
        }
        try {
            liveKinds.forEach { (id, kind) ->
                val existing = bindingById[id]
                val desiredSize = requireNotNull(desiredSizes[id])
                when (kind) {
                    WidgetKind.TODAY_LIST -> if (
                        existing?.kind != WidgetKind.TODAY_LIST || existing.sizeClass != desiredSize
                    ) {
                        if (owns(id, kind)) {
                            val mutation = gateway.reconcileBindingIfUnchanged(
                                id,
                                kind,
                                null,
                                desiredSize,
                                nowUtc,
                                existing,
                            )
                            if (mutation == WidgetBindingCasResult.STALE || !owns(id, kind)) {
                                return recordFailure(
                                    WidgetRefreshResultCode.DATABASE_BUSY,
                                    todayIds.size,
                                    singleIds.size,
                                    nowUtc,
                                )
                            }
                        }
                    }
                    WidgetKind.SINGLE_HABIT -> if (
                        existing?.kind == WidgetKind.SINGLE_HABIT &&
                        existing.sizeClass != desiredSize && owns(id, kind)
                    ) {
                        val mutation = gateway.reconcileBindingIfUnchanged(
                            id,
                            kind,
                            existing.habitId,
                            desiredSize,
                            nowUtc,
                            existing,
                        )
                        if (mutation == WidgetBindingCasResult.STALE || !owns(id, kind)) {
                            return recordFailure(
                                WidgetRefreshResultCode.DATABASE_BUSY,
                                todayIds.size,
                                singleIds.size,
                                nowUtc,
                            )
                        }
                    }
                }
            }
        } catch (error: ReminderDatabaseException) {
            return recordFailure(
                if (error.code == ReminderDatabaseErrorCode.DATABASE_BUSY) {
                    WidgetRefreshResultCode.DATABASE_BUSY
                } else {
                    WidgetRefreshResultCode.ERROR
                },
                todayIds.size,
                singleIds.size,
                nowUtc,
            )
        } catch (_: RuntimeException) {
            return recordFailure(
                WidgetRefreshResultCode.ERROR,
                todayIds.size,
                singleIds.size,
                nowUtc,
            )
        }

        WidgetTodayProjectionCache.publish(
            snapshot.projections.filterKeys { liveKinds[it] == WidgetKind.TODAY_LIST },
            snapshot.businessDate,
            timezoneId,
            snapshot.rolloverMinute,
        )
        liveKinds.forEach { (id, kind) ->
            if (!owns(id, kind)) return@forEach
            val projection = snapshot.projections[id] ?: WidgetProjectionResult.NeedsConfiguration
            val size = requireNotNull(desiredSizes[id])
            val views = when (projection) {
                is WidgetProjectionResult.Today -> WidgetRemoteViewsFactory.today(
                    applicationContext,
                    id,
                    size,
                    projection.projection,
                    compact = WidgetSizeClassifier.isCompact(
                        applicationContext.resources.configuration.fontScale,
                        appWidgetManager.getAppWidgetOptions(id).getInt(
                            AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT,
                            0,
                        ),
                    ),
                )
                is WidgetProjectionResult.SingleHabit -> WidgetRemoteViewsFactory.single(
                    applicationContext,
                    id,
                    projection.projection,
                )
                WidgetProjectionResult.NeedsConfiguration -> WidgetRemoteViewsFactory.status(
                    applicationContext,
                    id,
                    kind,
                    if (kind == WidgetKind.SINGLE_HABIT) {
                        WidgetRenderStatus.RECONFIGURE
                    } else {
                        WidgetRenderStatus.ERROR
                    },
                )
                is WidgetProjectionResult.Unavailable -> WidgetRemoteViewsFactory.status(
                    applicationContext,
                    id,
                    kind,
                    projection.reason.toRenderStatus(),
                )
            }
            if (!owns(id, kind)) return@forEach
            appWidgetManager.updateAppWidget(id, views)
            if (kind == WidgetKind.TODAY_LIST && size == WidgetSizeClass.LARGE) {
                appWidgetManager.notifyAppWidgetViewDataChanged(
                    id,
                    R.id.dailygram_widget_collection,
                )
            }
        }
        val configured = todayIds.size + singleIds.count { id ->
            bindingById[id]?.kind == WidgetKind.SINGLE_HABIT
        }
        val rolloverScheduler = WidgetDayRolloverScheduler(applicationContext)
        if (liveKinds.isEmpty()) {
            rolloverScheduler.cancel()
        } else {
            rolloverScheduler.schedule(nowUtc, timezoneId, snapshot.rolloverMinute)
        }
        diagnostics.record(
            result = WidgetRefreshResultCode.SUCCESS,
            configuredCount = configured,
            liveTodayCount = todayIds.size,
            liveSingleCount = singleIds.size,
            staleBindingCount = staleBindings.size,
            nowUtc = nowUtc,
        )
        return WidgetRefreshResultCode.SUCCESS
    }

    private fun recordFailure(
        code: WidgetRefreshResultCode,
        liveTodayCount: Int,
        liveSingleCount: Int,
        nowUtc: Long,
    ): WidgetRefreshResultCode {
        diagnostics.record(code, liveTodayCount, liveSingleCount, nowUtc)
        return code
    }

    private fun renderFailure(
        liveKinds: Map<Int, WidgetKind>,
        reason: WidgetProjectionUnavailableReason,
    ) {
        liveKinds.forEach { (id, kind) ->
            if (owns(id, kind)) {
                appWidgetManager.updateAppWidget(
                    id,
                    WidgetRemoteViewsFactory.status(
                        applicationContext,
                        id,
                        kind,
                        reason.toRenderStatus(),
                    ),
                )
            }
        }
    }

    private fun owns(platformWidgetId: Int, kind: WidgetKind): Boolean = when (kind) {
        WidgetKind.TODAY_LIST -> TodayWidgetProvider.ownsWidgetId(
            applicationContext,
            appWidgetManager,
            platformWidgetId,
        )
        WidgetKind.SINGLE_HABIT -> SingleHabitWidgetProvider.ownsWidgetId(
            applicationContext,
            appWidgetManager,
            platformWidgetId,
        )
    }

    companion object {
        private const val REFRESH_THREAD_NAME = "dailygram-widget-refresh-all"
        private const val BLOCKING_AWAIT_TIMEOUT_MILLIS = 15_000L
        private val ON_REFRESH_THREAD = ThreadLocal.withInitial { false }
        internal val EXECUTOR = ThreadPoolExecutor(
            1,
            1,
            0L,
            TimeUnit.MILLISECONDS,
            ArrayBlockingQueue(64),
            { task ->
                Thread(
                    {
                        ON_REFRESH_THREAD.set(true)
                        try {
                            task.run()
                        } finally {
                            ON_REFRESH_THREAD.remove()
                        }
                    },
                    REFRESH_THREAD_NAME,
                ).apply { isDaemon = true }
            },
            ThreadPoolExecutor.AbortPolicy(),
        )
        private val REQUEST_MERGER = WidgetRefreshRequestMerger<RefreshRequest>(
            execute = EXECUTOR::execute,
            refresh = { request ->
                executeRefreshRound(request.context, request.retryAttempt)
            },
            rejected = { request ->
                WidgetRefreshRetryScheduler(request.context)
                    .scheduleAfterFailure(request.retryAttempt)
                WidgetRefreshResultCode.DATABASE_BUSY
            },
        )

        fun request(
            context: Context,
            retryAttempt: Int = 0,
            complete: (WidgetRefreshResultCode) -> Unit = {},
            finish: () -> Unit = {},
        ) {
            val applicationContext = context.applicationContext
            REQUEST_MERGER.request(
                RefreshRequest(applicationContext, retryAttempt),
                complete,
                finish,
            )
        }

        internal fun refreshBlocking(
            context: Context,
            retryAttempt: Int = 0,
        ): WidgetRefreshResultCode = runSerial(
            rejected = {
                rejectRefresh(context.applicationContext, retryAttempt)
            },
        ) {
            executeRefreshRound(context.applicationContext, retryAttempt)
        }

        private fun executeRefreshRound(
            context: Context,
            retryAttempt: Int,
        ): WidgetRefreshResultCode {
            val applicationContext = context.applicationContext
            val retryScheduler = WidgetRefreshRetryScheduler(applicationContext)
            val ownedRetryGeneration = retryScheduler.captureGeneration()
            val coordinator = WidgetRefreshCoordinator(applicationContext)
            val code = coordinator.executeSnapshot(
                System.currentTimeMillis(),
                ZoneId.systemDefault().id,
            )
            if (code == WidgetRefreshResultCode.DATABASE_BUSY || coordinator.retryableFailure) {
                retryScheduler.scheduleAfterFailure(retryAttempt)
            } else {
                retryScheduler.cancelIfGeneration(ownedRetryGeneration)
            }
            return code
        }

        private fun rejectRefresh(
            context: Context,
            retryAttempt: Int,
        ): WidgetRefreshResultCode {
            val retryScheduler = WidgetRefreshRetryScheduler(context.applicationContext)
            retryScheduler.scheduleAfterFailure(retryAttempt)
            return WidgetRefreshResultCode.DATABASE_BUSY
        }

        private fun runSerial(
            timeoutMillis: Long = BLOCKING_AWAIT_TIMEOUT_MILLIS,
            rejected: () -> WidgetRefreshResultCode = { WidgetRefreshResultCode.DATABASE_BUSY },
            operation: () -> WidgetRefreshResultCode,
        ): WidgetRefreshResultCode {
            require(timeoutMillis > 0L)
            if (ON_REFRESH_THREAD.get() == true) return operation()
            val task = FutureTask(operation)
            try {
                EXECUTOR.execute(task)
            } catch (_: RejectedExecutionException) {
                return rejected()
            } catch (_: RuntimeException) {
                return rejected()
            }
            return try {
                task.get(timeoutMillis, TimeUnit.MILLISECONDS)
            } catch (_: InterruptedException) {
                Thread.currentThread().interrupt()
                rejected()
            } catch (_: TimeoutException) {
                rejected()
            } catch (_: ExecutionException) {
                WidgetRefreshResultCode.ERROR
            }
        }

        internal fun runSerialForTests(
            timeoutMillis: Long,
            rejected: () -> WidgetRefreshResultCode,
            operation: () -> WidgetRefreshResultCode,
        ): WidgetRefreshResultCode = runSerial(timeoutMillis, rejected, operation)
    }

    private data class RefreshRequest(
        val context: Context,
        val retryAttempt: Int,
    )
}

internal class WidgetRefreshRequestMerger<T : Any>(
    private val execute: (Runnable) -> Unit,
    private val refresh: (T) -> WidgetRefreshResultCode,
    private val rejected: (T) -> WidgetRefreshResultCode,
    private val maxPendingCallbacks: Int = 64,
    private val callbackDeadlineMillis: Long = ASYNC_CALLBACK_DEADLINE_MILLIS,
    private val scheduleDeadline: (Runnable, Long) -> WidgetRefreshDeadline =
        DEFAULT_DEADLINE_SCHEDULER,
) {
    private class Callback(
        private val complete: (WidgetRefreshResultCode) -> Unit,
        private val finish: () -> Unit,
    ) {
        private val delivered = AtomicBoolean(false)

        @Volatile
        private var deadline: WidgetRefreshDeadline? = null

        fun arm(deadline: WidgetRefreshDeadline) {
            this.deadline = deadline
            if (delivered.get()) deadline.cancel()
        }

        fun deliver(code: () -> WidgetRefreshResultCode): Boolean {
            if (!delivered.compareAndSet(false, true)) return false
            deadline?.cancel()
            val resolved = runCatching(code).getOrDefault(WidgetRefreshResultCode.DATABASE_BUSY)
            try {
                runCatching { complete(resolved) }
            } finally {
                runCatching(finish)
            }
            return true
        }
    }

    private val lock = Any()
    private val callbacks = mutableListOf<Callback>()
    private var workerActive = false
    private var latestPayload: T? = null

    init {
        require(maxPendingCallbacks > 0)
        require(callbackDeadlineMillis > 0L)
    }

    fun request(
        payload: T,
        complete: (WidgetRefreshResultCode) -> Unit,
        finish: () -> Unit,
    ) {
        val callback = Callback(complete, finish)
        var overflow = false
        val shouldExecute = synchronized(lock) {
            if (callbacks.size >= maxPendingCallbacks) {
                overflow = true
                false
            } else {
                callbacks += callback
                latestPayload = payload
                if (workerActive) {
                    false
                } else {
                    workerActive = true
                    true
                }
            }
        }
        if (overflow) {
            callback.deliver { rejected(payload) }
            return
        }
        armDeadline(callback, payload)
        if (!shouldExecute) return
        scheduleWorker()
    }

    internal fun pendingCallbackCountForTests(): Int = synchronized(lock) { callbacks.size }

    private fun scheduleWorker() {
        try {
            execute(Runnable(::runOneRound))
        } catch (_: RejectedExecutionException) {
            rejectPending()
        } catch (_: RuntimeException) {
            rejectPending()
        }
    }

    private fun runOneRound() {
        val payload: T
        val currentCallbacks: List<Callback>
        synchronized(lock) {
            payload = requireNotNull(latestPayload)
            currentCallbacks = callbacks.toList()
            callbacks.clear()
            latestPayload = null
        }
        val code = runCatching { refresh(payload) }
            .getOrDefault(WidgetRefreshResultCode.ERROR)
        deliver(currentCallbacks, code)
        val scheduleNext = synchronized(lock) {
            if (callbacks.isEmpty()) {
                workerActive = false
                false
            } else {
                true
            }
        }
        if (scheduleNext) scheduleWorker()
    }

    private fun rejectPending() {
        val rejectedPayload: T
        val rejectedCallbacks: List<Callback>
        synchronized(lock) {
            rejectedPayload = requireNotNull(latestPayload)
            rejectedCallbacks = callbacks.toList()
            callbacks.clear()
            latestPayload = null
            workerActive = false
        }
        rejectedCallbacks.forEach { callback ->
            callback.deliver { rejected(rejectedPayload) }
        }
    }

    private fun armDeadline(callback: Callback, payload: T) {
        val deadline = try {
            scheduleDeadline(
                Runnable {
                    synchronized(lock) { callbacks.remove(callback) }
                    callback.deliver { rejected(payload) }
                },
                callbackDeadlineMillis,
            )
        } catch (_: RejectedExecutionException) {
            synchronized(lock) { callbacks.remove(callback) }
            callback.deliver { rejected(payload) }
            return
        } catch (_: RuntimeException) {
            synchronized(lock) { callbacks.remove(callback) }
            callback.deliver { rejected(payload) }
            return
        }
        callback.arm(deadline)
    }

    private fun deliver(
        completed: List<Callback>,
        code: WidgetRefreshResultCode,
    ) {
        completed.forEach { callback -> callback.deliver { code } }
    }

    companion object {
        private const val ASYNC_CALLBACK_DEADLINE_MILLIS = 8_000L
        private val DEADLINE_EXECUTOR = ScheduledThreadPoolExecutor(
            1,
            { task -> Thread(task, "dailygram-widget-refresh-deadline").apply { isDaemon = true } },
        ).apply {
            removeOnCancelPolicy = true
            executeExistingDelayedTasksAfterShutdownPolicy = false
        }
        private val DEFAULT_DEADLINE_SCHEDULER:
            (Runnable, Long) -> WidgetRefreshDeadline = { task, delayMillis ->
                val future = DEADLINE_EXECUTOR.schedule(task, delayMillis, TimeUnit.MILLISECONDS)
                WidgetRefreshDeadline { future.cancel(false) }
            }
    }
}

internal fun interface WidgetRefreshDeadline {
    fun cancel()
}

internal class WidgetRefreshRetryScheduler(context: Context) {
    private val applicationContext = context.applicationContext
    private val alarmManager = applicationContext.getSystemService(AlarmManager::class.java)

    fun schedule(attempt: Int): Boolean = synchronized(GENERATION_LOCK) {
        if (attempt !in 1..MAX_ATTEMPTS) return@synchronized false
        val pendingIntent = PendingIntent.getBroadcast(
            applicationContext,
            REQUEST_CODE,
            intentFor(attempt),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        alarmManager.setAndAllowWhileIdle(
            AlarmManager.ELAPSED_REALTIME_WAKEUP,
            Math.addExact(SystemClock.elapsedRealtime(), DELAYS[attempt - 1]),
            pendingIntent,
        )
        retryGeneration++
        true
    }

    fun scheduleAfterFailure(retryAttempt: Int): Boolean = schedule(retryAttempt + 1)

    fun captureGeneration(): Long = synchronized(GENERATION_LOCK) { retryGeneration }

    fun cancelIfGeneration(expected: Long): Boolean = synchronized(GENERATION_LOCK) {
        if (retryGeneration != expected) return@synchronized false
        cancelLocked()
        retryGeneration++
        true
    }

    fun cancel() = synchronized(GENERATION_LOCK) {
        cancelLocked()
        retryGeneration++
    }

    private fun cancelLocked() {
        val pendingIntent = PendingIntent.getBroadcast(
            applicationContext,
            REQUEST_CODE,
            tokenIntent(),
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
        ) ?: return
        alarmManager.cancel(pendingIntent)
        pendingIntent.cancel()
    }

    fun intentFor(attempt: Int): Intent = tokenIntent().putExtra(EXTRA_ATTEMPT, attempt)

    private fun tokenIntent(): Intent = Intent(ACTION).apply {
        setPackage(applicationContext.packageName)
        component = ComponentName(applicationContext, WidgetRefreshRetryReceiver::class.java)
        data = Uri.parse(DATA_URI)
    }

    companion object {
        const val ACTION = "com.dailygram.widget.REFRESH_RETRY"
        const val EXTRA_ATTEMPT = "dailygram.widget.refresh_all.attempt"
        const val REQUEST_CODE = 0xD617
        const val MAX_ATTEMPTS = 3
        private const val DATA_URI = "dailygram://widget-refresh"
        private val DELAYS = longArrayOf(5_000L, 15_000L, 30_000L)
        private val GENERATION_LOCK = Any()
        private var retryGeneration = 0L
    }
}

class WidgetRefreshRetryReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val attempt = parseIntent(context, intent) ?: return
        val pendingResult = goAsync()
        WidgetRefreshCoordinator.request(context, attempt, finish = pendingResult::finish)
    }

    companion object {
        internal fun parseIntent(context: Context, intent: Intent): Int? = runCatching {
            if (intent.action != WidgetRefreshRetryScheduler.ACTION ||
                intent.`package` != context.packageName ||
                intent.component != ComponentName(context, WidgetRefreshRetryReceiver::class.java) ||
                intent.dataString != "dailygram://widget-refresh" ||
                intent.categories != null || intent.type != null || intent.selector != null ||
                intent.clipData != null
            ) return@runCatching null
            val extras = intent.extras ?: return@runCatching null
            if (extras.keySet() != setOf(WidgetRefreshRetryScheduler.EXTRA_ATTEMPT)) {
                return@runCatching null
            }
            @Suppress("DEPRECATION")
            (extras.get(WidgetRefreshRetryScheduler.EXTRA_ATTEMPT) as? Int)?.takeIf {
                it in 1..WidgetRefreshRetryScheduler.MAX_ATTEMPTS
            }
        }.getOrNull()
    }
}

private fun Bundle.toSizeClass(): WidgetSizeClass = WidgetSizeClassifier.classify(
    getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0),
    getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0),
)

private fun WidgetProjectionUnavailableReason.toRefreshCode(): WidgetRefreshResultCode = when (this) {
    WidgetProjectionUnavailableReason.DATABASE_MISSING -> WidgetRefreshResultCode.DATABASE_MISSING
    WidgetProjectionUnavailableReason.DATABASE_BUSY -> WidgetRefreshResultCode.DATABASE_BUSY
    WidgetProjectionUnavailableReason.UPGRADE_REQUIRED -> WidgetRefreshResultCode.UPGRADE_REQUIRED
    WidgetProjectionUnavailableReason.ERROR -> WidgetRefreshResultCode.ERROR
}

private fun WidgetProjectionUnavailableReason.toRenderStatus(): WidgetRenderStatus = when (this) {
    WidgetProjectionUnavailableReason.UPGRADE_REQUIRED -> WidgetRenderStatus.UPGRADE
    else -> WidgetRenderStatus.ERROR
}
