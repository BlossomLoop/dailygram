import 'dart:convert';
import 'dart:io';

import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/database/database_connection.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

import 'generated/schema.dart';
import 'generated/schema_v1.dart' as v1;

void main() {
  late Directory temporaryDirectory;

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp(
      'dailygram-migration-test-',
    );
  });

  tearDown(() async {
    if (temporaryDirectory.existsSync()) {
      await temporaryDirectory.delete(recursive: true);
    }
  });

  test('v1 snapshot migrates to the current database schema', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    final schema = await verifier.schemaAt(1);
    addTearDown(schema.close);
    final fixture = v1.DatabaseAtV1(schema.newConnection());
    await fixture.customStatement('''
        INSERT INTO schema_metadata
          (singleton_id, schema_version, minimum_reader_version,
           migrated_at_utc)
        VALUES (1, 1, 1, 1)
      ''');
    await fixture.close();

    final database = AppDatabase(schema.newConnection());
    addTearDown(database.close);

    await verifier.migrateAndValidate(
      database,
      1,
      options: const ValidationOptions(validateDropped: true),
    );
  });

  test('schema snapshots retain v1 and add the current v2 schema', () async {
    final snapshot =
        jsonDecode(await File('test/drift/drift_schema_v1.json').readAsString())
            as Map<String, Object?>;

    expect(GeneratedHelper.versions, [1, 2]);
    expect((snapshot['_meta']! as Map<String, Object?>)['version'], '1.3.0');
    final entities = snapshot['entities']! as List<Object?>;
    final names = entities
        .cast<Map<String, Object?>>()
        .map(
          (entity) =>
              (entity['data']! as Map<String, Object?>)['name'] as String,
        )
        .toSet();
    expect(
      names,
      containsAll({
        'habits',
        'habit_schedule_versions',
        'habit_records',
        'habit_record_operations',
        'habit_pauses',
        'app_settings',
        'widget_bindings',
        'schema_metadata',
      }),
    );
  });

  test(
    'v1 fixture migrates to v2 while retaining every pre-existing row value',
    () async {
      final fixture = await _copyFixture(
        temporaryDirectory,
        'schema_v1.sqlite',
      );
      final before = _readAllFixtureRows(fixture);
      expect(before.values.every((rows) => rows.length == 1), isTrue);
      expect(before['habits']!.single['name'], 'Fixture habit');
      final migrationStartedAt = DateTime.now().toUtc().millisecondsSinceEpoch;

      final database = AppDatabase(
        NativeDatabase(fixture, setup: configureNativeDatabase),
      );
      await database.customSelect('SELECT 1').getSingle();
      await database.close();

      final after = _readAllFixtureRows(fixture);
      for (final table in _fixtureTables.keys.where(
        (name) => name != 'app_settings' && name != 'schema_metadata',
      )) {
        expect(after[table], before[table], reason: table);
      }
      expect(
        after['app_settings'],
        containsAll(before['app_settings']!),
        reason:
            'Every pre-existing setting row must remain byte-for-byte equal.',
      );
      expect(
        after['schema_metadata']!.single,
        containsPair(
          'singleton_id',
          before['schema_metadata']!.single['singleton_id'],
        ),
      );
      expect(after['schema_metadata']!.single['schema_version'], 2);
      expect(after['schema_metadata']!.single['minimum_reader_version'], 1);
      expect(
        after['schema_metadata']!.single['migrated_at_utc'],
        greaterThanOrEqualTo(migrationStartedAt),
      );
      expect(_readUserVersion(fixture), 2);
      expect(
        _readTableSql(fixture, 'schema_metadata'),
        contains('CHECK (schema_version = 2)'),
      );
    },
  );

  test('v1 migration installs strict onboarding setting constraints', () async {
    final fixture = await _copyFixture(temporaryDirectory, 'schema_v1.sqlite');
    final database = AppDatabase(
      NativeDatabase(fixture, setup: configureNativeDatabase),
    );
    addTearDown(database.close);

    await database.customStatement('''
      INSERT OR REPLACE INTO app_settings ("key", value_json, updated_at_utc)
      VALUES ('onboarding_complete', 'true', 1)
    ''');
    expect(
      await database
          .customSelect(
            "SELECT value_json FROM app_settings "
            "WHERE \"key\" = 'onboarding_complete'",
          )
          .map((row) => row.read<String>('value_json'))
          .getSingle(),
      'true',
    );

    for (final statement in <String>[
      '''
        INSERT OR REPLACE INTO app_settings
          ("key", value_json, updated_at_utc)
        VALUES ('onboarding_complete', 'not-json', 1)
      ''',
      '''
        INSERT OR REPLACE INTO app_settings
          ("key", value_json, updated_at_utc)
        VALUES ('onboarding_complete', '0', 1)
      ''',
      '''
        INSERT OR REPLACE INTO app_settings
          ("key", value_json, updated_at_utc)
        VALUES ('onboarding_complete', '"false"', 1)
      ''',
      '''
        INSERT OR REPLACE INTO app_settings
          ("key", value_json, updated_at_utc)
        VALUES ('unknown_key', 'false', 1)
      ''',
    ]) {
      await expectLater(database.customStatement(statement), throwsA(anything));
    }
  });

  test('failed v1 migration rolls back every schema and data change', () async {
    final fixture = await _copyFixture(temporaryDirectory, 'schema_v1.sqlite');
    _installFailingMetadataUpdateTrigger(fixture);
    final beforeRows = _readAllFixtureRows(fixture);
    final beforeSchema = _readSchemaObjects(fixture);
    final beforeSettingsSql = _readTableSql(fixture, 'app_settings');
    final beforeMetadataSql = _readTableSql(fixture, 'schema_metadata');
    final beforeUserVersion = _readUserVersion(fixture);
    final database = AppDatabase(
      NativeDatabase(fixture, setup: configureNativeDatabase),
    );

    try {
      await expectLater(
        database.customSelect('SELECT 1').getSingle(),
        throwsA(anything),
      );
    } finally {
      await database.close();
    }

    expect(_readAllFixtureRows(fixture), beforeRows);
    expect(_readSchemaObjects(fixture), beforeSchema);
    expect(_readTableSql(fixture, 'app_settings'), beforeSettingsSql);
    expect(_readTableSql(fixture, 'schema_metadata'), beforeMetadataSql);
    expect(_readUserVersion(fixture), beforeUserVersion);
    _expectNoSidecars(fixture);
  });

  test(
    'future user_version rejection leaves no persistent database changes',
    () async {
      final fixture = await _copyFixture(
        temporaryDirectory,
        'future_schema.sqlite',
      );

      await _expectRejectedWriteWithoutPersistence(fixture);
    },
  );

  test(
    'future metadata rejection leaves no persistent database changes',
    () async {
      final fixture = await _copyFixture(
        temporaryDirectory,
        'schema_v1.sqlite',
      );
      _mutateMetadata(
        fixture,
        'UPDATE schema_metadata '
        'SET schema_version = 3, minimum_reader_version = 3',
      );

      await _expectRejectedWriteWithoutPersistence(fixture);
    },
  );

  test('existing database without schema metadata fails explicitly', () async {
    final fixture = await _copyFixture(temporaryDirectory, 'schema_v1.sqlite');
    _mutateMetadata(fixture, 'DELETE FROM schema_metadata');

    await _expectOpenFailure(fixture, contains('missing its schema metadata'));
  });

  test('metadata singleton_id other than one fails explicitly', () async {
    final fixture = await _copyFixture(temporaryDirectory, 'schema_v1.sqlite');
    _mutateMetadata(fixture, 'UPDATE schema_metadata SET singleton_id = 2');

    await _expectOpenFailure(fixture, contains('singleton_id'));
  });

  test('damaged metadata version fails explicitly', () async {
    final fixture = await _copyFixture(temporaryDirectory, 'schema_v1.sqlite');
    _mutateMetadata(fixture, 'UPDATE schema_metadata SET schema_version = 0');

    await _expectOpenFailure(fixture, contains('invalid schema versions'));
  });

  test(
    'minimum reader newer than persisted schema is damaged metadata',
    () async {
      final fixture = await _copyFixture(
        temporaryDirectory,
        'schema_v1.sqlite',
      );
      _mutateMetadata(
        fixture,
        'UPDATE schema_metadata SET minimum_reader_version = 2',
      );

      await _expectOpenFailure(fixture, contains('invalid schema versions'));
    },
  );
}

