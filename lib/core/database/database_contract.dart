/// Version and capability constants shared with the database contract fixture.
const databaseContractVersion = 3;
const databaseContractSchemaVersion = 3;
const databaseContractMinimumReaderVersion = 3;
const databaseContractV1Version = 1;
const databaseContractV1SchemaVersion = 1;
const databaseContractV1MinimumReaderVersion = 1;
const databaseContractMetadataSingletonId = 1;
const databaseContractDatabaseName = 'dailygram';
const databaseContractFileName = 'dailygram.sqlite';
const databaseContractBusyTimeout = Duration(milliseconds: 3000);
const databaseContractRolloverSettingKey = 'rollover_minute';

const databaseContractRecordWriteTransactionId = 'record_write';
const databaseContractReceiverDeliveryClaimTransactionId =
    'receiver_delivery_claim';

/// Closed grammar used by structured Kotlin gateway predicates.
const Set<String> kotlinGatewayAllowedPredicateOperators = {
  'equals',
  'in',
  'less_than_or_equal',
  'less_than',
  'greater_than_or_equal',
  'is_null_or_greater_than',
  'is_null_or_greater_than_or_equal',
};

const Set<String> kotlinGatewayAllowedOperandSources = {'literal', 'parameter'};

const Set<String> kotlinGatewayAllowedResultCardinalities = {
  'many',
  'zero_or_one',
  'exactly_one',
};

const Set<String> kotlinGatewayAllowedNativeSuppressionReasons = {
  'permission_blocked',
  'channel_blocked',
};

const Set<String> kotlinGatewayAllowedReceiverSuppressionReasons = {
  'stale',
  'superseded',
  'permission_blocked',
  'channel_blocked',
};

const Set<String> databaseContractRecordWriteSameSourceParameters = {
  'habit_id',
  'business_date',
  'write_source',
};

/// Closed operation IDs available to the future Kotlin database gateway.
const Set<String> kotlinGatewayAllowedOperationIds = {
  'read_today_habits',
  'read_today_schedule_versions',
  'read_today_pauses',
  'read_today_records',
  'read_current_habit_record',
  'read_rollover_setting',
  'read_widget_binding',
  'read_schema_metadata',
  'register_record_operation',
  'upsert_habit_record',
  'read_due_scheduled_notifications',
  'read_future_scheduled_notifications',
  'mark_scheduled_notification_fired',
  'suppress_scheduled_notification',
  'read_receiver_trigger_scheduled_notification',
  'read_receiver_delivery_candidates',
  'receiver_suppress_scheduled_notification',
  'receiver_mark_scheduled_notification_fired',
  'read_reminder_runtime_state',
  'update_reminder_runtime_state',
};
