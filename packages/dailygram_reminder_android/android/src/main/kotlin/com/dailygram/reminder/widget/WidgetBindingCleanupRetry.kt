package com.dailygram.reminder.widget

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.SystemClock
import com.dailygram.reminder.storage.ReminderDatabaseErrorCode
import com.dailygram.reminder.storage.ReminderDatabaseException
import java.util.concurrent.SynchronousQueue
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit

internal class WidgetBindingEpochStore(
    context: Context,
    private val commitOverride: ((String, Long) -> Boolean)? = null,
) {
    private val preferences: SharedPreferences = context.applicationContext.getSharedPreferences(
        PREFERENCES_NAME,
        Context.MODE_PRIVATE,
    )

    fun nextEpoch(
        platformWidgetId: Int,
        kind: WidgetKind,
        requestedNow: Long,
        existingRowEpoch: Long?,
    ): Long = synchronized(LOCK) {
        require(platformWidgetId > 0)
        require(requestedNow >= 0)
        require(existingRowEpoch == null || existingRowEpoch >= 0)
        val key = "${kind.databaseValue}:$platformWidgetId"
        val persisted = if (preferences.contains(key)) preferences.getLong(key, -1L) else -1L
        check(persisted >= -1L)
        val floor = maxOf(requestedNow, persisted, existingRowEpoch ?: -1L)
        check(floor < Long.MAX_VALUE) { "Widget binding epoch exhausted." }
        val next = floor + 1L
        val committed = commitOverride?.invoke(key, next)
            ?: preferences.edit().putLong(key, next).commit()
        check(committed) { "Widget binding epoch commit failed." }
        next
    }

    companion object {
        internal const val PREFERENCES_NAME = "dailygram_widget_binding_epochs"
        private val LOCK = Any()
    }
}

internal data class WidgetBindingCleanupRetryRequest(
    val platformWidgetId: Int,
    val expectedKind: WidgetKind,
    val expectedUpdatedAtUtc: Long,
    val retryAttempt: Int,
) {
    init {
        require(platformWidgetId > 0)
        require(expectedUpdatedAtUtc >= 0)
        require(retryAttempt in 1..WidgetBindingCleanupRetryScheduler.MAX_RETRY_ATTEMPTS)
    }

    val identity: WidgetBindingDeleteIdentity
        get() = WidgetBindingDeleteIdentity(platformWidgetId, expectedKind, expectedUpdatedAtUtc)
}

internal enum class WidgetBindingCleanupDeleteResult {
    DELETED,
    DATABASE_BUSY,
    TERMINAL,
}

internal class WidgetBindingCleanupRetryScheduler(context: Context) {
    private val applicationContext = context.applicationContext
    private val alarmManager = applicationContext.getSystemService(AlarmManager::class.java)

