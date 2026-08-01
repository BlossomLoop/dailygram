import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  test('creates the complete schema v2 contract', () async {
    expect(database.schemaVersion, 2);

    final tableRows = await database
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' "
          "AND name NOT LIKE 'sqlite_%'",
        )
        .get();
    expect(tableRows.map((row) => row.read<String>('name')).toSet(), {
      'habits',
      'habit_schedule_versions',
      'habit_records',
      'habit_record_operations',
      'habit_pauses',
      'app_settings',
      'widget_bindings',
      'schema_metadata',
    });

    expect(await _columnNames(database, 'habits'), {
      'id',
      'name',
      'record_type',
      'unit',
      'target_value_milli',
      'widget_step_milli',
      'color_token',
      'sort_order',
      'status',
      'starts_on',
      'created_at_utc',
      'updated_at_utc',
    });
    expect(await _columnNames(database, 'habit_schedule_versions'), {
      'id',
      'habit_id',
      'kind',
      'weekdays_mask',
      'weekly_target_days',
      'daily_target_value_milli',
      'effective_from',
      'effective_until',
      'created_at_utc',
    });
    expect(await _columnNames(database, 'habit_records'), {
      'habit_id',
      'business_date',
      'value_milli',
      'is_complete',
      'timezone_id',
      'utc_offset_minutes',
      'created_at_utc',
      'updated_at_utc',
      'write_source',
    });
    expect(await _columnNames(database, 'habit_record_operations'), {
      'operation_id',
      'habit_id',
      'business_date',
      'operation_type',
      'operand_milli',
      'applied_at_utc',
      'write_source',
    });
    expect(await _columnNames(database, 'habit_pauses'), {
      'id',
      'habit_id',
      'starts_on',
      'ends_on',
      'created_at_utc',
    });
    expect(await _columnNames(database, 'app_settings'), {
      'key',
      'value_json',
      'updated_at_utc',
    });
    expect(await _columnNames(database, 'widget_bindings'), {
      'platform_widget_id',
      'kind',
      'habit_id',
      'size_class',
      'updated_at_utc',
    });
    expect(await _columnNames(database, 'schema_metadata'), {
      'singleton_id',
      'schema_version',
      'minimum_reader_version',
      'migrated_at_utc',
    });

    expect(await _primaryKey(database, 'habits'), ['id']);
    expect(await _primaryKey(database, 'habit_records'), [
      'habit_id',
      'business_date',
    ]);
    expect(await _primaryKey(database, 'habit_record_operations'), [
      'operation_id',
    ]);
    expect(await _primaryKey(database, 'schema_metadata'), ['singleton_id']);

    expect(
      await _indexNames(database),
      containsAll({
        'idx_habit_records_business_date',
        'idx_habit_record_operations_habit_date',
        'idx_habit_schedule_versions_habit_effective_from',
        'idx_habit_pauses_habit_starts_on',
      }),
    );
    final widgetTableSql = await database
        .customSelect(
          "SELECT sql FROM sqlite_master WHERE type = 'table' "
          "AND name = 'widget_bindings'",
        )
        .map((row) => row.read<String>('sql'))
        .getSingle();
    expect(widgetTableSql.toUpperCase(), contains('WITHOUT ROWID'));

    for (final table in {'habits', 'habit_record_operations'}) {
      final tableSql = await database
          .customSelect(
            "SELECT sql FROM sqlite_master WHERE type = 'table' AND name = ?",
            variables: [Variable.withString(table)],
          )
          .map((row) => row.read<String>('sql'))
          .getSingle();
      expect(
        tableSql,
        contains('= $booleanCompletionValueMilli'),
        reason: '$table must share the domain boolean completion value',
      );
    }

    for (final table in {
      'habit_schedule_versions',
      'habit_records',
      'habit_record_operations',
      'habit_pauses',
      'widget_bindings',
    }) {
      final foreignKeys = await database
          .customSelect('PRAGMA foreign_key_list("$table")')
          .get();
      expect(foreignKeys, isNotEmpty, reason: '$table must reference habits');
      for (final row in foreignKeys) {
        expect(row.read<String>('table'), 'habits');
        expect(row.read<String>('on_delete').toUpperCase(), 'CASCADE');
      }
    }
  });

  test(
    'rejects invalid enum, date, numeric, bool, and interval values',
    () async {
      await _insertHabit(database);

      final invalidStatements = <String>[
        _habitSql(id: 'bad-record-type', recordType: 'unknown'),
        _habitSql(id: 'bad-status', status: 'deleted'),
        _habitSql(id: 'bad-date', startsOn: '2026-7-31'),
        _habitSql(id: 'bad-name', name: '   '),
        _habitSql(id: '   '),
        _habitSql(id: 'bad-unit', unit: '   '),
        _habitSql(id: 'bad-color', colorToken: '   '),
        _habitSql(id: 'bad-target', targetValueMilli: 0),
        _habitSql(
          id: 'bad-boolean-target',
          recordType: 'boolean',
          targetValueMilli: 2000,
        ),
        _habitSql(id: 'bad-step', widgetStepMilli: 0),
        _habitSql(id: 'bad-sort', sortOrder: -1),
        _habitSql(id: 'bad-created', createdAtUtc: -1),
        _habitSql(id: 'bad-updated', createdAtUtc: 2, updatedAtUtc: 1),
        '''
        INSERT INTO habit_schedule_versions
          (id, habit_id, kind, weekdays_mask, weekly_target_days,
           daily_target_value_milli, effective_from, effective_until,
           created_at_utc)
        VALUES ('s1', 'habit-1', 'daily', 1, 1, 1000,
                '2026-08-01', NULL, 1)
      ''',
        '''
        INSERT INTO habit_schedule_versions
          (id, habit_id, kind, weekdays_mask, weekly_target_days,
           daily_target_value_milli, effective_from, effective_until,
           created_at_utc)
        VALUES ('s2', 'habit-1', 'weekdays', 0, 0, 1000,
                '2026-08-01', NULL, 1)
      ''',
        '''
        INSERT INTO habit_schedule_versions
          (id, habit_id, kind, weekdays_mask, weekly_target_days,
           daily_target_value_milli, effective_from, effective_until,
           created_at_utc)
        VALUES ('s3', 'habit-1', 'weekly_quota', 1, 2, 1000,
                '2026-08-03', NULL, 1)
      ''',
        '''
        INSERT INTO habit_schedule_versions
          (id, habit_id, kind, weekdays_mask, weekly_target_days,
           daily_target_value_milli, effective_from, effective_until,
           created_at_utc)
        VALUES ('s4', 'habit-1', 'weekly_quota', 0, 8, 1000,
                '2026-08-03', NULL, 1)
      ''',
        '''
        INSERT INTO habit_schedule_versions
          (id, habit_id, kind, weekdays_mask, weekly_target_days,
           daily_target_value_milli, effective_from, effective_until,
           created_at_utc)
        VALUES ('s5', 'habit-1', 'weekdays', 1, 1, 0,
                '2026-08-01', NULL, 1)
      ''',
        '''
        INSERT INTO habit_schedule_versions
          (id, habit_id, kind, weekdays_mask, weekly_target_days,
           daily_target_value_milli, effective_from, effective_until,
           created_at_utc)
        VALUES ('s6', 'habit-1', 'weekdays', 1, 1, 1000,
                '2026-08-02', '2026-08-02', 1)
      ''',
        '''
        INSERT INTO habit_schedule_versions
          (id, habit_id, kind, weekdays_mask, weekly_target_days,
           daily_target_value_milli, effective_from, effective_until,
           created_at_utc)
        VALUES ('   ', 'habit-1', 'weekdays', 1, 1, 1000,
                '2026-08-02', NULL, 1)
      ''',
        '''
        INSERT INTO habit_schedule_versions
          (id, habit_id, kind, weekdays_mask, weekly_target_days,
           daily_target_value_milli, effective_from, effective_until,
           created_at_utc)
        VALUES ('s-negative-time', 'habit-1', 'weekdays', 1, 1, 1000,
                '2026-08-02', NULL, -1)
      ''',
        '''
        INSERT INTO habit_records
          (habit_id, business_date, value_milli, is_complete, timezone_id,
           utc_offset_minutes, created_at_utc, updated_at_utc, write_source)
        VALUES ('habit-1', '2026-8-01', 0, 0, 'Asia/Shanghai',
                480, 1, 1, 'app')
      ''',
        '''
        INSERT INTO habit_records
          (habit_id, business_date, value_milli, is_complete, timezone_id,
           utc_offset_minutes, created_at_utc, updated_at_utc, write_source)
        VALUES ('habit-1', '2026-08-01', -1, 0, 'Asia/Shanghai',
                480, 1, 1, 'app')
      ''',
        '''
        INSERT INTO habit_records
          (habit_id, business_date, value_milli, is_complete, timezone_id,
           utc_offset_minutes, created_at_utc, updated_at_utc, write_source)
        VALUES ('habit-1', '2026-08-01', 0, 2, 'Asia/Shanghai',
                480, 1, 1, 'app')
      ''',
        '''
        INSERT INTO habit_records
          (habit_id, business_date, value_milli, is_complete, timezone_id,
           utc_offset_minutes, created_at_utc, updated_at_utc, write_source)
        VALUES ('habit-1', '2026-08-01', 0, 0, 'Asia/Shanghai',
                900, 1, 1, 'app')
      ''',
        '''
        INSERT INTO habit_records
          (habit_id, business_date, value_milli, is_complete, timezone_id,
           utc_offset_minutes, created_at_utc, updated_at_utc, write_source)
        VALUES ('habit-1', '2026-08-01', 0, 0, 'Asia/Shanghai',
                480, 1, 1, 'sync')
      ''',
        '''
        INSERT INTO habit_records
          (habit_id, business_date, value_milli, is_complete, timezone_id,
           utc_offset_minutes, created_at_utc, updated_at_utc, write_source)
        VALUES ('habit-1', '2026-08-01', 0, 0, '   ',
                480, 1, 1, 'app')
      ''',
        '''
        INSERT INTO habit_records
          (habit_id, business_date, value_milli, is_complete, timezone_id,
           utc_offset_minutes, created_at_utc, updated_at_utc, write_source)
        VALUES ('habit-1', '2026-08-01', 0, 0, 'Asia/Shanghai',
                480, -1, 1, 'app')
      ''',
        '''
        INSERT INTO habit_records
          (habit_id, business_date, value_milli, is_complete, timezone_id,
           utc_offset_minutes, created_at_utc, updated_at_utc, write_source)
        VALUES ('habit-1', '2026-08-01', 0, 0, 'Asia/Shanghai',
                480, 2, 1, 'app')
      ''',
        '''
        INSERT INTO habit_pauses
          (id, habit_id, starts_on, ends_on, created_at_utc)
        VALUES ('p1', 'habit-1', '2026-08-02', '2026-08-01', 1)
      ''',
        '''
        INSERT INTO habit_pauses
          (id, habit_id, starts_on, ends_on, created_at_utc)
        VALUES ('   ', 'habit-1', '2026-08-01', NULL, 1)
      ''',
        '''
        INSERT INTO habit_pauses
          (id, habit_id, starts_on, ends_on, created_at_utc)
        VALUES ('p-negative-time', 'habit-1', '2026-08-01', NULL, -1)
      ''',
        '''
        INSERT INTO app_settings ("key", value_json, updated_at_utc)
        VALUES ('unplanned_key', 'null', 1)
      ''',
        '''
        INSERT INTO app_settings ("key", value_json, updated_at_utc)
        VALUES ('theme_mode', '"system"', -1)
      ''',
        '''
        INSERT INTO widget_bindings
          (platform_widget_id, kind, habit_id, size_class, updated_at_utc)
        VALUES (1, 'today_list', 'habit-1', 'small', 1)
      ''',
        '''
        INSERT INTO widget_bindings
          (platform_widget_id, kind, habit_id, size_class, updated_at_utc)
        VALUES (2, 'single_habit', NULL, 'small', 1)
      ''',
        '''
        INSERT INTO widget_bindings
          (platform_widget_id, kind, habit_id, size_class, updated_at_utc)
        VALUES (3, 'unknown', NULL, 'small', 1)
      ''',
        '''
        INSERT INTO widget_bindings
          (platform_widget_id, kind, habit_id, size_class, updated_at_utc)
        VALUES (4, 'today_list', NULL, '   ', 1)
      ''',
        '''
        INSERT INTO widget_bindings
          (platform_widget_id, kind, habit_id, size_class, updated_at_utc)
        VALUES (5, 'today_list', NULL, 'small', -1)
      ''',
      ];

      for (final statement in invalidStatements) {
        await expectLater(
          database.customStatement(statement),
          throwsA(anything),
          reason: statement,
        );
      }
    },
  );

  test(
    'rejects impossible calendar dates in every business-date field',
    () async {
      await _insertHabit(database);

      final invalidDateStatements = <String>[
        _habitSql(id: 'bad-month', startsOn: '2026-99-99'),
        _habitSql(id: 'bad-day', startsOn: '2026-02-30'),
        '''
        INSERT INTO habit_schedule_versions
          (id, habit_id, kind, weekdays_mask, weekly_target_days,
           daily_target_value_milli, effective_from, effective_until,
           created_at_utc)
        VALUES ('s-date-from', 'habit-1', 'weekdays', 1, 1, 1000,
                '2026-02-30', NULL, 1)
      ''',
        '''
        INSERT INTO habit_schedule_versions
          (id, habit_id, kind, weekdays_mask, weekly_target_days,
           daily_target_value_milli, effective_from, effective_until,
           created_at_utc)
        VALUES ('s-date-until', 'habit-1', 'weekdays', 1, 1, 1000,
                '2026-02-01', '2026-99-99', 1)
      ''',
        '''
        INSERT INTO habit_schedule_versions
          (id, habit_id, kind, weekdays_mask, weekly_target_days,
           daily_target_value_milli, effective_from, effective_until,
           created_at_utc)
        VALUES ('s-quota-date', 'habit-1', 'weekly_quota', 0, 1, 1000,
                '2026-99-99', NULL, 1)
      ''',
        '''
        INSERT INTO habit_records
          (habit_id, business_date, value_milli, is_complete, timezone_id,
           utc_offset_minutes, created_at_utc, updated_at_utc, write_source)
        VALUES ('habit-1', '2026-02-30', 0, 0, 'Asia/Shanghai',
                480, 1, 1, 'app')
      ''',
        '''
        INSERT INTO habit_record_operations
          (operation_id, habit_id, business_date, operation_type, operand_milli,
           applied_at_utc, write_source)
        VALUES ('op-date', 'habit-1', '2026-99-99', 'toggle', 1000, 1, 'app')
      ''',
        '''
        INSERT INTO habit_pauses
          (id, habit_id, starts_on, ends_on, created_at_utc)
        VALUES ('p-date-start', 'habit-1', '2026-02-30', NULL, 1)
      ''',
        '''
        INSERT INTO habit_pauses
          (id, habit_id, starts_on, ends_on, created_at_utc)
        VALUES ('p-date-end', 'habit-1', '2026-02-01', '2026-99-99', 1)
      ''',
      ];

      for (final statement in invalidDateStatements) {
        await expectLater(
          database.customStatement(statement),
          throwsA(anything),
          reason: statement,
        );
      }
    },
  );

  test('rejects an otherwise-valid weekly quota starting off Monday', () async {
    await _insertHabit(database);

    await expectLater(
      database.customStatement('''
        INSERT INTO habit_schedule_versions
          (id, habit_id, kind, weekdays_mask, weekly_target_days,
           daily_target_value_milli, effective_from, effective_until,
           created_at_utc)
        VALUES ('quota-tuesday', 'habit-1', 'weekly_quota', 0, 1, 1000,
                '2026-08-04', NULL, 1)
      '''),
      throwsA(anything),
    );
  });

  test('enforces the JSON schema associated with each setting key', () async {
    final validSettings = <String, String>{
      'theme_mode': '"system"',
      'language': '"zh"',
      'rollover_minute': '1439',
      'notification_privacy': 'true',
      'follow_up_default': '{"enabled":true,"interval_minutes":15,"count":3}',
    };
    for (final entry in validSettings.entries) {
      await _upsertSetting(database, entry.key, entry.value);
    }

    final invalidSettings = <String, List<String>>{
      'theme_mode': ['not-json', '"sepia"', 'true'],
      'language': ['"en"', 'null'],
      'rollover_minute': ['-1', '1440', '"0"', '1.5'],
      'notification_privacy': ['0', '"true"', 'null'],
      'follow_up_default': [
        '{"enabled":true,"interval_minutes":15}',
        '{"enabled":1,"interval_minutes":15,"count":1}',
        '{"enabled":true,"interval_minutes":0,"count":1}',
        '{"enabled":true,"interval_minutes":15,"count":4}',
        '{"enabled":true,"interval_minutes":15,"count":1,"extra":0}',
      ],
    };

    for (final entry in invalidSettings.entries) {
      for (final valueJson in entry.value) {
        await expectLater(
          _upsertSetting(database, entry.key, valueJson),
          throwsA(anything),
          reason: '${entry.key}: $valueJson',
        );
      }
    }
  });

  test('requires an explicit positive Android Int widget id', () async {
    for (final statement in <String>[
      '''
        INSERT INTO widget_bindings
          (kind, habit_id, size_class, updated_at_utc)
        VALUES ('today_list', NULL, 'small', 1)
      ''',
      '''
        INSERT INTO widget_bindings
          (platform_widget_id, kind, habit_id, size_class, updated_at_utc)
        VALUES (0, 'today_list', NULL, 'small', 1)
      ''',
      '''
        INSERT INTO widget_bindings
          (platform_widget_id, kind, habit_id, size_class, updated_at_utc)
        VALUES (2147483648, 'today_list', NULL, 'small', 1)
      ''',
    ]) {
      await expectLater(
        database.customStatement(statement),
        throwsA(anything),
        reason: statement,
      );
    }

    for (final widgetId in <int>[1, 42, 2147483647]) {
      await database.customStatement('''
        INSERT INTO widget_bindings
          (platform_widget_id, kind, habit_id, size_class, updated_at_utc)
        VALUES ($widgetId, 'today_list', NULL, 'small', 1)
      ''');
    }
    expect(await _rowCount(database, 'widget_bindings'), 3);
  });

  test(
    'enforces operation receipt contract and operation idempotency key',
    () async {
      await _insertHabit(database);

      await database.customStatement('''
      INSERT INTO habit_record_operations
        (operation_id, habit_id, business_date, operation_type, operand_milli,
         applied_at_utc, write_source)
      VALUES ('op-1', 'habit-1', '2026-08-01', 'toggle', 1000, 1, 'app')
    ''');

      for (final statement in <String>[
        '''
        INSERT INTO habit_record_operations
          (operation_id, habit_id, business_date, operation_type, operand_milli,
           applied_at_utc, write_source)
        VALUES ('op-1', 'habit-1', '2026-08-01', 'toggle', 1000, 1, 'app')
      ''',
        '''
        INSERT INTO habit_record_operations
          (operation_id, habit_id, business_date, operation_type, operand_milli,
           applied_at_utc, write_source)
        VALUES ('op-2', 'habit-1', '2026-08-01', 'toggle', 1, 1, 'app')
      ''',
        '''
        INSERT INTO habit_record_operations
          (operation_id, habit_id, business_date, operation_type, operand_milli,
           applied_at_utc, write_source)
        VALUES ('op-3', 'habit-1', '2026-08-01', 'increment', 0, 1, 'widget')
      ''',
        '''
        INSERT INTO habit_record_operations
          (operation_id, habit_id, business_date, operation_type, operand_milli,
           applied_at_utc, write_source)
        VALUES ('op-4', 'habit-1', '2026-08-01', 'decrement', 1, 1, 'app')
      ''',
        '''
        INSERT INTO habit_record_operations
          (operation_id, habit_id, business_date, operation_type, operand_milli,
           applied_at_utc, write_source)
        VALUES ('op-5', 'habit-1', '2026-08-01', 'increment', 1, 1, 'import')
      ''',
      ]) {
        await expectLater(
          database.customStatement(statement),
          throwsA(anything),
        );
      }
    },
  );

  test('deleting a habit cascades to every habit-owned table', () async {
    await _insertHabit(database);
    await database.customStatement('''
      INSERT INTO habit_schedule_versions
        (id, habit_id, kind, weekdays_mask, weekly_target_days,
         daily_target_value_milli, effective_from, effective_until,
         created_at_utc)
      VALUES ('s1', 'habit-1', 'weekdays', 1, 1, 1000,
              '2026-08-01', NULL, 1)
    ''');
    await database.customStatement('''
      INSERT INTO habit_records
        (habit_id, business_date, value_milli, is_complete, timezone_id,
         utc_offset_minutes, created_at_utc, updated_at_utc, write_source)
      VALUES ('habit-1', '2026-08-01', 1000, 1, 'Asia/Shanghai',
              480, 1, 1, 'widget')
    ''');
    await database.customStatement('''
      INSERT INTO habit_record_operations
        (operation_id, habit_id, business_date, operation_type, operand_milli,
         applied_at_utc, write_source)
      VALUES ('op-1', 'habit-1', '2026-08-01', 'increment', 1000, 1, 'widget')
    ''');
    await database.customStatement('''
      INSERT INTO habit_pauses
        (id, habit_id, starts_on, ends_on, created_at_utc)
      VALUES ('p1', 'habit-1', '2026-08-02', NULL, 1)
    ''');
    await database.customStatement('''
      INSERT INTO widget_bindings
        (platform_widget_id, kind, habit_id, size_class, updated_at_utc)
      VALUES (1, 'single_habit', 'habit-1', 'small', 1)
    ''');
    await database.customStatement('''
      INSERT INTO widget_bindings
        (platform_widget_id, kind, habit_id, size_class, updated_at_utc)
      VALUES (2, 'today_list', NULL, 'large', 1)
    ''');

    await database.customStatement("DELETE FROM habits WHERE id = 'habit-1'");

    for (final table in {
      'habit_schedule_versions',
      'habit_records',
      'habit_record_operations',
      'habit_pauses',
    }) {
      expect(await _rowCount(database, table), 0, reason: table);
    }
    expect(await _rowCount(database, 'widget_bindings'), 1);
  });

  test(
    'initializes v2 metadata and all M3 settings without overwriting values',
    () async {
      expect(await _rowCount(database, 'schema_metadata'), 1);
      final metadata = await database
          .customSelect('SELECT * FROM schema_metadata')
          .getSingle();
      expect(metadata.read<int>('singleton_id'), 1);
      expect(metadata.read<int>('schema_version'), 2);
      expect(metadata.read<int>('minimum_reader_version'), 1);
      expect(metadata.read<int>('migrated_at_utc'), greaterThan(0));

      final settings = await database
          .customSelect(
            'SELECT "key", value_json FROM app_settings ORDER BY "key"',
          )
          .get();
      expect(
        {
          for (final setting in settings)
            setting.read<String>('key'): setting.read<String>('value_json'),
        },
        {
          'onboarding_complete': 'false',
          'rollover_minute': '0',
          'theme_mode': '"system"',
        },
      );

      await database.customStatement('''
        UPDATE app_settings
        SET value_json = 'true', updated_at_utc = 2
        WHERE "key" = 'onboarding_complete'
      ''');
      await database.customSelect('SELECT 1').getSingle();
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

      await expectLater(
        database.customStatement('''
        INSERT INTO schema_metadata
          (singleton_id, schema_version, minimum_reader_version,
           migrated_at_utc)
        VALUES (2, 2, 1, 1)
      '''),
        throwsA(anything),
      );
      await expectLater(
        database.customStatement('''
        INSERT INTO schema_metadata
          (singleton_id, schema_version, minimum_reader_version,
           migrated_at_utc)
        VALUES (1, 2, 1, 1)
      '''),
        throwsA(anything),
      );
    },
  );

  test('app settings enforce strict JSON and onboarding booleans', () async {
    await _upsertSetting(database, 'onboarding_complete', 'true');
    await _upsertSetting(database, 'onboarding_complete', 'false');

    for (final value in ['not-json', '0', '1', 'null', '"false"']) {
      await expectLater(
        _upsertSetting(database, 'onboarding_complete', value),
        throwsA(anything),
        reason: value,
      );
    }
    await expectLater(
      _upsertSetting(database, 'unknown_key', 'false'),
      throwsA(anything),
    );
    await expectLater(
      _upsertSetting(database, 'theme_mode', 'not-json'),
      throwsA(anything),
    );
  });

  test('schema v2 metadata rejects every non-v2 schema version', () async {
    for (final version in [1, 3]) {
      await expectLater(
        database.customStatement(
          'UPDATE schema_metadata SET schema_version = ? '
          'WHERE singleton_id = 1',
          [version],
        ),
        throwsA(anything),
        reason: 'schema_version=$version',
      );
    }
  });
}

