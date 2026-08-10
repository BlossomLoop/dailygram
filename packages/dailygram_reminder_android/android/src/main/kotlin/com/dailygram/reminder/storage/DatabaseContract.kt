package com.dailygram.reminder.storage

import android.content.Context
import io.flutter.util.PathUtils
import java.io.File
import java.lang.StringBuilder
import java.nio.charset.StandardCharsets
import java.security.MessageDigest

enum class ContractViolationCode(val wireCode: String) {
    DUPLICATE_KEY("duplicate_key"),
    UNKNOWN_FIELD("unknown_field"),
    UNKNOWN_OPERATION("unknown_operation"),
    CONTRACT_MISMATCH("contract_mismatch"),
    INVALID_JSON("invalid_json"),
    PAYLOAD_TOO_LARGE("payload_too_large"),
    NAME_TOO_LONG("name_too_long"),
    REVISION_MISMATCH("revision_mismatch"),
    UNKNOWN_KIND("unknown_kind"),
    FIELD_TYPE("field_type"),
    FIELD_TYPE_STRING("field_type_string"),
    FIELD_TYPE_INTEGER("field_type_integer"),
    IDENTITY_MISMATCH("identity_mismatch"),
    VERSION_MISMATCH("version_mismatch"),
    INVALID_VALUE("invalid_value"),
}

class ReminderContractException(
    val code: ContractViolationCode,
) : IllegalArgumentException(code.wireCode)

enum class ReminderSuppressionReason(val databaseValue: String) {
    PERMISSION_BLOCKED("permission_blocked"),
    CHANNEL_BLOCKED("channel_blocked"),
}

internal enum class ReceiverSuppressionReason(val databaseValue: String) {
    STALE("stale"),
    SUPERSEDED("superseded"),
    PERMISSION_BLOCKED("permission_blocked"),
    CHANNEL_BLOCKED("channel_blocked"),
}

object DatabaseContract {
    const val DATABASE_FILE_NAME = "dailygram.sqlite"
    const val SCHEMA_VERSION = 3
    const val MINIMUM_READER_VERSION = 3
    const val METADATA_SINGLETON_ID = 1
    const val BUSY_TIMEOUT_MILLIS = 3000

    fun databaseFile(context: Context): File =
        File(PathUtils.getDataDirectory(context.applicationContext), DATABASE_FILE_NAME)

    internal const val SCHEMA_METADATA_TABLE = "schema_metadata"
    internal const val SCHEDULED_NOTIFICATIONS_TABLE = "scheduled_notifications"

    private val tableNames = setOf(
        "habits",
        "habit_schedule_versions",
        "habit_records",
        "habit_record_operations",
        "habit_pauses",
        "app_settings",
        "widget_bindings",
        SCHEMA_METADATA_TABLE,
        "habit_reminder_configs",
        "habit_reminder_times",
        SCHEDULED_NOTIFICATIONS_TABLE,
        "notification_cancellation_debts",
        "reminder_runtime_state",
    )

    private val operationIds = setOf(
        "read_today_habits",
        "read_today_schedule_versions",
        "read_today_pauses",
        "read_today_records",
        "read_current_habit_record",
        "read_rollover_setting",
        "read_widget_binding",
        "read_schema_metadata",
        "register_record_operation",
        "upsert_habit_record",
        "read_due_scheduled_notifications",
        "read_future_scheduled_notifications",
        "mark_scheduled_notification_fired",
        "suppress_scheduled_notification",
        "read_receiver_trigger_scheduled_notification",
        "read_receiver_delivery_candidates",
        "receiver_suppress_scheduled_notification",
        "receiver_mark_scheduled_notification_fired",
        "read_system_recovery_future_scheduled_notifications",
        "read_system_recovery_generation",
        "reset_failed_system_recovery_notification",
        "record_system_recovery_and_advance_generation",
        "read_system_generation",
        "advance_system_generation",
        "read_reminder_runtime_state",
        "update_reminder_runtime_state",
    )

