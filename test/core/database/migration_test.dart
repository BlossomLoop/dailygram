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

  test('v1 snapshot matches the current database schema', () async {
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

  test('v1 snapshot records the complete first formal schema', () async {
    final snapshot =
        jsonDecode(await File('test/drift/drift_schema_v1.json').readAsString())
            as Map<String, Object?>;

    expect(GeneratedHelper.versions, [1]);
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

  test('opening the frozen v1 fixture preserves every stored value', () async {
    final fixture = await _copyFixture(temporaryDirectory, 'schema_v1.sqlite');
    final before = _readAllFixtureRows(fixture);
    expect(before.values.every((rows) => rows.length == 1), isTrue);
    expect(before['habits']!.single['name'], 'Fixture habit');

    final database = AppDatabase(
      NativeDatabase(fixture, setup: configureNativeDatabase),
    );
    await database.customSelect('SELECT 1').getSingle();
    await database.close();

    expect(_readAllFixtureRows(fixture), before);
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
        'SET schema_version = 2, minimum_reader_version = 2',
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
