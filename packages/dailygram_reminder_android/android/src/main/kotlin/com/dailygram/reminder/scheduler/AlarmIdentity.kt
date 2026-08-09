package com.dailygram.reminder.scheduler

import java.nio.charset.StandardCharsets

data class AlarmIdentity(
    val stableId: String,
    val revision: Long,
) {
    init {
        require(stableId.isNotBlank()) { "Stable reminder ID must not be blank." }
        require(revision > 0L) { "Schedule revision must be positive." }
    }

    val action: String = ACTION
    val receiverClassName: String = RECEIVER_CLASS_NAME
    val dataUri: String =
        "$URI_SCHEME://$URI_AUTHORITY/${percentEncode(stableId)}/$revision"
    val notificationTag: String = stableId
    val requestCode: Int = 0

    companion object {
        const val ACTION = "com.dailygram.reminder.ALARM"
        const val RECEIVER_CLASS_NAME =
            "com.dailygram.reminder.receiver.ReminderAlarmReceiver"
        private const val URI_SCHEME = "dailygram"
        private const val URI_AUTHORITY = "reminder-alarm"

        private fun percentEncode(value: String): String {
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
    }
}