const _fixtureTables = <String, String>{
  'habits': 'id',
  'habit_schedule_versions': 'id',
  'habit_records': 'habit_id, business_date',
  'habit_record_operations': 'operation_id',
  'habit_pauses': 'id',
  'app_settings': '"key"',
  'widget_bindings': 'platform_widget_id',
  'schema_metadata': 'singleton_id',
};

Future<File> _copyFixture(Directory destination, String name) {
  return File('test/fixtures/database/$name').copy('${destination.path}/$name');
}

Future<void> _expectRejectedWriteWithoutPersistence(File fixture) async {
  final beforeBytes = await fixture.readAsBytes();
  final beforeRows = _readAllFixtureRows(fixture);
  final beforeUserVersion = _readUserVersion(fixture);
  _expectNoSidecars(fixture);

  final database = AppDatabase(
    NativeDatabase(fixture, setup: configureNativeDatabase),
  );
  try {
    await expectLater(
      database.customStatement('''
        INSERT INTO habits
          (id, name, record_type, unit, target_value_milli,
           widget_step_milli, color_token, sort_order, status, starts_on,
           created_at_utc, updated_at_utc)
        VALUES
          ('must-not-write', 'Blocked write', 'boolean', 'times', 1000,
           1000, 'fixture-red', 1, 'active', '2026-01-01', 1, 1)
      '''),
      throwsA(isA<UnsupportedDatabaseVersionException>()),
    );
  } finally {
    await database.close();
  }

  expect(
    await fixture.readAsBytes(),
    beforeBytes,
    reason: 'Rejected databases must remain byte-for-byte unchanged.',
  );
  expect(_readAllFixtureRows(fixture), beforeRows);
  expect(_readUserVersion(fixture), beforeUserVersion);
  _expectNoSidecars(fixture);
}

