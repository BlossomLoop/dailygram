package com.dailygram.reminder.storage

import java.nio.charset.StandardCharsets
import java.time.LocalDate
import java.time.format.DateTimeParseException

sealed interface ReminderNotificationPayload {
    val ownerType: String
    val ownerId: String
    val displayName: String?
    val payloadVersion: Int
    val scheduleRevision: Long
    val habitName: String? get() = null
}

data class HabitReminderNotificationPayload(
    val id: String,
    val habitId: String,
    override val habitName: String?,
    val kind: String,
    val businessDate: String,
    override val payloadVersion: Int,
    override val scheduleRevision: Long,
) : ReminderNotificationPayload {
    override val ownerType: String = "habit"
    override val ownerId: String get() = habitId
    override val displayName: String? get() = habitName
}

data class AnniversaryReminderNotificationPayload(
    val anniversaryId: String,
    val name: String?,
    val occurrenceDate: String,
    override val payloadVersion: Int,
    override val scheduleRevision: Long,
) : ReminderNotificationPayload {
    override val ownerType: String = "anniversary"
    override val ownerId: String get() = anniversaryId
    override val displayName: String? get() = name
}

class ReminderProjection private constructor(
    val id: String,
    val ownerType: String,
    val ownerId: String,
    val sourceTimeId: String?,
    val businessDate: String,
    val fireAtUtc: Long,
    val expiresAtUtc: Long,
    val kind: String,
    val sequence: Int,
    val scheduleRevision: Long,
    val scheduledMode: String,
    val payloadVersion: Int,
    internal val payloadJson: String,
    val payload: ReminderNotificationPayload,
) {
    companion object {
        private const val HABIT_PAYLOAD_VERSION = 1
        private const val ANNIVERSARY_PAYLOAD_VERSION = 2
        private const val MAX_PAYLOAD_BYTES = 1024
        private const val MAX_NAME_CODE_POINTS = 60
        private val habitPayloadFields = setOf(
            "id",
            "habit_id",
            "habit_name",
            "kind",
            "business_date",
            "payload_version",
            "schedule_revision",
        )
        private val anniversaryPayloadFields = setOf(
            "ownerType",
            "ownerId",
            "name",
            "occurrenceDate",
            "payloadVersion",
            "scheduleRevision",
        )
        private val habitKinds = setOf("primary", "follow_up")
        private val scheduledModes = setOf("ordinary", "exact")

        fun fromDatabase(
            id: String,
            ownerType: String,
            ownerId: String,
            sourceTimeId: String?,
            businessDate: String,
            fireAtUtc: Long,
            expiresAtUtc: Long,
            kind: String,
            sequence: Int,
            scheduleRevision: Long,
            scheduledMode: String,
            payloadVersion: Int,
            payloadJson: String,
        ): ReminderProjection {
            if (id.isBlank() || ownerId.isBlank() ||
                fireAtUtc < 0 || expiresAtUtc <= fireAtUtc ||
                scheduleRevision <= 0 || scheduledMode !in scheduledModes ||
                !validBusinessDate(businessDate)
            ) {
                throw ReminderContractException(ContractViolationCode.INVALID_VALUE)
            }
            when (ownerType) {
                "habit" -> if (
                    sourceTimeId.isNullOrBlank() ||
                    payloadVersion != HABIT_PAYLOAD_VERSION ||
                    kind !in habitKinds ||
                    (kind == "primary" && sequence != 0) ||
                    (kind == "follow_up" && sequence !in 1..3)
                ) {
                    throw ReminderContractException(ContractViolationCode.INVALID_VALUE)
                }
                "anniversary" -> if (
                    sourceTimeId != null ||
                    payloadVersion != ANNIVERSARY_PAYLOAD_VERSION ||
                    kind != "anniversary" ||
                    sequence != 0
                ) {
                    throw ReminderContractException(ContractViolationCode.INVALID_VALUE)
                }
                else -> throw ReminderContractException(ContractViolationCode.INVALID_VALUE)
            }
            val payload = decodePayload(
                json = payloadJson,
                expectedRevision = scheduleRevision,
                expectedId = id,
                expectedOwnerId = ownerId,
                expectedKind = kind,
                expectedBusinessDate = businessDate,
                expectedPayloadVersion = payloadVersion,
            )
            return ReminderProjection(
                id = id,
                ownerType = ownerType,
                ownerId = ownerId,
                sourceTimeId = sourceTimeId,
                businessDate = businessDate,
                fireAtUtc = fireAtUtc,
                expiresAtUtc = expiresAtUtc,
                kind = kind,
                sequence = sequence,
                scheduleRevision = scheduleRevision,
                scheduledMode = scheduledMode,
                payloadVersion = payloadVersion,
                payloadJson = payloadJson,
                payload = payload,
            )
        }

        fun decodePayload(
            json: String,
            expectedRevision: Long,
            expectedId: String? = null,
            expectedOwnerId: String? = null,
            expectedKind: String? = null,
            expectedBusinessDate: String? = null,
            expectedPayloadVersion: Int? = null,
        ): ReminderNotificationPayload {
            if (json.toByteArray(StandardCharsets.UTF_8).size > MAX_PAYLOAD_BYTES) {
                throw ReminderContractException(ContractViolationCode.PAYLOAD_TOO_LARGE)
            }
            val payload = StrictJson.parseObject(json)
            val hasHabitVersion = "payload_version" in payload
            val hasAnniversaryVersion = "payloadVersion" in payload
            if (hasHabitVersion == hasAnniversaryVersion) {
                throw ReminderContractException(ContractViolationCode.INVALID_VALUE)
            }
            return if (hasHabitVersion) {
                decodeHabitPayload(
                    payload = payload,
                    expectedRevision = expectedRevision,
                    expectedId = expectedId,
                    expectedOwnerId = expectedOwnerId,
                    expectedKind = expectedKind,
                    expectedBusinessDate = expectedBusinessDate,
                    expectedPayloadVersion = expectedPayloadVersion,
                )
            } else {
                decodeAnniversaryPayload(
                    payload = payload,
                    expectedRevision = expectedRevision,
                    expectedOwnerId = expectedOwnerId,
                    expectedBusinessDate = expectedBusinessDate,
                    expectedPayloadVersion = expectedPayloadVersion,
                )
            }
        }

        private fun decodeHabitPayload(
            payload: Map<String, Any?>,
            expectedRevision: Long,
            expectedId: String?,
            expectedOwnerId: String?,
            expectedKind: String?,
            expectedBusinessDate: String?,
            expectedPayloadVersion: Int?,
        ): HabitReminderNotificationPayload {
            payload.requireExactFields(habitPayloadFields)
            val id = payload.requiredString("id")
            val habitId = payload.requiredString("habit_id")
            val habitName = payload["habit_name"].let { value ->
                when (value) {
                    null -> null
                    is String -> value
                    else -> throw ReminderContractException(ContractViolationCode.FIELD_TYPE)
                }
            }
            val kind = payload.requiredString("kind")
            val businessDate = payload.requiredString("business_date")
            val payloadVersion = payload.requiredLong("payload_version")
            val scheduleRevision = payload.requiredLong("schedule_revision")

            if (id.isBlank() || habitId.isBlank() || scheduleRevision <= 0) {
                throw ReminderContractException(ContractViolationCode.INVALID_VALUE)
            }
            if (habitName != null &&
                habitName.codePointCount(0, habitName.length) > MAX_NAME_CODE_POINTS
            ) {
                throw ReminderContractException(ContractViolationCode.NAME_TOO_LONG)
            }
            if (kind !in habitKinds) {
                throw ReminderContractException(ContractViolationCode.UNKNOWN_KIND)
            }
            if (!validBusinessDate(businessDate)) {
                throw ReminderContractException(ContractViolationCode.INVALID_VALUE)
            }
            if (payloadVersion != HABIT_PAYLOAD_VERSION.toLong() ||
                expectedPayloadVersion?.toLong()?.let { it != payloadVersion } == true
            ) {
                throw ReminderContractException(ContractViolationCode.VERSION_MISMATCH)
            }
            if (scheduleRevision != expectedRevision) {
                throw ReminderContractException(ContractViolationCode.REVISION_MISMATCH)
            }
            if (expectedId?.let { it != id } == true ||
                expectedOwnerId?.let { it != habitId } == true ||
                expectedKind?.let { it != kind } == true ||
                expectedBusinessDate?.let { it != businessDate } == true
            ) {
                throw ReminderContractException(ContractViolationCode.IDENTITY_MISMATCH)
            }
            return HabitReminderNotificationPayload(
                id = id,
                habitId = habitId,
                habitName = habitName,
                kind = kind,
                businessDate = businessDate,
                payloadVersion = payloadVersion.toInt(),
                scheduleRevision = scheduleRevision,
            )
        }

        private fun decodeAnniversaryPayload(
            payload: Map<String, Any?>,
            expectedRevision: Long,
            expectedOwnerId: String?,
            expectedBusinessDate: String?,
            expectedPayloadVersion: Int?,
        ): AnniversaryReminderNotificationPayload {
            payload.requireExactFields(anniversaryPayloadFields)
            if (payload.requiredString("ownerType") != "anniversary") {
                throw ReminderContractException(ContractViolationCode.INVALID_VALUE)
            }
            val ownerId = payload.requiredString("ownerId")
            val name = payload["name"].let { value ->
                when (value) {
                    null -> null
                    is String -> value
                    else -> throw ReminderContractException(ContractViolationCode.FIELD_TYPE)
                }
            }
            val occurrenceDate = payload.requiredString("occurrenceDate")
            val payloadVersion = payload.requiredLong("payloadVersion")
            val scheduleRevision = payload.requiredLong("scheduleRevision")
            if (ownerId.isBlank() ||
                !validBusinessDate(occurrenceDate) ||
                scheduleRevision <= 0
            ) {
                throw ReminderContractException(ContractViolationCode.INVALID_VALUE)
            }
            if (name != null &&
                (name.isBlank() || name.codePointCount(0, name.length) > MAX_NAME_CODE_POINTS)
            ) {
                throw ReminderContractException(ContractViolationCode.NAME_TOO_LONG)
            }
            if (payloadVersion != ANNIVERSARY_PAYLOAD_VERSION.toLong() ||
                expectedPayloadVersion?.toLong()?.let { it != payloadVersion } == true
            ) {
                throw ReminderContractException(ContractViolationCode.VERSION_MISMATCH)
            }
            if (scheduleRevision != expectedRevision) {
                throw ReminderContractException(ContractViolationCode.REVISION_MISMATCH)
            }
            if (expectedOwnerId?.let { it != ownerId } == true ||
                expectedBusinessDate?.let { it != occurrenceDate } == true
            ) {
                throw ReminderContractException(ContractViolationCode.IDENTITY_MISMATCH)
            }
            return AnniversaryReminderNotificationPayload(
                anniversaryId = ownerId,
                name = name,
                occurrenceDate = occurrenceDate,
                payloadVersion = payloadVersion.toInt(),
                scheduleRevision = scheduleRevision,
            )
        }

        private fun validBusinessDate(value: String): Boolean {
            if (!Regex("[0-9]{4}-[0-9]{2}-[0-9]{2}").matches(value)) return false
            return try {
                LocalDate.parse(value)
                true
            } catch (_: DateTimeParseException) {
                false
            }
        }
    }
}