    private val rootFields = setOf(
        "contractVersion",
        "schemaVersion",
        "minimumReaderVersion",
        "metadataSingletonId",
        "databaseName",
        "databaseFileName",
        "busyTimeoutMillis",
        "tables",
        "kotlinGateway",
    )
    private val gatewayFields = setOf(
        "allowedOperations",
        "deniedCapabilities",
        "schemaMismatchBehavior",
        "transactions",
    )
    private val tableFields = setOf("name", "columns")
    private val columnFields = setOf("name", "type", "nullable", "primaryKeyPosition")
    private val operationFields = setOf(
        "id",
        "action",
        "transaction",
        "table",
        "columns",
        "predicates",
        "resultCardinality",
        "updateColumns",
        "parameters",
        "assignments",
    )
    private const val AUTHORITY_SHA256 =
        "5b50803ef31e014077a31ecf8b8eb2ed9e59defda647b19db08af2af6d73bd08"
    private val fixedTableShapes = mapOf(
        SCHEMA_METADATA_TABLE to listOf(
            ColumnShape("singleton_id", "INTEGER", nullable = false, primaryKeyPosition = 1),
            ColumnShape("schema_version", "INTEGER", nullable = false, primaryKeyPosition = 0),
            ColumnShape("minimum_reader_version", "INTEGER", nullable = false, primaryKeyPosition = 0),
            ColumnShape("migrated_at_utc", "INTEGER", nullable = false, primaryKeyPosition = 0),
        ),
        SCHEDULED_NOTIFICATIONS_TABLE to listOf(
            ColumnShape("id", "TEXT", nullable = false, primaryKeyPosition = 1),
            ColumnShape("owner_type", "TEXT", nullable = false, primaryKeyPosition = 0),
            ColumnShape("owner_id", "TEXT", nullable = false, primaryKeyPosition = 0),
            ColumnShape("source_time_id", "TEXT", nullable = true, primaryKeyPosition = 0),
            ColumnShape("business_date", "TEXT", nullable = false, primaryKeyPosition = 0),
            ColumnShape("fire_at_utc", "INTEGER", nullable = false, primaryKeyPosition = 0),
            ColumnShape("expires_at_utc", "INTEGER", nullable = false, primaryKeyPosition = 0),
            ColumnShape("kind", "TEXT", nullable = false, primaryKeyPosition = 0),
            ColumnShape("sequence", "INTEGER", nullable = false, primaryKeyPosition = 0),
            ColumnShape("status", "TEXT", nullable = false, primaryKeyPosition = 0),
            ColumnShape("schedule_revision", "INTEGER", nullable = false, primaryKeyPosition = 0),
            ColumnShape("terminal_reason", "TEXT", nullable = true, primaryKeyPosition = 0),
            ColumnShape("scheduled_mode", "TEXT", nullable = true, primaryKeyPosition = 0),
            ColumnShape("payload_version", "INTEGER", nullable = false, primaryKeyPosition = 0),
            ColumnShape("payload", "TEXT", nullable = false, primaryKeyPosition = 0),
            ColumnShape("updated_at_utc", "INTEGER", nullable = false, primaryKeyPosition = 0),
        ),
    )

    fun verifyAuthority(json: String) {
        verifyStructure(json)
        requireContract(sha256(json) == AUTHORITY_SHA256)
    }

    internal fun verifyStructure(json: String) {
        val root = StrictJson.parseObject(json)
        root.requireExactFields(rootFields)
        requireContract(root.requiredLong("contractVersion") == 3L)
        requireContract(root.requiredLong("schemaVersion") == SCHEMA_VERSION.toLong())
        requireContract(
            root.requiredLong("minimumReaderVersion") == MINIMUM_READER_VERSION.toLong(),
        )
        requireContract(root.requiredLong("metadataSingletonId") == METADATA_SINGLETON_ID.toLong())
        requireContract(root.requiredString("databaseName") == "dailygram")
        requireContract(root.requiredString("databaseFileName") == DATABASE_FILE_NAME)
        requireContract(root.requiredLong("busyTimeoutMillis") == BUSY_TIMEOUT_MILLIS.toLong())

        val seenTables = linkedSetOf<String>()
        root.requiredArray("tables").forEach { rawTable ->
            val table = rawTable.requiredObject()
            table.requireExactFields(tableFields)
            val tableName = table.requiredString("name")
            if (!seenTables.add(tableName)) {
                throw ReminderContractException(ContractViolationCode.DUPLICATE_KEY)
            }
            val seenColumns = linkedSetOf<String>()
            val columns = table.requiredArray("columns").map { rawColumn ->
                val column = rawColumn.requiredObject()
                column.requireExactFields(columnFields)
                val columnName = column.requiredString("name")
                if (!seenColumns.add(columnName)) {
                    throw ReminderContractException(ContractViolationCode.DUPLICATE_KEY)
                }
                val primaryKeyPosition = column.requiredLong("primaryKeyPosition")
                requireContract(primaryKeyPosition in 0..Int.MAX_VALUE.toLong())
                ColumnShape(
                    name = columnName,
                    type = column.requiredString("type"),
                    nullable = column.requiredBoolean("nullable"),
                    primaryKeyPosition = primaryKeyPosition.toInt(),
                )
            }
            val primaryKeyPositions = columns.map { it.primaryKeyPosition }
                .filter { it > 0 }
                .sorted()
            requireContract(
                primaryKeyPositions == (1..primaryKeyPositions.size).toList(),
            )
            fixedTableShapes[tableName]?.let { expected ->
                requireContract(columns == expected)
            }
        }
        requireContract(seenTables == tableNames)

        val gateway = root.requiredObject("kotlinGateway")
        gateway.requireExactFields(gatewayFields)
        requireContract(gateway.requiredString("schemaMismatchBehavior") == "reject")
        val seenOperations = linkedSetOf<String>()
        var suppressOperation: Map<String, Any?>? = null
        var receiverTriggerOperation: Map<String, Any?>? = null
        var receiverCandidatesOperation: Map<String, Any?>? = null
        var receiverSuppressOperation: Map<String, Any?>? = null
        var receiverFiredOperation: Map<String, Any?>? = null
        gateway.requiredArray("allowedOperations").forEach { rawOperation ->
            val operation = rawOperation.requiredObject()
            operation.requireAllowedFields(operationFields)
            val id = operation.requiredString("id")
            if (!seenOperations.add(id)) {
                throw ReminderContractException(ContractViolationCode.DUPLICATE_KEY)
            }
            if (id !in operationIds) {
                throw ReminderContractException(ContractViolationCode.UNKNOWN_OPERATION)
            }
            if (id == "suppress_scheduled_notification") {
                suppressOperation = operation
            }
            if (id == "receiver_suppress_scheduled_notification") {
                receiverSuppressOperation = operation
            }
            if (id == "read_receiver_trigger_scheduled_notification") {
                receiverTriggerOperation = operation
            }
            if (id == "read_receiver_delivery_candidates") {
                receiverCandidatesOperation = operation
            }
            if (id == "receiver_mark_scheduled_notification_fired") {
                receiverFiredOperation = operation
            }
            systemRecoveryOperationShapes[id]?.let { expected ->
                requireContract(operation == expected)
            }
        }
        requireContract(seenOperations == operationIds)
        verifySuppressionAllowlist(checkNotNull(suppressOperation))
        verifyReceiverSelectOperation(
            operation = checkNotNull(receiverTriggerOperation),
            expectedId = "read_receiver_trigger_scheduled_notification",
            expectedPredicates = receiverTriggerPredicates,
            expectedCardinality = "zero_or_one",
        )
        verifyReceiverSelectOperation(
            operation = checkNotNull(receiverCandidatesOperation),
            expectedId = "read_receiver_delivery_candidates",
            expectedPredicates = receiverCandidatePredicates,
            expectedCardinality = "many",
        )
        verifyReceiverTerminalOperation(
            operation = checkNotNull(receiverSuppressOperation),
            expectedId = "receiver_suppress_scheduled_notification",
            expectedStatus = "suppressed",
            expectedReasons = ReceiverSuppressionReason.entries
                .map { it.databaseValue }
                .toSet(),
        )
        verifyReceiverTerminalOperation(
            operation = checkNotNull(receiverFiredOperation),
            expectedId = "receiver_mark_scheduled_notification_fired",
            expectedStatus = "fired",
            expectedReasons = null,
        )
        verifyTransactions(gateway.requiredArray("transactions"))
    }

