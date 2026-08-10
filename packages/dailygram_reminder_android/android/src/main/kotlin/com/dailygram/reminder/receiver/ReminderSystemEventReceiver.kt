package com.dailygram.reminder.receiver

import android.app.AlarmManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import com.dailygram.reminder.scheduler.AlarmIdentity
import com.dailygram.reminder.scheduler.AlarmScheduleMode
import com.dailygram.reminder.scheduler.AndroidAlarmGateway
import com.dailygram.reminder.scheduler.ReminderScheduleRequest
import com.dailygram.reminder.storage.FutureReminderProjection
import com.dailygram.reminder.storage.ReminderContractException
import com.dailygram.reminder.storage.ReminderDatabaseErrorCode
import com.dailygram.reminder.storage.ReminderDatabaseException
import com.dailygram.reminder.storage.ReminderProjectionIdentity
import com.dailygram.reminder.storage.SystemRecoveryEvent
import com.dailygram.reminder.storage.ReminderDatabaseGateway
import com.dailygram.reminder.work.ReminderWorkEnqueuer
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.SynchronousQueue
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit

internal enum class SystemEvent(
    val action: String,
    val code: String,
    val requestCode: Int,
    val recoveryEvent: SystemRecoveryEvent?,
) {
    BOOT(Intent.ACTION_BOOT_COMPLETED, "boot", 7_101, SystemRecoveryEvent.BOOT),
    PACKAGE_REPLACED(Intent.ACTION_MY_PACKAGE_REPLACED, "package", 7_102, null),
    TIME_CHANGED(Intent.ACTION_TIME_CHANGED, "time", 7_103, SystemRecoveryEvent.TIME_CHANGED),
    TIMEZONE_CHANGED(
        Intent.ACTION_TIMEZONE_CHANGED,
        "timezone",
        7_104,
        SystemRecoveryEvent.TIMEZONE_CHANGED,
    ),
    EXACT_ALARM_PERMISSION_CHANGED(
        AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED,
        "exact",
        7_105,
        SystemRecoveryEvent.EXACT_ALARM_PERMISSION_CHANGED,
    ),
}

internal enum class SystemEventProcessingCode {
    ENQUEUED,
    WORK_ENQUEUE_FAILED,
    RETRY_SCHEDULED,
    PERMANENT_FAILURE,
}

internal data class SystemEventOperations(
    val readFuture: (Long) -> List<FutureReminderProjection>,
    val restoreAlarm: (FutureReminderProjection) -> Unit,
    val recordRecovery: (SystemRecoveryEvent, List<ReminderProjectionIdentity>, Long) -> Long,
    val advanceGeneration: () -> Long,
    val enqueue: (Long) -> Unit,
    val scheduleRetry: (SystemEvent, Long) -> Unit,
    val cancelRetry: (SystemEvent) -> Unit,
)

internal class ReminderSystemEventProcessor(
    private val operations: SystemEventOperations,
) {
    fun process(event: SystemEvent, nowUtc: Long): SystemEventProcessingCode {
        if (nowUtc < 0) return SystemEventProcessingCode.PERMANENT_FAILURE
        return try {
            val generation = if (event == SystemEvent.PACKAGE_REPLACED) {
                operations.advanceGeneration()
            } else if (event == SystemEvent.BOOT) {
                val failed = operations.readFuture(nowUtc).mapNotNull { projection ->
                    try {
                        operations.restoreAlarm(projection)
                        null
                    } catch (_: RuntimeException) {
                        ReminderProjectionIdentity(projection.id, projection.scheduleRevision)
                    }
                }
                operations.recordRecovery(SystemRecoveryEvent.BOOT, failed, nowUtc)
            } else {
                operations.recordRecovery(
                    requireNotNull(event.recoveryEvent),
                    emptyList(),
                    nowUtc,
                )
            }
            try {
                operations.enqueue(generation)
                runCatching { operations.cancelRetry(event) }
                SystemEventProcessingCode.ENQUEUED
            } catch (_: RuntimeException) {
                try {
                    operations.scheduleRetry(event, nowUtc)
                    SystemEventProcessingCode.RETRY_SCHEDULED
                } catch (_: RuntimeException) {
                    SystemEventProcessingCode.WORK_ENQUEUE_FAILED
                }
            }
        } catch (error: ReminderDatabaseException) {
            if (error.code == ReminderDatabaseErrorCode.DATABASE_BUSY ||
                error.code == ReminderDatabaseErrorCode.GENERATION_CONFLICT
            ) {
                try {
                    operations.scheduleRetry(event, nowUtc)
                    SystemEventProcessingCode.RETRY_SCHEDULED
                } catch (_: RuntimeException) {
                    SystemEventProcessingCode.PERMANENT_FAILURE
                }
            } else {
                SystemEventProcessingCode.PERMANENT_FAILURE
            }
        } catch (_: ReminderContractException) {
            SystemEventProcessingCode.PERMANENT_FAILURE
        } catch (_: RuntimeException) {
            SystemEventProcessingCode.PERMANENT_FAILURE
        }
    }
}

class ReminderSystemEventReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val event = parseIntent(intent) ?: return
        val pendingResult = goAsync()
        val applicationContext = context.applicationContext
        val retryScheduler = SystemEventRetryScheduler(applicationContext)
        dispatch(
            event = event,
            nowUtc = System.currentTimeMillis(),
            execute = executor::execute,
            process = { processProduction(applicationContext, retryScheduler, event) },
            retry = retryScheduler::schedule,
            finish = pendingResult::finish,
        )
    }

    companion object {
        private const val LOG_TAG = "DailygramSystemEvent"
        private const val TIME_PREFERENCE_EXTRA =
            "android.intent.extra.TIME_PREF_24_HOUR_FORMAT"
        private const val SYSTEM_USER_HANDLE_EXTRA = "android.intent.extra.user_handle"
        internal val executor = ThreadPoolExecutor(
            2,
            2,
            0,
            TimeUnit.SECONDS,
            SynchronousQueue(),
            { task -> Thread(task, "dailygram-system-event").apply { isDaemon = true } },
            ThreadPoolExecutor.AbortPolicy(),
        )
        @Volatile
        internal var operationsFactory:
            ((Context, SystemEventRetryScheduler) -> SystemEventOperations)? = null

        internal fun dispatch(
            event: SystemEvent,
            nowUtc: Long,
            execute: (Runnable) -> Unit,
            process: () -> Unit,
            retry: (SystemEvent, Long) -> Unit,
            finish: () -> Unit,
        ) {
            try {
                execute {
                    try {
                        process()
                    } finally {
                        finish()
                    }
                }
            } catch (_: RejectedExecutionException) {
                try {
                    retry(event, nowUtc)
                } catch (_: RuntimeException) {
                    Log.e(LOG_TAG, "system_event_${event.code}_retry_schedule_failed")
                } finally {
                    finish()
                }
            }
        }

        private fun productionProcessor(
            context: Context,
            retryScheduler: SystemEventRetryScheduler,
        ): ReminderSystemEventProcessor {
            operationsFactory?.let { factory ->
                return ReminderSystemEventProcessor(factory(context, retryScheduler))
            }
            val databaseGateway = ReminderDatabaseGateway(context)
            val alarmGateway = AndroidAlarmGateway(context)
            return ReminderSystemEventProcessor(
                SystemEventOperations(
                    readFuture = databaseGateway::readSystemRecoveryFuture,
                    restoreAlarm = { projection ->
                        val identity = AlarmIdentity(projection.id, projection.scheduleRevision)
                        val mode = if (projection.scheduledMode == "exact") {
                            AlarmScheduleMode.EXACT
                        } else {
                            AlarmScheduleMode.ORDINARY
                        }
                        val request = ReminderScheduleRequest(
                            id = projection.id,
                            revision = projection.scheduleRevision,
                            fireAtUtcMillis = projection.fireAtUtc,
                            expiresAtUtcMillis = projection.expiresAtUtc,
                            payloadVersion = projection.payloadVersion,
                            payloadJson = projection.payloadJson,
                            preferredMode = mode,
                        )
                        if (mode == AlarmScheduleMode.EXACT) {
                            alarmGateway.scheduleExact(identity, request)
                        } else {
                            alarmGateway.scheduleOrdinary(identity, request)
                        }
                    },
                    recordRecovery = databaseGateway::recordSystemRecovery,
                    advanceGeneration = databaseGateway::advanceSystemGeneration,
                    enqueue = ReminderWorkEnqueuer(context)::enqueue,
                    scheduleRetry = retryScheduler::schedule,
                    cancelRetry = retryScheduler::cancel,
                ),
            )
        }

        internal fun processProduction(
            context: Context,
            retryScheduler: SystemEventRetryScheduler,
            event: SystemEvent,
        ) {
            val code = productionProcessor(context, retryScheduler)
                .process(event, System.currentTimeMillis())
            if (code != SystemEventProcessingCode.ENQUEUED) {
                Log.e(LOG_TAG, "system_event_${event.code}_${code.name.lowercase()}")
            }
        }

        internal fun parseIntent(intent: Intent): SystemEvent? {
            val event = SystemEvent.entries.singleOrNull { it.action == intent.action } ?: return null
            if (intent.data != null || intent.categories != null) return null
            val extras = intent.extras
            val keys = extras?.keySet().orEmpty()
            return when (event) {
                SystemEvent.BOOT,
                SystemEvent.PACKAGE_REPLACED -> event.takeIf {
                    keys.isEmpty() ||
                        keys == setOf(SYSTEM_USER_HANDLE_EXTRA) &&
                        (extras?.getInt(SYSTEM_USER_HANDLE_EXTRA, -1) ?: -1) >= 0
                }
                SystemEvent.TIMEZONE_CHANGED -> event.takeIf {
                    keys == setOf(Intent.EXTRA_TIMEZONE) &&
                        !intent.getStringExtra(Intent.EXTRA_TIMEZONE).isNullOrBlank()
                }
                SystemEvent.TIME_CHANGED -> event.takeIf {
                    keys.isEmpty() ||
                        keys == setOf(TIME_PREFERENCE_EXTRA) &&
                        intent.getIntExtra(TIME_PREFERENCE_EXTRA, -1) >= 0
                }
                else -> event.takeIf { keys.isEmpty() }
            }
        }
    }
}
