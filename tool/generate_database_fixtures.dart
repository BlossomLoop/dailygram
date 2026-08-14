import 'dart:convert';
import 'dart:io';

import 'package:dailygram/core/database/reminder_database_triggers.dart';
import 'package:dailygram/core/database/tables/anniversary_reminders_table.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

const _v1SnapshotPath = 'test/drift/drift_schema_v1.json';
const _v2SnapshotPath = 'test/drift/drift_schema_v2.json';
const _v3SnapshotPath = 'test/drift/drift_schema_v3.json';
const _v4SnapshotPath = 'test/drift/drift_schema_v4.json';
const _v5SnapshotPath = 'test/drift/drift_schema_v5.json';
const _fixtureDirectory = 'test/fixtures/database';
const _fixtureTimestamp = 1767225600000;
const _fixtureNames = <String>[
  'schema_v1.sqlite',
  'schema_v2.sqlite',
  'schema_v3.sqlite',
  'schema_v4.sqlite',
  'schema_v5.sqlite',
  'future_schema.sqlite',
];

typedef FixtureFileReplacer = void Function(File temporary, File output);
typedef FixtureBackupFileMover = void Function(File output, File backup);

void main(List<String> arguments) {
  generateDatabaseFixtures(arguments);
}

void generateDatabaseFixtures(
  List<String> arguments, {
  FixtureFileReplacer replaceFixtureFile = _replaceFixtureFile,
  FixtureBackupFileMover backupFixtureFile = _backupFixtureFile,
}) {
  if (arguments.length > 1 ||
      (arguments.isNotEmpty && arguments.single != '--check')) {
    stderr.writeln(
      'Usage: dart run tool/generate_database_fixtures.dart [--check]',
    );
    exitCode = 64;
    return;
  }

  final v1CreateStatements = _readCreateStatements(_v1SnapshotPath);
  final v2CreateStatements = _readCreateStatements(_v2SnapshotPath);
  final v3CreateStatements = _readCreateStatements(_v3SnapshotPath);
  final v4CreateStatements = _readCreateStatements(_v4SnapshotPath);
  final v5CreateStatements = _readCreateStatements(_v5SnapshotPath);

  if (arguments.isNotEmpty) {
    _checkFixtures(
      v1CreateStatements,
      v2CreateStatements,
      v3CreateStatements,
      v4CreateStatements,
      v5CreateStatements,
      replaceFixtureFile: replaceFixtureFile,
      backupFixtureFile: backupFixtureFile,
    );
    return;
  }

  final outputDirectory = Directory(_fixtureDirectory)
    ..createSync(recursive: true);

  _generateFixtures(
    outputDirectory: outputDirectory,
    v1CreateStatements: v1CreateStatements,
    v2CreateStatements: v2CreateStatements,
    v3CreateStatements: v3CreateStatements,
    v4CreateStatements: v4CreateStatements,
    v5CreateStatements: v5CreateStatements,
    replaceFixtureFile: replaceFixtureFile,
    backupFixtureFile: backupFixtureFile,
  );
}

List<String> _readCreateStatements(String snapshotPath) {
  final snapshot =
      jsonDecode(File(snapshotPath).readAsStringSync()) as Map<String, Object?>;
  final createStatements = (snapshot['fixed_sql']! as List<Object?>)
      .cast<Map<String, Object?>>()
      .expand(
        (entity) => (entity['sql']! as List<Object?>)
            .cast<Map<String, Object?>>()
            .where((statement) => statement['dialect'] == 'sqlite')
            .map((statement) => statement['sql']! as String),
      )
      .toList(growable: false);
  return createStatements;
}

