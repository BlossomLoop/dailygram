package com.dailygram.reminder.scheduler

import com.dailygram.reminder.storage.ReminderContractException
import com.dailygram.reminder.storage.ReminderProjection

enum class AlarmScheduleMode { ORDINARY, EXACT }

enum class AlarmScheduleCode {
    SCHEDULED,
    ALREADY_EXISTS,
    PERMISSION_BLOCKED,
    CHANNEL_BLOCKED,
    PAYLOAD_REJECTED,
    PLATFORM_FAILURE,
}

enum class AlarmCancelCode { CANCELLED, NOT_FOUND, PLATFORM_FAILURE }

data class ReminderCapabilities(
    val runtimePermissionGranted: Boolean,
    val appNotificationsEnabled: Boolean,
    val channelEnabled: Boolean,
    val exactSchedulingAvailable: Boolean,
) {
    val canDisplay: Boolean
        get() = runtimePermissionGranted && appNotificationsEnabled && channelEnabled
}

data class ReminderScheduleRequest(
    val id: String,
    val revision: Long,
    val fireAtUtcMillis: Long,
    val expiresAtUtcMillis: Long,
    val payloadVersion: Int,
    val payloadJson: String,
    val preferredMode: AlarmScheduleMode,
)

data class AlarmScheduleResult(
    val code: AlarmScheduleCode,
    val actualMode: AlarmScheduleMode? = null,
)

interface AlarmGateway {
    fun exists(identity: AlarmIdentity): Boolean

    fun scheduleOrdinary(identity: AlarmIdentity, request: ReminderScheduleRequest)

    @Throws(SecurityException::class)
    fun scheduleExact(identity: AlarmIdentity, request: ReminderScheduleRequest)

    fun cancel(identity: AlarmIdentity): Boolean
}

class DailygramAlarmScheduler(
    private val gateway: AlarmGateway,
    private val capabilitySource: () -> ReminderCapabilities,
) {
    fun capabilities(): ReminderCapabilities = capabilitySource()

    fun schedule(request: ReminderScheduleRequest): AlarmScheduleResult {
        if (!validRequest(request)) {
            return AlarmScheduleResult(AlarmScheduleCode.PAYLOAD_REJECTED)
        }
        try {
            ReminderProjection.decodePayload(
                json = request.payloadJson,
                expectedRevision = request.revision,
                expectedId = request.id,
                expectedPayloadVersion = request.payloadVersion,
            )
        } catch (_: ReminderContractException) {
            return AlarmScheduleResult(AlarmScheduleCode.PAYLOAD_REJECTED)
        }

        return try {
            val capabilities = capabilitySource()
            if (!capabilities.runtimePermissionGranted ||
                !capabilities.appNotificationsEnabled
            ) {
                return AlarmScheduleResult(AlarmScheduleCode.PERMISSION_BLOCKED)
            }
            if (!capabilities.channelEnabled) {
                return AlarmScheduleResult(AlarmScheduleCode.CHANNEL_BLOCKED)
            }

            val identity = AlarmIdentity(request.id, request.revision)
            val successCode = if (gateway.exists(identity)) {
                AlarmScheduleCode.ALREADY_EXISTS
            } else {
                AlarmScheduleCode.SCHEDULED
            }
            if (request.preferredMode == AlarmScheduleMode.EXACT &&
                capabilities.exactSchedulingAvailable
            ) {
                try {
                    gateway.scheduleExact(identity, request)
                    AlarmScheduleResult(
                        code = successCode,
                        actualMode = AlarmScheduleMode.EXACT,
                    )
                } catch (_: SecurityException) {
                    gateway.scheduleOrdinary(identity, request)
                    AlarmScheduleResult(
                        code = successCode,
                        actualMode = AlarmScheduleMode.ORDINARY,
                    )
                }
            } else {
                gateway.scheduleOrdinary(identity, request)
                AlarmScheduleResult(
                    code = successCode,
                    actualMode = AlarmScheduleMode.ORDINARY,
                )
            }
        } catch (_: RuntimeException) {
            AlarmScheduleResult(AlarmScheduleCode.PLATFORM_FAILURE)
        }
    }

    fun cancel(id: String, revision: Long): AlarmCancelCode = try {
        if (gateway.cancel(AlarmIdentity(id, revision))) {
            AlarmCancelCode.CANCELLED
        } else {
            AlarmCancelCode.NOT_FOUND
        }
    } catch (_: RuntimeException) {
        AlarmCancelCode.PLATFORM_FAILURE
    }

    private fun validRequest(request: ReminderScheduleRequest): Boolean =
        request.id.isNotBlank() &&
            request.revision > 0L &&
            request.fireAtUtcMillis >= 0L &&
            request.expiresAtUtcMillis > request.fireAtUtcMillis &&
            request.payloadVersion in setOf(1, 2)
}
