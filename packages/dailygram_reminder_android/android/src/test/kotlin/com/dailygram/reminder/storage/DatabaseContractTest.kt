package com.dailygram.reminder.storage

import com.dailygram.reminder.widget.WidgetDatabaseGateway
import java.io.ByteArrayInputStream

object DatabaseContractTest {
    @JvmStatic
    fun main(args: Array<String>) {
        val databaseAuthority = resource("database-contract-v4.json")
        val reminderAuthority = resource("reminder_contract_v1.json")
        val widgetRules = resource("widget_rules_v1.json")

        verifyWidgetRulesFixture(widgetRules)

        DatabaseContract.verifyStructure(databaseAuthority)
        val widgetGateway = StrictJson.parseObject(databaseAuthority)
            .requiredObject("kotlinGateway")
        val anniversarySnapshot = widgetGateway.requiredArray("transactions")
            .map { it.requiredObject() }
            .singleOrNull { it.requiredString("id") == "anniversary_reminder_snapshot" }
        check(anniversarySnapshot != null) {
            "anniversary_reminder_snapshot authority is missing."
        }
        check(anniversarySnapshot.requiredBoolean("readOnly"))
        check(anniversarySnapshot.requiredLong("maximumExecutionsPerOperation") == 1L)
        check(anniversarySnapshot.requiredArray("orderedOperationIds").size == 2)
        check(
            anniversarySnapshot.requiredObject("payloadShape")
                .requiredArray("exactFields")
                .map { it as String } ==
                listOf(
                    "ownerType",
                    "ownerId",
                    "name",
                    "occurrenceDate",
                    "payloadVersion",
                    "scheduleRevision",
                ),
        )
        val widgetRefreshSnapshot = widgetGateway.requiredArray("transactions")
            .map { it.requiredObject() }
            .singleOrNull { it.requiredString("id") == "widget_refresh_snapshot" }
        check(widgetRefreshSnapshot != null) {
            "widget_refresh_snapshot transaction authority is missing."
        }
        check(widgetRefreshSnapshot.requiredBoolean("readOnly"))
        check(widgetRefreshSnapshot.requiredLong("maximumExecutionsPerOperation") == 1L)
        check(widgetRefreshSnapshot.requiredArray("orderedOperationIds").size == 11)
        check(widgetRefreshSnapshot.requiredArray("optionalOperationGroups").size == 2)
        check(
            widgetRefreshSnapshot.requiredObject("exactSqlByOperationId") ==
                WidgetDatabaseGateway.REFRESH_SNAPSHOT_SQL_BY_OPERATION_ID,
        ) { "widget refresh snapshot SQL drifted from authority." }
        check(
            widgetRefreshSnapshot.requiredArray("jsonArrayParameters")
                .map { it.requiredObject() }
                .single { it.requiredString("parameter") == "single_habit_ids" }
                .requiredLong("maximumItems") == 500L,
        )
        val widgetBindingHabit = widgetGateway.requiredArray("allowedOperations")
            .map { it.requiredObject() }
            .singleOrNull { it.requiredString("id") == "read_widget_binding_habit" }
        check(
            widgetBindingHabit == mapOf(
                "id" to "read_widget_binding_habit",
                "action" to "select",
                "transaction" to "widget_binding_upsert",
                "table" to "habits",
                "columns" to listOf("id", "status"),
                "predicates" to listOf(
                    mapOf(
                        "column" to "id",
                        "operator" to "equals",
                        "operand" to mapOf("source" to "parameter", "parameter" to "habit_id"),
                    ),
                    mapOf(
                        "column" to "status",
                        "operator" to "equals",
                        "operand" to mapOf("source" to "literal", "value" to "active"),
                    ),
                ),
                "resultCardinality" to "zero_or_one",
                "updateColumns" to emptyList<String>(),
            ),
        ) { "read_widget_binding_habit exact shape is missing." }
        val widgetBindingEpoch = widgetGateway.requiredArray("allowedOperations")
            .map { it.requiredObject() }
            .singleOrNull { it.requiredString("id") == "read_widget_binding_epoch" }
        check(
            widgetBindingEpoch == mapOf(
                "id" to "read_widget_binding_epoch",
                "action" to "select",
                "transaction" to "widget_binding_upsert",
                "table" to "widget_bindings",
                "columns" to listOf("platform_widget_id", "updated_at_utc"),
                "predicates" to listOf(
                    mapOf(
                        "column" to "platform_widget_id",
                        "operator" to "equals",
                        "operand" to mapOf(
                            "source" to "parameter",
                            "parameter" to "platform_widget_id",
                        ),
                    ),
                ),
                "resultCardinality" to "zero_or_one",
                "updateColumns" to emptyList<String>(),
            ),
        ) { "read_widget_binding_epoch exact shape is missing." }
        val widgetBindingDelete = widgetGateway.requiredArray("allowedOperations")
            .map { it.requiredObject() }
            .single { it.requiredString("id") == "delete_widget_binding" }
        check(
            widgetBindingDelete == mapOf(
                "id" to "delete_widget_binding",
                "action" to "delete_single",
                "transaction" to "widget_binding_delete",
                "table" to "widget_bindings",
                "columns" to listOf("platform_widget_id", "kind", "updated_at_utc"),
                "predicates" to listOf(
                    mapOf(
                        "column" to "platform_widget_id",
                        "operator" to "equals",
                        "operand" to mapOf(
                            "source" to "parameter",
                            "parameter" to "platform_widget_id",
                        ),
                    ),
                    mapOf(
                        "column" to "kind",
                        "operator" to "equals",
                        "operand" to mapOf("source" to "parameter", "parameter" to "kind"),
                    ),
                    mapOf(
                        "column" to "updated_at_utc",
                        "operator" to "equals",
                        "operand" to mapOf(
                            "source" to "parameter",
                            "parameter" to "updated_at_utc",
                        ),
                    ),
                ),
                "resultCardinality" to "zero_or_one",
                "updateColumns" to emptyList<String>(),
            ),
        ) { "delete_widget_binding must use the full binding identity." }
        val widgetBindingUpsert = widgetGateway.requiredArray("transactions")
            .map { it.requiredObject() }
            .single { it.requiredString("id") == "widget_binding_upsert" }
        check(
            widgetBindingUpsert == mapOf(
                "id" to "widget_binding_upsert",
                "mode" to "short",
                "atomic" to true,
                "orderedOperationIds" to listOf(
                    "read_widget_binding_epoch",
                    "read_widget_binding_habit",
                    "upsert_widget_binding",
                ),
                "expectedAffectedRowsPerWrite" to 1L,
                "rollbackOnUnexpectedAffectedRows" to true,
                "exactSql" to WIDGET_BINDING_UPSERT_SQL,
                "sameSourceBindings" to listOf(
                    mapOf(
                        "source" to mapOf("source" to "parameter", "parameter" to "habit_id"),
                        "targets" to listOf(
                            mapOf("operationId" to "read_widget_binding_habit", "column" to "id"),
                            mapOf("operationId" to "upsert_widget_binding", "column" to "habit_id"),
                        ),
                    ),
                    mapOf(
                        "source" to mapOf(
                            "source" to "parameter",
                            "parameter" to "platform_widget_id",
                        ),
                        "targets" to listOf(
                            mapOf(
                                "operationId" to "read_widget_binding_epoch",
                                "column" to "platform_widget_id",
                            ),
                            mapOf(
                                "operationId" to "upsert_widget_binding",
                                "column" to "platform_widget_id",
                            ),
                        ),
                    ),
                ),
            ),
        ) { "widget_binding_upsert read/write shape is not closed." }
        check(
            widgetBindingUpsert.requiredString("exactSql") ==
                WidgetDatabaseGateway.UPSERT_BINDING_SQL,
        ) { "widget binding authority SQL drifted from the gateway statement." }
        val rollbackOperations = widgetGateway.requiredArray("allowedOperations")
            .map { it.requiredObject() }
            .filter { it.requiredString("id").startsWith("rollback_") ||
                it.requiredString("id") == "read_widget_rollback_habit" }
            .associateBy { it.requiredString("id") }
        check(
            rollbackOperations == mapOf(
                "read_widget_rollback_habit" to widgetRollbackHabitOperation,
                "rollback_delete_widget_binding" to widgetRollbackDeleteOperation,
                "rollback_restore_widget_binding" to widgetRollbackRestoreOperation,
            ),
        ) { "widget binding rollback operations are not closed." }
        val widgetBindingRollback = widgetGateway.requiredArray("transactions")
            .map { it.requiredObject() }
            .singleOrNull { it.requiredString("id") == "widget_binding_rollback" }
        check(widgetBindingRollback == widgetRollbackTransaction) {
            "widget binding rollback transaction is not closed."
        }
        check(
            widgetBindingRollback?.requiredString("exactDeleteSql") ==
                WidgetDatabaseGateway.ROLLBACK_BINDING_DELETE_SQL &&
                widgetBindingRollback.requiredString("exactRestoreSql") ==
                WidgetDatabaseGateway.ROLLBACK_BINDING_RESTORE_SQL,
        ) { "widget binding rollback authority SQL drifted from gateway statements." }
        val recordWriteBusinessDateTargets = StrictJson.parseObject(databaseAuthority)
            .requiredObject("kotlinGateway")
            .requiredArray("transactions")
            .map { it.requiredObject() }
            .single { it.requiredString("id") == "record_write" }
            .requiredArray("sameSourceBindings")
            .map { it.requiredObject() }
            .single {
                it.requiredObject("source").requiredString("parameter") == "business_date"
            }
            .requiredArray("targets")
            .map {
                val target = it.requiredObject()
                listOf(
                    target.requiredString("operationId"),
                    target.requiredString("column"),
                )
            }
        check(
            recordWriteBusinessDateTargets == listOf(
                listOf("register_record_operation", "business_date"),
                listOf("read_widget_record_operation", "business_date"),
                listOf("read_widget_record_habit", "starts_on"),
                listOf("read_widget_record_schedule", "effective_from"),
                listOf("read_widget_record_schedule", "effective_until"),
                listOf("read_widget_record_pause", "starts_on"),
                listOf("read_widget_record_pause", "ends_on"),
                listOf("read_widget_record_current", "business_date"),
                listOf("upsert_habit_record", "business_date"),
            ),
        ) { "record_write business_date validation targets are not closed." }
        val widgetOperationsById = widgetGateway.requiredArray("allowedOperations")
            .map { it.requiredObject() }
            .associateBy { it.requiredString("id") }
        check(
            widgetOperationsById["read_widget_record_operation"] == mapOf(
                "id" to "read_widget_record_operation",
                "action" to "select",
                "transaction" to "record_write",
                "table" to "habit_record_operations",
                "columns" to listOf(
                    "operation_id",
                    "habit_id",
                    "business_date",
                    "operation_type",
                    "operand_milli",
                    "applied_at_utc",
                    "write_source",
                ),
                "predicates" to listOf(
                    mapOf(
                        "column" to "operation_id",
                        "operator" to "equals",
                        "operand" to mapOf(
                            "source" to "parameter",
                            "parameter" to "operation_id",
                        ),
                    ),
                ),
                "resultCardinality" to "exactly_one",
                "updateColumns" to emptyList<String>(),
            ),
        ) { "Missing closed duplicate receipt validation operation." }
        check(
            widgetOperationsById["read_widget_requested_generation"] == mapOf(
                "id" to "read_widget_requested_generation",
                "action" to "select",
                "transaction" to "none",
                "table" to "reminder_runtime_state",
                "columns" to listOf("singleton_id", "requested_generation"),
                "predicates" to listOf(
                    mapOf(
                        "column" to "singleton_id",
                        "operator" to "equals",
                        "operand" to mapOf("source" to "literal", "value" to 1L),
                    ),
                ),
                "resultCardinality" to "exactly_one",
                "updateColumns" to emptyList<String>(),
            ),
        ) { "Missing post-commit widget generation read operation." }
        check(
            widgetOperationsById["read_widget_record_generation"] == mapOf(
                "id" to "read_widget_record_generation",
                "action" to "select",
                "transaction" to "record_write",
                "table" to "reminder_runtime_state",
                "columns" to listOf("singleton_id", "requested_generation"),
                "predicates" to listOf(
                    mapOf(
                        "column" to "singleton_id",
                        "operator" to "equals",
                        "operand" to mapOf("source" to "literal", "value" to 1L),
                    ),
                ),
                "resultCardinality" to "exactly_one",
                "updateColumns" to emptyList<String>(),
            ),
        ) { "Missing in-transaction widget generation guard read operation." }
        val recordWrite = widgetGateway.requiredArray("transactions")
            .map { it.requiredObject() }
            .single { it.requiredString("id") == "record_write" }
        check(
            recordWrite.requiredArray("orderedOperationIds") == listOf(
                "register_record_operation",
                "read_widget_record_operation",
                "read_widget_record_habit",
                "read_widget_record_schedule",
                "read_widget_record_pause",
                "read_widget_record_current",
                "read_widget_record_generation",
                "upsert_habit_record",
            ),
        ) { "record_write must validate the receipt immediately after registration." }
        check(
            recordWrite.requiredString("duplicateValidationOperationId") ==
                "read_widget_record_operation" &&
                recordWrite.requiredString("duplicateStopsAfterOperationId") ==
                "read_widget_record_operation",
        ) { "record_write duplicate branch is not closed." }
        check(
            recordWrite.requiredArray("duplicateValidationColumns") == listOf(
                "operation_id",
                "habit_id",
                "business_date",
                "operation_type",
                "operand_milli",
                "write_source",
            ),
        ) { "record_write duplicate comparison columns are not closed." }
        check(
            recordWrite.requiredObject("affectedRowsByOutcome") == mapOf(
                "applied" to mapOf(
                    "register_record_operation" to 1L,
                    "upsert_habit_record" to 1L,
                    "total" to 2L,
                ),
                "duplicate" to mapOf(
                    "register_record_operation" to 0L,
                    "upsert_habit_record" to 0L,
                    "total" to 0L,
                ),
            ),
        ) { "record_write affected-row outcomes are not closed." }
        check("maxAggregateRows" !in recordWrite)
        check("expectedAffectedRowsPerRecordWrite" !in recordWrite)
        val widgetStructureMutations = linkedMapOf(
            "widget week record action" to
                mutateOperation(databaseAuthority, "read_widget_week_records") {
                    it["action"] = "arbitrary_sql"
                },
            "widget binding predicate parameter" to
                mutateOperation(databaseAuthority, "upsert_widget_binding") {
                    it.predicate("platform_widget_id")
                        .objectValue("operand")["parameter"] = "wrong_parameter"
                },
            "widget binding delete cardinality" to
                mutateOperation(databaseAuthority, "delete_widget_binding") {
                    it["resultCardinality"] = "exactly_one"
                },
            "widget projection table" to
                mutateOperation(databaseAuthority, "read_widget_reminder_configs") {
                    it["table"] = "habit_reminder_times"
                },
            "widget week schedule boundary" to
                mutateOperation(databaseAuthority, "read_widget_week_schedule_versions") {
                    it.predicate("effective_until")["operator"] =
                        "is_null_or_greater_than_or_equal"
                },
            "widget record validation transaction" to
                mutateOperation(databaseAuthority, "read_widget_record_habit") {
                    it["transaction"] = "none"
                },
            "widget receipt validation table" to
                mutateOperation(databaseAuthority, "read_widget_record_operation") {
                    it["table"] = "habit_records"
                },
            "widget requested generation transaction" to
                mutateOperation(databaseAuthority, "read_widget_requested_generation") {
                    it["transaction"] = "record_write"
                },
            "widget record generation transaction" to
                mutateOperation(databaseAuthority, "read_widget_record_generation") {
                    it["transaction"] = "none"
                },
            "widget binding upsert affected rows" to
                mutateTransaction(databaseAuthority, "widget_binding_upsert") {
                    it["expectedAffectedRowsPerWrite"] = 0L
                },
            "widget binding upsert exact SQL" to
                mutateTransaction(databaseAuthority, "widget_binding_upsert") {
                    it["exactSql"] = "INSERT INTO widget_bindings DEFAULT VALUES"
                },
            "widget binding delete rollback" to
                mutateTransaction(databaseAuthority, "widget_binding_delete") {
                    it["rollbackOnUnexpectedAffectedRows"] = false
                },
            "widget binding habit wrong predicate" to
                mutateOperation(databaseAuthority, "read_widget_binding_habit") {
                    it.predicate("status").objectValue("operand")["value"] = "paused"
                },
            "widget binding habit wrong transaction" to
                mutateOperation(databaseAuthority, "read_widget_binding_habit") {
                    it["transaction"] = "none"
                },
            "widget binding upsert operation order" to
                mutateTransaction(databaseAuthority, "widget_binding_upsert") {
                    it.listValue("orderedOperationIds").reverse()
                },
            "widget refresh snapshot operation order" to
                mutateTransaction(databaseAuthority, "widget_refresh_snapshot") {
                    it.listValue("orderedOperationIds").reverse()
                },
            "widget refresh snapshot missing optional branch" to
                mutateTransaction(databaseAuthority, "widget_refresh_snapshot") {
                    it.listValue("optionalOperationGroups").removeLast()
                },
            "widget refresh snapshot repeated operation" to
                mutateTransaction(databaseAuthority, "widget_refresh_snapshot") {
                    it["maximumExecutionsPerOperation"] = 2L
                },
            "widget refresh snapshot ids overflow" to
                mutateTransaction(databaseAuthority, "widget_refresh_snapshot") {
                    it.listValue("jsonArrayParameters")
                        .map { value -> value.objectMap() }
                        .single { value -> value["parameter"] == "single_habit_ids" }
                        .set("maximumItems", 501L)
                },
            "widget refresh snapshot extra field" to
                mutateTransaction(databaseAuthority, "widget_refresh_snapshot") {
                    it["unexpected"] = true
                },
            "widget refresh snapshot batch parameter" to
                mutateOperation(
                    databaseAuthority,
                    "read_widget_refresh_week_records_batch",
                ) {
                    it.predicate("habit_id").objectValue("operand")["parameter"] =
                        "habit_id"
                },
            "widget binding upsert missing same-source binding" to
                mutateTransaction(databaseAuthority, "widget_binding_upsert") {
                    it.remove("sameSourceBindings")
                },
            "widget binding upsert wrong same-source target" to
                mutateTransaction(databaseAuthority, "widget_binding_upsert") {
                    val target = it.listValue("sameSourceBindings")
                        .map { value -> value.objectMap() }
                        .single { value ->
                            value.objectValue("source")["parameter"] == "habit_id"
                        }
                        .listValue("targets")
                        .last().objectMap()
                    target["column"] = "platform_widget_id"
                },
            "record write missing business-date validation target" to
                mutateTransaction(databaseAuthority, "record_write") {
                    val binding = it.listValue("sameSourceBindings")
                        .map { value -> value.objectMap() }
                        .single { value ->
                            value.objectValue("source")["parameter"] == "business_date"
                        }
                    binding.listValue("targets").removeIf { value ->
                        val target = value.objectMap()
                        target["operationId"] == "read_widget_record_pause" &&
                            target["column"] == "starts_on"
                    }
                },
            "record write wrong business-date validation target" to
                mutateTransaction(databaseAuthority, "record_write") {
                    val binding = it.listValue("sameSourceBindings")
                        .map { value -> value.objectMap() }
                        .single { value ->
                            value.objectValue("source")["parameter"] == "business_date"
                        }
                    val target = binding.listValue("targets")
                        .map { value -> value.objectMap() }
                        .single { value ->
                            value["operationId"] == "read_widget_record_schedule" &&
                                value["column"] == "effective_until"
                        }
                    target["column"] = "business_date"
                },
            "record write duplicate validation operation" to
                mutateTransaction(databaseAuthority, "record_write") {
                    it["duplicateValidationOperationId"] = "read_widget_record_current"
                },
            "record write duplicate validation columns" to
                mutateTransaction(databaseAuthority, "record_write") {
                    it.listValue("duplicateValidationColumns").removeLast()
                },
            "record write duplicate stop" to
                mutateTransaction(databaseAuthority, "record_write") {
                    it["duplicateStopsAfterOperationId"] = "register_record_operation"
                },
            "record write applied receipt rows" to
                mutateTransaction(databaseAuthority, "record_write") {
                    it.objectValue("affectedRowsByOutcome")
                        .objectValue("applied")["register_record_operation"] = 0L
                },
            "record write applied record rows" to
                mutateTransaction(databaseAuthority, "record_write") {
                    it.objectValue("affectedRowsByOutcome")
                        .objectValue("applied")["upsert_habit_record"] = 0L
                },
            "record write applied total rows" to
                mutateTransaction(databaseAuthority, "record_write") {
                    it.objectValue("affectedRowsByOutcome")
                        .objectValue("applied")["total"] = 1L
                },
            "record write duplicate receipt rows" to
                mutateTransaction(databaseAuthority, "record_write") {
                    it.objectValue("affectedRowsByOutcome")
                        .objectValue("duplicate")["register_record_operation"] = 1L
                },
            "record write duplicate record rows" to
                mutateTransaction(databaseAuthority, "record_write") {
                    it.objectValue("affectedRowsByOutcome")
                        .objectValue("duplicate")["upsert_habit_record"] = 1L
                },
            "record write duplicate total rows" to
                mutateTransaction(databaseAuthority, "record_write") {
                    it.objectValue("affectedRowsByOutcome")
                        .objectValue("duplicate")["total"] = 1L
                },
        )
        val acceptedWidgetMutations = widgetStructureMutations.filterValues { mutated ->
            runCatching { DatabaseContract.verifyStructure(mutated) }.isSuccess
        }.keys
        check(acceptedWidgetMutations.isEmpty()) {
            "Accepted widget structure mutations: $acceptedWidgetMutations"
        }
        DatabaseContract.verifyAuthority(databaseAuthority)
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
        check(DatabaseContract.SCHEMA_VERSION == 4)
        check(DatabaseContract.MINIMUM_READER_VERSION == 4)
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
                    needle = "\"parameter\": \"owner_type\"",
                    replacement = "\"parameter\": \"owner_id\"",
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
                ) as HabitReminderNotificationPayload
                check(decoded.scheduleRevision == expectedRevision)
                val habitName = decoded.habitName
                check(habitName?.codePointCount(0, habitName.length) == 60)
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
        check((validProjection.payload as HabitReminderNotificationPayload).id == "projection")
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