    fun parseSuppressionReason(value: String): ReminderSuppressionReason =
        ReminderSuppressionReason.entries.singleOrNull { it.databaseValue == value }
            ?: throw ReminderContractException(ContractViolationCode.INVALID_VALUE)

    private fun verifySuppressionAllowlist(operation: Map<String, Any?>) {
        val terminalReason = operation.requiredArray("assignments")
            .map { it.requiredObject() }
            .singleOrNull { it.requiredString("column") == "terminal_reason" }
            ?: throw ReminderContractException(ContractViolationCode.CONTRACT_MISMATCH)
        val values = terminalReason.requiredObject("value")
            .requiredArray("allowedValues")
            .map { it as? String ?: throw ReminderContractException(ContractViolationCode.FIELD_TYPE) }
            .toSet()
        requireContract(values == ReminderSuppressionReason.entries.map { it.databaseValue }.toSet())
    }

    private fun verifyReceiverTerminalOperation(
        operation: Map<String, Any?>,
        expectedId: String,
        expectedStatus: String,
        expectedReasons: Set<String>?,
    ) {
        requireContract(operation == receiverOperationShapes.getValue(expectedId))
        requireContract(operation.requiredString("action") == "update_conditional")
        requireContract(operation.requiredString("transaction") == RECEIVER_TRANSACTION_ID)
        requireContract(operation.requiredString("table") == SCHEDULED_NOTIFICATIONS_TABLE)
        requireContract(operation.requiredString("resultCardinality") == "exactly_one")
        val predicates = operation.requiredArray("predicates").map { it.requiredObject() }
        requireContract(predicates.size == 3)
        requireContract(
            predicates.map { it.requiredString("column") } ==
                listOf("id", "status", "schedule_revision"),
        )
        val statusPredicate = predicates[1]
        requireContract(statusPredicate.requiredString("operator") == "equals")
        val statusOperand = statusPredicate.requiredObject("operand")
        requireContract(statusOperand.requiredString("source") == "literal")
        requireContract(statusOperand.requiredString("value") == "scheduled")
        val assignments = operation.requiredArray("assignments")
            .map { it.requiredObject() }
        val status = assignments.singleOrNull { it.requiredString("column") == "status" }
            ?.requiredObject("value")
            ?: throw ReminderContractException(ContractViolationCode.CONTRACT_MISMATCH)
        requireContract(status.requiredString("source") == "literal")
        requireContract(status.requiredString("value") == expectedStatus)
        val updatedAt = assignments.singleOrNull {
            it.requiredString("column") == "updated_at_utc"
        }?.requiredObject("value")
            ?: throw ReminderContractException(ContractViolationCode.CONTRACT_MISMATCH)
        requireContract(updatedAt.requiredString("source") == "parameter")
        requireContract(updatedAt.requiredString("parameter") == "updated_at_utc")
        val reason = assignments.singleOrNull {
            it.requiredString("column") == "terminal_reason"
        }
        if (expectedReasons == null) {
            requireContract(reason == null)
            requireContract(assignments.size == 2)
            requireContract(
                operation.requiredArray("parameters") == listOf(
                    parameterShape("id", "TEXT"),
                    parameterShape("schedule_revision", "INTEGER"),
                    parameterShape("updated_at_utc", "INTEGER"),
                ),
            )
            requireContract(
                operation.requiredArray("updateColumns").map { it as? String } ==
                    listOf("status", "updated_at_utc"),
            )
        } else {
            requireContract(assignments.size == 3)
            val reasonValue = reason?.requiredObject("value")
                ?: throw ReminderContractException(ContractViolationCode.CONTRACT_MISMATCH)
            requireContract(reasonValue.requiredString("source") == "parameter")
            requireContract(reasonValue.requiredString("parameter") == "terminal_reason")
            val values = reasonValue
                .requiredArray("allowedValues")
                .map {
                    it as? String
                        ?: throw ReminderContractException(ContractViolationCode.FIELD_TYPE)
                }
                .toSet()
            requireContract(values == expectedReasons)
            requireContract(
                operation.requiredArray("parameters") == listOf(
                    parameterShape("id", "TEXT"),
                    parameterShape("schedule_revision", "INTEGER"),
                    parameterShape("terminal_reason", "TEXT"),
                    parameterShape("updated_at_utc", "INTEGER"),
                ),
            )
            requireContract(
                operation.requiredArray("updateColumns").map { it as? String } ==
                    listOf("status", "terminal_reason", "updated_at_utc"),
            )
        }
    }

