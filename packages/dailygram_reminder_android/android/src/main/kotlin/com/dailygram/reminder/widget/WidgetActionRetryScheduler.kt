package com.dailygram.reminder.widget

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.SystemClock
import java.nio.charset.StandardCharsets
import java.security.MessageDigest

internal class WidgetActionRetryScheduler(
    context: Context,
) {
    private val applicationContext = context.applicationContext
    private val alarmManager = applicationContext.getSystemService(AlarmManager::class.java)

    fun schedule(request: WidgetRecordWriteRequest, retryAttempt: Int): Boolean {
        if (retryAttempt !in 1..MAX_RETRY_ATTEMPTS) return false
        val pendingIntent = PendingIntent.getBroadcast(
            applicationContext,
            stableRequestCode(retryDataUri(request)),
            intentFor(request, retryAttempt),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        alarmManager.setAndAllowWhileIdle(
            AlarmManager.ELAPSED_REALTIME_WAKEUP,
            Math.addExact(SystemClock.elapsedRealtime(), RETRY_DELAYS_MILLIS[retryAttempt - 1]),
            pendingIntent,
        )
        return true
    }

    fun cancel(request: WidgetRecordWriteRequest) {
        val pendingIntent = PendingIntent.getBroadcast(
            applicationContext,
            stableRequestCode(retryDataUri(request)),
            intentFor(request, 1),
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
        ) ?: return
        alarmManager.cancel(pendingIntent)
        pendingIntent.cancel()
    }

    internal fun intentFor(request: WidgetRecordWriteRequest, retryAttempt: Int): Intent {
        require(retryAttempt in 1..MAX_RETRY_ATTEMPTS)
        return Intent(RETRY_ACTION).apply {
            setPackage(applicationContext.packageName)
            component = ComponentName(
                applicationContext.packageName,
                WidgetActionIdentity.RECEIVER_CLASS_NAME,
            )
            data = Uri.parse(retryDataUri(request))
            request.identity.extraValues.forEach { (key, value) ->
                when (value) {
                    is String -> putExtra(key, value)
                    is Int -> putExtra(key, value)
                    is Long -> putExtra(key, value)
                    else -> throw IllegalArgumentException("Unsupported retry identity field.")
                }
            }
            putExtra(EXTRA_APPLIED_AT_UTC, request.appliedAtUtc)
            putExtra(EXTRA_RETRY_ATTEMPT, retryAttempt)
            putExtra(EXTRA_RETRY_PAYLOAD_SHA256, retryPayloadSha256(request, retryAttempt))
        }
    }

    companion object {
        const val RETRY_ACTION = "com.dailygram.widget.RECORD_RETRY"
        const val EXTRA_APPLIED_AT_UTC = "dailygram.widget.retry.applied_at_utc"
        const val EXTRA_RETRY_ATTEMPT = "dailygram.widget.retry.attempt"
        const val EXTRA_RETRY_PAYLOAD_SHA256 = "dailygram.widget.retry.payload_sha256"
        const val MAX_RETRY_ATTEMPTS = 3
        val RETRY_EXTRA_FIELDS = WidgetActionIdentity.EXTRA_FIELDS + setOf(
            EXTRA_APPLIED_AT_UTC,
            EXTRA_RETRY_ATTEMPT,
            EXTRA_RETRY_PAYLOAD_SHA256,
        )
        private val RETRY_DELAYS_MILLIS = longArrayOf(5_000L, 15_000L, 30_000L)

        internal fun retryDataUri(request: WidgetRecordWriteRequest): String = listOf(
            request.identity.providerClassName,
            request.identity.platformWidgetId.toString(),
            request.identity.habitId,
            request.identity.businessDate,
            request.identity.recordAction.databaseValue,
            request.identity.operationId,
        ).joinToString(
            separator = "/",
            prefix = "dailygram://widget-record-retry/",
            transform = ::percentEncode,
        )

        internal fun retryPayloadSha256(
            request: WidgetRecordWriteRequest,
            retryAttempt: Int,
        ): String {
            val identity = request.identity
            return canonicalFieldsSha256(
                listOf(
                    identity.providerClassName,
                    identity.platformWidgetId.toString(),
                    identity.habitId,
                    identity.businessDate,
                    identity.recordAction.databaseValue,
                    identity.operandMilli.toString(),
                    identity.operationId,
                    request.appliedAtUtc.toString(),
                    retryAttempt.toString(),
                ),
            )
        }
    }
}

internal fun canonicalFieldsSha256(fields: List<String>): String {
    val digest = MessageDigest.getInstance("SHA-256")
    fields.forEach { field ->
        val bytes = field.toByteArray(StandardCharsets.UTF_8)
        digest.update((bytes.size ushr 24).toByte())
        digest.update((bytes.size ushr 16).toByte())
        digest.update((bytes.size ushr 8).toByte())
        digest.update(bytes.size.toByte())
        digest.update(bytes)
    }
    return buildString(64) {
        digest.digest().forEach { byte ->
            val unsigned = byte.toInt() and 0xff
            append(DIGEST_HEX[unsigned ushr 4])
            append(DIGEST_HEX[unsigned and 0x0f])
        }
    }
}

private const val DIGEST_HEX = "0123456789abcdef"
