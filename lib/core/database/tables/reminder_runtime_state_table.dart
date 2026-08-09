import 'package:drift/drift.dart';

class ReminderRuntimeState extends Table {
  IntColumn get singletonId => integer()();
  IntColumn get lastReconciledAtUtc => integer().nullable()();
  TextColumn get lastResult => text()();
  TextColumn get lastErrorCode => text().nullable()();
  TextColumn get lastRecoveryEvent => text().nullable()();
  IntColumn get lastRecoveryAtUtc => integer().nullable()();
  IntColumn get scheduledCount => integer()();
  IntColumn get retryCount => integer()();
  IntColumn get capacityWaitingCount => integer()();
  IntColumn get payloadVersion => integer()();
  IntColumn get requestedGeneration => integer()();
  IntColumn get completedGeneration => integer()();

  @override
  Set<Column<Object>> get primaryKey => {singletonId};

  @override
  List<String> get customConstraints => [
    'CHECK (singleton_id = 1)',
    'CHECK (last_reconciled_at_utc IS NULL OR last_reconciled_at_utc >= 0)',
    "CHECK (last_result IN ('idle', 'success', 'partial', 'failure'))",
    "CHECK (last_error_code IS NULL OR last_error_code IN ("
        "'reconcile_retry', 'permission_blocked', 'channel_blocked', "
        "'payload_invalid', 'capacity_waiting'))",
    "CHECK (last_recovery_event IS NULL OR last_recovery_event IN ("
        "'boot', 'time_changed', 'timezone_changed', "
        "'exact_alarm_permission_changed'))",
    'CHECK ((last_recovery_event IS NULL) = (last_recovery_at_utc IS NULL))',
    'CHECK (last_recovery_at_utc IS NULL OR last_recovery_at_utc >= 0)',
    'CHECK (scheduled_count >= 0)',
    'CHECK (retry_count >= 0)',
    'CHECK (capacity_waiting_count >= 0)',
    'CHECK (payload_version > 0)',
    'CHECK (requested_generation >= 0)',
    'CHECK (completed_generation BETWEEN 0 AND requested_generation)',
  ];

  @override
  String get tableName => 'reminder_runtime_state';
}
