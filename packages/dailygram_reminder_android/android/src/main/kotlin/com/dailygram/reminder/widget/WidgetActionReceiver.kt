package com.dailygram.reminder.widget

import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.util.Log
import java.time.ZoneId
import java.util.concurrent.SynchronousQueue
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit

internal data class WidgetActionTrigger(
    val request: WidgetRecordWriteRequest,
    val retryAttempt: Int,
)

class WidgetActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val nowUtc = System.currentTimeMillis()
        val trigger = parseIntent(
            context = context,
            intent = intent,
            nowUtc = nowUtc,
            timezoneId = ZoneId.systemDefault().id,
        ) ?: return
        val pendingResult = goAsync()
        val applicationContext = context.applicationContext
        val retryScheduler = WidgetActionRetryScheduler(applicationContext)
        dispatch(
            trigger = trigger,
            execute = executor::execute,
            write = { WidgetRecordWriter(applicationContext).write(trigger.request) },
            scheduleRetry = { request, attempt -> retryScheduler.schedule(request, attempt) },
            cancelRetry = { retryScheduler.cancel(trigger.request) },
            finish = pendingResult::finish,
        )
    }

    companion object {
        private const val LOG_TAG = "DailygramWidgetAction"
        internal val executor = ThreadPoolExecutor(
            2,
            2,
            0L,
            TimeUnit.SECONDS,
            SynchronousQueue(),
            { task -> Thread(task, "dailygram-widget-action").apply { isDaemon = true } },
            ThreadPoolExecutor.AbortPolicy(),
        )

        internal fun parseIntent(
            context: Context,
            intent: Intent,
            nowUtc: Long,
            timezoneId: String,
        ): WidgetActionTrigger? = runCatching {
            if (nowUtc < 0L || timezoneId.isBlank()) return@runCatching null
            val expectedComponent = ComponentName(
                context.packageName,
                WidgetActionIdentity.RECEIVER_CLASS_NAME,
            )
            if (intent.`package` != context.packageName || intent.component != expectedComponent ||
                intent.categories != null || intent.type != null || intent.selector != null ||
                intent.clipData != null
            ) {
                return@runCatching null
            }
            val retry = intent.action == WidgetActionRetryScheduler.RETRY_ACTION
            if (!retry && intent.action != WidgetActionIdentity.ACTION) return@runCatching null
            val extras = intent.extras ?: return@runCatching null
            val expectedFields = if (retry) {
                WidgetActionRetryScheduler.RETRY_EXTRA_FIELDS
            } else {
                WidgetActionIdentity.EXTRA_FIELDS
            }
            if (extras.keySet() != expectedFields) return@runCatching null

            val actionValue = extras.strictString(WidgetActionIdentity.EXTRA_RECORD_ACTION)
                ?: return@runCatching null
            val action = WidgetRecordAction.entries.singleOrNull {
                it.databaseValue == actionValue
            } ?: return@runCatching null
            val identity = WidgetActionIdentity(
                providerClassName = extras.strictString(WidgetActionIdentity.EXTRA_PROVIDER_CLASS)
                    ?: return@runCatching null,
                platformWidgetId = extras.strictInt(WidgetActionIdentity.EXTRA_WIDGET_ID)
                    ?: return@runCatching null,
                habitId = extras.strictString(WidgetActionIdentity.EXTRA_HABIT_ID)
                    ?: return@runCatching null,
                businessDate = extras.strictString(WidgetActionIdentity.EXTRA_BUSINESS_DATE)
                    ?: return@runCatching null,
                recordAction = action,
                operandMilli = extras.strictLong(WidgetActionIdentity.EXTRA_OPERAND_MILLI)
                    ?: return@runCatching null,
                operationId = extras.strictString(WidgetActionIdentity.EXTRA_OPERATION_ID)
                    ?: return@runCatching null,
            )

            if (!retry) {
                if (intent.dataString != identity.dataUri) {
                    return@runCatching null
                }
                return@runCatching WidgetActionTrigger(
                    request = WidgetRecordWriteRequest(
                        identity = identity,
                        appliedAtUtc = nowUtc,
                        nowUtc = nowUtc,
                        timezoneId = timezoneId,
                    ),
                    retryAttempt = 0,
                )
            }

            val appliedAtUtc = extras.strictLong(WidgetActionRetryScheduler.EXTRA_APPLIED_AT_UTC)
                ?: return@runCatching null
            val retryAttempt = extras.strictInt(WidgetActionRetryScheduler.EXTRA_RETRY_ATTEMPT)
                ?: return@runCatching null
            val payloadDigest = extras.strictString(
                WidgetActionRetryScheduler.EXTRA_RETRY_PAYLOAD_SHA256,
            ) ?: return@runCatching null
            if (retryAttempt !in 1..WidgetActionRetryScheduler.MAX_RETRY_ATTEMPTS) {
                return@runCatching null
            }
            val request = WidgetRecordWriteRequest(
                identity = identity,
                appliedAtUtc = appliedAtUtc,
                nowUtc = nowUtc,
                timezoneId = timezoneId,
            )
            if (intent.dataString != WidgetActionRetryScheduler.retryDataUri(request)) {
                return@runCatching null
            }
            if (payloadDigest != WidgetActionRetryScheduler.retryPayloadSha256(
                    request,
                    retryAttempt,
                )
            ) {
                return@runCatching null
            }
            WidgetActionTrigger(request, retryAttempt)
        }.getOrNull()

        internal fun dispatch(
            trigger: WidgetActionTrigger,
            execute: (Runnable) -> Unit,
            write: () -> WidgetRecordWriteResult,
            scheduleRetry: (WidgetRecordWriteRequest, Int) -> Boolean,
            cancelRetry: () -> Unit,
            finish: () -> Unit,
        ) {
            fun cancel() {
                runCatching(cancelRetry)
            }

            fun retryOrCancel() {
                val scheduled = runCatching {
                    scheduleRetry(trigger.request, trigger.retryAttempt + 1)
                }.getOrDefault(false)
                if (!scheduled) cancel()
            }

            try {
                execute {
                    try {
                        when (write().code) {
                            WidgetRecordWriteCode.APPLIED,
                            WidgetRecordWriteCode.DUPLICATE,
                            WidgetRecordWriteCode.STALE_BUSINESS_DATE,
                            WidgetRecordWriteCode.INELIGIBLE,
                            WidgetRecordWriteCode.PERMANENT_FAILURE -> cancel()
                            WidgetRecordWriteCode.RETRYABLE_FAILURE,
                            WidgetRecordWriteCode.ENQUEUE_FAILED -> retryOrCancel()
                        }
                    } catch (_: RuntimeException) {
                        Log.e(LOG_TAG, "widget_action_processing_failed")
                        cancel()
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

        private fun Bundle.strictString(key: String): String? = strictValue(key) as? String

        private fun Bundle.strictInt(key: String): Int? = strictValue(key) as? Int

        private fun Bundle.strictLong(key: String): Long? = strictValue(key) as? Long

        @Suppress("DEPRECATION")
        private fun Bundle.strictValue(key: String): Any? = get(key)
    }
}
