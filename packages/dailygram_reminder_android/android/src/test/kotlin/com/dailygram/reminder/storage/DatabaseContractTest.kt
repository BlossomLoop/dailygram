package com.dailygram.reminder.storage

import java.io.ByteArrayInputStream

object DatabaseContractTest {
    @JvmStatic
    fun main(args: Array<String>) {
        val databaseAuthority = resource("database-contract-v3.json")
        val reminderAuthority = resource("reminder_contract_v1.json")

        DatabaseContract.verifyAuthority(databaseAuthority)
        check(DatabaseContract.DATABASE_FILE_NAME == "dailygram.sqlite")
        check(DatabaseContract.SCHEMA_VERSION == 3)
        check(DatabaseContract.MINIMUM_READER_VERSION == 3)
        check(DatabaseContract.BUSY_TIMEOUT_MILLIS == 3000)

        val sqliteHeader = "SQLite format 3\u0000".toByteArray(Charsets.US_ASCII)
        check(SQLiteFileHeaderValidator.isValid(ByteArrayInputStream(sqliteHeader)))
        check(
            SQLiteFileHeaderValidator.isValid(
                object : ByteArrayInputStream(sqliteHeader) {
                    override fun read(buffer: ByteArray, offset: Int, length: Int): Int =
                        super.read(buffer, offset, minOf(length, 1))
                },
            ),
        )
        check(!SQLiteFileHeaderValidator.isValid(ByteArrayInputStream(sqliteHeader.copyOf(15))))
        check(!SQLiteFileHeaderValidator.isValid(ByteArrayInputStream("not sqlite".toByteArray())))

        expectViolation(ContractViolationCode.DUPLICATE_KEY) {
            DatabaseContract.verifyAuthority(
                databaseAuthority.replaceFirst(
                    "{",
                    "{\"contractVersion\":3,",
                ),
            )
        }
        expectViolation(ContractViolationCode.UNKNOWN_FIELD) {
            DatabaseContract.verifyAuthority(
                databaseAuthority.replaceFirst(
                    "{",
                    "{\"unexpected\":true,",
                ),
            )
        }
        expectViolation(ContractViolationCode.UNKNOWN_OPERATION) {
            DatabaseContract.verifyAuthority(
                databaseAuthority.replace(
                    "\"read_due_scheduled_notifications\"",
                    "\"read_everything\"",
                ),
            )
        }
        expectViolation(ContractViolationCode.CONTRACT_MISMATCH) {
            DatabaseContract.verifyAuthority(
                replaceWithinTable(
                    databaseAuthority,
                    tableName = "schema_metadata",
                    needle = "\"name\": \"migrated_at_utc\",\n          \"type\": \"INTEGER\"",
                    replacement = "\"name\": \"migrated_at_utc\",\n          \"type\": \"TEXT\"",
                ),
            )
        }
        expectViolation(ContractViolationCode.CONTRACT_MISMATCH) {
            DatabaseContract.verifyAuthority(
                replaceWithinOperation(
                    databaseAuthority,
                    operationId = "read_receiver_delivery_candidates",
                    needle = "\"value\": \"habit\"",
                    replacement = "\"value\": \"anniversary\"",
                ),
            )
        }
        expectViolation(ContractViolationCode.CONTRACT_MISMATCH) {
            DatabaseContract.verifyAuthority(
                replaceWithinTable(
                    databaseAuthority,
                    tableName = "scheduled_notifications",
                    needle = "\"name\": \"source_time_id\",\n          \"type\": \"TEXT\",\n          \"nullable\": true",
                    replacement = "\"name\": \"source_time_id\",\n          \"type\": \"TEXT\",\n          \"nullable\": false",
                ),
            )
        }
        expectViolation(ContractViolationCode.CONTRACT_MISMATCH) {
            DatabaseContract.verifyAuthority(
                replaceWithinOperation(
                    databaseAuthority,
                    operationId = "read_today_habits",
                    needle = "\"action\": \"select\"",
                    replacement = "\"action\": \"delete\"",
                ),
            )
        }
        listOf(
            Pair("\"action\": \"select\"", "\"action\": \"delete\""),
            Pair(
                "\"table\": \"scheduled_notifications\"",
                "\"table\": \"habits\"",
            ),
            Pair(
                "\"resultCardinality\": \"exactly_one\"",
                "\"resultCardinality\": \"many\"",
            ),
            Pair(
                "\"operator\": \"less_than_or_equal\"",
                "\"operator\": \"equals\"",
            ),
            Pair(
                "\"value\": \"fired\"",
                "\"value\": \"suppressed\"",
            ),
        ).forEach { (needle, replacement) ->
            expectViolation(ContractViolationCode.CONTRACT_MISMATCH) {
                DatabaseContract.verifyAuthority(
                    replaceWithinRelevantOperation(databaseAuthority, needle, replacement),
                )
            }
        }
        expectViolation(ContractViolationCode.CONTRACT_MISMATCH) {
            DatabaseContract.verifyAuthority(
                replaceWithinTransaction(
                    databaseAuthority,
                    transactionId = "receiver_delivery_claim",
                    needle = "\"atomic\": true",
                    replacement = "\"atomic\": false",
                ),
            )
        }
        expectViolation(ContractViolationCode.CONTRACT_MISMATCH) {
            DatabaseContract.verifyAuthority(
                replaceWithinTransaction(
                    databaseAuthority,
                    transactionId = "receiver_delivery_claim",
                    needle = "\"payloadValidation\": \"all_candidates_before_terminal_writes\"",
                    replacement = "\"payloadValidation\": \"after_first_write\"",
                ),
            )
        }
        expectViolation(ContractViolationCode.CONTRACT_MISMATCH) {
            DatabaseContract.verifyAuthority(
                replaceWithinOperation(
                    databaseAuthority,
                    operationId = "receiver_suppress_scheduled_notification",
                    needle = "\"stale\"",
                    replacement = "\"permission_blocked\"",
                ),
            )
        }

        val fixture = StrictJson.parseObject(reminderAuthority)
        val payloadCases = fixture.requiredArray("payload_cases")
        payloadCases.forEach { rawCase ->
            val case = rawCase.requiredObject()
            val expectedRevision = case.requiredLong("expected_revision")
            val valid = case.requiredBoolean("valid")
            val payload = encodeJson(case.requiredObject("payload"))
            if (valid) {
                val decoded = ReminderProjection.decodePayload(
                    json = payload,
                    expectedRevision = expectedRevision,
                )
                check(decoded.scheduleRevision == expectedRevision)
                check(decoded.habitName?.codePointCount(0, decoded.habitName.length) == 60)
            } else {
                val expectedReason = case.requiredString("reason")
                expectViolation(expectedReason) {
                    ReminderProjection.decodePayload(
                        json = payload,
                        expectedRevision = expectedRevision,
                    )
                }
            }
        }

        expectViolation(ContractViolationCode.DUPLICATE_KEY) {
            ReminderProjection.decodePayload(
                json = """{
                  "id":"duplicate","id":"duplicate-again",
                  "habit_id":"habit-1","habit_name":"Exercise",
                  "kind":"primary","business_date":"2026-08-03",
                  "payload_version":1,"schedule_revision":1
                }""".trimIndent(),
                expectedRevision = 1,
            )
        }
        expectViolation(ContractViolationCode.PAYLOAD_TOO_LARGE) {
            ReminderProjection.decodePayload(
                json = """{
                  "id":"large","habit_id":"habit-1",
                  "habit_name":"${"a".repeat(1000)}","kind":"primary",
                  "business_date":"2026-08-03","payload_version":1,
                  "schedule_revision":1
                }""".trimIndent(),
                expectedRevision = 1,
            )
        }
        listOf(
            "\uD800",
            "\uDC00",
        ).forEach { loneSurrogate ->
            expectViolation(ContractViolationCode.INVALID_JSON) {
                StrictJson.parseObject("{\"value\":\"$loneSurrogate\"}")
            }
        }
        listOf(
            "\\uD800",
            "\\uDC00",
        ).forEach { escapedLoneSurrogate ->
            expectViolation(ContractViolationCode.INVALID_JSON) {
                StrictJson.parseObject("{\"value\":\"$escapedLoneSurrogate\"}")
            }
        }
        check(StrictJson.parseObject("{\"value\":\"\uD83D\uDE00\"}").requiredString("value") == "😀")
        check(StrictJson.parseObject("{\"value\":\"\\uD83D\\uDE00\"}").requiredString("value") == "😀")
        check(DatabaseContract.parseSuppressionReason("permission_blocked") ==
            ReminderSuppressionReason.PERMISSION_BLOCKED)
        check(DatabaseContract.parseSuppressionReason("channel_blocked") ==
            ReminderSuppressionReason.CHANNEL_BLOCKED)
        expectViolation(ContractViolationCode.INVALID_VALUE) {
            DatabaseContract.parseSuppressionReason("stale")
        }
        expectViolation(ContractViolationCode.INVALID_VALUE) {
            DatabaseContract.parseSuppressionReason("superseded")
        }

        val validPayload =
            """{"id":"projection","habit_id":"habit-projection","habit_name":"Exercise","kind":"primary","business_date":"2035-08-05","payload_version":1,"schedule_revision":1}"""
        val validProjection = projection(payload = validPayload)
        check(validProjection.payload.id == "projection")
        listOf<() -> Unit>(
            { projection(ownerType = "anniversary", payload = validPayload) },
            { projection(ownerId = " ", payload = validPayload) },
            { projection(sourceTimeId = "", payload = validPayload) },
            { projection(sourceTimeId = null, payload = validPayload) },
            { projection(fireAtUtc = -1, payload = validPayload) },
            { projection(expiresAtUtc = 2070000000000, payload = validPayload) },
            { projection(kind = "follow_up", sequence = 0, payload = validPayload) },
            { projection(kind = "primary", sequence = 1, payload = validPayload) },
            { projection(scheduledMode = "deferred", payload = validPayload) },
            { projection(payloadVersion = 2, payload = validPayload) },
        ).forEach { invalidProjection ->
            expectViolation(ContractViolationCode.INVALID_VALUE, invalidProjection)
        }
    }

