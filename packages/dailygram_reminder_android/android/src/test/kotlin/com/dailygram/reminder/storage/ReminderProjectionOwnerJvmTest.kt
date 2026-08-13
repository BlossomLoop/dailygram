package com.dailygram.reminder.storage

import com.dailygram.reminder.notification.ReminderNotificationContentPolicy
import com.dailygram.reminder.notification.ReminderNotificationContent
import com.dailygram.reminder.scheduler.AlarmGateway
import com.dailygram.reminder.scheduler.AlarmIdentity
import com.dailygram.reminder.scheduler.AlarmScheduleCode
import com.dailygram.reminder.scheduler.AlarmScheduleMode
import com.dailygram.reminder.scheduler.DailygramAlarmScheduler
import com.dailygram.reminder.scheduler.ReminderCapabilities
import com.dailygram.reminder.scheduler.ReminderScheduleRequest
import java.time.LocalDate

object ReminderProjectionOwnerJvmTest {
    @JvmStatic
    fun main(args: Array<String>) {
        decodesHabitV1WithoutChangingItsContent()
        decodesAnniversaryV2AndClosedRelativeBody()
        schedulerAcceptsClosedAnniversaryV2()
        rejectsOwnerKindSourceVersionAndPayloadDrift()
    }

    private fun schedulerAcceptsClosedAnniversaryV2() {
        val gateway = RecordingAlarmGateway()
        val scheduler = DailygramAlarmScheduler(gateway) {
            ReminderCapabilities(
                runtimePermissionGranted = true,
                appNotificationsEnabled = true,
                channelEnabled = true,
                exactSchedulingAvailable = false,
            )
        }
        val result = scheduler.schedule(
            ReminderScheduleRequest(
                id = "anniversary-stable",
                revision = 7,
                fireAtUtcMillis = 1_000,
                expiresAtUtcMillis = 2_000,
                payloadVersion = 2,
                payloadJson = anniversaryPayload(),
                preferredMode = AlarmScheduleMode.ORDINARY,
            ),
        )

        check(result.code == AlarmScheduleCode.SCHEDULED)
        check(gateway.scheduled?.stableId == "anniversary-stable")
    }

    private fun decodesHabitV1WithoutChangingItsContent() {
        val projection = habitProjection()
        val payload = projection.payload as HabitReminderNotificationPayload

        check(payload.habitId == "habit-1")
        check(payload.habitName == "Exercise")
        check(payload.kind == "primary")
        check(projection.sourceTimeId == "time-1")
        check(
            ReminderNotificationContentPolicy.content(
                projection,
                today = LocalDate.parse("2035-08-05"),
            ) == ReminderNotificationContent("Exercise", "该打卡了"),
        )
    }

    private fun decodesAnniversaryV2AndClosedRelativeBody() {
        val todayProjection = anniversaryProjection(occurrenceDate = "2035-08-05")
        val payload = todayProjection.payload as AnniversaryReminderNotificationPayload

        check(payload.anniversaryId == "anniversary-1")
        check(payload.name == "Birthday")
        check(payload.occurrenceDate == "2035-08-05")
        check(todayProjection.sourceTimeId == null)
        check(
            ReminderNotificationContentPolicy.content(
                todayProjection,
                today = LocalDate.parse("2035-08-05"),
            ) == ReminderNotificationContent("Birthday", "今天"),
        )
        check(
            ReminderNotificationContentPolicy.content(
                anniversaryProjection(occurrenceDate = "2035-08-08"),
                today = LocalDate.parse("2035-08-05"),
            ) == ReminderNotificationContent("Birthday", "还有 3 天"),
        )
    }

    private fun rejectsOwnerKindSourceVersionAndPayloadDrift() {
        val invalid = listOf<() -> ReminderProjection>(
            { anniversaryProjection(ownerType = "habit") },
            { anniversaryProjection(sourceTimeId = "unexpected") },
            { anniversaryProjection(kind = "primary") },
            { anniversaryProjection(payloadVersion = 1) },
            {
                anniversaryProjection(
                    payloadJson = anniversaryPayload(occurrenceDate = "2035-08-06"),
                )
            },
            {
                anniversaryProjection(
                    payloadJson = anniversaryPayload(extra = ",\"route\":\"/private\""),
                )
            },
            { habitProjection(sourceTimeId = null) },
            { habitProjection(ownerType = "anniversary") },
        )
        invalid.forEach { mutation ->
            check(runCatching(mutation).exceptionOrNull() is ReminderContractException)
        }
    }

    private fun habitProjection(
        ownerType: String = "habit",
        sourceTimeId: String? = "time-1",
    ): ReminderProjection = ReminderProjection.fromDatabase(
        id = "habit-stable",
        ownerType = ownerType,
        ownerId = "habit-1",
        sourceTimeId = sourceTimeId,
        businessDate = "2035-08-05",
        fireAtUtc = 1_000,
        expiresAtUtc = 2_000,
        kind = "primary",
        sequence = 0,
        scheduleRevision = 7,
        scheduledMode = "ordinary",
        payloadVersion = 1,
        payloadJson =
            """{"id":"habit-stable","habit_id":"habit-1","habit_name":"Exercise","kind":"primary","business_date":"2035-08-05","payload_version":1,"schedule_revision":7}""",
    )

    private fun anniversaryProjection(
        ownerType: String = "anniversary",
        sourceTimeId: String? = null,
        kind: String = "anniversary",
        payloadVersion: Int = 2,
        occurrenceDate: String = "2035-08-05",
        payloadJson: String = anniversaryPayload(occurrenceDate = occurrenceDate),
    ): ReminderProjection = ReminderProjection.fromDatabase(
        id = "anniversary-stable",
        ownerType = ownerType,
        ownerId = "anniversary-1",
        sourceTimeId = sourceTimeId,
        businessDate = occurrenceDate,
        fireAtUtc = 1_000,
        expiresAtUtc = 2_000,
        kind = kind,
        sequence = 0,
        scheduleRevision = 7,
        scheduledMode = "ordinary",
        payloadVersion = payloadVersion,
        payloadJson = payloadJson,
    )

    private fun anniversaryPayload(
        occurrenceDate: String = "2035-08-05",
        extra: String = "",
    ): String =
        """{"ownerType":"anniversary","ownerId":"anniversary-1","name":"Birthday","occurrenceDate":"$occurrenceDate","payloadVersion":2,"scheduleRevision":7$extra}"""

    private class RecordingAlarmGateway : AlarmGateway {
        var scheduled: AlarmIdentity? = null

        override fun exists(identity: AlarmIdentity): Boolean = false

        override fun scheduleOrdinary(
            identity: AlarmIdentity,
            request: ReminderScheduleRequest,
        ) {
            scheduled = identity
        }

        override fun scheduleExact(
            identity: AlarmIdentity,
            request: ReminderScheduleRequest,
        ) = error("not used")

        override fun cancel(identity: AlarmIdentity): Boolean = false
    }
}
