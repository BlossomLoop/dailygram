package com.dailygram.reminder.widget

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.SystemClock
import java.nio.charset.StandardCharsets
import java.security.MessageDigest
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.SynchronousQueue
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit

internal data class WidgetConfigurationRollbackDebt(
    val platformWidgetId: Int,
    val expectedAppliedEpoch: Long,
    val originalBinding: WidgetConfigurationOriginalBinding?,
    val requestedNowUtc: Long,
    val attempt: Int = 0,
) {
    init {
        require(platformWidgetId > 0)
        require(expectedAppliedEpoch >= 0)
        require(requestedNowUtc >= 0)
        require(attempt in 0..WidgetConfigurationRollbackRetryScheduler.MAX_BACKOFF_INDEX)
    }

    val digest: String
        get() = MessageDigest.getInstance("SHA-256").digest(
            listOf(
                DEBT_VERSION.toString(),
                platformWidgetId.toString(),
                expectedAppliedEpoch.toString(),
                originalBinding?.habitId.orEmpty(),
                originalBinding?.sizeClass?.databaseValue.orEmpty(),
                originalBinding?.epoch?.toString().orEmpty(),
                requestedNowUtc.toString(),
            ).joinToString("\u0000").toByteArray(StandardCharsets.UTF_8),
        ).joinToString("") { "%02x".format(it.toInt() and 0xff) }

    companion object {
        const val DEBT_VERSION = 1
    }
}

internal class WidgetConfigurationRollbackDebtStore(context: Context) {
    private val preferences: SharedPreferences = context.applicationContext.getSharedPreferences(
        PREFERENCES_NAME,
        Context.MODE_PRIVATE,
    )

    fun save(debt: WidgetConfigurationRollbackDebt): Boolean = synchronized(LOCK) {
        val prefix = prefix(debt.platformWidgetId)
        val editor = preferences.edit()
            .putInt("${prefix}version", WidgetConfigurationRollbackDebt.DEBT_VERSION)
            .putString("${prefix}digest", debt.digest)
            .putLong("${prefix}applied_epoch", debt.expectedAppliedEpoch)
            .putLong("${prefix}requested_now", debt.requestedNowUtc)
            .putInt("${prefix}attempt", debt.attempt)
            .putBoolean("${prefix}has_original", debt.originalBinding != null)
        debt.originalBinding?.let { original ->
            editor
                .putString("${prefix}original_habit", original.habitId)
                .putString("${prefix}original_size", original.sizeClass.databaseValue)
                .putLong("${prefix}original_epoch", original.epoch)
        } ?: editor
            .remove("${prefix}original_habit")
            .remove("${prefix}original_size")
            .remove("${prefix}original_epoch")
        editor.commit()
    }

    fun load(platformWidgetId: Int): WidgetConfigurationRollbackDebt? = synchronized(LOCK) {
        if (platformWidgetId <= 0) return@synchronized null
        val prefix = prefix(platformWidgetId)
        if (!preferences.contains("${prefix}applied_epoch")) return@synchronized null
        runCatching {
            check(
                preferences.getInt("${prefix}version", -1) ==
                    WidgetConfigurationRollbackDebt.DEBT_VERSION,
            )
            val persistedDigest = checkNotNull(
                preferences.getString("${prefix}digest", null),
            )
            val hasOriginal = preferences.getBoolean("${prefix}has_original", false)
            val original = if (hasOriginal) {
                WidgetConfigurationOriginalBinding(
                    habitId = checkNotNull(preferences.getString("${prefix}original_habit", null)),
                    sizeClass = WidgetSizeClass.entries.single {
                        it.databaseValue == checkNotNull(
                            preferences.getString("${prefix}original_size", null),
                        )
                    },
                    epoch = preferences.getLong("${prefix}original_epoch", -1L),
                )
            } else {
                null
            }
            val debt = WidgetConfigurationRollbackDebt(
                platformWidgetId = platformWidgetId,
                expectedAppliedEpoch = preferences.getLong("${prefix}applied_epoch", -1L),
                originalBinding = original,
                requestedNowUtc = preferences.getLong("${prefix}requested_now", -1L),
                attempt = preferences.getInt("${prefix}attempt", -1),
            )
            check(debt.digest == persistedDigest)
            debt
        }.getOrNull()
    }

    fun advance(expected: WidgetConfigurationRollbackDebt): WidgetConfigurationRollbackDebt? =
        synchronized(LOCK) {
            val current = load(expected.platformWidgetId) ?: return@synchronized null
            if (current.digest != expected.digest || current.attempt != expected.attempt) {
                return@synchronized null
            }
            val next = current.copy(
                attempt = minOf(
                    current.attempt + 1,
                    WidgetConfigurationRollbackRetryScheduler.MAX_BACKOFF_INDEX,
                ),
            )
            next.takeIf(::save)
        }

