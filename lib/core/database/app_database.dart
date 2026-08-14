import 'package:dailygram/core/database/database_connection.dart';
import 'package:dailygram/core/database/reminder_database_triggers.dart';
import 'package:dailygram/core/database/tables/anniversaries_table.dart';
import 'package:dailygram/core/database/tables/anniversary_reminders_table.dart';
import 'package:dailygram/core/database/tables/app_settings_table.dart';
import 'package:dailygram/core/database/tables/habit_pauses_table.dart';
import 'package:dailygram/core/database/tables/habit_reminder_configs_table.dart';
import 'package:dailygram/core/database/tables/habit_reminder_times_table.dart';
import 'package:dailygram/core/database/tables/habit_record_operations_table.dart';
import 'package:dailygram/core/database/tables/habit_records_table.dart';
import 'package:dailygram/core/database/tables/habit_schedule_versions_table.dart';
import 'package:dailygram/core/database/tables/habits_table.dart';
import 'package:dailygram/core/database/tables/notification_cancellation_debts_table.dart';
import 'package:dailygram/core/database/tables/reminder_runtime_state_table.dart';
import 'package:dailygram/core/database/tables/scheduled_notifications_table.dart';
import 'package:dailygram/core/database/tables/schema_metadata_table.dart';
import 'package:dailygram/core/database/tables/widget_bindings_table.dart';
import 'package:dailygram/core/time/business_date_calculator.dart';
import 'package:drift/drift.dart';

part 'app_database.g.dart';

final class DatabaseMigrationContext {
  DatabaseMigrationContext({
    required String timezoneId,
    required this.migratedAtUtc,
  }) : timezoneId = timezoneId.trim() {
    if (this.timezoneId.isEmpty) {
      throw ArgumentError.value(timezoneId, 'timezoneId');
    }
    if (!migratedAtUtc.isUtc) {
      throw ArgumentError.value(migratedAtUtc, 'migratedAtUtc');
    }
  }

  factory DatabaseMigrationContext.systemUtc() => DatabaseMigrationContext(
    timezoneId: 'Etc/UTC',
    migratedAtUtc: DateTime.now().toUtc(),
  );

  final String timezoneId;
  final DateTime migratedAtUtc;
}