    private fun verifyReceiverSelectOperation(
        operation: Map<String, Any?>,
        expectedId: String,
        expectedPredicates: List<Map<String, Any?>>,
        expectedCardinality: String,
    ) {
        requireContract(operation == receiverOperationShapes.getValue(expectedId))
        requireContract(operation.requiredString("action") == "select")
        requireContract(operation.requiredString("transaction") == RECEIVER_TRANSACTION_ID)
        requireContract(operation.requiredString("table") == SCHEDULED_NOTIFICATIONS_TABLE)
        requireContract(
            operation.requiredArray("columns").map { it as? String } == receiverProjectionColumns,
        )
        requireContract(operation.requiredArray("predicates") == expectedPredicates)
        requireContract(operation.requiredString("resultCardinality") == expectedCardinality)
        requireContract(operation.requiredArray("updateColumns").isEmpty())
    }

    private fun verifyTransactions(rawTransactions: List<Any?>) {
        val transactions = rawTransactions.map { it.requiredObject() }
        requireContract(transactions.size == transactionShapes.size)
        val transactionIds = transactions.map { it.requiredString("id") }
        requireContract(transactionIds.toSet().size == transactionIds.size)
        requireContract(transactionIds.toSet() == transactionShapes.keys)
        transactions.forEach { transaction ->
            requireContract(
                transaction == transactionShapes.getValue(transaction.requiredString("id")),
            )
        }
    }

    private fun requireContract(condition: Boolean) {
        if (!condition) {
            throw ReminderContractException(ContractViolationCode.CONTRACT_MISMATCH)
        }
    }

    private fun sha256(value: String): String =
        MessageDigest.getInstance("SHA-256")
            .digest(value.toByteArray(StandardCharsets.UTF_8))
            .joinToString("") { byte -> "%02x".format(byte) }

    private data class ColumnShape(
        val name: String,
        val type: String,
        val nullable: Boolean,
        val primaryKeyPosition: Int,
    )