void _generateFixtures({
  required Directory outputDirectory,
  required List<String> v1CreateStatements,
  required List<String> v2CreateStatements,
  required List<String> v3CreateStatements,
  required List<String> v4CreateStatements,
  required List<String> v5CreateStatements,
  required FixtureFileReplacer replaceFixtureFile,
  required FixtureBackupFileMover backupFixtureFile,
}) {
  final stagingDirectory = outputDirectory.createTempSync('.fixture-staging-');
  try {
    final specifications = [
      (
        name: _fixtureNames[0],
        createStatements: v1CreateStatements,
        schemaVersion: 1,
        futureSchema: false,
      ),
      (
        name: _fixtureNames[1],
        createStatements: v2CreateStatements,
        schemaVersion: 2,
        futureSchema: false,
      ),
      (
        name: _fixtureNames[2],
        createStatements: v3CreateStatements,
        schemaVersion: 3,
        futureSchema: false,
      ),
      (
        name: _fixtureNames[3],
        createStatements: v4CreateStatements,
        schemaVersion: 4,
        futureSchema: false,
      ),
      (
        name: _fixtureNames[4],
        createStatements: v5CreateStatements,
        schemaVersion: 5,
        futureSchema: false,
      ),
      (
        name: _fixtureNames[5],
        createStatements: v5CreateStatements,
        schemaVersion: 5,
        futureSchema: true,
      ),
    ];
    for (final specification in specifications) {
      final staged = File('${stagingDirectory.path}/${specification.name}');
      _generateFixture(
        output: staged,
        createStatements: specification.createStatements,
        schemaVersion: specification.schemaVersion,
        futureSchema: specification.futureSchema,
        replaceFixtureFile: _replaceFixtureFile,
      );
      _validateFixture(staged);
    }
    _replaceFixtureSet(
      stagingDirectory: stagingDirectory,
      outputDirectory: outputDirectory,
      replaceFixtureFile: replaceFixtureFile,
      backupFixtureFile: backupFixtureFile,
    );
  } finally {
    if (stagingDirectory.existsSync()) {
      stagingDirectory.deleteSync(recursive: true);
    }
  }
}

void _validateFixture(File fixture) {
  final database = sqlite.sqlite3.open(fixture.path);
  try {
    final integrityResults = database
        .select('PRAGMA integrity_check')
        .map((row) => row.values.single)
        .toList(growable: false);
    if (integrityResults.length != 1 || integrityResults.single != 'ok') {
      throw StateError(
        'Generated fixture ${fixture.path} failed integrity_check: '
        '$integrityResults',
      );
    }
  } finally {
    database.close();
  }
}

void _replaceFixtureSet({
  required Directory stagingDirectory,
  required Directory outputDirectory,
  required FixtureFileReplacer replaceFixtureFile,
  required FixtureBackupFileMover backupFixtureFile,
}) {
  final outputs = [
    for (final name in _fixtureNames) File('${outputDirectory.path}/$name'),
  ];
  final backups = [for (final output in outputs) File('${output.path}.backup')];
  final existed = [for (final output in outputs) output.existsSync()];
  final backupCreated = List<bool>.filled(outputs.length, false);
  final replacementInstalled = List<bool>.filled(outputs.length, false);
  var succeeded = false;
  try {
    for (var index = 0; index < outputs.length; index++) {
      _deleteDatabaseFiles(backups[index]);
      if (existed[index]) {
        try {
          backupFixtureFile(outputs[index], backups[index]);
          backupCreated[index] = true;
        } on Object {
          backupCreated[index] = backups[index].existsSync();
          rethrow;
        }
      }
    }
    for (var index = 0; index < outputs.length; index++) {
      try {
        replaceFixtureFile(
          File('${stagingDirectory.path}/${_fixtureNames[index]}'),
          outputs[index],
        );
        replacementInstalled[index] = true;
      } on Object {
        replacementInstalled[index] = outputs[index].existsSync();
        rethrow;
      }
    }
    succeeded = true;
  } finally {
    if (!succeeded) {
      for (var index = 0; index < outputs.length; index++) {
        if (replacementInstalled[index]) {
          _deleteDatabaseFiles(outputs[index]);
        }
        if (backupCreated[index] && backups[index].existsSync()) {
          backups[index].renameSync(outputs[index].path);
        }
      }
    }
    for (final backup in backups) {
      _deleteDatabaseFiles(backup);
    }
  }
}