@DriftDatabase(
  tables: [
    Habits,
    HabitScheduleVersions,
    HabitRecords,
    HabitRecordOperations,
    HabitPauses,
    AppSettings,
    WidgetBindings,
    SchemaMetadata,
    HabitReminderConfigs,
    HabitReminderTimes,
    ScheduledNotifications,
    NotificationCancellationDebts,
    ReminderRuntimeState,
    Anniversaries,
    AnniversaryReminders,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor, {DatabaseMigrationContext? migrationContext})
    : migrationContext =
          migrationContext ?? DatabaseMigrationContext.systemUtc();

  AppDatabase.production({required this.migrationContext})
    : super(openProductionDatabaseConnection());

  final DatabaseMigrationContext migrationContext;

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) async {
      await transaction(() async {
        await migrator.createAll();
        final now = DateTime.now().toUtc().millisecondsSinceEpoch;
        await _seedCurrentSchemaRows(now);
        await _installReminderTriggers();
        await _installAnniversaryTriggers();
      });
    },
    onUpgrade: (migrator, from, to) async {
      if (from > schemaVersion || to > schemaVersion) {
        throw UnsupportedDatabaseVersionException(
          'Database schema version $from is newer than supported version '
          '$schemaVersion.',
        );
      }
      if (to != schemaVersion ||
          (from != 1 && from != 2 && from != 3 && from != 4)) {
        throw UnsupportedDatabaseVersionException(
          'No migration path exists from schema version $from to $to.',
        );
      }
      await transaction(() async {
        if (from == 1) {
          await _migrateV1ToV2();
        }
        if (from <= 2) {
          await _migrateV2ToV3(migrator);
        }
        if (from <= 3) {
          await _migrateV3ToV4(migrator);
        }
        await _migrateV4ToV5();
      });
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      await customStatement(
        'PRAGMA busy_timeout = ${databaseBusyTimeout.inMilliseconds}',
      );

      final metadataRows = await _readMetadataRows();
      _validateMetadataRows(metadataRows);

      await customStatement('PRAGMA journal_mode = WAL');
      final journalModeRow = await customSelect(
        'PRAGMA journal_mode',
      ).getSingle();
      final databaseList = await customSelect('PRAGMA database_list').get();
      final mainDatabase = databaseList.singleWhere(
        (row) => row.read<String>('name') == 'main',
      );
      ensureSupportedJournalMode(
        journalMode: journalModeRow.data.values.single as String,
        isInMemory: mainDatabase.read<String>('file').isEmpty,
      );
    },
  );

  Future<void> _migrateV1ToV2() async {
    final metadataRows = await _readMetadataRows();
    _validateMetadataRows(metadataRows);
    final metadata = metadataRows.single;
    if (metadata.read<int>('schema_version') != 1 ||
        metadata.read<int>('minimum_reader_version') != 1) {
      throw UnsupportedDatabaseVersionException(
        'Expected schema v1 metadata before the v1 to v2 migration.',
      );
    }
    await _rebuildAppSettingsAsV2();
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _rebuildSchemaMetadataAsV2(now);
  }

  Future<void> _migrateV2ToV3(Migrator migrator) async {
    final metadataRows = await _readMetadataRows();
    _validateMetadataRows(metadataRows);
    final metadata = metadataRows.single;
    if (metadata.read<int>('schema_version') != 2 ||
        metadata.read<int>('minimum_reader_version') != 1) {
      throw UnsupportedDatabaseVersionException(
        'Expected schema v2 metadata before the v2 to v3 migration.',
      );
    }
    await _normalizeLegacyFollowUpInterval();
    await migrator.alterTable(TableMigration(appSettings));
    await migrator.createTable(habitReminderConfigs);
    await migrator.createTable(habitReminderTimes);
    await migrator.createTable(scheduledNotifications);
    await migrator.createTable(notificationCancellationDebts);
    await migrator.createTable(reminderRuntimeState);
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _rebuildSchemaMetadataAsV3(now);
    await _seedCurrentSchemaRows(now);
    await _installReminderTriggers();
  }

  Future<void> _migrateV3ToV4(Migrator migrator) async {
    final metadataRows = await _readMetadataRows();
    _validateMetadataRows(metadataRows);
    final metadata = metadataRows.single;
    if (metadata.read<int>('schema_version') != 3 ||
        metadata.read<int>('minimum_reader_version') != 3) {
      throw UnsupportedDatabaseVersionException(
        'Expected schema v3 metadata before the v3 to v4 migration.',
      );
    }
    await migrator.createTable(anniversaries);
    await migrator.createTable(anniversaryReminders);
    await _rebuildSchemaMetadata(
      createStatement: _schemaMetadataV4CreateStatement,
      schemaVersion: 4,
      minimumReaderVersion: 4,
      migratedAtUtc: migrationContext.migratedAtUtc.millisecondsSinceEpoch,
    );
    await _installAnniversaryTriggers();
  }

  Future<void> _migrateV4ToV5() async {
    final metadataRows = await _readMetadataRows();
    _validateMetadataRows(metadataRows);
    final metadata = metadataRows.single;
    if (metadata.read<int>('schema_version') != 4 ||
        metadata.read<int>('minimum_reader_version') != 4) {
      throw UnsupportedDatabaseVersionException(
        'Expected schema v4 metadata before the v4 to v5 migration.',
      );
    }
    final rolloverRow = await customSelect('''
      SELECT value_json
      FROM app_settings
      WHERE "key" = 'rollover_minute'
    ''').getSingle();
    final rolloverMinute = int.parse(rolloverRow.read<String>('value_json'));
    final duplicateOpenPause = await customSelect('''
      SELECT habit_id
      FROM habit_pauses
      WHERE ends_on IS NULL
      GROUP BY habit_id
      HAVING COUNT(*) > 1
      LIMIT 1
    ''').getSingleOrNull();
    if (duplicateOpenPause != null) {
      throw UnsupportedDatabaseVersionException(
        'Schema v4 contains multiple open pauses for one habit.',
      );
    }
    final archived = await customSelect('''
      SELECT h.id, h.updated_at_utc
      FROM habits AS h
      WHERE h.status = 'archived'
        AND NOT EXISTS (
          SELECT 1
          FROM habit_pauses AS p
          WHERE p.habit_id = h.id AND p.ends_on IS NULL
        )
      ORDER BY h.id
    ''').get();
    final scheduledArchivedProjection = await customSelect('''
      SELECT n.id
      FROM scheduled_notifications AS n
      INNER JOIN habits AS h ON h.id = n.owner_id
      WHERE n.owner_type = 'habit'
        AND n.status = 'scheduled'
        AND h.status = 'archived'
      LIMIT 1
    ''').getSingleOrNull();
    if (scheduledArchivedProjection != null) {
      throw UnsupportedDatabaseVersionException(
        'Schema v4 contains a scheduled notification for an archived habit.',
      );
    }
    const calculator = BusinessDateCalculator();
    final migratedAtUtc = migrationContext.migratedAtUtc.millisecondsSinceEpoch;
    await _dropPauseInvalidationTriggers();
    for (final row in archived) {
      final habitId = row.read<String>('id');
      final archiveDate = calculator.fromUtc(
        utc: DateTime.fromMillisecondsSinceEpoch(
          row.read<int>('updated_at_utc'),
          isUtc: true,
        ),
        timezoneId: migrationContext.timezoneId,
        rolloverMinute: rolloverMinute,
      );
      final covering = await customSelect(
        '''
          SELECT id
          FROM habit_pauses
          WHERE habit_id = ?
            AND starts_on <= ?
            AND ends_on >= ?
          ORDER BY starts_on DESC, id
        ''',
        variables: [
          Variable.withString(habitId),
          Variable.withString('$archiveDate'),
          Variable.withString('$archiveDate'),
        ],
      ).get();
      if (covering.length > 1) {
        throw UnsupportedDatabaseVersionException(
          'Schema v4 contains overlapping pauses for archived habit $habitId.',
        );
      }
      if (covering.isNotEmpty) {
        await customStatement(
          'UPDATE habit_pauses SET ends_on = NULL WHERE id = ?',
          [covering.single.read<String>('id')],
        );
      } else {
        await customStatement(
          '''
          INSERT INTO habit_pauses
            (id, habit_id, starts_on, ends_on, created_at_utc)
          VALUES (?, ?, ?, NULL, ?)
        ''',
          [
            await _nextLegacyArchivePauseId(habitId),
            habitId,
            '$archiveDate',
            migratedAtUtc,
          ],
        );
      }
    }
    await _installReminderTriggers();
    await _rebuildSchemaMetadata(
      createStatement: _schemaMetadataV5CreateStatement,
      schemaVersion: 5,
      minimumReaderVersion: 5,
      migratedAtUtc: migratedAtUtc,
    );
  }

  Future<String> _nextLegacyArchivePauseId(String habitId) async {
    final prefix = 'v5-legacy-archive-$habitId';
    var suffix = 0;
    while (true) {
      final candidate = suffix == 0 ? prefix : '$prefix-$suffix';
      final occupied = await customSelect(
        'SELECT 1 FROM habit_pauses WHERE id = ?',
        variables: [Variable.withString(candidate)],
      ).getSingleOrNull();
      if (occupied == null) return candidate;
      suffix++;
    }
  }

  Future<void> _dropPauseInvalidationTriggers() async {
    for (final name in const [
      'trg_habit_pauses_reminders_insert',
      'trg_habit_pauses_reminders_update',
    ]) {
      await customStatement('DROP TRIGGER IF EXISTS $name');
    }
  }

  Future<void> _rebuildSchemaMetadata({
    required String createStatement,
    required int schemaVersion,
    required int minimumReaderVersion,
    required int migratedAtUtc,
  }) async {
    await customStatement(
      'ALTER TABLE schema_metadata RENAME TO schema_metadata_migration_backup',
    );
    await customStatement(createStatement);
    await customStatement(
      '''
      INSERT INTO schema_metadata
        (singleton_id, schema_version, minimum_reader_version,
         migrated_at_utc)
      SELECT singleton_id, ?, ?, ?
      FROM schema_metadata_migration_backup
    ''',
      [schemaVersion, minimumReaderVersion, migratedAtUtc],
    );
    await customStatement('DROP TABLE schema_metadata_migration_backup');
  }

  Future<void> _rebuildAppSettingsAsV2() async {
    await customStatement(
      'ALTER TABLE app_settings RENAME TO app_settings_v1_backup',
    );
    await customStatement(_appSettingsV2CreateStatement);
    await customStatement('''
      INSERT INTO app_settings ("key", value_json, updated_at_utc)
      SELECT "key", value_json, updated_at_utc
      FROM app_settings_v1_backup
    ''');
    await customStatement('DROP TABLE app_settings_v1_backup');
  }

  Future<void> _rebuildSchemaMetadataAsV2(int migratedAtUtc) async {
    await customStatement(
      'ALTER TABLE schema_metadata RENAME TO schema_metadata_v1_backup',
    );
    await customStatement(_schemaMetadataV2CreateStatement);
    await customStatement(
      '''
      INSERT INTO schema_metadata
        (singleton_id, schema_version, minimum_reader_version,
         migrated_at_utc)
      SELECT singleton_id, 2, 1, ?
      FROM schema_metadata_v1_backup
    ''',
      [migratedAtUtc],
    );
    await customStatement('DROP TABLE schema_metadata_v1_backup');
  }

  Future<void> _rebuildSchemaMetadataAsV3(int migratedAtUtc) async {
    await customStatement(
      'ALTER TABLE schema_metadata RENAME TO schema_metadata_v2_backup',
    );
    await customStatement(_schemaMetadataV3CreateStatement);
    await customStatement(
      '''
      INSERT INTO schema_metadata
        (singleton_id, schema_version, minimum_reader_version,
         migrated_at_utc)
      SELECT singleton_id, 3, 3, ?
      FROM schema_metadata_v2_backup
    ''',
      [migratedAtUtc],
    );
    await customStatement('DROP TABLE schema_metadata_v2_backup');
  }

  Future<void> _normalizeLegacyFollowUpInterval() {
    return customStatement('''
      UPDATE app_settings
      SET value_json = json_set(value_json, '\$.interval_minutes', 30)
      WHERE "key" = 'follow_up_default'
        AND json_extract(value_json, '\$.interval_minutes')
            NOT IN (10, 30, 60, 120)
    ''');
  }

  Future<void> _seedCurrentSchemaRows(int now) async {
    await customStatement(
      '''
        INSERT OR IGNORE INTO schema_metadata
          (singleton_id, schema_version, minimum_reader_version,
           migrated_at_utc)
        VALUES (1, 5, 5, ?)
      ''',
      [now],
    );
    await customStatement('''
      INSERT OR IGNORE INTO reminder_runtime_state
        (singleton_id, last_reconciled_at_utc, last_result,
         last_error_code, last_recovery_event, last_recovery_at_utc,
         scheduled_count, retry_count, capacity_waiting_count,
         payload_version, requested_generation, completed_generation)
      VALUES (1, NULL, 'idle', NULL, NULL, NULL, 0, 0, 0, 1, 0, 0)
    ''');
    for (final setting in <(String, String)>[
      ('rollover_minute', '0'),
      ('theme_mode', '"system"'),
      ('onboarding_complete', 'false'),
      ('notification_privacy', 'false'),
      ('follow_up_default', '{"enabled":true,"interval_minutes":30,"count":2}'),
      ('reminder_precision_mode', '"ordinary"'),
    ]) {
      await customStatement(
        '''
          INSERT OR IGNORE INTO app_settings
            ("key", value_json, updated_at_utc)
          VALUES (?, ?, ?)
        ''',
        [setting.$1, setting.$2, now],
      );
    }
  }

  Future<void> _installReminderTriggers() async {
    for (final statement in reminderDatabaseTriggerStatements) {
      await customStatement(statement);
    }
  }

  Future<void> _installAnniversaryTriggers() async {
    for (final statement in anniversaryDatabaseTriggerStatements) {
      await customStatement(statement);
    }
  }

  Future<List<QueryRow>> _readMetadataRows() {
    return customSelect('''
      SELECT singleton_id, schema_version, minimum_reader_version
      FROM schema_metadata
    ''').get();
  }

  void _validateMetadataRows(List<QueryRow> metadataRows) {
    if (metadataRows.isEmpty) {
      throw UnsupportedDatabaseVersionException(
        'Existing database is missing its schema metadata.',
      );
    }
    if (metadataRows.length != 1 ||
        metadataRows.single.read<int>('singleton_id') != 1) {
      throw UnsupportedDatabaseVersionException(
        'Database schema metadata must contain exactly one row with '
        'singleton_id 1.',
      );
    }
    final metadata = metadataRows.single;
    final persistedVersion = metadata.read<int>('schema_version');
    final minimumReaderVersion = metadata.read<int>('minimum_reader_version');
    if (persistedVersion < 1 ||
        minimumReaderVersion < 1 ||
        minimumReaderVersion > persistedVersion) {
      throw UnsupportedDatabaseVersionException(
        'Database metadata contains invalid schema versions: '
        'schema version $persistedVersion and minimum reader version '
        '$minimumReaderVersion, but this app supports version '
        '$schemaVersion.',
      );
    }
    if (persistedVersion > schemaVersion ||
        minimumReaderVersion > schemaVersion) {
      throw UnsupportedDatabaseVersionException(
        'Database metadata requires schema version $persistedVersion '
        'and minimum reader version $minimumReaderVersion, but this app '
        'supports version $schemaVersion.',
      );
    }
  }
}

