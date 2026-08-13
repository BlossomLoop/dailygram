package com.dailygram.reminder.widget

import android.app.PendingIntent
import java.nio.charset.StandardCharsets
import java.security.MessageDigest
import java.time.LocalDate
import java.time.format.DateTimeParseException

internal enum class WidgetRecordAction(val databaseValue: String) {
    TOGGLE("toggle"),
    INCREMENT("increment"),
}

internal data class WidgetActionIdentity(
    val providerClassName: String,
    val platformWidgetId: Int,
    val habitId: String,
    val businessDate: String,
    val recordAction: WidgetRecordAction,
    val operandMilli: Long,
    val operationId: String,
) {
    init {
        require(providerClassName in PROVIDER_CLASS_NAMES)
        require(platformWidgetId > 0)
        require(habitId.isNotBlank() && habitId.length <= MAX_ID_LENGTH)
        require(operationId.isNotBlank() && operationId.length <= MAX_OPERATION_ID_LENGTH)
        requireCanonicalDate(businessDate)
        require(
            when (recordAction) {
                WidgetRecordAction.TOGGLE -> operandMilli == TOGGLE_OPERAND_MILLI
                WidgetRecordAction.INCREMENT -> operandMilli > 0L
            },
        )
    }

    val actionName: String = ACTION
    val receiverClassName: String = RECEIVER_CLASS_NAME
    val dataUri: String = listOf(
        providerClassName,
        platformWidgetId.toString(),
        habitId,
        businessDate,
        recordAction.databaseValue,
    ).joinToString(
        separator = "/",
        prefix = "$URI_SCHEME://$URI_AUTHORITY/",
        transform = ::percentEncode,
    )
    val extraValues: Map<String, Any> = linkedMapOf(
        EXTRA_PROVIDER_CLASS to providerClassName,
        EXTRA_WIDGET_ID to platformWidgetId,
        EXTRA_HABIT_ID to habitId,
        EXTRA_BUSINESS_DATE to businessDate,
        EXTRA_RECORD_ACTION to recordAction.databaseValue,
        EXTRA_OPERAND_MILLI to operandMilli,
        EXTRA_OPERATION_ID to operationId,
    )
    val requestCode: Int = stableRequestCode(dataUri)
    val pendingIntentFlags: Int = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

    companion object {
        const val ACTION = "com.dailygram.widget.RECORD"
        const val RECEIVER_CLASS_NAME =
            "com.dailygram.reminder.widget.WidgetActionReceiver"
        const val TODAY_PROVIDER_CLASS_NAME =
            "com.dailygram.reminder.widget.TodayWidgetProvider"
        const val SINGLE_PROVIDER_CLASS_NAME =
            "com.dailygram.reminder.widget.SingleHabitWidgetProvider"
        const val EXTRA_PROVIDER_CLASS = "dailygram.widget.provider"
        const val EXTRA_WIDGET_ID = "dailygram.widget.id"
        const val EXTRA_HABIT_ID = "dailygram.widget.habit_id"
        const val EXTRA_BUSINESS_DATE = "dailygram.widget.business_date"
        const val EXTRA_RECORD_ACTION = "dailygram.widget.record_action"
        const val EXTRA_OPERAND_MILLI = "dailygram.widget.operand_milli"
        const val EXTRA_OPERATION_ID = "dailygram.widget.operation_id"
        val EXTRA_FIELDS = setOf(
            EXTRA_PROVIDER_CLASS,
            EXTRA_WIDGET_ID,
            EXTRA_HABIT_ID,
            EXTRA_BUSINESS_DATE,
            EXTRA_RECORD_ACTION,
            EXTRA_OPERAND_MILLI,
            EXTRA_OPERATION_ID,
        )
        internal val PROVIDER_CLASS_NAMES = setOf(
            TODAY_PROVIDER_CLASS_NAME,
            SINGLE_PROVIDER_CLASS_NAME,
        )
        private const val URI_SCHEME = "dailygram"
        private const val URI_AUTHORITY = "widget-record"
        private const val MAX_ID_LENGTH = 128
        private const val MAX_OPERATION_ID_LENGTH = 128
        private const val TOGGLE_OPERAND_MILLI = 1_000L
    }
}

internal data class WidgetCollectionTemplateIdentity(
    val platformWidgetId: Int,
) {
    init {
        require(platformWidgetId > 0)
    }

    val actionName: String = WidgetActionIdentity.ACTION
    val receiverClassName: String = WidgetActionIdentity.RECEIVER_CLASS_NAME
    val dataUri: String? = null
    val extraValues: Map<String, Any> = emptyMap()
    val requestCode: Int = platformWidgetId
    val pendingIntentFlags: Int = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
}

private fun requireCanonicalDate(value: String) {
    val parsed = try {
        LocalDate.parse(value)
    } catch (_: DateTimeParseException) {
        throw IllegalArgumentException("Invalid business date.")
    }
    require(parsed.toString() == value && parsed.year in 1..9999)
}

internal fun stableRequestCode(value: String): Int {
    val digest = MessageDigest.getInstance("SHA-256")
        .digest(value.toByteArray(StandardCharsets.UTF_8))
    return ((digest[0].toInt() and 0x7f) shl 24) or
        ((digest[1].toInt() and 0xff) shl 16) or
        ((digest[2].toInt() and 0xff) shl 8) or
        (digest[3].toInt() and 0xff)
}

internal fun percentEncode(value: String): String {
    val result = StringBuilder()
    value.toByteArray(StandardCharsets.UTF_8).forEach { byte ->
        val unsigned = byte.toInt() and 0xff
        val unreserved =
            unsigned in 'a'.code..'z'.code ||
                unsigned in 'A'.code..'Z'.code ||
                unsigned in '0'.code..'9'.code ||
                unsigned == '-'.code ||
                unsigned == '.'.code ||
                unsigned == '_'.code ||
                unsigned == '~'.code
        if (unreserved) {
            result.append(unsigned.toChar())
        } else {
            result.append('%')
            result.append(HEX[unsigned ushr 4])
            result.append(HEX[unsigned and 0x0f])
        }
    }
    return result.toString()
}

private const val HEX = "0123456789ABCDEF"