class FutureReminderProjection private constructor(
    val id: String,
    val fireAtUtc: Long,
    val expiresAtUtc: Long,
    val status: String,
    val scheduleRevision: Long,
    val scheduledMode: String,
    val payloadVersion: Int,
    internal val payloadJson: String,
    val payload: ReminderNotificationPayload,
) {
    companion object {
        fun fromDatabase(
            id: String,
            fireAtUtc: Long,
            expiresAtUtc: Long,
            status: String,
            scheduleRevision: Long,
            scheduledMode: String,
            payloadVersion: Int,
            payloadJson: String,
        ): FutureReminderProjection {
            if (id.isBlank() || fireAtUtc < 0 || expiresAtUtc <= fireAtUtc ||
                status != "scheduled" || scheduleRevision <= 0 ||
                scheduledMode !in setOf("ordinary", "exact") || payloadVersion !in setOf(1, 2)
            ) {
                throw ReminderContractException(ContractViolationCode.INVALID_VALUE)
            }
            val payload = ReminderProjection.decodePayload(
                json = payloadJson,
                expectedRevision = scheduleRevision,
                expectedId = id,
                expectedPayloadVersion = payloadVersion,
            )
            return FutureReminderProjection(
                id = id,
                fireAtUtc = fireAtUtc,
                expiresAtUtc = expiresAtUtc,
                status = status,
                scheduleRevision = scheduleRevision,
                scheduledMode = scheduledMode,
                payloadVersion = payloadVersion,
                payloadJson = payloadJson,
                payload = payload,
            )
        }
    }
}

sealed interface ReminderProjectionMutationResult {
    data object Applied : ReminderProjectionMutationResult
    data object NotApplied : ReminderProjectionMutationResult
}

sealed interface ReceiverDeliveryClaimResult {
    data class Selected(val projection: ReminderProjection) : ReceiverDeliveryClaimResult
    data object Blocked : ReceiverDeliveryClaimResult
    data object NoOp : ReceiverDeliveryClaimResult
}
