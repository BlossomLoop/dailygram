package com.dailygram.reminder.storage

import java.io.ByteArrayInputStream

object DatabaseContractTest {
    @JvmStatic
    fun main(args: Array<String>) {
        val databaseAuthority = resource("database-contract-v3.json")
        val reminderAuthority = resource("reminder_contract_v1.json")

        DatabaseContract.verifyAuthority(databaseAuthority)
        DatabaseContract.verifyStructure(databaseAuthority)
        val authorityGateway = StrictJson.parseObject(databaseAuthority)
            .requiredObject("kotlinGateway")
        val receiverSuppressionReasons = authorityGateway.requiredArray("allowedOperations")
            .map { it.requiredObject() }
            .single { it.requiredString("id") == "receiver_suppress_scheduled_notification" }
            .requiredArray("assignments")
            .map { it.requiredObject() }
            .single { it.requiredString("column") == "terminal_reason" }
            .requiredObject("value")
            .requiredArray("allowedValues")
            .map { it as String }
        check(
            receiverSuppressionReasons == listOf(
                "stale",
                "superseded",
                "permission_blocked",
                "channel_blocked",
            ),
        )
        val receiverDispositions = authorityGateway.requiredArray("transactions")
            .map { it.requiredObject() }
            .single { it.requiredString("id") == "receiver_delivery_claim" }
            .requiredObject("terminalReasonByDisposition")
        check(
            receiverDispositions == mapOf(
                "stale" to "stale",
                "superseded" to "superseded",
                "permission_blocked" to "permission_blocked",
                "channel_blocked" to "channel_blocked",
            ),
        )
        val operationsById = authorityGateway.requiredArray("allowedOperations")
            .map { it.requiredObject() }
            .associateBy { it.requiredString("id") }
        check(
            operationsById["read_system_recovery_generation"]
                ?.requiredString("transaction") == "system_recovery_record_and_advance",
        ) { "Missing transaction-bound system recovery generation read." }
        check(
            operationsById["read_system_generation"]
                ?.requiredString("transaction") == "system_generation_advance",
        ) { "Missing transaction-bound generic system generation read." }
        val transactionsById = authorityGateway.requiredArray("transactions")
            .map { it.requiredObject() }
            .associateBy { it.requiredString("id") }
        check(
            transactionsById.getValue("system_recovery_record_and_advance")
                .requiredArray("orderedOperationIds") == listOf(
                "read_system_recovery_generation",
                "reset_failed_system_recovery_notification",
                "record_system_recovery_and_advance_generation",
            ),
        )
        check(
            transactionsById.getValue("system_generation_advance")
                .requiredArray("orderedOperationIds") == listOf(
                "read_system_generation",
                "advance_system_generation",
            ),
        )
        val receiverStructureMutations = linkedMapOf(
            "terminal id operator" to
                mutateOperation(databaseAuthority, "receiver_suppress_scheduled_notification") {
                it.predicate("id")["operator"] = "less_than"
            },
            "terminal id binding" to
                mutateOperation(databaseAuthority, "receiver_suppress_scheduled_notification") {
                it.predicate("id").objectValue("operand")["parameter"] = "terminal_reason"
            },
            "terminal revision operator" to
                mutateOperation(databaseAuthority, "receiver_mark_scheduled_notification_fired") {
                it.predicate("schedule_revision")["operator"] = "less_than"
            },
            "terminal revision binding" to
                mutateOperation(databaseAuthority, "receiver_mark_scheduled_notification_fired") {
                it.predicate("schedule_revision")
                    .objectValue("operand")["parameter"] = "updated_at_utc"
            },
            "terminal status literal" to
                mutateOperation(databaseAuthority, "receiver_suppress_scheduled_notification") {
                it.predicate("status").objectValue("operand")["value"] = "cancel_pending"
            },
            "terminal status operator" to
                mutateOperation(databaseAuthority, "receiver_suppress_scheduled_notification") {
                it.predicate("status")["operator"] = "in"
            },
            "parameter name" to
                mutateOperation(databaseAuthority, "receiver_mark_scheduled_notification_fired") {
                it.parameter("id")["name"] = "notification_id"
            },
            "parameter type" to
                mutateOperation(databaseAuthority, "receiver_mark_scheduled_notification_fired") {
                it.parameter("id")["type"] = "BLOB"
            },
            "parameter nullable" to
                mutateOperation(databaseAuthority, "receiver_mark_scheduled_notification_fired") {
                it.parameter("id")["nullable"] = true
            },
            "parameter extra field" to
                mutateOperation(databaseAuthority, "receiver_mark_scheduled_notification_fired") {
                it.parameter("id")["default"] = ""
            },
            "missing assignment" to
                mutateOperation(databaseAuthority, "receiver_mark_scheduled_notification_fired") {
                it.listValue("assignments").removeLast()
            },
            "extra assignment" to
                mutateOperation(databaseAuthority, "receiver_mark_scheduled_notification_fired") {
                it.listValue("assignments").add(
                    linkedMapOf(
                        "column" to "terminal_reason",
                        "value" to linkedMapOf("source" to "literal", "value" to "stale"),
                    ),
                )
            },
            "updated-at binding" to
                mutateOperation(databaseAuthority, "receiver_mark_scheduled_notification_fired") {
                it.assignment("updated_at_utc")
                    .objectValue("value")["parameter"] = "schedule_revision"
            },
            "reason allowlist" to
                mutateOperation(databaseAuthority, "receiver_suppress_scheduled_notification") {
                it.assignment("terminal_reason").objectValue("value")
                    .listValue("allowedValues").add("payload_invalid")
            },
            "unknown operation" to
                mutateOperation(databaseAuthority, "read_receiver_trigger_scheduled_notification") {
                it["id"] = "read_receiver_anything"
            },
            "operation extra field" to
                mutateOperation(databaseAuthority, "read_receiver_delivery_candidates") {
                it["limit"] = 1L
            },
            "transaction mode" to mutateTransaction(databaseAuthority) { it["mode"] = "long" },
            "transaction atomic" to mutateTransaction(databaseAuthority) { it["atomic"] = false },
            "transaction operation order" to mutateTransaction(databaseAuthority) {
                val ordered = it.listValue("orderedOperationIds")
                ordered.add(ordered.removeAt(0))
            },
            "transaction trigger operation" to mutateTransaction(databaseAuthority) {
                it["triggerOperationId"] = "read_receiver_delivery_candidates"
            },
            "transaction candidate operation" to mutateTransaction(databaseAuthority) {
                it["candidateOperationId"] = "read_receiver_trigger_scheduled_notification"
            },
            "transaction terminal operations" to mutateTransaction(databaseAuthority) {
                it.listValue("terminalOperationIds").add("read_receiver_delivery_candidates")
            },
            "transaction payload validation" to mutateTransaction(databaseAuthority) {
                it["payloadValidation"] = "after_first_write"
            },
            "transaction same group" to mutateTransaction(databaseAuthority) {
                it.listValue("sameGroupColumns").remove("business_date")
            },
            "transaction selection order" to mutateTransaction(databaseAuthority) {
                it.listValue("selectionOrder").first().objectMap()["direction"] = "ascending"
            },
            "transaction stale condition" to mutateTransaction(databaseAuthority) {
                it.objectValue("staleWhen")["operator"] = "less_than"
            },
            "transaction reason disposition" to mutateTransaction(databaseAuthority) {
                it.objectValue("terminalReasonByDisposition")["superseded"] = "stale"
            },
            "transaction affected rows" to mutateTransaction(databaseAuthority) {
                it["expectedAffectedRowsPerTerminalWrite"] = 0L
            },
            "transaction no-op conditions" to mutateTransaction(databaseAuthority) {
                it.listValue("noOpTriggerConditions").add("payload_mismatch")
            },
            "transaction extra field" to mutateTransaction(databaseAuthority) {
                it["timeoutMillis"] = 1L
            },
            "transaction missing field" to mutateTransaction(databaseAuthority) {
                it.remove("selectionOrder")
            },
            "duplicate record-write transaction" to mutateTransactions(databaseAuthority) {
                it.add(it.deepCopyTransaction("record_write"))
            },
            "duplicate receiver transaction" to mutateTransactions(databaseAuthority) {
                it.add(it.deepCopyTransaction("receiver_delivery_claim"))
            },
            "unknown extra transaction" to mutateTransactions(databaseAuthority) {
                val extra = it.deepCopyTransaction("record_write")
                extra["id"] = "arbitrary_transaction"
                it.add(extra)
            },
            "record-write mode" to mutateTransaction(databaseAuthority, "record_write") {
                it["mode"] = "long"
            },
            "record-write atomic" to mutateTransaction(databaseAuthority, "record_write") {
                it["atomic"] = false
            },
            "record-write operation order" to mutateTransaction(databaseAuthority, "record_write") {
                val ordered = it.listValue("orderedOperationIds")
                ordered.add(ordered.removeAt(0))
            },
            "record-write duplicate behavior" to
                mutateTransaction(databaseAuthority, "record_write") {
                    it["duplicateOperationBehavior"] = "continue_transaction"
                },
            "record-write max rows" to mutateTransaction(databaseAuthority, "record_write") {
                it["maxAggregateRows"] = 2L
            },
            "record-write source binding" to mutateTransaction(databaseAuthority, "record_write") {
                it.listValue("sameSourceBindings").first().objectMap()
                    .objectValue("source")["parameter"] = "business_date"
            },
            "record-write extra field" to mutateTransaction(databaseAuthority, "record_write") {
                it["timeoutMillis"] = 1L
            },
            "record-write missing field" to mutateTransaction(databaseAuthority, "record_write") {
                it.remove("sameSourceBindings")
            },
        )
        val acceptedMutations = mutableListOf<String>()
        val wrongFailures = mutableListOf<String>()
        val systemRecoveryStructureMutations = linkedMapOf<String, String>()
        listOf(
            "read_system_recovery_future_scheduled_notifications",
            "read_system_recovery_generation",
            "reset_failed_system_recovery_notification",
            "record_system_recovery_and_advance_generation",
            "read_system_generation",
            "advance_system_generation",
        ).forEach { operationId ->
            systemRecoveryStructureMutations["$operationId extra field"] =
                mutateOperation(databaseAuthority, operationId) { it["unknown"] = true }
            systemRecoveryStructureMutations["$operationId missing field"] =
                mutateOperation(databaseAuthority, operationId) { it.remove("columns") }
        }
        listOf(
            "system_recovery_record_and_advance",
            "system_generation_advance",
        ).forEach { transactionId ->
            systemRecoveryStructureMutations["$transactionId extra field"] =
                mutateTransaction(databaseAuthority, transactionId) { it["unknown"] = true }
            systemRecoveryStructureMutations["$transactionId missing field"] =
                mutateTransaction(databaseAuthority, transactionId) { it.remove("atomic") }
        }
        systemRecoveryStructureMutations += linkedMapOf(
            "recovery future boundary" to mutateOperation(
                databaseAuthority,
                "read_system_recovery_future_scheduled_notifications",
            ) { it.predicate("fire_at_utc")["operator"] = "greater_than_or_equal" },
            "reset scheduled predicate" to mutateOperation(
                databaseAuthority,
                "reset_failed_system_recovery_notification",
            ) { it.predicate("status").objectValue("operand")["value"] = "planned" },
            "reset null assignment" to mutateOperation(
                databaseAuthority,
                "reset_failed_system_recovery_notification",
            ) { it.assignment("scheduled_mode").objectValue("value")["value"] = "ordinary" },
            "recovery event allowlist" to mutateOperation(
                databaseAuthority,
                "record_system_recovery_and_advance_generation",
            ) {
                it.assignment("last_recovery_event").objectValue("value")
                    .listValue("allowedValues").add("package_replaced")
            },
            "generation expected operand" to mutateOperation(
                databaseAuthority,
                "advance_system_generation",
            ) {
                it.listValue("predicates")[1].objectMap()
                    .objectValue("operand")["parameter"] = "next_generation"
            },
            "generation next assignment" to mutateOperation(
                databaseAuthority,
                "advance_system_generation",
            ) {
                it.assignment("requested_generation").objectValue("value")["parameter"] =
                    "expected_generation"
            },
            "recovery repeatable operation" to mutateTransaction(
                databaseAuthority,
                "system_recovery_record_and_advance",
            ) { it["repeatableOperationId"] = "record_system_recovery_and_advance_generation" },
            "recovery operation order" to mutateTransaction(
                databaseAuthority,
                "system_recovery_record_and_advance",
            ) {
                val ordered = it.listValue("orderedOperationIds")
                ordered.add(ordered.removeAt(0))
            },
            "recovery atomic" to mutateTransaction(
                databaseAuthority,
                "system_recovery_record_and_advance",
            ) { it["atomic"] = false },
            "recovery maximum repeat" to mutateTransaction(
                databaseAuthority,
                "system_recovery_record_and_advance",
            ) { it["maximumRepeatCount"] = 129L },
            "recovery rollback" to mutateTransaction(
                databaseAuthority,
                "system_recovery_record_and_advance",
            ) { it["rollbackOnUnexpectedAffectedRows"] = false },
            "recovery expected rows" to mutateTransaction(
                databaseAuthority,
                "system_recovery_record_and_advance",
            ) { it["expectedAffectedRowsPerWrite"] = 0L },
            "generation successor relation" to mutateTransaction(
                databaseAuthority,
                "system_generation_advance",
            ) { it.objectValue("generationAdvance")["relation"] = "greater_than" },
        )
        (receiverStructureMutations + systemRecoveryStructureMutations).forEach { (name, mutated) ->
            val error = runCatching { DatabaseContract.verifyStructure(mutated) }.exceptionOrNull()
            when (error) {
                null -> acceptedMutations += name
                !is ReminderContractException -> wrongFailures += "$name:${error::class.simpleName}"
            }
        }
        check(acceptedMutations.isEmpty()) { "Accepted mutations: $acceptedMutations" }
        check(wrongFailures.isEmpty()) { "Non-contract failures: $wrongFailures" }
        check(DatabaseContract.DATABASE_FILE_NAME == "dailygram.sqlite")
        check(DatabaseContract.SCHEMA_VERSION == 3)
        check(DatabaseContract.MINIMUM_READER_VERSION == 3)
        check(DatabaseContract.BUSY_TIMEOUT_MILLIS == 3000)
        val overflowingPrimaryKey = replaceWithinTable(
            databaseAuthority,
            tableName = "schema_metadata",
            needle = "\"name\": \"migrated_at_utc\",\n" +
                "          \"type\": \"INTEGER\",\n" +
                "          \"nullable\": false,\n" +
                "          \"primaryKeyPosition\": 0",
            replacement = "\"name\": \"migrated_at_utc\",\n" +
                "          \"type\": \"INTEGER\",\n" +
                "          \"nullable\": false,\n" +
                "          \"primaryKeyPosition\": 4294967296",
        )
        check(
            runCatching { DatabaseContract.verifyStructure(overflowingPrimaryKey) }
                .exceptionOrNull() is ReminderContractException,
        )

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

    @Suppress("UNCHECKED_CAST")
    private fun mutateOperation(
        authority: String,
        operationId: String,
        mutation: (MutableMap<String, Any?>) -> Unit,
    ): String {
        val root = StrictJson.parseObject(authority) as MutableMap<String, Any?>
        val gateway = root["kotlinGateway"] as MutableMap<String, Any?>
        val operations = gateway["allowedOperations"] as MutableList<Any?>
        val operation = operations
            .map { it as MutableMap<String, Any?> }
            .single { it["id"] == operationId }
        mutation(operation)
        return encodeJson(root)
    }

    @Suppress("UNCHECKED_CAST")
    private fun mutateTransaction(
        authority: String,
        transactionId: String = "receiver_delivery_claim",
        mutation: (MutableMap<String, Any?>) -> Unit,
    ): String {
        val root = StrictJson.parseObject(authority) as MutableMap<String, Any?>
        val gateway = root["kotlinGateway"] as MutableMap<String, Any?>
        val transactions = gateway["transactions"] as MutableList<Any?>
        val transaction = transactions
            .map { it as MutableMap<String, Any?> }
            .single { it["id"] == transactionId }
        mutation(transaction)
        return encodeJson(root)
    }

    @Suppress("UNCHECKED_CAST")
    private fun mutateTransactions(
        authority: String,
        mutation: (MutableList<Any?>) -> Unit,
    ): String {
        val root = StrictJson.parseObject(authority) as MutableMap<String, Any?>
        val gateway = root["kotlinGateway"] as MutableMap<String, Any?>
        val transactions = gateway["transactions"] as MutableList<Any?>
        mutation(transactions)
        return encodeJson(root)
    }

    @Suppress("UNCHECKED_CAST")
    private fun MutableMap<String, Any?>.objectValue(
        field: String,
    ): MutableMap<String, Any?> = get(field) as MutableMap<String, Any?>

    @Suppress("UNCHECKED_CAST")
    private fun MutableMap<String, Any?>.listValue(field: String): MutableList<Any?> =
        get(field) as MutableList<Any?>

    @Suppress("UNCHECKED_CAST")
    private fun MutableMap<String, Any?>.predicate(
        column: String,
    ): MutableMap<String, Any?> = listValue("predicates")
        .map { it as MutableMap<String, Any?> }
        .single { it["column"] == column }

    @Suppress("UNCHECKED_CAST")
    private fun MutableMap<String, Any?>.assignment(
        column: String,
    ): MutableMap<String, Any?> = listValue("assignments")
        .map { it as MutableMap<String, Any?> }
        .single { it["column"] == column }

    @Suppress("UNCHECKED_CAST")
    private fun MutableMap<String, Any?>.parameter(
        name: String,
    ): MutableMap<String, Any?> = listValue("parameters")
        .map { it as MutableMap<String, Any?> }
        .single { it["name"] == name }

    @Suppress("UNCHECKED_CAST")
    private fun Any?.objectMap(): MutableMap<String, Any?> =
        this as MutableMap<String, Any?>

    @Suppress("UNCHECKED_CAST")
    private fun MutableList<Any?>.deepCopyTransaction(
        transactionId: String,
    ): MutableMap<String, Any?> {
        val original = map { it as MutableMap<String, Any?> }
            .single { it["id"] == transactionId }
        return StrictJson.parseObject(encodeJson(original)) as MutableMap<String, Any?>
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