    fun schedule(identity: WidgetBindingDeleteIdentity, retryAttempt: Int): Boolean {
        if (retryAttempt !in 1..MAX_RETRY_ATTEMPTS) return false
        val pendingIntent = PendingIntent.getBroadcast(
            applicationContext,
            requestCode(identity),
            intentFor(identity, retryAttempt),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        alarmManager.setAndAllowWhileIdle(
            AlarmManager.ELAPSED_REALTIME_WAKEUP,
            Math.addExact(SystemClock.elapsedRealtime(), RETRY_DELAYS_MILLIS[retryAttempt - 1]),
            pendingIntent,
        )
        return true
    }

    fun cancel(identity: WidgetBindingDeleteIdentity) {
        val pendingIntent = PendingIntent.getBroadcast(
            applicationContext,
            requestCode(identity),
            tokenIntent(identity),
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
        ) ?: return
        alarmManager.cancel(pendingIntent)
        pendingIntent.cancel()
    }

    fun isPending(identity: WidgetBindingDeleteIdentity): Boolean = PendingIntent.getBroadcast(
        applicationContext,
        requestCode(identity),
        tokenIntent(identity),
        PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
    ) != null

    internal fun intentFor(identity: WidgetBindingDeleteIdentity, retryAttempt: Int): Intent {
        val request = WidgetBindingCleanupRetryRequest(
            identity.platformWidgetId,
            identity.kind,
            identity.updatedAtUtc,
            retryAttempt,
        )
        return Intent(ACTION).apply {
            setPackage(applicationContext.packageName)
            component = ComponentName(
                applicationContext,
                WidgetBindingCleanupRetryReceiver::class.java,
            )
            data = tokenUri(request.identity)
            putExtra(EXTRA_WIDGET_ID, request.platformWidgetId)
            putExtra(EXTRA_EXPECTED_KIND, request.expectedKind.databaseValue)
            putExtra(EXTRA_EXPECTED_UPDATED_AT, request.expectedUpdatedAtUtc)
            putExtra(EXTRA_RETRY_ATTEMPT, request.retryAttempt)
        }
    }

    private fun tokenIntent(identity: WidgetBindingDeleteIdentity): Intent = Intent(ACTION).apply {
        setPackage(applicationContext.packageName)
        component = ComponentName(
            applicationContext,
            WidgetBindingCleanupRetryReceiver::class.java,
        )
        data = tokenUri(identity)
    }

    private fun tokenUri(identity: WidgetBindingDeleteIdentity): Uri = Uri.parse(
        "dailygram://widget-binding-cleanup/${identity.kind.databaseValue}/" +
            "${identity.platformWidgetId}/${identity.updatedAtUtc}",
    )

    private fun requestCode(identity: WidgetBindingDeleteIdentity): Int =
        31 * (31 * identity.platformWidgetId + identity.kind.ordinal) +
            (identity.updatedAtUtc xor (identity.updatedAtUtc ushr 32)).toInt()

    companion object {
        const val ACTION = "com.dailygram.widget.BINDING_CLEANUP_RETRY"
        const val EXTRA_WIDGET_ID = "dailygram.widget.cleanup.id"
        const val EXTRA_EXPECTED_KIND = "dailygram.widget.cleanup.kind"
        const val EXTRA_EXPECTED_UPDATED_AT = "dailygram.widget.cleanup.updated_at"
        const val EXTRA_RETRY_ATTEMPT = "dailygram.widget.cleanup.attempt"
        const val MAX_RETRY_ATTEMPTS = 3
        internal val EXTRA_FIELDS = setOf(
            EXTRA_WIDGET_ID,
            EXTRA_EXPECTED_KIND,
            EXTRA_EXPECTED_UPDATED_AT,
            EXTRA_RETRY_ATTEMPT,
        )
        private val RETRY_DELAYS_MILLIS = longArrayOf(5_000L, 15_000L, 30_000L)
    }
}

class WidgetBindingCleanupRetryReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val request = parseIntent(context, intent) ?: return
        val pendingResult = goAsync()
        val applicationContext = context.applicationContext
        val scheduler = WidgetBindingCleanupRetryScheduler(applicationContext)
        dispatch(
            request = request,
            execute = EXECUTOR::execute,
            delete = {
                try {
                    WidgetDatabaseGateway(applicationContext).deleteBinding(request.identity)
                    WidgetBindingCleanupDeleteResult.DELETED
                } catch (error: ReminderDatabaseException) {
                    if (error.code == ReminderDatabaseErrorCode.DATABASE_BUSY) {
                        WidgetBindingCleanupDeleteResult.DATABASE_BUSY
                    } else {
                        WidgetBindingCleanupDeleteResult.TERMINAL
                    }
                } catch (_: RuntimeException) {
                    WidgetBindingCleanupDeleteResult.TERMINAL
                }
            },
            schedule = scheduler::schedule,
            cancel = { scheduler.cancel(request.identity) },
            finish = pendingResult::finish,
        )
    }

    companion object {
        private val EXECUTOR = ThreadPoolExecutor(
            1,
            1,
            0L,
            TimeUnit.MILLISECONDS,
            SynchronousQueue(),
            { task -> Thread(task, "dailygram-widget-cleanup").apply { isDaemon = true } },
            ThreadPoolExecutor.AbortPolicy(),
        )

        internal fun parseIntent(
            context: Context,
            intent: Intent,
        ): WidgetBindingCleanupRetryRequest? = runCatching {
            if (intent.action != WidgetBindingCleanupRetryScheduler.ACTION ||
                intent.`package` != context.packageName ||
                intent.component != ComponentName(
                    context,
                    WidgetBindingCleanupRetryReceiver::class.java,
                ) ||
                intent.categories != null || intent.type != null ||
                intent.selector != null || intent.clipData != null
            ) {
                return@runCatching null
            }
            val extras = intent.extras ?: return@runCatching null
            if (extras.keySet() != WidgetBindingCleanupRetryScheduler.EXTRA_FIELDS) {
                return@runCatching null
            }
            @Suppress("DEPRECATION")
            val widgetId = extras.get(WidgetBindingCleanupRetryScheduler.EXTRA_WIDGET_ID) as? Int
                ?: return@runCatching null
            @Suppress("DEPRECATION")
            val expectedKindRaw = extras.get(
                WidgetBindingCleanupRetryScheduler.EXTRA_EXPECTED_KIND,
            ) as? String ?: return@runCatching null
            val expectedKind = WidgetKind.entries.singleOrNull {
                it.databaseValue == expectedKindRaw
            } ?: return@runCatching null
            @Suppress("DEPRECATION")
            val expectedUpdatedAtUtc = extras.get(
                WidgetBindingCleanupRetryScheduler.EXTRA_EXPECTED_UPDATED_AT,
            ) as? Long ?: return@runCatching null
            @Suppress("DEPRECATION")
            val attempt = extras.get(
                WidgetBindingCleanupRetryScheduler.EXTRA_RETRY_ATTEMPT,
            ) as? Int ?: return@runCatching null
            val request = WidgetBindingCleanupRetryRequest(
                widgetId,
                expectedKind,
                expectedUpdatedAtUtc,
                attempt,
            )
            if (intent.dataString !=
                "dailygram://widget-binding-cleanup/${request.expectedKind.databaseValue}/" +
                "${request.platformWidgetId}/${request.expectedUpdatedAtUtc}"
            ) {
                return@runCatching null
            }
            request
        }.getOrNull()

        internal fun dispatch(
            request: WidgetBindingCleanupRetryRequest,
            execute: (Runnable) -> Unit,
            delete: () -> WidgetBindingCleanupDeleteResult,
            schedule: (WidgetBindingDeleteIdentity, Int) -> Boolean,
            cancel: () -> Unit,
            finish: () -> Unit,
        ) {
            fun retryOrCancel() {
                val nextAttempt = request.retryAttempt + 1
                val scheduled = nextAttempt <= WidgetBindingCleanupRetryScheduler.MAX_RETRY_ATTEMPTS &&
                    runCatching {
                        schedule(request.identity, nextAttempt)
                    }.getOrDefault(false)
                if (!scheduled) runCatching(cancel)
            }
            try {
                execute {
                    try {
                        when (runCatching(delete).getOrDefault(
                            WidgetBindingCleanupDeleteResult.TERMINAL,
                        )) {
                            WidgetBindingCleanupDeleteResult.DATABASE_BUSY -> retryOrCancel()
                            WidgetBindingCleanupDeleteResult.DELETED,
                            WidgetBindingCleanupDeleteResult.TERMINAL -> runCatching(cancel)
                        }
                    } finally {
                        finish()
                    }
                }
            } catch (_: RuntimeException) {
                try {
                    retryOrCancel()
                } finally {
                    finish()
                }
            }
        }
    }
}

