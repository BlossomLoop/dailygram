import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart' as sqlite;

const _snapshotPath = 'test/drift/drift_schema_v1.json';
const _fixtureDirectory = 'test/fixtures/database';
const _fixtureTimestamp = 1767225600000;
const _fixtureNames = <String>['schema_v1.sqlite', 'future_schema.sqlite'];

void main(List<String> arguments) {
  if (arguments.length > 1 ||
      (arguments.isNotEmpty && arguments.single != '--check')) {
    stderr.writeln(
      'Usage: dart run tool/generate_database_fixtures.dart [--check]',
    );
    exitCode = 64;
    return;
  }

  final snapshot =
      jsonDecode(File(_snapshotPath).readAsStringSync())
          as Map<String, Object?>;
  final createStatements = (snapshot['fixed_sql']! as List<Object?>)
      .cast<Map<String, Object?>>()
      .expand(
        (entity) => (entity['sql']! as List<Object?>)
            .cast<Map<String, Object?>>()
            .where((statement) => statement['dialect'] == 'sqlite')
            .map((statement) => statement['sql']! as String),
      )
      .toList(growable: false);

  if (arguments.isNotEmpty) {
    _checkFixtures(createStatements);
    return;
  }

  final outputDirectory = Directory(_fixtureDirectory)
    ..createSync(recursive: true);

  _generateFixtures(
    outputDirectory: outputDirectory,
    createStatements: createStatements,
  );
}

void _generateFixtures({
  required Directory outputDirectory,
  required List<String> createStatements,
}) {
  _generateFixture(
    output: File('${outputDirectory.path}/${_fixtureNames[0]}'),
    createStatements: createStatements,
    futureSchema: false,
  );
  _generateFixture(
    output: File('${outputDirectory.path}/${_fixtureNames[1]}'),
    createStatements: createStatements,
    futureSchema: true,
  );
}

void _checkFixtures(List<String> createStatements) {
  final temporaryDirectory = Directory.systemTemp.createTempSync(
    'dailygram-database-fixtures-check-',
  );
  try {
    _generateFixtures(
      outputDirectory: temporaryDirectory,
      createStatements: createStatements,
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
        'Database fixtures do not match $_snapshotPath: '
        '${mismatches.join(', ')}',
      );
      stderr.writeln(
        'Regenerate them with: '
        'dart run tool/generate_database_fixtures.dart',
      );
      exitCode = 1;
      return;
    }

    stdout.writeln('Database fixtures match $_snapshotPath.');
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
  required bool futureSchema,
}) {
  final temporary = File('${output.path}.tmp');
  _deleteDatabaseFiles(temporary);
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
      _insertCanaryData(database);
      database.execute('PRAGMA user_version = 1');
      if (futureSchema) {
        database.execute('PRAGMA ignore_check_constraints = ON');
        database.execute('''
          UPDATE schema_metadata
          SET schema_version = 2, minimum_reader_version = 2
          WHERE singleton_id = 1
        ''');
        database.execute('PRAGMA ignore_check_constraints = OFF');
        database.execute('''
          CREATE TABLE future_schema_canary (
            id INTEGER NOT NULL PRIMARY KEY,
            marker TEXT NOT NULL
          )
        ''');
        database.execute(
          "INSERT INTO future_schema_canary (id, marker) VALUES (1, 'future-v2')",
        );
        database.execute('PRAGMA user_version = 2');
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

  _deleteDatabaseFiles(output);
  temporary.renameSync(output.path);
}

void _insertCanaryData(sqlite.Database database) {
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
    VALUES (1, 1, 1, $_fixtureTimestamp)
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
