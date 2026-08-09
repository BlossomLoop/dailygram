import 'package:drift/drift.dart';

@TableIndex(
  name: 'idx_scheduled_notifications_owner',
  columns: {#ownerType, #ownerId},
)
@TableIndex(
  name: 'idx_scheduled_notifications_status_fire',
  columns: {#status, #fireAtUtc},
)
@TableIndex(
  name: 'idx_scheduled_notifications_source_fire',
  columns: {#sourceTimeId, #fireAtUtc},
)
@TableIndex(
  name: 'idx_scheduled_notifications_due_projection',
  columns: {#ownerId, #businessDate, #status, #fireAtUtc},
)
class ScheduledNotifications extends Table {
  TextColumn get id => text()();
  TextColumn get ownerType => text()();
  TextColumn get ownerId => text()();
  TextColumn get sourceTimeId => text().nullable()();
  TextColumn get businessDate => text()();
  IntColumn get fireAtUtc => integer()();
  IntColumn get expiresAtUtc => integer()();
  TextColumn get kind => text()();
  IntColumn get sequence => integer()();
  TextColumn get status => text()();
  IntColumn get scheduleRevision => integer()();
  TextColumn get terminalReason => text().nullable()();
  TextColumn get scheduledMode => text().nullable()();
  IntColumn get payloadVersion => integer()();
  TextColumn get payload => text()();
  IntColumn get updatedAtUtc => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'CHECK (length(trim(id)) > 0)',
    "CHECK (owner_type IN ('habit', 'anniversary'))",
    'CHECK (length(trim(owner_id)) > 0)',
    'CHECK (source_time_id IS NULL OR length(trim(source_time_id)) > 0)',
    "CHECK (length(business_date) = 10 AND business_date GLOB "
        "'[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]' "
        "AND date(business_date, '+0 days') IS NOT NULL "
        "AND date(business_date, '+0 days') = business_date "
        'AND CAST(substr(business_date, 1, 4) AS INTEGER) '
        'BETWEEN 1 AND 9999)',
    'CHECK (fire_at_utc >= 0)',
    'CHECK (expires_at_utc > fire_at_utc)',
    "CHECK (kind IN ('primary', 'follow_up', 'anniversary'))",
    "CHECK ((kind IN ('primary', 'anniversary') AND sequence = 0) "
        "OR (kind = 'follow_up' AND sequence BETWEEN 1 AND 3))",
    "CHECK (status IN ('planned', 'scheduled', 'cancel_pending', "
        "'cancelled', 'fired', 'suppressed'))",
    'CHECK (schedule_revision > 0)',
    "CHECK (terminal_reason IS NULL OR terminal_reason IN ("
        "'permission_blocked', 'channel_blocked', 'stale', 'superseded', "
        "'past_due', 'payload_invalid'))",
    "CHECK ((status = 'suppressed' AND terminal_reason IS NOT NULL) "
        "OR (status <> 'suppressed' AND terminal_reason IS NULL))",
    "CHECK (scheduled_mode IS NULL OR scheduled_mode IN ('ordinary', 'exact'))",
    "CHECK ((status = 'scheduled' AND scheduled_mode IS NOT NULL) "
        "OR status <> 'scheduled')",
    'CHECK (payload_version > 0)',
    "CHECK (json_valid(payload) = 1 AND json_type(payload) = 'object')",
    'CHECK (updated_at_utc >= 0)',
  ];

  @override
  String get tableName => 'scheduled_notifications';
}
