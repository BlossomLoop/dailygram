package com.dailygram.reminder.scheduler

object ReminderScheduleArguments {
    private val scheduleFields = setOf(
        "id",
        "revision",
        "fireAtUtcMillis",
        "expiresAtUtcMillis",
        "payloadVersion",
        "payloadJson",
        "preferredMode",
    )
    private val cancelFields = setOf("id", "revision")

    fun parseSchedule(arguments: Any?): ReminderScheduleRequest? {
        val values = strictMap(arguments, scheduleFields) ?: return null
        val id = values["id"] as? String ?: return null
        val revision = strictLong(values["revision"]) ?: return null
        val fireAt = strictLong(values["fireAtUtcMillis"]) ?: return null
        val expiresAt = strictLong(values["expiresAtUtcMillis"]) ?: return null
        val payloadVersionLong = strictLong(values["payloadVersion"]) ?: return null
        val payloadVersion = payloadVersionLong.takeIf { it in 1..Int.MAX_VALUE }?.toInt()
            ?: return null
        val payloadJson = values["payloadJson"] as? String ?: return null
        val preferredMode = when (values["preferredMode"]) {
            "ordinary" -> AlarmScheduleMode.ORDINARY
            "exact" -> AlarmScheduleMode.EXACT
            else -> return null
        }
        if (id.isBlank() || revision <= 0L || fireAt < 0L || expiresAt <= fireAt) {
            return null
        }
        return ReminderScheduleRequest(
            id = id,
            revision = revision,
            fireAtUtcMillis = fireAt,
            expiresAtUtcMillis = expiresAt,
            payloadVersion = payloadVersion,
            payloadJson = payloadJson,
            preferredMode = preferredMode,
        )
    }

    fun parseCancel(arguments: Any?): AlarmIdentity? {
        val values = strictMap(arguments, cancelFields) ?: return null
        val id = values["id"] as? String ?: return null
        val revision = strictLong(values["revision"]) ?: return null
        return try {
            AlarmIdentity(id, revision)
        } catch (_: IllegalArgumentException) {
            null
        }
    }

    private fun strictMap(
        arguments: Any?,
        expectedFields: Set<String>,
    ): Map<*, *>? {
        val values = arguments as? Map<*, *> ?: return null
        if (values.size != expectedFields.size ||
            values.keys.any { it !is String || it !in expectedFields }
        ) {
            return null
        }
        return values
    }

    private fun strictLong(value: Any?): Long? = when (value) {
        is Int -> value.toLong()
        is Long -> value
        else -> null
    }
}