internal data class WidgetBindingReconcileRetryRequest(
    val retryAttempt: Int,
) {
    init {
        require(retryAttempt in 1..WidgetBindingReconcileRetryScheduler.MAX_RETRY_ATTEMPTS)
    }
}

internal class WidgetBindingReconcileRetryScheduler(context: Context) {
    private val applicationContext = context.applicationContext
    private val alarmManager = applicationContext.getSystemService(AlarmManager::class.java)

    fun schedule(retryAttempt: Int): Boolean {
        if (retryAttempt !in 1..MAX_RETRY_ATTEMPTS) return false
        val pendingIntent = PendingIntent.getBroadcast(
            applicationContext,
            REQUEST_CODE,
            intentFor(retryAttempt),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        alarmManager.setAndAllowWhileIdle(
            AlarmManager.ELAPSED_REALTIME_WAKEUP,
            Math.addExact(SystemClock.elapsedRealtime(), RETRY_DELAYS_MILLIS[retryAttempt - 1]),
            pendingIntent,
        )
        return true
    }

    fun cancel() {
        val pendingIntent = PendingIntent.getBroadcast(
            applicationContext,
            REQUEST_CODE,
            intentFor(1),
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
        ) ?: return
        alarmManager.cancel(pendingIntent)
        pendingIntent.cancel()
    }

    internal fun intentFor(retryAttempt: Int): Intent {
        val request = WidgetBindingReconcileRetryRequest(retryAttempt)
        return Intent(ACTION).apply {
            setPackage(applicationContext.packageName)
            component = ComponentName(
                applicationContext,
                WidgetBindingReconcileRetryReceiver::class.java,
            )
            data = Uri.parse(DATA_URI)
            putExtra(EXTRA_RETRY_ATTEMPT, request.retryAttempt)
        }
    }

    companion object {
        const val ACTION = "com.dailygram.widget.BINDING_RECONCILE_RETRY"
        const val EXTRA_RETRY_ATTEMPT = "dailygram.widget.reconcile.attempt"
        const val MAX_RETRY_ATTEMPTS = 3
        internal const val DATA_URI = "dailygram://widget-binding-reconcile"
        internal val EXTRA_FIELDS = setOf(EXTRA_RETRY_ATTEMPT)
        private const val REQUEST_CODE = 0xD617
        private val RETRY_DELAYS_MILLIS = longArrayOf(5_000L, 15_000L, 30_000L)
    }
}

class WidgetBindingReconcileRetryReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val request = parseIntent(context, intent) ?: return
        val pendingResult = goAsync()
        val applicationContext = context.applicationContext
        val scheduler = WidgetBindingReconcileRetryScheduler(applicationContext)
        dispatch(
            request = request,
            execute = EXECUTOR::execute,
            reconcile = {
                when (WidgetRefreshCoordinator(applicationContext).refreshNow()) {
                    WidgetRefreshResultCode.SUCCESS -> WidgetBindingReconcileResult.SUCCESS
                    WidgetRefreshResultCode.DATABASE_BUSY ->
                        WidgetBindingReconcileResult.DATABASE_BUSY
                    else -> WidgetBindingReconcileResult.TERMINAL
                }
            },
            schedule = scheduler::schedule,
            cancel = scheduler::cancel,
            finish = pendingResult::finish,
        )
    }

    companion object {
        private val EXECUTOR = ThreadPoolExecutor(
            1,
            1,
            0L,
            TimeUnit.MILLISECONDS,
            SynchronousQueue(),
            { task -> Thread(task, "dailygram-widget-reconcile").apply { isDaemon = true } },
            ThreadPoolExecutor.AbortPolicy(),
        )

        internal fun parseIntent(
            context: Context,
            intent: Intent,
        ): WidgetBindingReconcileRetryRequest? = runCatching {
            if (intent.action != WidgetBindingReconcileRetryScheduler.ACTION ||
                intent.`package` != context.packageName ||
                intent.component != ComponentName(
                    context,
                    WidgetBindingReconcileRetryReceiver::class.java,
                ) ||
                intent.dataString != WidgetBindingReconcileRetryScheduler.DATA_URI ||
                intent.categories != null || intent.type != null ||
                intent.selector != null || intent.clipData != null
            ) {
                return@runCatching null
            }
            val extras = intent.extras ?: return@runCatching null
            if (extras.keySet() != WidgetBindingReconcileRetryScheduler.EXTRA_FIELDS) {
                return@runCatching null
            }
            @Suppress("DEPRECATION")
            val attempt = extras.get(
                WidgetBindingReconcileRetryScheduler.EXTRA_RETRY_ATTEMPT,
            ) as? Int ?: return@runCatching null
            WidgetBindingReconcileRetryRequest(attempt)
        }.getOrNull()

        internal fun dispatch(
            request: WidgetBindingReconcileRetryRequest,
            execute: (Runnable) -> Unit,
            reconcile: () -> WidgetBindingReconcileResult,
            schedule: (Int) -> Boolean,
            cancel: () -> Unit,
            finish: () -> Unit,
        ) {
            fun retryOrCancel() {
                val nextAttempt = request.retryAttempt + 1
                val scheduled = nextAttempt <= WidgetBindingReconcileRetryScheduler.MAX_RETRY_ATTEMPTS &&
                    runCatching { schedule(nextAttempt) }.getOrDefault(false)
                if (!scheduled) runCatching(cancel)
            }
            try {
                execute {
                    try {
                        when (runCatching(reconcile).getOrDefault(
                            WidgetBindingReconcileResult.TERMINAL,
                        )) {
                            WidgetBindingReconcileResult.DATABASE_BUSY -> retryOrCancel()
                            WidgetBindingReconcileResult.SUCCESS,
                            WidgetBindingReconcileResult.TERMINAL -> runCatching(cancel)
                        }
                    } finally {
                        finish()
                    }
                }
            } catch (_: RuntimeException) {
                try {
                    retryOrCancel()
                } finally {
                    finish()
                }
            }
        }
    }
}