const _appSettingsV2CreateStatement = '''
  CREATE TABLE app_settings (
    "key" TEXT NOT NULL PRIMARY KEY,
    value_json TEXT NOT NULL,
    updated_at_utc INTEGER NOT NULL,
    CHECK ("key" IN ('theme_mode', 'language', 'rollover_minute',
      'notification_privacy', 'follow_up_default', 'onboarding_complete')),
    CHECK (COALESCE(CASE
      WHEN json_valid(value_json) = 0 THEN 0
      WHEN "key" = 'theme_mode' THEN
        (json_type(value_json) = 'text'
         AND json_extract(value_json, '\$') IN ('system', 'light', 'dark'))
      WHEN "key" = 'language' THEN
        (json_type(value_json) = 'text'
         AND json_extract(value_json, '\$') = 'zh')
      WHEN "key" = 'rollover_minute' THEN
        (json_type(value_json) = 'integer'
         AND json_extract(value_json, '\$') BETWEEN 0 AND 1439)
      WHEN "key" = 'notification_privacy' THEN
        (json_type(value_json) IN ('true', 'false'))
      WHEN "key" = 'onboarding_complete' THEN
        (json_type(value_json) IN ('true', 'false'))
      WHEN "key" = 'follow_up_default' THEN
        (json_type(value_json) = 'object'
         AND json_type(value_json, '\$.enabled') IN ('true', 'false')
         AND json_type(value_json, '\$.interval_minutes') = 'integer'
         AND json_extract(value_json, '\$.interval_minutes') > 0
         AND json_type(value_json, '\$.count') = 'integer'
         AND json_extract(value_json, '\$.count') BETWEEN 0 AND 3
         AND json_remove(value_json, '\$.enabled', '\$.interval_minutes',
                         '\$.count') = '{}')
      ELSE 0 END, 0) = 1),
    CHECK (updated_at_utc >= 0)
  )
''';