void _checkFixtures(
  List<String> v1CreateStatements,
  List<String> v2CreateStatements,
  List<String> v3CreateStatements,
  List<String> v4CreateStatements,
  List<String> v5CreateStatements, {
  required FixtureFileReplacer replaceFixtureFile,
  required FixtureBackupFileMover backupFixtureFile,
}) {
  final temporaryDirectory = Directory.systemTemp.createTempSync(
    'dailygram-database-fixtures-check-',
  );
  try {
    _generateFixtures(
      outputDirectory: temporaryDirectory,
      v1CreateStatements: v1CreateStatements,
      v2CreateStatements: v2CreateStatements,
      v3CreateStatements: v3CreateStatements,
      v4CreateStatements: v4CreateStatements,
      v5CreateStatements: v5CreateStatements,
      replaceFixtureFile: replaceFixtureFile,
      backupFixtureFile: backupFixtureFile,
    );

    final mismatches = <String>[];
    for (final fixtureName in _fixtureNames) {
      final expected = File('$_fixtureDirectory/$fixtureName');
      final generated = File('${temporaryDirectory.path}/$fixtureName');
      if (!expected.existsSync() ||
          !_bytesEqual(
            expected.readAsBytesSync(),
            generated.readAsBytesSync(),
          )) {
        mismatches.add(expected.path);
      }
    }

    if (mismatches.isNotEmpty) {
      stderr.writeln(
        'Database fixtures do not match $_v1SnapshotPath and '
        '$_v2SnapshotPath and $_v3SnapshotPath and $_v4SnapshotPath and '
        '$_v5SnapshotPath: '
        '${mismatches.join(', ')}',
      );
      stderr.writeln(
        'Regenerate them with: '
        'dart run tool/generate_database_fixtures.dart',
      );
      exitCode = 1;
      return;
    }

    stdout.writeln(
      'Database fixtures match $_v1SnapshotPath, $_v2SnapshotPath, '
      '$_v3SnapshotPath, $_v4SnapshotPath, and $_v5SnapshotPath.',
    );
  } finally {
    temporaryDirectory.deleteSync(recursive: true);
  }
}

bool _bytesEqual(List<int> left, List<int> right) {
  if (left.length != right.length) {
    return false;
  }
  for (var index = 0; index < left.length; index++) {
    if (left[index] != right[index]) {
      return false;
    }
  }
  return true;
}

void _generateFixture({
  required File output,
  required List<String> createStatements,
  required int schemaVersion,
  required bool futureSchema,
  required FixtureFileReplacer replaceFixtureFile,
}) {
  final temporary = File('${output.path}.tmp');
  _deleteDatabaseFiles(temporary);
  try {
    final database = sqlite.sqlite3.open(temporary.path);
    try {
      database.execute('PRAGMA page_size = 4096');
      database.execute('PRAGMA journal_mode = DELETE');
      database.execute('PRAGMA foreign_keys = ON');
      database.execute('BEGIN IMMEDIATE');
      try {
        for (final statement in createStatements) {
          database.execute(statement);
        }
        _insertCanaryData(database, schemaVersion: schemaVersion);
        if (schemaVersion >= 3) {
          for (final statement in reminderDatabaseTriggerStatements) {
            database.execute(statement);
          }
        }
        if (schemaVersion >= 4) {
          for (final statement in anniversaryDatabaseTriggerStatements) {
            database.execute(statement);
          }
        }
        database.execute('PRAGMA user_version = $schemaVersion');
        if (futureSchema) {
          _rebuildSchemaMetadataAsFutureV6(database);
          database.execute('''
          CREATE TABLE future_schema_canary (
            id INTEGER NOT NULL PRIMARY KEY,
            marker TEXT NOT NULL
          )
        ''');
          database.execute(
            "INSERT INTO future_schema_canary (id, marker) "
            "VALUES (1, 'future-v6')",
          );
          database.execute('PRAGMA user_version = 6');
        }
        database.execute('COMMIT');
      } on Object {
        database.execute('ROLLBACK');
        rethrow;
      }
      database.execute('VACUUM');
    } finally {
      database.close();
    }
    _replaceFixtureWithBackup(
      temporary: temporary,
      output: output,
      replaceFixtureFile: replaceFixtureFile,
    );
  } finally {
    _deleteDatabaseFiles(temporary);
  }
}

