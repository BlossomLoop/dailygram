package com.dailygram.reminder.scheduler

object AlarmIdentityTest {
    @JvmStatic
    fun main(args: Array<String>) {
        encodesTheCompleteStableIdentity()
        choosesOrdinaryAndExactApis()
        fallsBackWhenExactSchedulingRaces()
        blocksUnavailableNotificationLayers()
        usesOneIdentityForIdempotentScheduleAndCancel()
        rejectsInvalidPayloadBeforeCallingAndroid()
        rejectsMalformedMethodArguments()
    }

    private fun encodesTheCompleteStableIdentity() {
        val stableId =
            "dg1|5:habit|7:habit-1|6:time-1|10:2026-08-03|7:primary|1:0"
        val identity = AlarmIdentity(
            stableId = stableId,
            revision = 7L,
        )

        check(identity.action == "com.dailygram.reminder.ALARM")
        check(
            identity.receiverClassName ==
                "com.dailygram.reminder.receiver.ReminderAlarmReceiver",
        )
        check(
            identity.dataUri ==
                "dailygram://reminder-alarm/" +
                "dg1%7C5%3Ahabit%7C7%3Ahabit-1%7C6%3Atime-1%7C" +
                "10%3A2026-08-03%7C7%3Aprimary%7C1%3A0/7",
        )
        check(identity.notificationTag == stableId)
        check(identity.requestCode == 0)
    }

    private fun choosesOrdinaryAndExactApis() {
        val gateway = FakeAlarmGateway()
        val scheduler = DailygramAlarmScheduler(gateway) { allowedCapabilities() }

        val ordinary = scheduler.schedule(request(AlarmScheduleMode.ORDINARY))
        val exact = scheduler.schedule(request(AlarmScheduleMode.EXACT, revision = 2L))

        check(ordinary.code == AlarmScheduleCode.SCHEDULED)
        check(ordinary.actualMode == AlarmScheduleMode.ORDINARY)
        check(exact.code == AlarmScheduleCode.SCHEDULED)
        check(exact.actualMode == AlarmScheduleMode.EXACT)
        check(gateway.ordinaryCalls.size == 1)
        check(gateway.exactCalls.size == 1)
    }

    private fun fallsBackWhenExactSchedulingRaces() {
        val gateway = FakeAlarmGateway(exactThrowsSecurityException = true)
        val scheduler = DailygramAlarmScheduler(gateway) { allowedCapabilities() }

        val result = scheduler.schedule(request(AlarmScheduleMode.EXACT))

        check(result.code == AlarmScheduleCode.SCHEDULED)
        check(result.actualMode == AlarmScheduleMode.ORDINARY)
        check(gateway.exactCalls.size == 1)
        check(gateway.ordinaryCalls.size == 1)
    }

    private fun blocksUnavailableNotificationLayers() {
        val cases = listOf(
            ReminderCapabilities(false, true, true, true) to
                AlarmScheduleCode.PERMISSION_BLOCKED,
            ReminderCapabilities(true, false, true, true) to
                AlarmScheduleCode.PERMISSION_BLOCKED,
            ReminderCapabilities(true, true, false, true) to
                AlarmScheduleCode.CHANNEL_BLOCKED,
        )
        cases.forEach { (capabilities, expected) ->
            val gateway = FakeAlarmGateway()
            val scheduler = DailygramAlarmScheduler(gateway) { capabilities }

            check(scheduler.schedule(request(AlarmScheduleMode.EXACT)).code == expected)
            check(gateway.ordinaryCalls.isEmpty())
            check(gateway.exactCalls.isEmpty())
        }
    }

