import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/database/reminder_database_triggers.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  test('creates the complete schema v5 contract', () async {
    expect(database.schemaVersion, 5);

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
      'habit_reminder_configs',
      'habit_reminder_times',
      'scheduled_notifications',
      'notification_cancellation_debts',
      'reminder_runtime_state',
      'anniversaries',
      'anniversary_reminders',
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
    expect(await _columnNames(database, 'habit_reminder_configs'), {
      'habit_id',
      'enabled',
      'follow_up_count',
      'follow_up_interval_minutes',
      'created_at_utc',
      'updated_at_utc',
    });
    expect(await _columnNames(database, 'habit_reminder_times'), {
      'id',
      'habit_id',
      'minute_of_day',
      'created_at_utc',
      'updated_at_utc',
    });
    expect(await _columnNames(database, 'scheduled_notifications'), {
      'id',
      'owner_type',
      'owner_id',
      'source_time_id',
      'business_date',
      'fire_at_utc',
      'expires_at_utc',
      'kind',
      'sequence',
      'status',
      'schedule_revision',
      'terminal_reason',
      'scheduled_mode',
      'payload_version',
      'payload',
      'updated_at_utc',
    });
    expect(await _columnNames(database, 'notification_cancellation_debts'), {
      'stable_id',
      'schedule_revision',
      'created_at_utc',
      'updated_at_utc',
    });
    expect(await _columnNames(database, 'reminder_runtime_state'), {
      'singleton_id',
      'last_reconciled_at_utc',
      'last_result',
      'last_error_code',
      'last_recovery_event',
      'last_recovery_at_utc',
      'scheduled_count',
      'retry_count',
      'capacity_waiting_count',
      'payload_version',
      'requested_generation',
      'completed_generation',
    });
    expect(await _columnNames(database, 'anniversaries'), {
      'id',
      'name',
      'calendar_type',
      'year',
      'month',
      'day',
      'is_leap_month',
      'repeat_yearly',
      'color_token',
      'sort_order',
      'status',
      'created_at_utc',
      'updated_at_utc',
    });
    expect(await _columnNames(database, 'anniversary_reminders'), {
      'id',
      'anniversary_id',
      'days_before',
      'minute_of_day',
      'enabled',
      'created_at_utc',
      'updated_at_utc',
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
    expect(await _primaryKey(database, 'notification_cancellation_debts'), [
      'stable_id',
      'schedule_revision',
    ]);
    expect(await _primaryKey(database, 'anniversaries'), ['id']);
    expect(await _primaryKey(database, 'anniversary_reminders'), ['id']);

    expect(
      await _indexNames(database),
      containsAll({
        'idx_habit_records_business_date',
        'idx_habit_record_operations_habit_date',
        'idx_habit_schedule_versions_habit_effective_from',
        'idx_habit_pauses_habit_starts_on',
        'idx_habit_reminder_times_habit_minute',
        'idx_scheduled_notifications_owner',
        'idx_scheduled_notifications_status_fire',
        'idx_scheduled_notifications_source_fire',
        'idx_scheduled_notifications_due_projection',
        'idx_anniversaries_status_sort',
        'idx_anniversary_reminders_anniversary_time',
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
      'anniversary_reminders',
    }) {
      final foreignKeys = await database
          .customSelect('PRAGMA foreign_key_list("$table")')
          .get();
      expect(foreignKeys, isNotEmpty, reason: '$table must reference habits');
      for (final row in foreignKeys) {
        expect(
          row.read<String>('table'),
          table == 'anniversary_reminders' ? 'anniversaries' : 'habits',
        );
        expect(row.read<String>('on_delete').toUpperCase(), 'CASCADE');
      }
    }
  });

  test(
    'enforces anniversary v4 checks, capacity, uniqueness, and cascade',
    () async {
      Future<void> insertAnniversary({
        String id = 'anniversary-1',
        String name = 'Fixture anniversary',
        String calendarType = 'gregorian',
        int? year = 2024,
        int month = 2,
        int day = 29,
        int isLeapMonth = 0,
        int repeatYearly = 1,
        String colorToken = 'rose',
      }) {
        return database.customStatement(
          '''
          INSERT INTO anniversaries
            (id, name, calendar_type, year, month, day, is_leap_month,
             repeat_yearly, color_token, sort_order, status,
             created_at_utc, updated_at_utc)
          VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 0, 'active', 1, 1)
        ''',
          [
            id,
            name,
            calendarType,
            year,
            month,
            day,
            isLeapMonth,
            repeatYearly,
            colorToken,
          ],
        );
      }

      await insertAnniversary();
      for (final invalid in <Future<void> Function()>[
        () => insertAnniversary(id: 'blank-name', name: '   '),
        () => insertAnniversary(id: 'gregorian-leap', isLeapMonth: 1),
        () =>
            insertAnniversary(id: 'once-no-year', year: null, repeatYearly: 0),
        () => insertAnniversary(
          id: 'bad-gregorian-date',
          year: 2023,
          month: 2,
          day: 29,
        ),
        () => insertAnniversary(id: 'bad-color', colorToken: 'unknown'),
      ]) {
        await expectLater(invalid(), throwsA(anything));
      }

      for (var index = 0; index < 5; index += 1) {
        await database.customStatement(
          '''
          INSERT INTO anniversary_reminders
            (id, anniversary_id, days_before, minute_of_day, enabled,
             created_at_utc, updated_at_utc)
          VALUES (?, 'anniversary-1', ?, 480, 1, 1, 1)
        ''',
          ['reminder-$index', index],
        );
      }
      await expectLater(
        database.customStatement('''
        INSERT INTO anniversary_reminders
          (id, anniversary_id, days_before, minute_of_day, enabled,
           created_at_utc, updated_at_utc)
        VALUES ('reminder-six', 'anniversary-1', 6, 480, 1, 1, 1)
      '''),
        throwsA(anything),
      );
      await expectLater(
        database.customStatement('''
        INSERT INTO anniversary_reminders
          (id, anniversary_id, days_before, minute_of_day, enabled,
           created_at_utc, updated_at_utc)
        VALUES ('reminder-duplicate', 'anniversary-1', 0, 480, 0, 1, 1)
      '''),
        throwsA(anything),
      );

      await database.customStatement(
        "DELETE FROM anniversaries WHERE id = 'anniversary-1'",
      );
      expect(await _rowCount(database, 'anniversary_reminders'), 0);
    },
  );

  test('schema v4 fixture contains every live custom trigger', () async {
    final liveTriggers = await _liveTriggerSql(database);
    final fixture = sqlite.sqlite3.open(
      'test/fixtures/database/schema_v4.sqlite',
    );
    try {
      final fixtureTriggers = {
        for (final row in fixture.select(
          "SELECT name, sql FROM sqlite_master WHERE type = 'trigger' "
          'ORDER BY name',
        ))
          row['name']! as String: _normalizeSql(row['sql']! as String),
      };
      expect(liveTriggers, isNotEmpty);
      expect(fixtureTriggers, liveTriggers);
    } finally {
      fixture.close();
    }
  });

  test(
    'enforces reminder table checks and reminder-time upper bound',
    () async {
      await _insertHabit(database);
      await database.customStatement('''
      INSERT INTO habit_reminder_configs
        (habit_id, enabled, follow_up_count, follow_up_interval_minutes,
         created_at_utc, updated_at_utc)
      VALUES ('habit-1', 1, 2, 30, 1, 1)
    ''');
      for (var index = 0; index < 3; index++) {
        await database.customStatement('''
        INSERT INTO habit_reminder_times
          (id, habit_id, minute_of_day, created_at_utc, updated_at_utc)
        VALUES ('time-$index', 'habit-1', ${480 + index}, 1, 1)
      ''');
      }
      await expectLater(
        database.customStatement('''
        INSERT INTO habit_reminder_times
          (id, habit_id, minute_of_day, created_at_utc, updated_at_utc)
        VALUES ('time-4', 'habit-1', 600, 1, 1)
      '''),
        throwsA(anything),
      );

      final invalidNotifications = <String>[
        _scheduledNotificationSql(id: 'bad-expiry', expiresAtUtc: 100),
        _scheduledNotificationSql(id: 'bad-revision', scheduleRevision: 0),
        _scheduledNotificationSql(
          id: 'bad-reason',
          status: 'scheduled',
          scheduledMode: 'ordinary',
          terminalReason: 'stale',
        ),
        _scheduledNotificationSql(
          id: 'bad-mode',
          status: 'scheduled',
          scheduledMode: null,
        ),
        _scheduledNotificationSql(
          id: 'bad-suppression',
          status: 'suppressed',
          terminalReason: null,
        ),
      ];
      for (final statement in invalidNotifications) {
        await expectLater(
          database.customStatement(statement),
          throwsA(anything),
        );
      }
    },
  );

  test('runtime error codes use the frozen closed diagnostic set', () async {
    for (final code in [
      'reconcile_retry',
      'permission_blocked',
      'channel_blocked',
      'payload_invalid',
      'capacity_waiting',
    ]) {
      await database.customStatement(
        'UPDATE reminder_runtime_state SET last_error_code = ? '
        'WHERE singleton_id = 1',
        [code],
      );
    }

    for (final code in [
      'alarm.blocked-1',
      'CHANNEL_ERROR',
      'retry_2',
      'has space',
      'has\nnewline',
      '自由文本',
      '',
    ]) {
      await expectLater(
        database.customStatement(
          'UPDATE reminder_runtime_state SET last_error_code = ? '
          'WHERE singleton_id = 1',
          [code],
        ),
        throwsA(anything),
        reason: code,
      );
    }
  });

  test(
    'runtime completion preserves trigger-owned requested generation',
    () async {
      await database.customStatement('''
      UPDATE app_settings
      SET value_json = '1', updated_at_utc = updated_at_utc + 1
      WHERE "key" = 'rollover_minute'
    ''');
      final generation = await _requestedGeneration(database);
      final completedBefore = await _completedGeneration(database);

      await database.customStatement('''
      UPDATE app_settings
      SET value_json = '2', updated_at_utc = updated_at_utc + 1
      WHERE "key" = 'rollover_minute'
    ''');
      await database.customStatement(
        '''
      UPDATE reminder_runtime_state
      SET completed_generation = ?, last_result = 'success'
      WHERE singleton_id = 1
        AND requested_generation >= ?
        AND completed_generation = ?
        AND completed_generation < ?
      ''',
        [generation, generation, completedBefore, generation],
      );
      expect(await _sqliteChanges(database), 1);
      expect(await _requestedGeneration(database), generation + 1);
      expect(await _completedGeneration(database), generation);

      await database.customStatement(
        '''
      UPDATE reminder_runtime_state
      SET completed_generation = ?, last_result = 'success'
      WHERE singleton_id = 1
        AND requested_generation >= ?
        AND completed_generation = ?
        AND completed_generation < ?
      ''',
        [generation, generation, completedBefore, generation],
      );
      expect(await _sqliteChanges(database), 0);
      expect(
        await _requestedGeneration(database),
        greaterThan(await _completedGeneration(database)),
      );
    },
  );

  test(
    'runtime completion is bound to one monotonic processed generation',
    () async {
      for (var generation = 0; generation < 5; generation++) {
        await database.customStatement('''
        UPDATE app_settings
        SET updated_at_utc = updated_at_utc + 1
        WHERE "key" = 'rollover_minute'
      ''');
      }
      await database.customStatement('''
      UPDATE reminder_runtime_state
      SET completed_generation = 2
      WHERE singleton_id = 1
    ''');

      Future<int> complete({
        required int processedGeneration,
        required int expectedCompletedGeneration,
      }) async {
        await database.customStatement(
          '''
        UPDATE reminder_runtime_state
        SET completed_generation = ?, last_result = 'success'
        WHERE singleton_id = 1
          AND requested_generation >= ?
          AND completed_generation = ?
          AND completed_generation < ?
        ''',
          [
            processedGeneration,
            processedGeneration,
            expectedCompletedGeneration,
            processedGeneration,
          ],
        );
        return _sqliteChanges(database);
      }

      expect(
        await complete(processedGeneration: 2, expectedCompletedGeneration: 2),
        0,
      );
      expect(
        await complete(processedGeneration: 4, expectedCompletedGeneration: 2),
        1,
      );
      expect(await _completedGeneration(database), 4);
      expect(
        await complete(processedGeneration: 5, expectedCompletedGeneration: 2),
        0,
      );
      expect(
        await complete(processedGeneration: 5, expectedCompletedGeneration: 4),
        1,
      );
      expect(await _completedGeneration(database), 5);
    },
  );

  test('trigger DDL exposes a deterministic clock injection point', () {
    final statements = buildReminderDatabaseTriggerStatements(
      nowMillisecondsExpression: '1234',
    );
    final invalidationStatements = statements.where(
      (statement) => statement.contains('UPDATE scheduled_notifications'),
    );
    expect(invalidationStatements, isNotEmpty);
    for (final statement in invalidationStatements) {
      expect(statement, contains('fire_at_utc > (1234)'));
      expect(statement, isNot(contains("strftime('%s', 'now')")));
    }
  });

  for (final family in _triggerFamilyMatrix) {
    for (final operation in ['insert', 'update', 'delete']) {
      test(
        '${family.name} $operation trigger has scoped invalidation',
        () async {
          await _installReminderTriggersWithClock(database, 1000);
          await _insertHabit(database);
          await database.customStatement(_habitSql(id: 'habit-2'));
          if (operation != 'insert') {
            await database.customStatement(family.insertSql);
          }
          for (final projection in family.projections) {
            await database.customStatement(
              _scheduledNotificationSql(
                id: projection.id,
                ownerId: projection.ownerId,
                sourceTimeId: projection.sourceTimeId,
                businessDate: projection.businessDate,
                fireAtUtc: 1001,
                expiresAtUtc: 2000,
                status: 'scheduled',
                scheduledMode: 'ordinary',
              ),
            );
          }
          final generationBefore = await _requestedGeneration(database);

          await database.customStatement(switch (operation) {
            'insert' => family.insertSql,
            'update' => family.updateSql,
            'delete' => family.deleteSql,
            _ => throw StateError('Unknown matrix operation: $operation'),
          });

          expect(await _statusesById(database), {
            for (final projection in family.projections)
              projection.id:
                  (operation == 'update'
                          ? family.updateCancelledIds
                          : family.insertDeleteCancelledIds)
                      .contains(projection.id)
                  ? 'cancel_pending'
                  : 'scheduled',
          });
          expect(await _requestedGeneration(database), generationBefore + 1);
        },
      );
    }
  }

  test('habit deletion preserves scheduled cancellation identity', () async {
    await _insertHabit(database);
    await database.customStatement(_triggerFamilyMatrix[0].insertSql);
    await database.customStatement(_triggerFamilyMatrix[1].insertSql);
    await database.customStatement(_triggerFamilyMatrix[2].insertSql);
    await database.customStatement('''
      INSERT INTO habit_reminder_configs
        (habit_id, enabled, follow_up_count, follow_up_interval_minutes,
         created_at_utc, updated_at_utc)
      VALUES ('habit-1', 1, 2, 30, 1, 1)
    ''');
    await database.customStatement('''
      INSERT INTO habit_reminder_times
        (id, habit_id, minute_of_day, created_at_utc, updated_at_utc)
      VALUES ('time-1', 'habit-1', 480, 1, 1)
    ''');
    await database.customStatement(
      _scheduledNotificationSql(
        id: 'scheduled-1',
        status: 'scheduled',
        scheduledMode: 'ordinary',
      ),
    );

    final generationBefore = await _requestedGeneration(database);
    await database.customStatement("DELETE FROM habits WHERE id = 'habit-1'");

    expect(await _rowCount(database, 'habit_reminder_configs'), 0);
    expect(await _rowCount(database, 'habit_reminder_times'), 0);
    final retained = await database
        .customSelect(
          "SELECT owner_id, source_time_id, status FROM scheduled_notifications "
          "WHERE id = 'scheduled-1'",
        )
        .getSingle();
    expect(retained.read<String>('owner_id'), 'habit-1');
    expect(retained.read<String>('source_time_id'), 'time-1');
    expect(retained.read<String>('status'), 'cancel_pending');
    expect(await _requestedGeneration(database), generationBefore + 1);
  });

  test('schedule changes invalidate only their effective date range', () async {
    await _insertHabit(database);
    await _insertScopedScheduledRows(database);
    final generationBefore = await _requestedGeneration(database);

    await database.customStatement('''
      INSERT INTO habit_schedule_versions
        (id, habit_id, kind, weekdays_mask, weekly_target_days,
         daily_target_value_milli, effective_from, effective_until,
         created_at_utc)
      VALUES ('schedule-scope', 'habit-1', 'weekdays', 127, 7, 1000,
              '2026-08-04', '2026-08-07', 1)
    ''');

    expect(await _statusesById(database), {
      'scheduled-before': 'scheduled',
      'scheduled-inside': 'cancel_pending',
      'scheduled-after': 'scheduled',
      'scheduled-past-fire': 'scheduled',
    });
    expect(await _requestedGeneration(database), generationBefore + 1);
  });

  test('pause changes invalidate only their inclusive date range', () async {
    await _insertHabit(database);
    await _insertScopedScheduledRows(database);
    final generationBefore = await _requestedGeneration(database);

    await database.customStatement('''
      INSERT INTO habit_pauses
        (id, habit_id, starts_on, ends_on, created_at_utc)
      VALUES ('pause-scope', 'habit-1', '2026-08-04', '2026-08-06', 1)
    ''');

    expect(await _statusesById(database), {
      'scheduled-before': 'scheduled',
      'scheduled-inside': 'cancel_pending',
      'scheduled-after': 'scheduled',
      'scheduled-past-fire': 'scheduled',
    });
    expect(await _requestedGeneration(database), generationBefore + 1);
  });

  test('record changes invalidate only the matching business date', () async {
    await _insertHabit(database);
    await _insertScopedScheduledRows(database);
    final generationBefore = await _requestedGeneration(database);

    await database.customStatement('''
      INSERT INTO habit_records
        (habit_id, business_date, value_milli, is_complete, timezone_id,
         utc_offset_minutes, created_at_utc, updated_at_utc, write_source)
      VALUES ('habit-1', '2026-08-05', 1000, 1, 'Etc/UTC', 0, 1, 1, 'app')
    ''');

    expect(await _statusesById(database), {
      'scheduled-before': 'scheduled',
      'scheduled-inside': 'cancel_pending',
      'scheduled-after': 'scheduled',
      'scheduled-past-fire': 'scheduled',
    });
    expect(await _requestedGeneration(database), generationBefore + 1);
  });

  test('reminder-config changes invalidate only the matching owner', () async {
    await _insertHabit(database);
    await database.customStatement(_habitSql(id: 'habit-2'));
    await database.customStatement(
      _scheduledNotificationSql(
        id: 'config-owner-1',
        ownerId: 'habit-1',
        status: 'scheduled',
        scheduledMode: 'ordinary',
      ),
    );
    await database.customStatement(
      _scheduledNotificationSql(
        id: 'config-owner-2',
        ownerId: 'habit-2',
        sourceTimeId: 'time-2',
        status: 'scheduled',
        scheduledMode: 'ordinary',
      ),
    );
    final generationBefore = await _requestedGeneration(database);

    await database.customStatement('''
      INSERT INTO habit_reminder_configs
        (habit_id, enabled, follow_up_count, follow_up_interval_minutes,
         created_at_utc, updated_at_utc)
      VALUES ('habit-1', 1, 2, 30, 1, 1)
    ''');

    expect(await _statusesById(database), {
      'config-owner-1': 'cancel_pending',
      'config-owner-2': 'scheduled',
    });
    expect(await _requestedGeneration(database), generationBefore + 1);
  });

  test('reminder-time changes invalidate only the matching source', () async {
    await _insertHabit(database);
    for (final entry in [('time-1', 480), ('time-2', 600)]) {
      await database.customStatement('''
        INSERT INTO habit_reminder_times
          (id, habit_id, minute_of_day, created_at_utc, updated_at_utc)
        VALUES ('${entry.$1}', 'habit-1', ${entry.$2}, 1, 1)
      ''');
    }
    await database.customStatement(
      _scheduledNotificationSql(
        id: 'source-1',
        sourceTimeId: 'time-1',
        businessDate: '2026-08-05',
        status: 'scheduled',
        scheduledMode: 'ordinary',
      ),
    );
    await database.customStatement(
      _scheduledNotificationSql(
        id: 'source-2',
        sourceTimeId: 'time-2',
        businessDate: '2026-08-05',
        status: 'scheduled',
        scheduledMode: 'ordinary',
      ),
    );
    final generationBefore = await _requestedGeneration(database);

    await database.customStatement('''
      UPDATE habit_reminder_times
      SET minute_of_day = 481, updated_at_utc = 2
      WHERE id = 'time-1'
    ''');

    expect(await _statusesById(database), {
      'source-1': 'cancel_pending',
      'source-2': 'scheduled',
    });
    expect(await _requestedGeneration(database), generationBefore + 1);
  });

  test(
    'schedule trigger respects current-second millisecond boundary',
    () async {
      await _insertHabit(database);
      await _expectFixedClockBoundary(
        database,
        mutation: () => database.customStatement('''
        INSERT INTO habit_schedule_versions
          (id, habit_id, kind, weekdays_mask, weekly_target_days,
           daily_target_value_milli, effective_from, effective_until,
           created_at_utc)
        VALUES ('schedule-ms', 'habit-1', 'weekdays', 127, 7, 1000,
                '2026-08-05', '2026-08-06', 1)
      '''),
      );
    },
  );

  test('pause trigger respects current-second millisecond boundary', () async {
    await _insertHabit(database);
    await _expectFixedClockBoundary(
      database,
      mutation: () => database.customStatement('''
        INSERT INTO habit_pauses
          (id, habit_id, starts_on, ends_on, created_at_utc)
        VALUES ('pause-ms', 'habit-1', '2026-08-05', '2026-08-05', 1)
      '''),
    );
  });

  test('record trigger respects current-second millisecond boundary', () async {
    await _insertHabit(database);
    await _expectFixedClockBoundary(
      database,
      mutation: () => database.customStatement('''
        INSERT INTO habit_records
          (habit_id, business_date, value_milli, is_complete, timezone_id,
           utc_offset_minutes, created_at_utc, updated_at_utc, write_source)
        VALUES ('habit-1', '2026-08-05', 1000, 1, 'Etc/UTC', 0, 1, 1, 'app')
      '''),
    );
  });

  test('config trigger respects current-second millisecond boundary', () async {
    await _insertHabit(database);
    await _expectFixedClockBoundary(
      database,
      mutation: () => database.customStatement('''
        INSERT INTO habit_reminder_configs
          (habit_id, enabled, follow_up_count, follow_up_interval_minutes,
           created_at_utc, updated_at_utc)
        VALUES ('habit-1', 1, 2, 30, 1, 1)
      '''),
    );
  });

  test('time trigger respects current-second millisecond boundary', () async {
    await _insertHabit(database);
    await _expectFixedClockBoundary(
      database,
      sourceTimeId: 'time-ms',
      mutation: () => database.customStatement('''
        INSERT INTO habit_reminder_times
          (id, habit_id, minute_of_day, created_at_utc, updated_at_utc)
        VALUES ('time-ms', 'habit-1', 480, 1, 1)
      '''),
    );
  });

  test('relevant settings invalidate scheduled projections', () async {
    await _insertHabit(database);
    await database.customStatement(
      _scheduledNotificationSql(
        id: 'scheduled-setting',
        status: 'scheduled',
        scheduledMode: 'exact',
      ),
    );
    final generationBefore = await _requestedGeneration(database);

    await database.customStatement('''
      UPDATE app_settings
      SET value_json = '60', updated_at_utc = updated_at_utc + 1
      WHERE "key" = 'rollover_minute'
    ''');

    expect(
      await database
          .customSelect(
            "SELECT status FROM scheduled_notifications "
            "WHERE id = 'scheduled-setting'",
          )
          .map((row) => row.read<String>('status'))
          .getSingle(),
      'cancel_pending',
    );
    expect(await _requestedGeneration(database), generationBefore + 1);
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
      'follow_up_default': '{"enabled":true,"interval_minutes":30,"count":3}',
      'reminder_precision_mode': '"exact_preferred"',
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
        '{"enabled":true,"interval_minutes":30}',
        '{"enabled":1,"interval_minutes":30,"count":1}',
        '{"enabled":true,"interval_minutes":0,"count":1}',
        '{"enabled":true,"interval_minutes":15,"count":1}',
        '{"enabled":true,"interval_minutes":30,"count":4}',
        '{"enabled":true,"interval_minutes":30,"count":1,"extra":0}',
      ],
      'reminder_precision_mode': ['"exact"', 'true', 'null'],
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
    'initializes v5 metadata and reminder defaults without overwriting values',
    () async {
      expect(await _rowCount(database, 'schema_metadata'), 1);
      final metadata = await database
          .customSelect('SELECT * FROM schema_metadata')
          .getSingle();
      expect(metadata.read<int>('singleton_id'), 1);
      expect(metadata.read<int>('schema_version'), 5);
      expect(metadata.read<int>('minimum_reader_version'), 5);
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
          'follow_up_default':
              '{"enabled":true,"interval_minutes":30,"count":2}',
          'notification_privacy': 'false',
          'reminder_precision_mode': '"ordinary"',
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
        VALUES (2, 5, 5, 1)
      '''),
        throwsA(anything),
      );
      await expectLater(
        database.customStatement('''
        INSERT INTO schema_metadata
          (singleton_id, schema_version, minimum_reader_version,
           migrated_at_utc)
        VALUES (1, 5, 5, 1)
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

  test('schema v5 metadata rejects every non-v5 schema version', () async {
    for (final version in [1, 2, 3, 4, 6]) {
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

Future<int> _requestedGeneration(AppDatabase database) {
  return database
      .customSelect(
        'SELECT requested_generation FROM reminder_runtime_state '
        'WHERE singleton_id = 1',
      )
      .map((row) => row.read<int>('requested_generation'))
      .getSingle();
}

Future<int> _completedGeneration(AppDatabase database) {
  return database
      .customSelect(
        'SELECT completed_generation FROM reminder_runtime_state '
        'WHERE singleton_id = 1',
      )
      .map((row) => row.read<int>('completed_generation'))
      .getSingle();
}

Future<int> _sqliteChanges(AppDatabase database) {
  return database
      .customSelect('SELECT changes() AS changed_rows')
      .map((row) => row.read<int>('changed_rows'))
      .getSingle();
}

Future<void> _expectFixedClockBoundary(
  AppDatabase database, {
  String sourceTimeId = 'time-1',
  required Future<void> Function() mutation,
}) async {
  const now = 1000;
  await _installReminderTriggersWithClock(database, now);
  await database.customStatement(
    _scheduledNotificationSql(
      id: 'current-second-past',
      sourceTimeId: sourceTimeId,
      businessDate: '2026-08-05',
      fireAtUtc: now,
      expiresAtUtc: now + 2000,
      status: 'scheduled',
      scheduledMode: 'ordinary',
    ),
  );
  await database.customStatement(
    _scheduledNotificationSql(
      id: 'current-second-future',
      sourceTimeId: sourceTimeId,
      businessDate: '2026-08-05',
      fireAtUtc: now + 1,
      expiresAtUtc: now + 2000,
      status: 'scheduled',
      scheduledMode: 'ordinary',
    ),
  );

  await mutation();

  expect(await _statusesById(database), {
    'current-second-future': 'cancel_pending',
    'current-second-past': 'scheduled',
  });
}

Future<void> _installReminderTriggersWithClock(
  AppDatabase database,
  int nowMilliseconds,
) async {
  final triggers = await database
      .customSelect("SELECT name FROM sqlite_master WHERE type = 'trigger'")
      .get();
  for (final trigger in triggers) {
    await database.customStatement(
      'DROP TRIGGER "${trigger.read<String>('name')}"',
    );
  }
  for (final statement in buildReminderDatabaseTriggerStatements(
    nowMillisecondsExpression: '$nowMilliseconds',
  )) {
    await database.customStatement(statement);
  }
}

Future<Map<String, String>> _liveTriggerSql(AppDatabase database) async {
  final rows = await database
      .customSelect(
        "SELECT name, sql FROM sqlite_master WHERE type = 'trigger' ORDER BY name",
      )
      .get();
  return {
    for (final row in rows)
      row.read<String>('name'): _normalizeSql(row.read<String>('sql')),
  };
}

String _normalizeSql(String sql) => sql.replaceAll(RegExp(r'\s+'), ' ').trim();

typedef _TriggerProjection = ({
  String id,
  String ownerId,
  String sourceTimeId,
  String businessDate,
});

typedef _TriggerFamily = ({
  String name,
  String insertSql,
  String updateSql,
  String deleteSql,
  List<_TriggerProjection> projections,
  Set<String> insertDeleteCancelledIds,
  Set<String> updateCancelledIds,
});

final _triggerFamilyMatrix = <_TriggerFamily>[
  (
    name: 'schedule',
    insertSql: '''
      INSERT INTO habit_schedule_versions
        (id, habit_id, kind, weekdays_mask, weekly_target_days,
         daily_target_value_milli, effective_from, effective_until,
         created_at_utc)
      VALUES ('matrix-schedule', 'habit-1', 'weekdays', 127, 7, 1000,
              '2026-08-05', '2026-08-06', 1)
    ''',
    updateSql: '''
      UPDATE habit_schedule_versions
      SET habit_id = 'habit-2', effective_from = '2026-08-07',
          effective_until = '2026-08-08'
      WHERE id = 'matrix-schedule'
    ''',
    deleteSql:
        "DELETE FROM habit_schedule_versions WHERE id = 'matrix-schedule'",
    projections: [
      (
        id: 'old-only',
        ownerId: 'habit-1',
        sourceTimeId: 'time-1',
        businessDate: '2026-08-05',
      ),
      (
        id: 'new-only',
        ownerId: 'habit-2',
        sourceTimeId: 'time-1',
        businessDate: '2026-08-07',
      ),
      (
        id: 'neither',
        ownerId: 'habit-2',
        sourceTimeId: 'time-1',
        businessDate: '2026-08-05',
      ),
    ],
    insertDeleteCancelledIds: {'old-only'},
    updateCancelledIds: {'old-only', 'new-only'},
  ),
  (
    name: 'pause',
    insertSql: '''
      INSERT INTO habit_pauses
        (id, habit_id, starts_on, ends_on, created_at_utc)
      VALUES ('matrix-pause', 'habit-1', '2026-08-05', '2026-08-05', 1)
    ''',
    updateSql: '''
      UPDATE habit_pauses
      SET habit_id = 'habit-2', starts_on = '2026-08-07',
          ends_on = '2026-08-07'
      WHERE id = 'matrix-pause'
    ''',
    deleteSql: "DELETE FROM habit_pauses WHERE id = 'matrix-pause'",
    projections: [
      (
        id: 'old-only',
        ownerId: 'habit-1',
        sourceTimeId: 'time-1',
        businessDate: '2026-08-05',
      ),
      (
        id: 'new-only',
        ownerId: 'habit-2',
        sourceTimeId: 'time-1',
        businessDate: '2026-08-07',
      ),
      (
        id: 'neither',
        ownerId: 'habit-2',
        sourceTimeId: 'time-1',
        businessDate: '2026-08-05',
      ),
    ],
    insertDeleteCancelledIds: {'old-only'},
    updateCancelledIds: {'old-only', 'new-only'},
  ),
  (
    name: 'record',
    insertSql: '''
      INSERT INTO habit_records
        (habit_id, business_date, value_milli, is_complete, timezone_id,
         utc_offset_minutes, created_at_utc, updated_at_utc, write_source)
      VALUES ('habit-1', '2026-08-05', 0, 0, 'Etc/UTC', 0, 1, 1, 'app')
    ''',
    updateSql: '''
      UPDATE habit_records
      SET habit_id = 'habit-2', business_date = '2026-08-07',
          updated_at_utc = 2
      WHERE habit_id = 'habit-1' AND business_date = '2026-08-05'
    ''',
    deleteSql: '''
      DELETE FROM habit_records
      WHERE habit_id = 'habit-1' AND business_date = '2026-08-05'
    ''',
    projections: [
      (
        id: 'old-only',
        ownerId: 'habit-1',
        sourceTimeId: 'time-1',
        businessDate: '2026-08-05',
      ),
      (
        id: 'new-only',
        ownerId: 'habit-2',
        sourceTimeId: 'time-1',
        businessDate: '2026-08-07',
      ),
      (
        id: 'neither',
        ownerId: 'habit-2',
        sourceTimeId: 'time-1',
        businessDate: '2026-08-05',
      ),
    ],
    insertDeleteCancelledIds: {'old-only'},
    updateCancelledIds: {'old-only', 'new-only'},
  ),
  (
    name: 'config',
    insertSql: '''
      INSERT INTO habit_reminder_configs
        (habit_id, enabled, follow_up_count, follow_up_interval_minutes,
         created_at_utc, updated_at_utc)
      VALUES ('habit-1', 1, 2, 30, 1, 1)
    ''',
    updateSql: '''
      UPDATE habit_reminder_configs
      SET habit_id = 'habit-2', updated_at_utc = 2
      WHERE habit_id = 'habit-1'
    ''',
    deleteSql: "DELETE FROM habit_reminder_configs WHERE habit_id = 'habit-1'",
    projections: [
      (
        id: 'old-only',
        ownerId: 'habit-1',
        sourceTimeId: 'time-1',
        businessDate: '2026-08-05',
      ),
      (
        id: 'new-only',
        ownerId: 'habit-2',
        sourceTimeId: 'time-1',
        businessDate: '2026-08-05',
      ),
      (
        id: 'neither',
        ownerId: 'habit-3',
        sourceTimeId: 'time-1',
        businessDate: '2026-08-05',
      ),
    ],
    insertDeleteCancelledIds: {'old-only'},
    updateCancelledIds: {'old-only', 'new-only'},
  ),
  (
    name: 'time',
    insertSql: '''
      INSERT INTO habit_reminder_times
        (id, habit_id, minute_of_day, created_at_utc, updated_at_utc)
      VALUES ('matrix-time', 'habit-1', 480, 1, 1)
    ''',
    updateSql: '''
      UPDATE habit_reminder_times
      SET id = 'matrix-time-new', updated_at_utc = 2
      WHERE id = 'matrix-time'
    ''',
    deleteSql: "DELETE FROM habit_reminder_times WHERE id = 'matrix-time'",
    projections: [
      (
        id: 'old-only',
        ownerId: 'habit-1',
        sourceTimeId: 'matrix-time',
        businessDate: '2026-08-05',
      ),
      (
        id: 'new-only',
        ownerId: 'habit-1',
        sourceTimeId: 'matrix-time-new',
        businessDate: '2026-08-05',
      ),
      (
        id: 'neither',
        ownerId: 'habit-2',
        sourceTimeId: 'time-other',
        businessDate: '2026-08-05',
      ),
    ],
    insertDeleteCancelledIds: {'old-only'},
    updateCancelledIds: {'old-only', 'new-only'},
  ),
];

Future<void> _insertScopedScheduledRows(AppDatabase database) async {
  for (final entry in [
    ('scheduled-before', '2026-08-03', _futureFireAtUtc),
    ('scheduled-inside', '2026-08-05', _futureFireAtUtc + 1),
    ('scheduled-after', '2026-08-08', _futureFireAtUtc + 2),
    ('scheduled-past-fire', '2026-08-05', 100),
  ]) {
    await database.customStatement(
      _scheduledNotificationSql(
        id: entry.$1,
        businessDate: entry.$2,
        fireAtUtc: entry.$3,
        expiresAtUtc: entry.$3 + 1,
        status: 'scheduled',
        scheduledMode: 'ordinary',
      ),
    );
  }
}

Future<Map<String, String>> _statusesById(AppDatabase database) async {
  final rows = await database
      .customSelect(
        'SELECT id, status FROM scheduled_notifications ORDER BY id',
      )
      .get();
  return {
    for (final row in rows) row.read<String>('id'): row.read<String>('status'),
  };
}

const _futureFireAtUtc = 4102444800000;

String _scheduledNotificationSql({
  required String id,
  String ownerId = 'habit-1',
  String sourceTimeId = 'time-1',
  String businessDate = '2026-08-03',
  int fireAtUtc = _futureFireAtUtc,
  int expiresAtUtc = _futureFireAtUtc + 1,
  int scheduleRevision = 1,
  String status = 'planned',
  String? terminalReason,
  String? scheduledMode,
}) {
  final reasonSql = terminalReason == null ? 'NULL' : "'$terminalReason'";
  final modeSql = scheduledMode == null ? 'NULL' : "'$scheduledMode'";
  return '''
    INSERT INTO scheduled_notifications
      (id, owner_type, owner_id, source_time_id, business_date, fire_at_utc,
       expires_at_utc, kind, sequence, status, schedule_revision,
       terminal_reason, scheduled_mode, payload_version, payload,
       updated_at_utc)
    VALUES ('$id', 'habit', '$ownerId', '$sourceTimeId', '$businessDate',
            $fireAtUtc,
            $expiresAtUtc, 'primary', 0, '$status', $scheduleRevision,
            $reasonSql, $modeSql, 1,
            '{"id":"$id","payload_version":1,"schedule_revision":$scheduleRevision}',
            1)
  ''';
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
