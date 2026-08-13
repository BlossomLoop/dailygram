import 'package:dailygram/core/database/tables/anniversaries_table.dart';
import 'package:drift/drift.dart';

@TableIndex(
  name: 'idx_anniversary_reminders_anniversary_time',
  columns: {#anniversaryId, #daysBefore, #minuteOfDay},
  unique: true,
)
class AnniversaryReminders extends Table {
  TextColumn get id => text()();

  TextColumn get anniversaryId =>
      text().references(Anniversaries, #id, onDelete: KeyAction.cascade)();

  IntColumn get daysBefore => integer()();

  IntColumn get minuteOfDay => integer()();

  IntColumn get enabled => integer()();

  IntColumn get createdAtUtc => integer()();

  IntColumn get updatedAtUtc => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'CHECK (length(trim(id)) > 0)',
    'CHECK (days_before BETWEEN 0 AND 365)',
    'CHECK (minute_of_day BETWEEN 0 AND 1439)',
    'CHECK (enabled IN (0, 1))',
    'CHECK (created_at_utc >= 0)',
    'CHECK (updated_at_utc >= created_at_utc)',
  ];

  @override
  String get tableName => 'anniversary_reminders';
}

const anniversaryDatabaseTriggerStatements = <String>[
  '''
    CREATE TRIGGER trg_anniversary_reminders_limit_insert
    BEFORE INSERT ON anniversary_reminders
    WHEN NEW.enabled = 1 AND (
      SELECT COUNT(*) FROM anniversary_reminders
      WHERE anniversary_id = NEW.anniversary_id AND enabled = 1
    ) >= 5
    BEGIN
      SELECT RAISE(ABORT, 'An anniversary supports at most five reminders');
    END
  ''',
  '''
    CREATE TRIGGER trg_anniversary_reminders_limit_update
    BEFORE UPDATE OF anniversary_id, enabled ON anniversary_reminders
    WHEN NEW.enabled = 1 AND (
      SELECT COUNT(*) FROM anniversary_reminders
      WHERE anniversary_id = NEW.anniversary_id
        AND enabled = 1
        AND id <> OLD.id
    ) >= 5
    BEGIN
      SELECT RAISE(ABORT, 'An anniversary supports at most five reminders');
    END
  ''',
];