Map<String, List<Map<String, Object?>>> _readAllFixtureRows(File fixture) {
  final database = sqlite.sqlite3.open(fixture.path);
  try {
    return {
      for (final entry in _fixtureTables.entries)
        entry.key: database
            .select('SELECT * FROM "${entry.key}" ORDER BY ${entry.value}')
            .map(Map<String, Object?>.from)
            .toList(growable: false),
    };
  } finally {
    database.close();
  }
}

int _readUserVersion(File fixture) {
  final database = sqlite.sqlite3.open(fixture.path);
  try {
    return database.select('PRAGMA user_version').single.values.single as int;
  } finally {
    database.close();
  }
}

String _readTableSql(File fixture, String table) {
  final database = sqlite.sqlite3.open(fixture.path);
  try {
    return database.select(
          "SELECT sql FROM sqlite_master WHERE type = 'table' AND name = ?",
          [table],
        ).single['sql']!
        as String;
  } finally {
    database.close();
  }
}

Map<String, String> _readSchemaObjects(File fixture) {
  final database = sqlite.sqlite3.open(fixture.path);
  try {
    return {
      for (final row in database.select(
        "SELECT type, name, sql FROM sqlite_master "
        "WHERE name NOT LIKE 'sqlite_%' AND sql IS NOT NULL "
        'ORDER BY type, name',
      ))
        '${row['type']}:${row['name']}': row['sql']! as String,
    };
  } finally {
    database.close();
  }
}

void _installFailingMetadataUpdateTrigger(File fixture) {
  final database = sqlite.sqlite3.open(fixture.path);
  try {
    database.execute('''
      CREATE TRIGGER fail_schema_metadata_update
      BEFORE UPDATE ON schema_metadata
      BEGIN
        SELECT RAISE(FAIL, 'Injected schema metadata update failure');
      END
    ''');
  } finally {
    database.close();
  }
}

void _expectNoSidecars(File fixture) {
  for (final suffix in ['-wal', '-shm', '-journal']) {
    expect(File('${fixture.path}$suffix').existsSync(), isFalse);
  }
}

void _mutateMetadata(File fixture, String statement) {
  final database = sqlite.sqlite3.open(fixture.path);
  try {
    database.execute('PRAGMA ignore_check_constraints = ON');
    database.execute(statement);
    database.execute('PRAGMA ignore_check_constraints = OFF');
  } finally {
    database.close();
  }
}

Future<void> _expectOpenFailure(File fixture, Matcher messageMatcher) async {
  final previousWarningSetting =
      driftRuntimeOptions.dontWarnAboutMultipleDatabases;
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  try {
    final database = AppDatabase(
      NativeDatabase(fixture, setup: configureNativeDatabase),
    );
    try {
      await expectLater(
        database.customSelect('SELECT 1').getSingle(),
        throwsA(
          isA<UnsupportedDatabaseVersionException>().having(
            (error) => error.message,
            'message',
            messageMatcher,
          ),
        ),
      );
    } finally {
      await database.close();
    }
  } finally {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = previousWarningSetting;
  }
}
