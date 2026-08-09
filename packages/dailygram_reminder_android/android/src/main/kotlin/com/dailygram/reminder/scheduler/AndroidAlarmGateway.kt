package com.dailygram.reminder.scheduler

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri

class AndroidAlarmGateway(private val context: Context) : AlarmGateway {
    private val alarmManager = context.getSystemService(AlarmManager::class.java)

    override fun exists(identity: AlarmIdentity): Boolean =
        pendingIntent(identity, PendingIntent.FLAG_NO_CREATE) != null

    override fun scheduleOrdinary(
        identity: AlarmIdentity,
        request: ReminderScheduleRequest,
    ) {
        alarmManager.setAndAllowWhileIdle(
            AlarmManager.RTC_WAKEUP,
            request.fireAtUtcMillis,
            requireNotNull(pendingIntent(identity, 0, request)),
        )
    }

    override fun scheduleExact(
        identity: AlarmIdentity,
        request: ReminderScheduleRequest,
    ) {
        alarmManager.setExactAndAllowWhileIdle(
            AlarmManager.RTC_WAKEUP,
            request.fireAtUtcMillis,
            requireNotNull(pendingIntent(identity, 0, request)),
        )
    }

    override fun cancel(identity: AlarmIdentity): Boolean {
        val pendingIntent = pendingIntent(identity, PendingIntent.FLAG_NO_CREATE)
            ?: return false
        alarmManager.cancel(pendingIntent)
        pendingIntent.cancel()
        return true
    }

    fun intentFor(
        identity: AlarmIdentity,
        request: ReminderScheduleRequest? = null,
    ): Intent = Intent().apply {
        setClassName(context.packageName, identity.receiverClassName)
        action = identity.action
        data = Uri.parse(identity.dataUri)
        request?.let {
            putExtra(EXTRA_ID, it.id)
            putExtra(EXTRA_REVISION, it.revision)
            putExtra(EXTRA_FIRE_AT_UTC_MILLIS, it.fireAtUtcMillis)
            putExtra(EXTRA_EXPIRES_AT_UTC_MILLIS, it.expiresAtUtcMillis)
            putExtra(EXTRA_PAYLOAD_VERSION, it.payloadVersion)
            putExtra(EXTRA_PAYLOAD_JSON, it.payloadJson)
        }
    }

    fun pendingIntent(
        identity: AlarmIdentity,
        additionalFlags: Int,
        request: ReminderScheduleRequest? = null,
    ): PendingIntent? {
        val flags = pendingIntentFlags(additionalFlags)
        return PendingIntent.getBroadcast(
            context,
            identity.requestCode,
            intentFor(identity, request),
            flags,
        )
    }

    companion object {
        const val EXTRA_ID = "id"
        const val EXTRA_REVISION = "revision"
        const val EXTRA_FIRE_AT_UTC_MILLIS = "fireAtUtcMillis"
        const val EXTRA_EXPIRES_AT_UTC_MILLIS = "expiresAtUtcMillis"
        const val EXTRA_PAYLOAD_VERSION = "payloadVersion"
        const val EXTRA_PAYLOAD_JSON = "payloadJson"

        fun pendingIntentFlags(additionalFlags: Int): Int =
            PendingIntent.FLAG_IMMUTABLE or additionalFlags or
                if (additionalFlags and PendingIntent.FLAG_NO_CREATE == 0) {
                    PendingIntent.FLAG_UPDATE_CURRENT
                } else {
                    0
                }
    }
}