    private const val RECEIVER_TRANSACTION_ID = "receiver_delivery_claim"
    private val receiverOrderedOperationIds = listOf(
        "read_receiver_trigger_scheduled_notification",
        "read_receiver_delivery_candidates",
        "receiver_suppress_scheduled_notification",
        "receiver_mark_scheduled_notification_fired",
    )
    private val receiverProjectionColumns = listOf(
        "id",
        "owner_type",
        "owner_id",
        "source_time_id",
        "business_date",
        "fire_at_utc",
        "expires_at_utc",
        "kind",
        "sequence",
        "status",
        "schedule_revision",
        "scheduled_mode",
        "payload_version",
        "payload",
    )
    private val receiverTriggerPredicates = listOf(
        predicate("id", "equals", parameter("id")),
        predicate("status", "equals", literal("scheduled")),
        predicate("schedule_revision", "equals", parameter("schedule_revision")),
        predicate("fire_at_utc", "less_than_or_equal", parameter("now_utc")),
    )
    private val receiverCandidatePredicates = listOf(
        predicate("owner_type", "equals", literal("habit")),
        predicate("owner_id", "equals", parameter("owner_id")),
        predicate("business_date", "equals", parameter("business_date")),
        predicate("status", "equals", literal("scheduled")),
        predicate("fire_at_utc", "less_than_or_equal", parameter("now_utc")),
    )
    private val receiverTerminalPredicates = listOf(
        predicate("id", "equals", parameter("id")),
        predicate("status", "equals", literal("scheduled")),
        predicate("schedule_revision", "equals", parameter("schedule_revision")),
    )
    private val receiverOperationShapes = mapOf(
        "read_receiver_trigger_scheduled_notification" to receiverSelectOperationShape(
            id = "read_receiver_trigger_scheduled_notification",
            predicates = receiverTriggerPredicates,
            resultCardinality = "zero_or_one",
        ),
        "read_receiver_delivery_candidates" to receiverSelectOperationShape(
            id = "read_receiver_delivery_candidates",
            predicates = receiverCandidatePredicates,
            resultCardinality = "many",
        ),
        "receiver_suppress_scheduled_notification" to receiverTerminalOperationShape(
            id = "receiver_suppress_scheduled_notification",
            columns = listOf(
                "id",
                "status",
                "schedule_revision",
                "terminal_reason",
                "updated_at_utc",
            ),
            updateColumns = listOf("status", "terminal_reason", "updated_at_utc"),
            parameters = listOf(
                parameterShape("id", "TEXT"),
                parameterShape("schedule_revision", "INTEGER"),
                parameterShape("terminal_reason", "TEXT"),
                parameterShape("updated_at_utc", "INTEGER"),
            ),
            assignments = listOf(
                assignment("status", literal("suppressed")),
                assignment(
                    "terminal_reason",
                    mapOf(
                        "source" to "parameter",
                        "parameter" to "terminal_reason",
                        "allowedValues" to listOf(
                            "stale",
                            "superseded",
                            "permission_blocked",
                            "channel_blocked",
                        ),
                    ),
                ),
                assignment("updated_at_utc", parameter("updated_at_utc")),
            ),
        ),
        "receiver_mark_scheduled_notification_fired" to receiverTerminalOperationShape(
            id = "receiver_mark_scheduled_notification_fired",
            columns = listOf("id", "status", "schedule_revision", "updated_at_utc"),
            updateColumns = listOf("status", "updated_at_utc"),
            parameters = listOf(
                parameterShape("id", "TEXT"),
                parameterShape("schedule_revision", "INTEGER"),
                parameterShape("updated_at_utc", "INTEGER"),
            ),
            assignments = listOf(
                assignment("status", literal("fired")),
                assignment("updated_at_utc", parameter("updated_at_utc")),
            ),
        ),
    )
    private const val SYSTEM_RECOVERY_TRANSACTION_ID =
        "system_recovery_record_and_advance"
    private const val SYSTEM_GENERATION_TRANSACTION_ID = "system_generation_advance"
    private const val MAXIMUM_GENERATION = Long.MAX_VALUE
    private val generationPredicates = listOf(
        predicate("singleton_id", "equals", literal(1L)),
        predicate("requested_generation", "equals", parameter("expected_generation")),
        predicate("requested_generation", "less_than", literal(MAXIMUM_GENERATION)),
    )
    private val systemRecoveryOperationShapes = mapOf(
        "read_system_recovery_future_scheduled_notifications" to mapOf(
            "id" to "read_system_recovery_future_scheduled_notifications",
            "action" to "select",
            "transaction" to "none",
            "table" to SCHEDULED_NOTIFICATIONS_TABLE,
            "columns" to listOf(
                "id",
                "fire_at_utc",
                "expires_at_utc",
                "status",
                "schedule_revision",
                "scheduled_mode",
                "payload_version",
                "payload",
            ),
            "predicates" to listOf(
                predicate("status", "equals", literal("scheduled")),
                predicate("fire_at_utc", "greater_than", parameter("now_utc")),
            ),
            "resultCardinality" to "many",
            "updateColumns" to emptyList<String>(),
        ),
        "read_system_recovery_generation" to generationReadOperationShape(
            id = "read_system_recovery_generation",
            transactionId = SYSTEM_RECOVERY_TRANSACTION_ID,
        ),
        "reset_failed_system_recovery_notification" to mapOf(
            "id" to "reset_failed_system_recovery_notification",
            "action" to "update_conditional",
            "transaction" to SYSTEM_RECOVERY_TRANSACTION_ID,
            "table" to SCHEDULED_NOTIFICATIONS_TABLE,
            "columns" to listOf(
                "id",
                "status",
                "schedule_revision",
                "scheduled_mode",
                "updated_at_utc",
            ),
            "predicates" to receiverTerminalPredicates,
            "resultCardinality" to "exactly_one",
            "updateColumns" to listOf("status", "scheduled_mode", "updated_at_utc"),
            "parameters" to listOf(
                parameterShape("id", "TEXT"),
                parameterShape("schedule_revision", "INTEGER"),
                parameterShape("updated_at_utc", "INTEGER"),
            ),
            "assignments" to listOf(
                assignment("status", literal("planned")),
                assignment("scheduled_mode", literal(null)),
                assignment("updated_at_utc", parameter("updated_at_utc")),
            ),
        ),
        "record_system_recovery_and_advance_generation" to mapOf(
            "id" to "record_system_recovery_and_advance_generation",
            "action" to "update_conditional",
            "transaction" to SYSTEM_RECOVERY_TRANSACTION_ID,
            "table" to "reminder_runtime_state",
            "columns" to listOf(
                "singleton_id",
                "last_recovery_event",
                "last_recovery_at_utc",
                "requested_generation",
            ),
            "predicates" to generationPredicates,
            "resultCardinality" to "exactly_one",
            "updateColumns" to listOf(
                "last_recovery_event",
                "last_recovery_at_utc",
                "requested_generation",
            ),
            "parameters" to listOf(
                parameterShape("expected_generation", "INTEGER"),
                parameterShape("next_generation", "INTEGER"),
                parameterShape("recovery_event", "TEXT"),
                parameterShape("now_utc", "INTEGER"),
            ),
            "assignments" to listOf(
                assignment(
                    "last_recovery_event",
                    mapOf(
                        "source" to "parameter",
                        "parameter" to "recovery_event",
                        "allowedValues" to listOf(
                            "boot",
                            "time_changed",
                            "timezone_changed",
                            "exact_alarm_permission_changed",
                        ),
                    ),
                ),
                assignment("last_recovery_at_utc", parameter("now_utc")),
                assignment("requested_generation", parameter("next_generation")),
            ),
        ),
        "read_system_generation" to generationReadOperationShape(
            id = "read_system_generation",
            transactionId = SYSTEM_GENERATION_TRANSACTION_ID,
        ),
        "advance_system_generation" to mapOf(
            "id" to "advance_system_generation",
            "action" to "update_conditional",
            "transaction" to SYSTEM_GENERATION_TRANSACTION_ID,
            "table" to "reminder_runtime_state",
            "columns" to listOf("singleton_id", "requested_generation"),
            "predicates" to generationPredicates,
            "resultCardinality" to "exactly_one",
            "updateColumns" to listOf("requested_generation"),
            "parameters" to listOf(
                parameterShape("expected_generation", "INTEGER"),
                parameterShape("next_generation", "INTEGER"),
            ),
            "assignments" to listOf(
                assignment("requested_generation", parameter("next_generation")),
            ),
        ),
    )
    private val generationAdvanceShape = mapOf(
        "expectedParameter" to "expected_generation",
        "nextParameter" to "next_generation",
        "relation" to "exact_successor",
        "maximumValue" to MAXIMUM_GENERATION,
    )
    private val transactionShapes = mapOf(
        "record_write" to mapOf(
            "id" to "record_write",
            "mode" to "short",
            "atomic" to true,
            "orderedOperationIds" to listOf(
                "register_record_operation",
                "upsert_habit_record",
            ),
            "duplicateOperationBehavior" to "no_op_entire_transaction",
            "maxAggregateRows" to 1L,
            "sameSourceBindings" to listOf(
                recordWriteBinding("habit_id"),
                recordWriteBinding("business_date"),
                recordWriteBinding("write_source"),
            ),
        ),
        RECEIVER_TRANSACTION_ID to mapOf(
            "id" to RECEIVER_TRANSACTION_ID,
            "mode" to "short",
            "atomic" to true,
            "orderedOperationIds" to receiverOrderedOperationIds,
            "triggerOperationId" to receiverOrderedOperationIds[0],
            "candidateOperationId" to receiverOrderedOperationIds[1],
            "terminalOperationIds" to receiverOrderedOperationIds.drop(2),
            "sameGroupColumns" to listOf("owner_type", "owner_id", "business_date"),
            "selectionOrder" to listOf(
                mapOf("column" to "fire_at_utc", "direction" to "descending"),
                mapOf("column" to "id", "direction" to "ascending"),
            ),
            "staleWhen" to mapOf(
                "column" to "expires_at_utc",
                "operator" to "less_than_or_equal",
                "operand" to mapOf("source" to "parameter", "parameter" to "now_utc"),
            ),
            "terminalReasonByDisposition" to mapOf(
                "stale" to "stale",
                "superseded" to "superseded",
                "permission_blocked" to "permission_blocked",
                "channel_blocked" to "channel_blocked",
            ),
            "expectedAffectedRowsPerTerminalWrite" to 1L,
            "payloadValidation" to "all_candidates_before_terminal_writes",
            "noOpTriggerConditions" to listOf(
                "missing",
                "status_not_scheduled",
                "revision_mismatch",
                "not_due",
            ),
        ),
        SYSTEM_RECOVERY_TRANSACTION_ID to mapOf(
            "id" to SYSTEM_RECOVERY_TRANSACTION_ID,
            "mode" to "short",
            "atomic" to true,
            "orderedOperationIds" to listOf(
                "read_system_recovery_generation",
                "reset_failed_system_recovery_notification",
                "record_system_recovery_and_advance_generation",
            ),
            "repeatableOperationId" to "reset_failed_system_recovery_notification",
            "minimumRepeatCount" to 0L,
            "maximumRepeatCount" to 128L,
            "expectedAffectedRowsPerWrite" to 1L,
            "rollbackOnUnexpectedAffectedRows" to true,
            "generationAdvance" to generationAdvanceShape,
        ),
        SYSTEM_GENERATION_TRANSACTION_ID to mapOf(
            "id" to SYSTEM_GENERATION_TRANSACTION_ID,
            "mode" to "short",
            "atomic" to true,
            "orderedOperationIds" to listOf(
                "read_system_generation",
                "advance_system_generation",
            ),
            "expectedAffectedRowsPerWrite" to 1L,
            "rollbackOnUnexpectedAffectedRows" to true,
            "generationAdvance" to generationAdvanceShape,
        ),
    )