Future<Set<String>> _columnNames(AppDatabase database, String table) async {
  final rows = await database.customSelect('PRAGMA table_info("$table")').get();
  return rows.map((row) => row.read<String>('name')).toSet();
}

Future<List<String>> _primaryKey(AppDatabase database, String table) async {
  final rows = await database.customSelect('PRAGMA table_info("$table")').get();
  final primaryKeyColumns =
      rows.where((row) => row.read<int>('pk') > 0).toList()
        ..sort((a, b) => a.read<int>('pk').compareTo(b.read<int>('pk')));
  return primaryKeyColumns.map((row) => row.read<String>('name')).toList();
}

Future<Set<String>> _indexNames(AppDatabase database) async {
  final rows = await database
      .customSelect("SELECT name FROM sqlite_master WHERE type = 'index'")
      .get();
  return rows.map((row) => row.read<String>('name')).toSet();
}

Future<int> _rowCount(AppDatabase database, String table) async {
  final row = await database
      .customSelect('SELECT COUNT(*) AS count FROM "$table"')
      .getSingle();
  return row.read<int>('count');
}

Future<void> _insertHabit(AppDatabase database) {
  return database.customStatement(_habitSql(id: 'habit-1'));
}

Future<void> _upsertSetting(
  AppDatabase database,
  String key,
  String valueJson,
) {
  return database.customStatement(
    '''
      INSERT OR REPLACE INTO app_settings ("key", value_json, updated_at_utc)
      VALUES (?, ?, 1)
    ''',
    [key, valueJson],
  );
}

String _habitSql({
  required String id,
  String name = 'Read',
  String recordType = 'boolean',
  String unit = 'times',
  int targetValueMilli = 1000,
  int widgetStepMilli = 1000,
  String colorToken = 'blue',
  int sortOrder = 0,
  String status = 'active',
  String startsOn = '2026-07-31',
  int createdAtUtc = 1,
  int updatedAtUtc = 1,
}) {
  return '''
    INSERT INTO habits
      (id, name, record_type, unit, target_value_milli, widget_step_milli,
       color_token, sort_order, status, starts_on, created_at_utc,
       updated_at_utc)
    VALUES ('$id', '$name', '$recordType', '$unit', $targetValueMilli,
            $widgetStepMilli, '$colorToken', $sortOrder, '$status', '$startsOn',
            $createdAtUtc, $updatedAtUtc)
  ''';
}