const _schemaMetadataV2CreateStatement = '''
  CREATE TABLE schema_metadata (
    singleton_id INTEGER NOT NULL PRIMARY KEY,
    schema_version INTEGER NOT NULL,
    minimum_reader_version INTEGER NOT NULL,
    migrated_at_utc INTEGER NOT NULL,
    CHECK (singleton_id = 1),
    CHECK (schema_version = 2),
    CHECK (minimum_reader_version = 1),
    CHECK (migrated_at_utc >= 0)
  )
''';

const _schemaMetadataV3CreateStatement = '''
  CREATE TABLE schema_metadata (
    singleton_id INTEGER NOT NULL PRIMARY KEY,
    schema_version INTEGER NOT NULL,
    minimum_reader_version INTEGER NOT NULL,
    migrated_at_utc INTEGER NOT NULL,
    CHECK (singleton_id = 1),
    CHECK (schema_version = 3),
    CHECK (minimum_reader_version = 3),
    CHECK (migrated_at_utc >= 0)
  )
''';

const _schemaMetadataV4CreateStatement = '''
  CREATE TABLE schema_metadata (
    singleton_id INTEGER NOT NULL PRIMARY KEY,
    schema_version INTEGER NOT NULL,
    minimum_reader_version INTEGER NOT NULL,
    migrated_at_utc INTEGER NOT NULL,
    CHECK (singleton_id = 1),
    CHECK (schema_version = 4),
    CHECK (minimum_reader_version = 4),
    CHECK (migrated_at_utc >= 0)
  )
''';

const _schemaMetadataV5CreateStatement = '''
  CREATE TABLE schema_metadata (
    singleton_id INTEGER NOT NULL PRIMARY KEY,
    schema_version INTEGER NOT NULL,
    minimum_reader_version INTEGER NOT NULL,
    migrated_at_utc INTEGER NOT NULL,
    CHECK (singleton_id = 1),
    CHECK (schema_version = 5),
    CHECK (minimum_reader_version = 5),
    CHECK (migrated_at_utc >= 0)
  )
''';