    private const val WIDGET_BINDING_UPSERT_SQL =
        "INSERT INTO widget_bindings " +
            "(platform_widget_id, kind, habit_id, size_class, updated_at_utc) " +
            "VALUES (?, ?, ?, ?, ?) ON CONFLICT(platform_widget_id) DO UPDATE SET " +
            "kind = excluded.kind, habit_id = excluded.habit_id, " +
            "size_class = excluded.size_class, updated_at_utc = CASE " +
            "WHEN widget_bindings.updated_at_utc = 9223372036854775807 THEN NULL " +
            "WHEN excluded.updated_at_utc <= widget_bindings.updated_at_utc " +
            "THEN widget_bindings.updated_at_utc + 1 ELSE excluded.updated_at_utc END"

    private const val WIDGET_BINDING_ROLLBACK_DELETE_SQL =
        "DELETE FROM widget_bindings WHERE platform_widget_id = ? " +
            "AND kind = ? AND updated_at_utc = ?"
    private const val WIDGET_BINDING_ROLLBACK_RESTORE_SQL =
        "INSERT INTO widget_bindings " +
            "(platform_widget_id, kind, habit_id, size_class, updated_at_utc) " +
            "VALUES (?, ?, ?, ?, ?)"

    private val widgetRollbackHabitOperation = mapOf(
        "id" to "read_widget_rollback_habit",
        "action" to "select",
        "transaction" to "widget_binding_rollback",
        "table" to "habits",
        "columns" to listOf("id", "status"),
        "predicates" to listOf(
            mapOf(
                "column" to "id",
                "operator" to "equals",
                "operand" to mapOf("source" to "parameter", "parameter" to "habit_id"),
            ),
            mapOf(
                "column" to "status",
                "operator" to "equals",
                "operand" to mapOf("source" to "literal", "value" to "active"),
            ),
        ),
        "resultCardinality" to "zero_or_one",
        "updateColumns" to emptyList<String>(),
    )
    private val widgetRollbackDeleteOperation = mapOf(
        "id" to "rollback_delete_widget_binding",
        "action" to "delete_single",
        "transaction" to "widget_binding_rollback",
        "table" to "widget_bindings",
        "columns" to listOf("platform_widget_id", "kind", "updated_at_utc"),
        "predicates" to listOf(
            rollbackPredicate("platform_widget_id", "platform_widget_id"),
            rollbackPredicate("kind", "kind"),
            rollbackPredicate("updated_at_utc", "updated_at_utc"),
        ),
        "resultCardinality" to "zero_or_one",
        "updateColumns" to emptyList<String>(),
    )
    private val widgetRollbackRestoreOperation = mapOf(
        "id" to "rollback_restore_widget_binding",
        "action" to "insert_single",
        "transaction" to "widget_binding_rollback",
        "table" to "widget_bindings",
        "columns" to listOf(
            "platform_widget_id", "kind", "habit_id", "size_class", "updated_at_utc",
        ),
        "predicates" to listOf(rollbackPredicate("platform_widget_id", "platform_widget_id")),
        "resultCardinality" to "exactly_one",
        "updateColumns" to emptyList<String>(),
    )
    private val widgetRollbackTransaction = mapOf(
        "id" to "widget_binding_rollback",
        "mode" to "short",
        "atomic" to true,
        "orderedOperationIds" to listOf(
            "read_widget_rollback_habit",
            "rollback_delete_widget_binding",
            "rollback_restore_widget_binding",
        ),
        "optionalOperationIds" to listOf(
            "read_widget_rollback_habit",
            "rollback_restore_widget_binding",
        ),
        "affectedRowsByOutcome" to mapOf(
            "stale" to mapOf(
                "rollback_delete_widget_binding" to 0L,
                "rollback_restore_widget_binding" to 0L,
                "total" to 0L,
            ),
            "removed" to mapOf(
                "rollback_delete_widget_binding" to 1L,
                "rollback_restore_widget_binding" to 0L,
                "total" to 1L,
            ),
            "restored" to mapOf(
                "rollback_delete_widget_binding" to 1L,
                "rollback_restore_widget_binding" to 1L,
                "total" to 2L,
            ),
        ),
        "rollbackOnUnexpectedAffectedRows" to true,
        "restoreRequiresDeleteAffectedRows" to 1L,
        "exactDeleteSql" to WIDGET_BINDING_ROLLBACK_DELETE_SQL,
        "exactRestoreSql" to WIDGET_BINDING_ROLLBACK_RESTORE_SQL,
    )