    private fun predicate(
        column: String,
        operator: String,
        operand: Map<String, Any?>,
    ): Map<String, Any?> = mapOf(
        "column" to column,
        "operator" to operator,
        "operand" to operand,
    )

    private fun parameter(name: String): Map<String, Any?> =
        mapOf("source" to "parameter", "parameter" to name)

    private fun literal(value: Any?): Map<String, Any?> =
        mapOf("source" to "literal", "value" to value)

    private fun parameterShape(name: String, type: String): Map<String, Any?> =
        mapOf("name" to name, "type" to type, "nullable" to false)

    private fun receiverSelectOperationShape(
        id: String,
        predicates: List<Map<String, Any?>>,
        resultCardinality: String,
    ): Map<String, Any?> = mapOf(
        "id" to id,
        "action" to "select",
        "transaction" to RECEIVER_TRANSACTION_ID,
        "table" to SCHEDULED_NOTIFICATIONS_TABLE,
        "columns" to receiverProjectionColumns,
        "predicates" to predicates,
        "resultCardinality" to resultCardinality,
        "updateColumns" to emptyList<String>(),
    )

    private fun generationReadOperationShape(
        id: String,
        transactionId: String,
    ): Map<String, Any?> = mapOf(
        "id" to id,
        "action" to "select",
        "transaction" to transactionId,
        "table" to "reminder_runtime_state",
        "columns" to listOf("singleton_id", "requested_generation"),
        "predicates" to listOf(
            predicate("singleton_id", "equals", literal(1L)),
        ),
        "resultCardinality" to "exactly_one",
        "updateColumns" to emptyList<String>(),
    )

