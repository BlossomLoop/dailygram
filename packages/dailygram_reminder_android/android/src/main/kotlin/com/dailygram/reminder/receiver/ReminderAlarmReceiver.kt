package com.dailygram.reminder.receiver

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.util.Log
import com.dailygram.reminder.notification.AndroidReminderCapabilitySource
import com.dailygram.reminder.notification.ReminderNotificationFactory
import com.dailygram.reminder.scheduler.AlarmIdentity
import com.dailygram.reminder.scheduler.AndroidAlarmGateway
import com.dailygram.reminder.scheduler.ReminderCapabilities
import com.dailygram.reminder.storage.ReminderContractException
import com.dailygram.reminder.storage.ReminderDatabaseException
import com.dailygram.reminder.storage.ReminderDatabaseGateway
import com.dailygram.reminder.storage.ReminderProjection
import com.dailygram.reminder.storage.ReceiverDeliveryClaimResult
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.SynchronousQueue
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit

enum class ReceiverProcessingCode {
    DELIVERED,
    BLOCKED,
    NO_OP,
    INVALID_INTENT,
    CONTRACT_FAILED,
    DATABASE_FAILED,
    NOTIFICATION_FAILED,
}

class ReminderAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val trigger = parseTrigger(intent) ?: return
        val pendingResult = goAsync()
        try {
            executor.execute {
                try {
                    processValidated(
                        context = context.applicationContext,
                        trigger = trigger,
                        nowUtc = System.currentTimeMillis(),
                        capabilitySource = {
                            AndroidReminderCapabilitySource(context.applicationContext).read()
                        },
                        gateway = ReminderDatabaseGateway(context.applicationContext),
                        notificationPublisher = {
                            ReminderNotificationFactory(context.applicationContext).show(it)
                        },
                    )
                } finally {
                    pendingResult.finish()
                }
            }
        } catch (_: RejectedExecutionException) {
            try {
                val nowUtc = System.currentTimeMillis()
                if (!ReceiverRetryScheduler(context.applicationContext)
                        .schedule(intent, trigger, nowUtc)
                ) {
                    Log.e(LOG_TAG, "receiver_retry_schedule_failed")
                }
            } catch (_: RuntimeException) {
                Log.e(LOG_TAG, "receiver_retry_schedule_failed")
            } finally {
                pendingResult.finish()
            }
        }
    }

    companion object {
        private const val LOG_TAG = "DailygramReminder"
        private val intentFields = setOf(
            AndroidAlarmGateway.EXTRA_ID,
            AndroidAlarmGateway.EXTRA_REVISION,
            AndroidAlarmGateway.EXTRA_FIRE_AT_UTC_MILLIS,
            AndroidAlarmGateway.EXTRA_EXPIRES_AT_UTC_MILLIS,
            AndroidAlarmGateway.EXTRA_PAYLOAD_VERSION,
            AndroidAlarmGateway.EXTRA_PAYLOAD_JSON,
        )
        internal val executor = ThreadPoolExecutor(
            2,
            2,
            0,
            TimeUnit.SECONDS,
            SynchronousQueue(),
            { task -> Thread(task, "dailygram-reminder-receiver").apply { isDaemon = true } },
            ThreadPoolExecutor.AbortPolicy(),
        )

        internal fun process(
            context: Context,
            intent: Intent,
            nowUtc: Long,
            capabilitySource: () -> ReminderCapabilities,
            gateway: ReminderDatabaseGateway,
            notificationPublisher: (ReminderProjection) -> Unit,
        ): ReceiverProcessingCode {
            val trigger = parseTrigger(intent) ?: return ReceiverProcessingCode.INVALID_INTENT
            return processValidated(
                context = context,
                trigger = trigger,
                nowUtc = nowUtc,
                capabilitySource = capabilitySource,
                gateway = gateway,
                notificationPublisher = notificationPublisher,
            )
        }

        private fun processValidated(
            context: Context,
            trigger: ReceiverTrigger,
            nowUtc: Long,
            capabilitySource: () -> ReminderCapabilities,
            gateway: ReminderDatabaseGateway,
            notificationPublisher: (ReminderProjection) -> Unit,
        ): ReceiverProcessingCode {
            val capabilities = try {
                capabilitySource()
            } catch (_: RuntimeException) {
                Log.e(LOG_TAG, "capability_read_failed")
                return ReceiverProcessingCode.NO_OP
            }
            val blockedReason = when {
                !capabilities.runtimePermissionGranted || !capabilities.appNotificationsEnabled ->
                    "permission_blocked"
                !capabilities.channelEnabled -> "channel_blocked"
                else -> null
            }
            val claim = try {
                gateway.claimReceiverDelivery(
                    id = trigger.id,
                    scheduleRevision = trigger.revision,
                    fireAtUtc = trigger.fireAtUtc,
                    expiresAtUtc = trigger.expiresAtUtc,
                    payloadVersion = trigger.payloadVersion,
                    payloadJson = trigger.payloadJson,
                    nowUtc = nowUtc,
                    blockedReason = blockedReason?.let {
                        com.dailygram.reminder.storage.DatabaseContract.parseSuppressionReason(it)
                    },
                )
            } catch (_: ReminderContractException) {
                Log.e(LOG_TAG, "receiver_contract_failed")
                return ReceiverProcessingCode.CONTRACT_FAILED
            } catch (_: ReminderDatabaseException) {
                Log.e(LOG_TAG, "receiver_database_failed")
                return ReceiverProcessingCode.DATABASE_FAILED
            }
            val projection = when (claim) {
                ReceiverDeliveryClaimResult.Blocked -> return ReceiverProcessingCode.BLOCKED
                ReceiverDeliveryClaimResult.NoOp -> return ReceiverProcessingCode.NO_OP
                is ReceiverDeliveryClaimResult.Selected -> claim.projection
            }
            return try {
                notificationPublisher(projection)
                ReceiverProcessingCode.DELIVERED
            } catch (_: RuntimeException) {
                Log.e(LOG_TAG, "notification_publish_failed")
                ReceiverProcessingCode.NOTIFICATION_FAILED
            }
        }

        private fun parseTrigger(intent: Intent): ReceiverTrigger? = runCatching {
            if (intent.action != AlarmIdentity.ACTION) return@runCatching null
            val extras = intent.extras ?: return@runCatching null
            if (extras.keySet() != intentFields) return@runCatching null
            val id = extras.strictString(AndroidAlarmGateway.EXTRA_ID) ?: return@runCatching null
            val revision = extras.strictLong(AndroidAlarmGateway.EXTRA_REVISION) ?: return@runCatching null
            val fireAtUtc = extras.strictLong(AndroidAlarmGateway.EXTRA_FIRE_AT_UTC_MILLIS)
                ?: return@runCatching null
            val expiresAtUtc = extras.strictLong(AndroidAlarmGateway.EXTRA_EXPIRES_AT_UTC_MILLIS)
                ?: return@runCatching null
            val payloadVersion = extras.strictInt(AndroidAlarmGateway.EXTRA_PAYLOAD_VERSION)
                ?: return@runCatching null
            val payloadJson = extras.strictString(AndroidAlarmGateway.EXTRA_PAYLOAD_JSON)
                ?: return@runCatching null
            val identity = try {
                AlarmIdentity(id, revision)
            } catch (_: IllegalArgumentException) {
                return@runCatching null
            }
            if (intent.dataString != identity.dataUri || fireAtUtc < 0 ||
                expiresAtUtc <= fireAtUtc || payloadVersion !in setOf(1, 2)
            ) {
                return@runCatching null
            }
            ReminderProjection.decodePayload(
                json = payloadJson,
                expectedRevision = revision,
                expectedId = id,
                expectedPayloadVersion = payloadVersion,
            )
            ReceiverTrigger(
                id = id,
                revision = revision,
                fireAtUtc = fireAtUtc,
                expiresAtUtc = expiresAtUtc,
                payloadVersion = payloadVersion,
                payloadJson = payloadJson,
            )
        }.getOrNull()

        private fun Bundle.strictString(key: String): String? =
            strictValue(key) as? String

        private fun Bundle.strictLong(key: String): Long? =
            strictValue(key) as? Long

        private fun Bundle.strictInt(key: String): Int? =
            strictValue(key) as? Int

        @Suppress("DEPRECATION")
        private fun Bundle.strictValue(key: String): Any? = get(key)
    }
}

internal data class ReceiverTrigger(
    val id: String,
    val revision: Long,
    val fireAtUtc: Long,
    val expiresAtUtc: Long,
    val payloadVersion: Int,
    val payloadJson: String,
)