void _rebuildSchemaMetadataAsFutureV6(sqlite.Database database) {
  database.execute(
    'ALTER TABLE schema_metadata RENAME TO schema_metadata_v5_backup',
  );
  database.execute('''
    CREATE TABLE schema_metadata (
      singleton_id INTEGER NOT NULL PRIMARY KEY,
      schema_version INTEGER NOT NULL,
      minimum_reader_version INTEGER NOT NULL,
      migrated_at_utc INTEGER NOT NULL,
      CHECK (singleton_id = 1),
      CHECK (schema_version = 6),
      CHECK (minimum_reader_version = 6),
      CHECK (migrated_at_utc >= 0)
    )
  ''');
  database.execute('''
    INSERT INTO schema_metadata
      (singleton_id, schema_version, minimum_reader_version, migrated_at_utc)
    SELECT singleton_id, 6, 6, migrated_at_utc
    FROM schema_metadata_v5_backup
  ''');
  database.execute('DROP TABLE schema_metadata_v5_backup');
}

void _replaceFixtureWithBackup({
  required File temporary,
  required File output,
  required FixtureFileReplacer replaceFixtureFile,
}) {
  final backup = File('${output.path}.backup');
  _deleteDatabaseFiles(backup);
  final hadExistingOutput = output.existsSync();
  if (hadExistingOutput) {
    output.renameSync(backup.path);
  }

  try {
    replaceFixtureFile(temporary, output);
  } on Object {
    _deleteDatabaseFiles(output);
    if (hadExistingOutput && backup.existsSync()) {
      backup.renameSync(output.path);
    }
    rethrow;
  }

  _deleteDatabaseFiles(backup);
}

void _replaceFixtureFile(File temporary, File output) {
  temporary.renameSync(output.path);
}

void _backupFixtureFile(File output, File backup) {
  output.renameSync(backup.path);
}