    private fun receiverTerminalOperationShape(
        id: String,
        columns: List<String>,
        updateColumns: List<String>,
        parameters: List<Map<String, Any?>>,
        assignments: List<Map<String, Any?>>,
    ): Map<String, Any?> = mapOf(
        "id" to id,
        "action" to "update_conditional",
        "transaction" to RECEIVER_TRANSACTION_ID,
        "table" to SCHEDULED_NOTIFICATIONS_TABLE,
        "columns" to columns,
        "predicates" to receiverTerminalPredicates,
        "resultCardinality" to "exactly_one",
        "updateColumns" to updateColumns,
        "parameters" to parameters,
        "assignments" to assignments,
    )

    private fun assignment(
        column: String,
        value: Map<String, Any?>,
    ): Map<String, Any?> = mapOf("column" to column, "value" to value)

    private fun recordWriteBinding(parameter: String): Map<String, Any?> = mapOf(
        "source" to mapOf("source" to "parameter", "parameter" to parameter),
        "targets" to listOf(
            mapOf("operationId" to "register_record_operation", "column" to parameter),
            mapOf("operationId" to "upsert_habit_record", "column" to parameter),
        ),
    )
}

internal object StrictJson {
    fun parseObject(json: String): Map<String, Any?> {
        val parser = Parser(json)
        val value = parser.parseValue()
        parser.requireEnd()
        return value.requiredObject()
    }

    private class Parser(private val source: String) {
        private var index = 0

        fun parseValue(): Any? {
            skipWhitespace()
            if (index >= source.length) invalid()
            return when (source[index]) {
                '{' -> parseObject()
                '[' -> parseArray()
                '"' -> parseString()
                't' -> parseLiteral("true", true)
                'f' -> parseLiteral("false", false)
                'n' -> parseLiteral("null", null)
                '-', in '0'..'9' -> parseInteger()
                else -> invalid()
            }
        }

        fun requireEnd() {
            skipWhitespace()
            if (index != source.length) invalid()
        }

        private fun parseObject(): Map<String, Any?> {
            expect('{')
            skipWhitespace()
            val result = linkedMapOf<String, Any?>()
            if (consume('}')) return result
            while (true) {
                skipWhitespace()
                if (index >= source.length || source[index] != '"') invalid()
                val key = parseString()
                if (result.containsKey(key)) {
                    throw ReminderContractException(ContractViolationCode.DUPLICATE_KEY)
                }
                skipWhitespace()
                expect(':')
                result[key] = parseValue()
                skipWhitespace()
                if (consume('}')) return result
                expect(',')
            }
        }