    private fun usesOneIdentityForIdempotentScheduleAndCancel() {
        val gateway = FakeAlarmGateway()
        val scheduler = DailygramAlarmScheduler(gateway) { allowedCapabilities() }
        val request = request(AlarmScheduleMode.ORDINARY)

        scheduler.schedule(request)
        check(
            scheduler.schedule(request).code == AlarmScheduleCode.ALREADY_EXISTS,
        )
        check(gateway.activeIdentities.size == 1)
        check(scheduler.cancel(request.id, request.revision) == AlarmCancelCode.CANCELLED)
        check(gateway.cancelCalls.single() == AlarmIdentity(request.id, request.revision))
        check(scheduler.cancel(request.id, request.revision) == AlarmCancelCode.NOT_FOUND)
    }

    private fun rejectsInvalidPayloadBeforeCallingAndroid() {
        val gateway = FakeAlarmGateway()
        val scheduler = DailygramAlarmScheduler(gateway) { allowedCapabilities() }
        val invalid = request(AlarmScheduleMode.ORDINARY).copy(payloadJson = "{}")

        check(scheduler.schedule(invalid).code == AlarmScheduleCode.PAYLOAD_REJECTED)
        check(gateway.ordinaryCalls.isEmpty())
        check(gateway.exactCalls.isEmpty())
    }

    private fun rejectsMalformedMethodArguments() {
        val valid = mapOf<String, Any?>(
            "id" to "a",
            "revision" to 1L,
            "fireAtUtcMillis" to 1_000L,
            "expiresAtUtcMillis" to 2_000L,
            "payloadVersion" to 1,
            "payloadJson" to "{}",
            "preferredMode" to "ordinary",
        )
        check(ReminderScheduleArguments.parseSchedule(valid) != null)
        check(ReminderScheduleArguments.parseSchedule(valid + ("extra" to true)) == null)
        check(
            ReminderScheduleArguments.parseSchedule(
                valid + ("preferredMode" to "future"),
            ) == null,
        )
        check(
            ReminderScheduleArguments.parseSchedule(valid + ("revision" to 1.0)) == null,
        )
        check(ReminderScheduleArguments.parseCancel(mapOf("id" to "a", "revision" to 1L)) != null)
        check(
            ReminderScheduleArguments.parseCancel(
                mapOf("id" to "a", "revision" to 1L, "extra" to true),
            ) == null,
        )
    }

    private fun request(
        mode: AlarmScheduleMode,
        revision: Long = 1L,
    ): ReminderScheduleRequest {
        val id = "dg1|h|2026-08-09|primary|0"
        return ReminderScheduleRequest(
            id = id,
            revision = revision,
            fireAtUtcMillis = 1_000L,
            expiresAtUtcMillis = 2_000L,
            payloadVersion = 1,
            payloadJson =
                """{"id":"$id","habit_id":"h","habit_name":null,"kind":"primary","business_date":"2026-08-09","payload_version":1,"schedule_revision":$revision}""",
            preferredMode = mode,
        )
    }

    private fun allowedCapabilities() = ReminderCapabilities(
        runtimePermissionGranted = true,
        appNotificationsEnabled = true,
        channelEnabled = true,
        exactSchedulingAvailable = true,
    )
}

private class FakeAlarmGateway(
    private val exactThrowsSecurityException: Boolean = false,
) : AlarmGateway {
    val ordinaryCalls = mutableListOf<ReminderScheduleRequest>()
    val exactCalls = mutableListOf<ReminderScheduleRequest>()
    val cancelCalls = mutableListOf<AlarmIdentity>()
    val activeIdentities = mutableSetOf<AlarmIdentity>()

    override fun exists(identity: AlarmIdentity): Boolean = identity in activeIdentities

    override fun scheduleOrdinary(identity: AlarmIdentity, request: ReminderScheduleRequest) {
        ordinaryCalls += request
        activeIdentities += identity
    }

    override fun scheduleExact(identity: AlarmIdentity, request: ReminderScheduleRequest) {
        exactCalls += request
        if (exactThrowsSecurityException) throw SecurityException("permission changed")
        activeIdentities += identity
    }

    override fun cancel(identity: AlarmIdentity): Boolean {
        cancelCalls += identity
        return activeIdentities.remove(identity)
    }
}
