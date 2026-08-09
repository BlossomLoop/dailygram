import 'package:drift/drift.dart';

class NotificationCancellationDebts extends Table {
  TextColumn get stableId => text()();
  IntColumn get scheduleRevision => integer()();
  IntColumn get createdAtUtc => integer()();
  IntColumn get updatedAtUtc => integer()();

  @override
  Set<Column<Object>> get primaryKey => {stableId, scheduleRevision};

  @override
  List<String> get customConstraints => [
    'CHECK (length(trim(stable_id)) > 0)',
    'CHECK (schedule_revision > 0)',
    'CHECK (created_at_utc >= 0)',
    'CHECK (updated_at_utc >= created_at_utc)',
  ];

  @override
  String get tableName => 'notification_cancellation_debts';
}