        private fun parseArray(): List<Any?> {
            expect('[')
            skipWhitespace()
            val result = mutableListOf<Any?>()
            if (consume(']')) return result
            while (true) {
                result += parseValue()
                skipWhitespace()
                if (consume(']')) return result
                expect(',')
            }
        }

        private fun parseString(): String {
            expect('"')
            val result = StringBuilder()
            while (index < source.length) {
                val character = source[index++]
                when {
                    character == '"' -> return result.toString()
                    character == '\\' -> result.append(parseEscape())
                    character.code < 0x20 -> invalid()
                    character.isHighSurrogate() -> {
                        if (index >= source.length || !source[index].isLowSurrogate()) invalid()
                        result.append(character)
                        result.append(source[index++])
                    }
                    character.isLowSurrogate() -> invalid()
                    else -> result.append(character)
                }
            }
            invalid()
        }

        private fun parseEscape(): String {
            if (index >= source.length) invalid()
            return when (val escape = source[index++]) {
                '"', '\\', '/' -> escape.toString()
                'b' -> "\b"
                'f' -> "\u000C"
                'n' -> "\n"
                'r' -> "\r"
                't' -> "\t"
                'u' -> parseUnicodeEscape()
                else -> invalid()
            }
        }

        private fun parseUnicodeEscape(): String {
            val first = parseHexCodeUnit()
            if (first.isLowSurrogate()) invalid()
            if (!first.isHighSurrogate()) return first.toString()
            if (index + 2 > source.length || source[index] != '\\' || source[index + 1] != 'u') {
                invalid()
            }
            index += 2
            val second = parseHexCodeUnit()
            if (!second.isLowSurrogate()) invalid()
            return "$first$second"
        }

        private fun parseHexCodeUnit(): Char {
            if (index + 4 > source.length) invalid()
            val code = source.substring(index, index + 4).toIntOrNull(16) ?: invalid()
            index += 4
            return code.toChar()
        }

        private fun parseInteger(): Long {
            val start = index
            if (source[index] == '-') index++
            if (index >= source.length) invalid()
            if (source[index] == '0') {
                index++
                if (index < source.length && source[index] in '0'..'9') invalid()
            } else {
                if (source[index] !in '1'..'9') invalid()
                while (index < source.length && source[index] in '0'..'9') index++
            }
            if (index < source.length && source[index] in charArrayOf('.', 'e', 'E')) invalid()
            return source.substring(start, index).toLongOrNull() ?: invalid()
        }

        private fun <T> parseLiteral(literal: String, value: T): T {
            if (!source.startsWith(literal, index)) invalid()
            index += literal.length
            return value
        }

        private fun skipWhitespace() {
            while (index < source.length && source[index] in charArrayOf(' ', '\n', '\r', '\t')) {
                index++
            }
        }

        private fun expect(expected: Char) {
            if (!consume(expected)) invalid()
        }

        private fun consume(expected: Char): Boolean {
            if (index < source.length && source[index] == expected) {
                index++
                return true
            }
            return false
        }

        private fun invalid(): Nothing =
            throw ReminderContractException(ContractViolationCode.INVALID_JSON)
    }
}

internal fun Any?.requiredObject(): Map<String, Any?> =
    (this as? Map<*, *>)?.entries?.associate { entry ->
        val key = entry.key as? String
            ?: throw ReminderContractException(ContractViolationCode.FIELD_TYPE)
        key to entry.value
    } ?: throw ReminderContractException(ContractViolationCode.FIELD_TYPE)

internal fun Map<String, Any?>.requiredObject(field: String): Map<String, Any?> =
    get(field).requiredObject()

internal fun Map<String, Any?>.requiredArray(field: String): List<Any?> =
    get(field) as? List<Any?>
        ?: throw ReminderContractException(ContractViolationCode.FIELD_TYPE)

internal fun Map<String, Any?>.requiredString(field: String): String =
    get(field) as? String
        ?: throw ReminderContractException(ContractViolationCode.FIELD_TYPE)

internal fun Map<String, Any?>.requiredLong(field: String): Long =
    get(field) as? Long
        ?: throw ReminderContractException(ContractViolationCode.FIELD_TYPE)

internal fun Map<String, Any?>.requiredBoolean(field: String): Boolean =
    get(field) as? Boolean
        ?: throw ReminderContractException(ContractViolationCode.FIELD_TYPE)

internal fun Map<String, Any?>.requireExactFields(expected: Set<String>) {
    if (keys.any { it !in expected }) {
        throw ReminderContractException(ContractViolationCode.UNKNOWN_FIELD)
    }
    if (keys != expected) {
        throw ReminderContractException(ContractViolationCode.CONTRACT_MISMATCH)
    }
}

internal fun Map<String, Any?>.requireAllowedFields(allowed: Set<String>) {
    if (keys.any { it !in allowed }) {
        throw ReminderContractException(ContractViolationCode.UNKNOWN_FIELD)
    }
}