    fun clear(debt: WidgetConfigurationRollbackDebt): Boolean = synchronized(LOCK) {
        val current = load(debt.platformWidgetId)
        if (current?.digest != debt.digest) {
            return@synchronized false
        }
        val prefix = prefix(debt.platformWidgetId)
        preferences.edit()
            .remove("${prefix}version")
            .remove("${prefix}digest")
            .remove("${prefix}applied_epoch")
            .remove("${prefix}requested_now")
            .remove("${prefix}attempt")
            .remove("${prefix}has_original")
            .remove("${prefix}original_habit")
            .remove("${prefix}original_size")
            .remove("${prefix}original_epoch")
            .commit()
    }

    private fun prefix(platformWidgetId: Int): String = "$platformWidgetId:"

    companion object {
        internal const val PREFERENCES_NAME = "dailygram_widget_configuration_rollback"
        private val LOCK = Any()
    }
}

internal class WidgetConfigurationRollbackRetryScheduler(
    context: Context,
    private val debtStore: WidgetConfigurationRollbackDebtStore =
        WidgetConfigurationRollbackDebtStore(context),
    private val scheduleAlarmOverride: ((WidgetConfigurationRollbackDebt) -> Unit)? = null,
) {
    private val applicationContext = context.applicationContext
    private val alarmManager = applicationContext.getSystemService(AlarmManager::class.java)

    fun persistAndSchedule(debt: WidgetConfigurationRollbackDebt): Boolean {
        require(debt.attempt == 0)
        if (!debtStore.save(debt)) return false
        return schedule(debt)
    }

    fun ensureScheduled(platformWidgetId: Int): Boolean =
        debtStore.load(platformWidgetId)?.let(::schedule) ?: false

    fun isPending(platformWidgetId: Int): Boolean = debtStore.load(platformWidgetId) != null

    internal fun pendingDebt(platformWidgetId: Int): WidgetConfigurationRollbackDebt? =
        debtStore.load(platformWidgetId)

    fun complete(debt: WidgetConfigurationRollbackDebt): Boolean {
        val current = debtStore.load(debt.platformWidgetId) ?: return false
        if (current.digest != debt.digest) return false
        if (!debtStore.clear(debt)) return false
        cancel(current)
        return true
    }

    fun prearmNext(debt: WidgetConfigurationRollbackDebt): Boolean {
        val next = debtStore.advance(debt) ?: return false
        return schedule(next)
    }

    internal fun parse(intent: Intent): WidgetConfigurationRollbackDebt? {
        val extras = intent.extras ?: return null
        if (
            intent.action != ACTION ||
            intent.`package` != applicationContext.packageName ||
            intent.component != ComponentName(
                applicationContext,
                WidgetConfigurationRollbackRetryReceiver::class.java,
            ) ||
            intent.data?.scheme != DATA_SCHEME ||
            intent.data?.authority != DATA_AUTHORITY ||
            intent.data?.pathSegments?.size != 5 ||
            !intent.categories.isNullOrEmpty() ||
            intent.type != null ||
            intent.clipData != null ||
            intent.selector != null ||
            extras.keySet() != EXTRA_FIELDS
        ) {
            return null
        }
        val widgetId = extras.get(EXTRA_WIDGET_ID) as? Int ?: return null
        val expectedEpoch = extras.get(EXTRA_EXPECTED_APPLIED_EPOCH) as? Long ?: return null
        val version = extras.get(EXTRA_DEBT_VERSION) as? Int ?: return null
        val digest = extras.get(EXTRA_DEBT_DIGEST) as? String ?: return null
        val attempt = extras.get(EXTRA_ATTEMPT) as? Int ?: return null
        if (
            intent.data?.pathSegments != listOf(
                version.toString(),
                widgetId.toString(),
                expectedEpoch.toString(),
                digest,
                attempt.toString(),
            )
        ) {
            return null
        }
        return debtStore.load(widgetId)?.takeIf {
            version == WidgetConfigurationRollbackDebt.DEBT_VERSION &&
                it.expectedAppliedEpoch == expectedEpoch &&
                it.digest == digest &&
                it.attempt == attempt
        }
    }

    private fun schedule(debt: WidgetConfigurationRollbackDebt): Boolean = runCatching {
        scheduleAlarmOverride?.invoke(debt) ?: alarmManager.setAndAllowWhileIdle(
            AlarmManager.ELAPSED_REALTIME_WAKEUP,
            Math.addExact(SystemClock.elapsedRealtime(), RETRY_DELAYS_MILLIS[debt.attempt]),
            PendingIntent.getBroadcast(
                applicationContext,
                debt.platformWidgetId,
                intentFor(debt),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            ),
        )
    }.isSuccess

    private fun cancel(debt: WidgetConfigurationRollbackDebt) {
        val pendingIntent = PendingIntent.getBroadcast(
            applicationContext,
            debt.platformWidgetId,
            tokenIntent(debt),
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
        ) ?: return
        alarmManager.cancel(pendingIntent)
        pendingIntent.cancel()
    }

    internal fun intentFor(debt: WidgetConfigurationRollbackDebt): Intent =
        tokenIntent(debt).apply {
            putExtra(EXTRA_WIDGET_ID, debt.platformWidgetId)
            putExtra(EXTRA_EXPECTED_APPLIED_EPOCH, debt.expectedAppliedEpoch)
            putExtra(EXTRA_DEBT_VERSION, WidgetConfigurationRollbackDebt.DEBT_VERSION)
            putExtra(EXTRA_DEBT_DIGEST, debt.digest)
            putExtra(EXTRA_ATTEMPT, debt.attempt)
        }

    private fun tokenIntent(debt: WidgetConfigurationRollbackDebt): Intent = Intent(ACTION).apply {
        setPackage(applicationContext.packageName)
        component = ComponentName(
            applicationContext,
            WidgetConfigurationRollbackRetryReceiver::class.java,
        )
        data = Uri.parse(
            "$DATA_SCHEME://$DATA_AUTHORITY/${WidgetConfigurationRollbackDebt.DEBT_VERSION}/" +
                "${debt.platformWidgetId}/${debt.expectedAppliedEpoch}/${debt.digest}/" +
                debt.attempt,
        )
    }

    companion object {
        const val ACTION = "com.dailygram.widget.CONFIGURATION_ROLLBACK_RETRY"
        const val EXTRA_WIDGET_ID = "dailygram.widget.configuration_rollback.id"
        const val EXTRA_EXPECTED_APPLIED_EPOCH =
            "dailygram.widget.configuration_rollback.applied_epoch"
        const val EXTRA_DEBT_VERSION = "dailygram.widget.configuration_rollback.version"
        const val EXTRA_DEBT_DIGEST = "dailygram.widget.configuration_rollback.digest"
        const val EXTRA_ATTEMPT = "dailygram.widget.configuration_rollback.attempt"
        private const val DATA_SCHEME = "dailygram"
        private const val DATA_AUTHORITY = "widget-configuration-rollback"
        internal val RETRY_DELAYS_MILLIS = longArrayOf(
            5_000L,
            30_000L,
            120_000L,
            600_000L,
            1_800_000L,
        )
        internal const val MAX_BACKOFF_INDEX = 4
        private val EXTRA_FIELDS = setOf(
            EXTRA_WIDGET_ID,
            EXTRA_EXPECTED_APPLIED_EPOCH,
            EXTRA_DEBT_VERSION,
            EXTRA_DEBT_DIGEST,
            EXTRA_ATTEMPT,
        )
    }
}

class WidgetConfigurationRollbackRetryReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val scheduler = WidgetConfigurationRollbackRetryScheduler(context)
        val debt = scheduler.parse(intent) ?: return
        val pendingResult = goAsync()
        dispatch(
            debt = debt,
            execute = EXECUTOR::execute,
            prearm = scheduler::prearmNext,
            rollback = {
                WidgetDatabaseGateway(context).rollbackSingleHabitConfiguration(
                    platformWidgetId = debt.platformWidgetId,
                    expectedAppliedEpoch = debt.expectedAppliedEpoch,
                    originalBinding = debt.originalBinding,
                    requestedNowUtc = debt.requestedNowUtc,
                )
            },
            complete = { scheduler.complete(debt) },
            refresh = { WidgetRefreshCoordinator.refreshBlocking(context) },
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
            { task -> Thread(task, "dailygram-widget-config-rollback").apply { isDaemon = true } },
            ThreadPoolExecutor.AbortPolicy(),
        )

        internal fun dispatch(
            debt: WidgetConfigurationRollbackDebt,
            execute: (Runnable) -> Unit,
            prearm: (WidgetConfigurationRollbackDebt) -> Boolean,
            rollback: () -> WidgetConfigurationRollbackResult,
            complete: () -> Unit,
            refresh: () -> Unit,
            finish: () -> Unit,
        ) {
            val armed = runCatching { prearm(debt) }.getOrDefault(false)
            if (!armed) {
                finish()
                return
            }
            try {
                execute(
                    Runnable {
                        try {
                            if (runCatching(rollback).isSuccess) {
                                runCatching(complete)
                                runCatching(refresh)
                            }
                        } finally {
                            finish()
                        }
                    },
                )
            } catch (_: RejectedExecutionException) {
                finish()
            }
        }
    }
}