    private fun projection(
        ownerType: String = "habit",
        ownerId: String = "habit-projection",
        sourceTimeId: String? = "time-projection",
        fireAtUtc: Long = 2070000000000,
        expiresAtUtc: Long = 2070007200000,
        kind: String = "primary",
        sequence: Int = 0,
        scheduledMode: String = "ordinary",
        payloadVersion: Int = 1,
        payload: String,
    ): ReminderProjection = ReminderProjection.fromDatabase(
        id = "projection",
        ownerType = ownerType,
        ownerId = ownerId,
        sourceTimeId = sourceTimeId,
        businessDate = "2035-08-05",
        fireAtUtc = fireAtUtc,
        expiresAtUtc = expiresAtUtc,
        kind = kind,
        sequence = sequence,
        scheduleRevision = 1,
        scheduledMode = scheduledMode,
        payloadVersion = payloadVersion,
        payloadJson = payload,
    )

    private fun replaceWithinRelevantOperation(
        authority: String,
        needle: String,
        replacement: String,
    ): String {
        val relevantIds = listOf(
            "read_schema_metadata",
            "read_due_scheduled_notifications",
            "read_future_scheduled_notifications",
            "mark_scheduled_notification_fired",
            "suppress_scheduled_notification",
        )
        for (id in relevantIds) {
            val operationStart = authority.indexOf("\"id\": \"$id\"")
            if (operationStart < 0) continue
            val needleStart = authority.indexOf(needle, operationStart)
            val nextOperation = authority.indexOf("\"id\":", operationStart + 1)
            if (needleStart >= 0 && (nextOperation < 0 || needleStart < nextOperation)) {
                return authority.replaceRange(
                    needleStart,
                    needleStart + needle.length,
                    replacement,
                )
            }
        }
        error("Could not find relevant operation field $needle")
    }