void _insertCanaryData(sqlite.Database database, {required int schemaVersion}) {
  database.execute('''
    INSERT INTO habits
      (id, name, record_type, unit, target_value_milli, widget_step_milli,
       color_token, sort_order, status, starts_on, created_at_utc,
       updated_at_utc)
    VALUES
      ('fixture-habit', 'Fixture habit', 'boolean', 'times', 1000, 1000,
       'fixture-blue', 0, 'active', '2026-01-01', $_fixtureTimestamp,
       $_fixtureTimestamp)
  ''');
  database.execute('''
    INSERT INTO habit_schedule_versions
      (id, habit_id, kind, weekdays_mask, weekly_target_days,
       daily_target_value_milli, effective_from, effective_until,
       created_at_utc)
    VALUES
      ('fixture-schedule', 'fixture-habit', 'weekdays', 127, 7, 1000,
       '2026-01-01', NULL, $_fixtureTimestamp)
  ''');
  database.execute('''
    INSERT INTO habit_records
      (habit_id, business_date, value_milli, is_complete, timezone_id,
       utc_offset_minutes, created_at_utc, updated_at_utc, write_source)
    VALUES
      ('fixture-habit', '2026-01-02', 1000, 1, 'Etc/UTC', 0,
       $_fixtureTimestamp, $_fixtureTimestamp, 'app')
  ''');
  database.execute('''
    INSERT INTO habit_record_operations
      (operation_id, habit_id, business_date, operation_type, operand_milli,
       applied_at_utc, write_source)
    VALUES
      ('fixture-operation', 'fixture-habit', '2026-01-02', 'toggle', 1000,
       $_fixtureTimestamp, 'app')
  ''');
  database.execute('''
    INSERT INTO habit_pauses
      (id, habit_id, starts_on, ends_on, created_at_utc)
    VALUES
      ('fixture-pause', 'fixture-habit', '2026-01-03', '2026-01-04',
       $_fixtureTimestamp)
  ''');
  database.execute('''
    INSERT INTO app_settings ("key", value_json, updated_at_utc)
    VALUES ('rollover_minute', '0', $_fixtureTimestamp)
  ''');
  if (schemaVersion >= 2) {
    database.execute('''
      INSERT INTO app_settings ("key", value_json, updated_at_utc)
      VALUES ('theme_mode', '"system"', $_fixtureTimestamp)
    ''');
    database.execute('''
      INSERT INTO app_settings ("key", value_json, updated_at_utc)
      VALUES ('onboarding_complete', 'false', $_fixtureTimestamp)
    ''');
  }
  if (schemaVersion >= 3) {
    database.execute('''
      INSERT INTO app_settings ("key", value_json, updated_at_utc)
      VALUES ('notification_privacy', 'false', $_fixtureTimestamp)
    ''');
    database.execute('''
      INSERT INTO app_settings ("key", value_json, updated_at_utc)
      VALUES ('follow_up_default',
              '{"enabled":true,"interval_minutes":30,"count":2}',
              $_fixtureTimestamp)
    ''');
    database.execute('''
      INSERT INTO app_settings ("key", value_json, updated_at_utc)
      VALUES ('reminder_precision_mode', '"ordinary"', $_fixtureTimestamp)
    ''');
    database.execute('''
      INSERT INTO habit_reminder_configs
        (habit_id, enabled, follow_up_count, follow_up_interval_minutes,
         created_at_utc, updated_at_utc)
      VALUES ('fixture-habit', 1, 2, 30, $_fixtureTimestamp,
              $_fixtureTimestamp)
    ''');
    database.execute('''
      INSERT INTO habit_reminder_times
        (id, habit_id, minute_of_day, created_at_utc, updated_at_utc)
      VALUES ('fixture-reminder-time', 'fixture-habit', 480,
              $_fixtureTimestamp, $_fixtureTimestamp)
    ''');
    database.execute('''
      INSERT INTO scheduled_notifications
        (id, owner_type, owner_id, source_time_id, business_date,
         fire_at_utc, expires_at_utc, kind, sequence, status,
         schedule_revision, terminal_reason, scheduled_mode, payload_version,
         payload, updated_at_utc)
      VALUES ('fixture-notification', 'habit', 'fixture-habit',
              'fixture-reminder-time', '2026-01-05', $_fixtureTimestamp,
              ${_fixtureTimestamp + 7200000}, 'primary', 0, 'planned', 1,
              NULL, NULL, 1,
              '{"id":"fixture-notification","payload_version":1,"schedule_revision":1}',
              $_fixtureTimestamp)
    ''');
    database.execute('''
      INSERT INTO reminder_runtime_state
        (singleton_id, last_reconciled_at_utc, last_result, last_error_code,
         last_recovery_event, last_recovery_at_utc, scheduled_count,
         retry_count, capacity_waiting_count, payload_version,
         requested_generation, completed_generation)
      VALUES (1, NULL, 'idle', NULL, NULL, NULL, 0, 0, 0, 1, 0, 0)
    ''');
  }
  if (schemaVersion >= 4) {
    database.execute('''
      INSERT INTO anniversaries
        (id, name, calendar_type, year, month, day, is_leap_month,
         repeat_yearly, color_token, sort_order, status, created_at_utc,
         updated_at_utc)
      VALUES ('fixture-anniversary', 'Fixture anniversary', 'lunar', 2020,
              4, 1, 1, 1, 'rose', 0, 'active',
              $_fixtureTimestamp, $_fixtureTimestamp)
    ''');
    database.execute('''
      INSERT INTO anniversary_reminders
        (id, anniversary_id, days_before, minute_of_day, enabled,
         created_at_utc, updated_at_utc)
      VALUES ('fixture-anniversary-reminder', 'fixture-anniversary', 7, 480,
              1, $_fixtureTimestamp, $_fixtureTimestamp)
    ''');
  }
  database.execute('''
    INSERT INTO widget_bindings
      (platform_widget_id, kind, habit_id, size_class, updated_at_utc)
    VALUES
      (1, 'single_habit', 'fixture-habit', 'fixture-small',
       $_fixtureTimestamp)
  ''');
  database.execute('''
    INSERT INTO schema_metadata
      (singleton_id, schema_version, minimum_reader_version, migrated_at_utc)
    VALUES (1, $schemaVersion, ${schemaVersion >= 5 ? 5 : (schemaVersion >= 4 ? 4 : (schemaVersion >= 3 ? 3 : 1))},
            $_fixtureTimestamp)
  ''');
}

void _deleteDatabaseFiles(File databaseFile) {
  for (final suffix in ['', '-journal', '-wal', '-shm']) {
    final file = File('${databaseFile.path}$suffix');
    if (file.existsSync()) {
      file.deleteSync();
    }
  }
}