    private fun rollbackPredicate(column: String, parameter: String) = mapOf(
        "column" to column,
        "operator" to "equals",
        "operand" to mapOf("source" to "parameter", "parameter" to parameter),
    )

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

    private fun verifyWidgetRulesFixture(source: String) {
        val root = StrictJson.parseObject(source)
        root.requireExactFields(
            setOf("schema_version", "business_date_cases", "projection_cases"),
        )
        check(root.requiredLong("schema_version") == 1L)
        val businessCases = root.requiredArray("business_date_cases")
            .map { it.requiredObject() }
        businessCases.forEach { value ->
            value.requireExactFields(
                setOf(
                    "id",
                    "timezone_id",
                    "now_utc_millis",
                    "rollover_minute",
                    "boundary",
                    "expected_business_date",
                ),
            )
            value.requiredLong("now_utc_millis")
            check(value.requiredLong("rollover_minute") in 0L..1439L)
        }
        check(
            businessCases.map { it.requiredString("timezone_id") }.toSet() ==
                setOf("UTC", "Asia/Shanghai", "America/New_York"),
        )
        check(
            businessCases.map { it.requiredString("boundary") }.toSet().containsAll(
                setOf(
                    "before_rollover",
                    "at_rollover",
                    "dst_gap_before",
                    "dst_gap_after",
                    "dst_overlap_first",
                    "dst_overlap_second",
                ),
            ),
        )

        val projectionCases = root.requiredArray("projection_cases")
            .map { it.requiredObject() }
        check(
            projectionCases.map { it.requiredString("size_class") }.toSet() ==
                setOf("small", "medium", "large"),
        )
        val recordTypes = projectionCases.flatMap { projection ->
            projection.requiredArray("habits").map { habit ->
                habit.requiredObject().requiredString("record_type")
            }
        }.toSet()
        check(recordTypes == setOf("boolean", "count", "number", "duration"))
        val scheduleKinds = projectionCases.flatMap { projection ->
            projection.requiredArray("schedule_versions").map { schedule ->
                schedule.requiredObject().requiredString("kind")
            }
        }.toSet()
        check(scheduleKinds == setOf("weekdays", "weekly_quota"))
        check(projectionCases.any { it.requiredArray("pauses").isNotEmpty() })
        check(
            projectionCases.all { projection ->
                projection.requiredObject("expected").requiredLong("overflow_count") == 0L
            },
        )
    }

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
