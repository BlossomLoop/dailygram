import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart' as sqlite;

const _v1SnapshotPath = 'test/drift/drift_schema_v1.json';
const _v2SnapshotPath = 'test/drift/drift_schema_v2.json';
const _fixtureDirectory = 'test/fixtures/database';
const _fixtureTimestamp = 1767225600000;
const _fixtureNames = <String>[
  'schema_v1.sqlite',
  'schema_v2.sqlite',
  'future_schema.sqlite',
];

typedef FixtureFileReplacer = void Function(File temporary, File output);

void main(List<String> arguments) {
  generateDatabaseFixtures(arguments);
}

void generateDatabaseFixtures(
  List<String> arguments, {
  FixtureFileReplacer replaceFixtureFile = _replaceFixtureFile,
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

  if (arguments.isNotEmpty) {
    _checkFixtures(
      v1CreateStatements,
      v2CreateStatements,
      replaceFixtureFile: replaceFixtureFile,
    );
    return;
  }

  final outputDirectory = Directory(_fixtureDirectory)
    ..createSync(recursive: true);

  _generateFixtures(
    outputDirectory: outputDirectory,
    v1CreateStatements: v1CreateStatements,
    v2CreateStatements: v2CreateStatements,
    replaceFixtureFile: replaceFixtureFile,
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
  required FixtureFileReplacer replaceFixtureFile,
}) {
  _generateFixture(
    output: File('${outputDirectory.path}/${_fixtureNames[0]}'),
    createStatements: v1CreateStatements,
    schemaVersion: 1,
    futureSchema: false,
    replaceFixtureFile: replaceFixtureFile,
  );
  _generateFixture(
    output: File('${outputDirectory.path}/${_fixtureNames[1]}'),
    createStatements: v2CreateStatements,
    schemaVersion: 2,
    futureSchema: false,
    replaceFixtureFile: replaceFixtureFile,
  );
  _generateFixture(
    output: File('${outputDirectory.path}/${_fixtureNames[2]}'),
    createStatements: v2CreateStatements,
    schemaVersion: 2,
    futureSchema: true,
    replaceFixtureFile: replaceFixtureFile,
  );
}

void _checkFixtures(
  List<String> v1CreateStatements,
  List<String> v2CreateStatements, {
  required FixtureFileReplacer replaceFixtureFile,
}) {
  final temporaryDirectory = Directory.systemTemp.createTempSync(
    'dailygram-database-fixtures-check-',
  );
  try {
    _generateFixtures(
      outputDirectory: temporaryDirectory,
      v1CreateStatements: v1CreateStatements,
      v2CreateStatements: v2CreateStatements,
      replaceFixtureFile: replaceFixtureFile,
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
        '$_v2SnapshotPath: '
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
      'Database fixtures match $_v1SnapshotPath and $_v2SnapshotPath.',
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
        database.execute('PRAGMA user_version = $schemaVersion');
        if (futureSchema) {
          database.execute('PRAGMA ignore_check_constraints = ON');
          database.execute('''
          UPDATE schema_metadata
          SET schema_version = 3, minimum_reader_version = 3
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
            "INSERT INTO future_schema_canary (id, marker) "
            "VALUES (1, 'future-v3')",
          );
          database.execute('PRAGMA user_version = 3');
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
    VALUES (1, $schemaVersion, 1, $_fixtureTimestamp)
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
