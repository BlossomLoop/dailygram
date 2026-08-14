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
import 'generated/schema_v2.dart' as v2;
import 'generated/schema_v3.dart' as v3;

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

  test(
    'schema snapshots retain v1 through v4 and add current v5 schema',
    () async {
      final snapshot =
          jsonDecode(
                await File('test/drift/drift_schema_v1.json').readAsString(),
              )
              as Map<String, Object?>;

      expect(GeneratedHelper.versions, [1, 2, 3, 4, 5]);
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
    },
  );

  test('v3 snapshot migrates to the current database schema', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    final schema = await verifier.schemaAt(3);
    addTearDown(schema.close);
    final fixture = v3.DatabaseAtV3(schema.newConnection());
    await fixture.customStatement('''
      INSERT INTO schema_metadata
        (singleton_id, schema_version, minimum_reader_version,
         migrated_at_utc)
      VALUES (1, 3, 3, 1)
    ''');
    await fixture.close();

    final database = AppDatabase(schema.newConnection());
    addTearDown(database.close);
    await verifier.migrateAndValidate(
      database,
      3,
      options: const ValidationOptions(validateDropped: true),
    );
  });

  test('business migration code never executes PRAGMA statements', () {
    final source = File(
      'lib/core/database/app_database.dart',
    ).readAsStringSync();
    final migrationStart = source.indexOf('Future<void> _migrateV1ToV2');
    final migrationEnd = source.indexOf(
      'Future<void> _normalizeLegacyFollowUpInterval',
    );
    expect(migrationStart, greaterThanOrEqualTo(0));
    expect(migrationEnd, greaterThan(migrationStart));
    final businessMigrationSource = source.substring(
      migrationStart,
      migrationEnd,
    );
    expect(businessMigrationSource, isNot(contains('PRAGMA')));
    expect(source, isNot(contains('PRAGMA user_version')));
  });

  test('v2 snapshot migrates to the current database schema', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    final schema = await verifier.schemaAt(2);
    addTearDown(schema.close);
    final fixture = v2.DatabaseAtV2(schema.newConnection());
    await fixture.customStatement('''
      INSERT INTO schema_metadata
        (singleton_id, schema_version, minimum_reader_version,
         migrated_at_utc)
      VALUES (1, 2, 1, 1)
    ''');
    await fixture.close();

    final database = AppDatabase(schema.newConnection());
    addTearDown(database.close);
    await verifier.migrateAndValidate(
      database,
      2,
      options: const ValidationOptions(validateDropped: true),
    );
  });

  test(
    'v1 fixture upgrades sequentially to v5 and retains all canary values',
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
      for (final table in before.keys.where(
        (name) => name != 'app_settings' && name != 'schema_metadata',
      )) {
        expect(after[table], before[table], reason: table);
      }
      expect(after['habit_reminder_configs'], isEmpty);
      expect(after['habit_reminder_times'], isEmpty);
      expect(after['scheduled_notifications'], isEmpty);
      expect(after['notification_cancellation_debts'], isEmpty);
      expect(after['anniversaries'], isEmpty);
      expect(after['anniversary_reminders'], isEmpty);
      expect(
        after['reminder_runtime_state']!.single,
        containsPair('requested_generation', 0),
      );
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
      expect(after['schema_metadata']!.single['schema_version'], 5);
      expect(after['schema_metadata']!.single['minimum_reader_version'], 5);
      expect(
        after['schema_metadata']!.single['migrated_at_utc'],
        greaterThanOrEqualTo(migrationStartedAt),
      );
      expect(_readUserVersion(fixture), 5);
      expect(
        _readTableSql(fixture, 'schema_metadata'),
        contains('CHECK (schema_version = 5)'),
      );
    },
  );

  test('v2 fixture migrates to v5 with normalized reminder defaults', () async {
    final fixture = await _copyFixture(temporaryDirectory, 'schema_v2.sqlite');
    final raw = sqlite.sqlite3.open(fixture.path);
    try {
      raw.execute('''
        INSERT INTO app_settings ("key", value_json, updated_at_utc)
        VALUES ('follow_up_default',
                '{"enabled":false,"interval_minutes":15,"count":3}', 7)
      ''');
      raw.execute('''
        INSERT INTO app_settings ("key", value_json, updated_at_utc)
        VALUES ('notification_privacy', 'true', 8)
      ''');
    } finally {
      raw.close();
    }

    final database = AppDatabase(
      NativeDatabase(fixture, setup: configureNativeDatabase),
    );
    await database.customSelect('SELECT 1').getSingle();
    await database.close();

    final migrated = sqlite.sqlite3.open(fixture.path);
    try {
      final settings = {
        for (final row in migrated.select(
          'SELECT "key", value_json FROM app_settings',
        ))
          row['key']! as String: row['value_json']! as String,
      };
      expect(
        settings['follow_up_default'],
        '{"enabled":false,"interval_minutes":30,"count":3}',
      );
      expect(settings['notification_privacy'], 'true');
      expect(settings['reminder_precision_mode'], '"ordinary"');
      expect(
        migrated.select('SELECT * FROM reminder_runtime_state').single,
        containsPair('requested_generation', 0),
      );
      migrated.execute(
        'UPDATE reminder_runtime_state SET last_error_code = ? '
        'WHERE singleton_id = 1',
        ['reconcile_retry'],
      );
      for (final code in [
        'alarm.blocked-1',
        'has space',
        'has\nnewline',
        '自由文本',
        '',
      ]) {
        expect(
          () => migrated.execute(
            'UPDATE reminder_runtime_state SET last_error_code = ? '
            'WHERE singleton_id = 1',
            [code],
          ),
          throwsA(anything),
          reason: code,
        );
      }
      expect(migrated.select('PRAGMA user_version').single.values.single, 5);
    } finally {
      migrated.close();
    }
  });

  test('v3 fixture migrates to v5 and reopening is idempotent', () async {
    final fixture = await _copyFixture(temporaryDirectory, 'schema_v3.sqlite');
    final first = AppDatabase(
      NativeDatabase(fixture, setup: configureNativeDatabase),
    );
    await first.customSelect('SELECT 1').getSingle();
    await first.close();
    final afterFirst = _readAllFixtureRows(fixture);
    expect(afterFirst['anniversaries'], isEmpty);
    expect(afterFirst['anniversary_reminders'], isEmpty);
    expect(afterFirst['schema_metadata']!.single['schema_version'], 5);
    final second = AppDatabase(
      NativeDatabase(fixture, setup: configureNativeDatabase),
    );
    await second.customSelect('SELECT 1').getSingle();
    await second.close();
    expect(_readAllFixtureRows(fixture), afterFirst);
  });

  test(
    'v4 archived habits gain one deterministic open lifecycle pause',
    () async {
      final fixture = await _copyFixture(
        temporaryDirectory,
        'schema_v4.sqlite',
      );
      final archivedAtUtc = DateTime.utc(2026, 8, 12, 1).millisecondsSinceEpoch;
      final raw = sqlite.sqlite3.open(fixture.path);
      try {
        raw.execute('''
          UPDATE app_settings
          SET value_json = '240'
          WHERE "key" = 'rollover_minute'
        ''');
        for (final id in ['legacy-archived', 'legacy-closed', 'legacy-open']) {
          raw.execute(
            '''
            INSERT INTO habits
              (id, name, record_type, unit, target_value_milli,
               widget_step_milli, color_token, sort_order, status, starts_on,
               created_at_utc, updated_at_utc)
            SELECT ?, name, record_type, unit, target_value_milli,
                   widget_step_milli, color_token, sort_order, 'archived',
                   starts_on, created_at_utc, ?
            FROM habits WHERE id = 'fixture-habit'
          ''',
            [id, archivedAtUtc],
          );
        }
        raw.execute('''
          INSERT INTO habit_pauses
            (id, habit_id, starts_on, ends_on, created_at_utc)
          VALUES
            ('legacy-open-pause', 'legacy-open', '2026-08-10', NULL, 1),
            ('legacy-closed-pause', 'legacy-closed',
             '2026-08-10', '2026-08-12', 1),
            ('v5-legacy-archive-legacy-archived', 'fixture-habit',
             '2026-01-02', '2026-01-02', 1)
        ''');
      } finally {
        raw.close();
      }
      final before = _readAllFixtureRows(fixture);

      Future<List<Map<String, Object?>>> migrateAndRead() async {
        final database = AppDatabase(
          NativeDatabase(fixture, setup: configureNativeDatabase),
          migrationContext: DatabaseMigrationContext(
            timezoneId: 'Asia/Shanghai',
            migratedAtUtc: DateTime.utc(2026, 8, 14),
          ),
        );
        try {
          await database.customSelect('SELECT 1').getSingle();
        } finally {
          await database.close();
        }
        final migrated = sqlite.sqlite3.open(fixture.path);
        try {
          return migrated
              .select('''
                SELECT habit_id, starts_on, ends_on
                FROM habit_pauses
                WHERE ends_on IS NULL
                ORDER BY habit_id, starts_on
              ''')
              .map(Map<String, Object?>.from)
              .toList(growable: false);
        } finally {
          migrated.close();
        }
      }

      final afterFirst = await migrateAndRead();
      expect(afterFirst, [
        {
          'habit_id': 'legacy-archived',
          'starts_on': '2026-08-12',
          'ends_on': null,
        },
        {
          'habit_id': 'legacy-closed',
          'starts_on': '2026-08-10',
          'ends_on': null,
        },
        {'habit_id': 'legacy-open', 'starts_on': '2026-08-10', 'ends_on': null},
      ]);
      final afterRows = _readAllFixtureRows(fixture);
      for (final table in before.keys.where(
        (name) => name != 'habit_pauses' && name != 'schema_metadata',
      )) {
        expect(afterRows[table], before[table], reason: table);
      }
      expect(
        afterRows['habit_pauses']!.where(
          (row) =>
              row['habit_id'] != 'legacy-archived' &&
              row['habit_id'] != 'legacy-closed',
        ),
        before['habit_pauses']!.where(
          (row) => row['habit_id'] != 'legacy-closed',
        ),
      );
      expect(
        afterRows['habit_pauses']!
            .where((row) => row['habit_id'] == 'legacy-archived')
            .single['id'],
        'v5-legacy-archive-legacy-archived-1',
      );
      expect(await migrateAndRead(), afterFirst);
      expect(_readUserVersion(fixture), 5);
    },
  );

  test('v4 migration rejects duplicate open pauses without writing', () async {
    final fixture = await _copyFixture(temporaryDirectory, 'schema_v4.sqlite');
    final raw = sqlite.sqlite3.open(fixture.path);
    try {
      raw.execute('''
        UPDATE habits SET status = 'archived' WHERE id = 'fixture-habit'
      ''');
      raw.execute('''
        INSERT INTO habit_pauses
          (id, habit_id, starts_on, ends_on, created_at_utc)
        VALUES
          ('duplicate-open-1', 'fixture-habit', '2026-01-02', NULL, 1),
          ('duplicate-open-2', 'fixture-habit', '2026-01-03', NULL, 2)
      ''');
    } finally {
      raw.close();
    }
    final beforeRows = _readAllFixtureRows(fixture);
    final beforeSchema = _readSchemaObjects(fixture);

    await _expectOpenFailure(fixture, contains('multiple open pauses'));

    expect(_readAllFixtureRows(fixture), beforeRows);
    expect(_readSchemaObjects(fixture), beforeSchema);
    expect(_readUserVersion(fixture), 4);
  });

  test(
    'v4 migration rejects scheduled projections for archived habits',
    () async {
      final fixture = await _copyFixture(
        temporaryDirectory,
        'schema_v4.sqlite',
      );
      final raw = sqlite.sqlite3.open(fixture.path);
      try {
        raw.execute('''
          UPDATE habits
          SET status = 'archived', updated_at_utc = 1767225600000
          WHERE id = 'fixture-habit'
        ''');
        raw.execute('''
          UPDATE scheduled_notifications
          SET status = 'scheduled', fire_at_utc = 2051222400000,
              expires_at_utc = 2051229600000, scheduled_mode = 'ordinary'
          WHERE id = 'fixture-notification'
        ''');
      } finally {
        raw.close();
      }
      final beforeRows = _readAllFixtureRows(fixture);
      final beforeSchema = _readSchemaObjects(fixture);

      await _expectOpenFailure(
        fixture,
        contains('scheduled notification for an archived habit'),
      );

      expect(_readAllFixtureRows(fixture), beforeRows);
      expect(_readSchemaObjects(fixture), beforeSchema);
      expect(_readUserVersion(fixture), 4);
    },
  );

  test('failure after trigger removal restores the v4 schema', () async {
    final fixture = await _copyFixture(temporaryDirectory, 'schema_v4.sqlite');
    final raw = sqlite.sqlite3.open(fixture.path);
    try {
      raw.execute('''
        UPDATE habits
        SET status = 'archived', updated_at_utc = 1767225600000
        WHERE id = 'fixture-habit'
      ''');
      raw.execute('''
        INSERT INTO habit_pauses
          (id, habit_id, starts_on, ends_on, created_at_utc)
        VALUES
          ('overlap-1', 'fixture-habit', '2025-12-30', '2026-01-01', 1),
          ('overlap-2', 'fixture-habit', '2025-12-31', '2026-01-02', 2)
      ''');
    } finally {
      raw.close();
    }
    final beforeRows = _readAllFixtureRows(fixture);
    final beforeSchema = _readSchemaObjects(fixture);

    await _expectOpenFailure(fixture, contains('overlapping pauses'));

    expect(_readAllFixtureRows(fixture), beforeRows);
    expect(_readSchemaObjects(fixture), beforeSchema);
    expect(_readUserVersion(fixture), 4);
  });

  test('concurrent first opens retry safely after one v4 migration', () async {
    final fixture = await _copyFixture(temporaryDirectory, 'schema_v4.sqlite');
    final context = DatabaseMigrationContext(
      timezoneId: 'Asia/Shanghai',
      migratedAtUtc: DateTime.utc(2026, 8, 14),
    );
    final first = AppDatabase(
      NativeDatabase(fixture, setup: configureNativeDatabase),
      migrationContext: context,
    );
    final second = AppDatabase(
      NativeDatabase(fixture, setup: configureNativeDatabase),
      migrationContext: context,
    );
    Future<Object?> open(AppDatabase database) async {
      try {
        return await database.customSelect('SELECT 1').getSingle();
      } on Object catch (error) {
        return error;
      }
    }

    final outcomes = await Future.wait([open(first), open(second)]);
    final failures = outcomes.whereType<sqlite.SqliteException>().toList();
    expect(outcomes.length - failures.length, greaterThanOrEqualTo(1));
    for (final outcome in outcomes) {
      if (outcome is sqlite.SqliteException) {
        expect(outcome.message, contains('database is locked'));
      } else {
        expect(outcome, isNot(isA<Exception>()));
      }
    }
    await first.close();
    await second.close();

    final retry = AppDatabase(
      NativeDatabase(fixture, setup: configureNativeDatabase),
      migrationContext: context,
    );
    try {
      await retry.customSelect('SELECT 1').getSingle();
    } finally {
      await retry.close();
    }

    expect(_readUserVersion(fixture), 5);
    expect(
      _readAllFixtureRows(fixture)['schema_metadata']!.single,
      containsPair('schema_version', 5),
    );
  });

  test('invalid v4 metadata rolls back the entire v5 migration', () async {
    final fixture = await _copyFixture(temporaryDirectory, 'schema_v4.sqlite');
    _mutateMetadata(
      fixture,
      'UPDATE schema_metadata SET schema_version = 3, '
      'minimum_reader_version = 3',
    );
    final beforeRows = _readAllFixtureRows(fixture);
    final beforeSchema = _readSchemaObjects(fixture);
    final beforeUserVersion = _readUserVersion(fixture);

    await _expectOpenFailure(fixture, contains('Expected schema v4 metadata'));

    expect(_readAllFixtureRows(fixture), beforeRows);
    expect(_readSchemaObjects(fixture), beforeSchema);
    expect(_readUserVersion(fixture), beforeUserVersion);
  });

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
    _installV3RuntimeSchemaConflict(fixture);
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
        'SET schema_version = 6, minimum_reader_version = 6',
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
  'habit_reminder_configs': 'habit_id',
  'habit_reminder_times': 'id',
  'scheduled_notifications': 'id',
  'notification_cancellation_debts': 'stable_id, schedule_revision',
  'reminder_runtime_state': 'singleton_id',
  'anniversaries': 'id',
  'anniversary_reminders': 'id',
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
        if (database.select(
          "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ?",
          [entry.key],
        ).isNotEmpty)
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

void _installV3RuntimeSchemaConflict(File fixture) {
  final database = sqlite.sqlite3.open(fixture.path);
  try {
    database.execute('''
      CREATE VIEW reminder_runtime_state AS
      SELECT 1 AS singleton_id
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