    private fun replaceWithinOperation(
        authority: String,
        operationId: String,
        needle: String,
        replacement: String,
    ): String {
        val operationStart = authority.indexOf("\"id\": \"$operationId\"")
        check(operationStart >= 0)
        val needleStart = authority.indexOf(needle, operationStart)
        val nextOperation = authority.indexOf("\"id\":", operationStart + 1)
        check(needleStart >= 0 && (nextOperation < 0 || needleStart < nextOperation))
        return authority.replaceRange(needleStart, needleStart + needle.length, replacement)
    }

    private fun replaceWithinTable(
        authority: String,
        tableName: String,
        needle: String,
        replacement: String,
    ): String {
        val tableStart = authority.indexOf("\"name\": \"$tableName\"")
        check(tableStart >= 0)
        val needleStart = authority.indexOf(needle, tableStart)
        val nextTable = authority.indexOf("\n    {\n      \"name\":", tableStart + 1)
        check(needleStart >= 0 && (nextTable < 0 || needleStart < nextTable))
        return authority.replaceRange(needleStart, needleStart + needle.length, replacement)
    }

    private fun replaceWithinTransaction(
        authority: String,
        transactionId: String,
        needle: String,
        replacement: String,
    ): String {
        val transactionsStart = authority.indexOf("\"transactions\":")
        val transactionStart = authority.indexOf("\"id\": \"$transactionId\"", transactionsStart)
        check(transactionStart >= 0)
        val needleStart = authority.indexOf(needle, transactionStart)
        val nextTransaction = authority.indexOf("\n      {\n        \"id\":", transactionStart + 1)
        check(needleStart >= 0 && (nextTransaction < 0 || needleStart < nextTransaction))
        return authority.replaceRange(needleStart, needleStart + needle.length, replacement)
    }

    private fun resource(name: String): String =
        checkNotNull(DatabaseContractTest::class.java.classLoader?.getResource(name)) {
            "Missing generated test resource $name."
        }.readText()

    private fun expectViolation(
        expected: ContractViolationCode,
        operation: () -> Unit,
    ) {
        val error = runCatching(operation).exceptionOrNull()
        check(error is ReminderContractException && error.code == expected) {
            "Expected $expected, got $error."
        }
    }

    private fun expectViolation(
        expectedWireCode: String,
        operation: () -> Unit,
    ) {
        val error = runCatching(operation).exceptionOrNull()
        check(error is ReminderContractException && error.code.wireCode == expectedWireCode) {
            "Expected $expectedWireCode, got $error."
        }
    }

    private fun encodeJson(value: Any?): String = when (value) {
        null -> "null"
        is String -> "\"${value.replace("\\", "\\\\").replace("\"", "\\\"")}\""
        is Boolean, is Long -> value.toString()
        is List<*> -> value.joinToString(prefix = "[", postfix = "]") { encodeJson(it) }
        is Map<*, *> -> value.entries.joinToString(prefix = "{", postfix = "}") {
            "${encodeJson(it.key as String)}:${encodeJson(it.value)}"
        }
        else -> error("Unsupported fixture value ${value::class.java.name}.")
    }
}
