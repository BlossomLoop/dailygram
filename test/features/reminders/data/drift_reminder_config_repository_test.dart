import 'dart:async';
import 'dart:io';

import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/database/database_connection.dart';
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/core/settings/drift_app_settings_repository.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_config_repository.dart';
import 'package:dailygram/features/reminders/domain/reminder_config.dart';
import 'package:dailygram/features/reminders/domain/stable_reminder_id.dart';
import 'package:drift/drift.dart' show Variable, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late DriftReminderConfigRepository repository;

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory());
    repository = DriftReminderConfigRepository(database);
    await _insertHabit(database);
  });

  tearDown(() => database.close());

  test('a habit without rows loads the disabled domain default', () async {
    expect(await repository.load('habit-1'), _config());
  });

  test(
    'new-habit initialization accepts only a global follow-up default',
    () async {
      final initialized = await repository.initializeForNewHabit(
        habitId: 'habit-1',
        followUpDefault: const FollowUpDefault(
          enabled: true,
          intervalMinutes: 120,
          count: 3,
        ),
      );

      expect(
        initialized,
        _config(followUpCount: 3, followUpIntervalMinutes: 120),
      );
      expect(initialized.enabled, isFalse);
      expect(initialized.minuteOfDays, isEmpty);
    },
  );

  test('new-habit initialization maps a missing owner to not found', () async {
    await database.delete(database.habits).go();

    await expectLater(
      repository.initializeForNewHabit(
        habitId: 'habit-1',
        followUpDefault: FollowUpDefault.defaults,
      ),
      throwsA(isA<NotFoundFailure>()),
    );

    expect(await database.select(database.habitReminderConfigs).get(), isEmpty);
  });

  test(
    'background new-habit initialization maps a missing owner to not found',
    () async {
      await _withWalDatabases((databaseFile) async {
        final bootstrap = AppDatabase(
          NativeDatabase(databaseFile, setup: configureNativeDatabase),
        );
        await bootstrap.customSelect('SELECT 1').getSingle();
        await bootstrap.close();
        final backgroundDatabase = AppDatabase(
          NativeDatabase.createInBackground(
            databaseFile,
            setup: configureNativeDatabase,
          ),
        );
        try {
          await expectLater(
            DriftReminderConfigRepository(
              backgroundDatabase,
            ).initializeForNewHabit(
              habitId: 'missing',
              followUpDefault: FollowUpDefault.defaults,
            ),
            throwsA(isA<NotFoundFailure>()),
          );
        } finally {
          await backgroundDatabase.close();
        }
      });
    },
  );

  test('background SELECT failures are mapped to storage failures', () async {
    await _withWalDatabases((databaseFile) async {
      final bootstrap = AppDatabase(
        NativeDatabase(databaseFile, setup: configureNativeDatabase),
      );
      await _insertHabit(bootstrap);
      await bootstrap.customStatement('DROP TABLE habit_reminder_configs');
      await bootstrap.close();

      final backgroundDatabase = AppDatabase(
        NativeDatabase.createInBackground(
          databaseFile,
          setup: configureNativeDatabase,
        ),
      );
      try {
        await expectLater(
          DriftReminderConfigRepository(backgroundDatabase).load('habit-1'),
          throwsA(
            isA<StorageFailure>().having(
              (failure) => failure.code,
              'code',
              'reminder_config_read_failed',
            ),
          ),
        );
      } finally {
        await backgroundDatabase.close();
      }
    });
  });

  test('save replaces times and load returns them sorted', () async {
    await repository.save(
      _config(enabled: true, minuteOfDays: const [1080, 480, 720]),
    );
    await repository.save(
      _config(enabled: true, minuteOfDays: const [600, 300]),
    );

    expect(
      await repository.load('habit-1'),
      _config(enabled: true, minuteOfDays: const [300, 600]),
    );
    final storedTimes = await database
        .select(database.habitReminderTimes)
        .get();
    expect(
      storedTimes.map((row) => row.minuteOfDay),
      unorderedEquals([300, 600]),
    );
  });

  test(
    'repeated saves preserve source IDs and only add or remove changed minutes',
    () async {
      var clock = DateTime.fromMillisecondsSinceEpoch(1000, isUtc: true);
      final clockedRepository = DriftReminderConfigRepository(
        database,
        nowUtc: () => clock,
      );
      await clockedRepository.save(
        _config(enabled: true, minuteOfDays: const [480, 720]),
      );
      final first = await _storedTimeIdentities(database);
      final firstPlanIds = _stablePrimaryIds(first);

      clock = DateTime.fromMillisecondsSinceEpoch(2000, isUtc: true);
      await clockedRepository.save(
        _config(enabled: true, minuteOfDays: const [480, 720]),
      );
      final replay = await _storedTimeIdentities(database);
      expect(replay[480]!.id, first[480]!.id);
      expect(replay[720]!.id, first[720]!.id);
      expect(replay[480]!.createdAtUtc, 1000);
      expect(replay[480]!.updatedAtUtc, 2000);
      expect(_stablePrimaryIds(replay), firstPlanIds);

      clock = DateTime.fromMillisecondsSinceEpoch(1500, isUtc: true);
      await clockedRepository.save(
        _config(enabled: true, minuteOfDays: const [480, 720]),
      );
      final rollback = await _storedTimeIdentities(database);
      expect(rollback[480]!.id, first[480]!.id);
      expect(rollback[480]!.updatedAtUtc, 2000);
      expect(await _storedConfigUpdatedAt(database), 2000);

      clock = DateTime.fromMillisecondsSinceEpoch(3000, isUtc: true);
      await clockedRepository.save(
        _config(enabled: true, minuteOfDays: const [720, 1080]),
      );
      final changed = await _storedTimeIdentities(database);
      expect(changed, isNot(contains(480)));
      expect(changed[720]!.id, first[720]!.id);
      expect(changed[1080]!.id, isNot(anyOf(first[480]!.id, first[720]!.id)));
      expect(_stablePrimaryIds(changed)[720], firstPlanIds[720]);
      expect(_stablePrimaryIds(changed)[1080], isNot(firstPlanIds[480]));
    },
  );

  test('new-habit initialization uses the injected UTC clock', () async {
    final fixedNow = DateTime.fromMillisecondsSinceEpoch(4321, isUtc: true);
    final clockedRepository = DriftReminderConfigRepository(
      database,
      nowUtc: () => fixedNow,
    );

    await clockedRepository.initializeForNewHabit(
      habitId: 'habit-1',
      followUpDefault: FollowUpDefault.defaults,
    );

    final row = await database.customSelect('''
          SELECT created_at_utc, updated_at_utc
          FROM habit_reminder_configs
          WHERE habit_id = 'habit-1'
        ''').getSingle();
    expect(row.read<int>('created_at_utc'), 4321);
    expect(row.read<int>('updated_at_utc'), 4321);
  });

  test(
    'clock rollback never writes timestamps before config creation',
    () async {
      var clock = DateTime.fromMillisecondsSinceEpoch(1000, isUtc: true);
      final clockedRepository = DriftReminderConfigRepository(
        database,
        nowUtc: () => clock,
      );
      await clockedRepository.save(
        _config(enabled: true, minuteOfDays: const [480]),
      );

      clock = DateTime.fromMillisecondsSinceEpoch(500, isUtc: true);
      await clockedRepository.save(
        _config(enabled: true, minuteOfDays: const [600]),
      );

      final configRow = await database.customSelect('''
          SELECT created_at_utc, updated_at_utc
          FROM habit_reminder_configs
          WHERE habit_id = 'habit-1'
        ''').getSingle();
      final timeRow = await database.customSelect('''
          SELECT created_at_utc, updated_at_utc
          FROM habit_reminder_times
          WHERE habit_id = 'habit-1'
        ''').getSingle();
      expect(configRow.read<int>('created_at_utc'), 1000);
      expect(configRow.read<int>('updated_at_utc'), 1000);
      expect(timeRow.read<int>('created_at_utc'), 1000);
      expect(timeRow.read<int>('updated_at_utc'), 1000);
    },
  );

  test('a failed time replacement rolls the whole save back', () async {
    final original = _config(enabled: true, minuteOfDays: const [480]);
    await repository.save(original);
    await database.customStatement('''
      CREATE TRIGGER fail_second_reminder_time
      BEFORE INSERT ON habit_reminder_times
      WHEN NEW.minute_of_day = 720
      BEGIN
        SELECT RAISE(FAIL, 'private injected time failure');
      END
    ''');

    await expectLater(
      repository.save(
        _config(
          enabled: true,
          minuteOfDays: const [600, 720],
          followUpCount: 3,
          followUpIntervalMinutes: 60,
        ),
      ),
      throwsA(isA<StorageFailure>()),
    );

    expect(await repository.load('habit-1'), original);
  });

  test('saving for an owner that does not exist is not found', () async {
    await expectLater(
      repository.save(_config(habitId: 'missing')),
      throwsA(isA<NotFoundFailure>()),
    );
    expect(await database.select(database.habitReminderConfigs).get(), isEmpty);
    expect(await database.select(database.habitReminderTimes).get(), isEmpty);
  });

  test('owner deletion race produces no half configuration', () async {
    await database.customStatement('''
      CREATE TRIGGER delete_owner_before_reminder_config
      BEFORE INSERT ON habit_reminder_configs
      WHEN NEW.habit_id = 'habit-1'
      BEGIN
        DELETE FROM habits WHERE id = NEW.habit_id;
      END
    ''');

    await expectLater(
      repository.save(_config(enabled: true, minuteOfDays: const [480])),
      throwsA(isA<NotFoundFailure>()),
    );

    expect(await _habitCount(database), 1);
    expect(await database.select(database.habitReminderConfigs).get(), isEmpty);
    expect(await database.select(database.habitReminderTimes).get(), isEmpty);
  });

  test('corrupt config rows are reported as storage failures', () async {
    await database.customStatement('PRAGMA ignore_check_constraints = ON');
    try {
      await database.customStatement('''
        INSERT INTO habit_reminder_configs
          (habit_id, enabled, follow_up_count, follow_up_interval_minutes,
           created_at_utc, updated_at_utc)
        VALUES ('habit-1', 1, 4, 30, 1, 1)
      ''');
    } finally {
      await database.customStatement('PRAGMA ignore_check_constraints = OFF');
    }

    await expectLater(
      repository.load('habit-1'),
      throwsA(isA<StorageFailure>()),
    );
  });

  test(
    'corrupt reminder time identity and timestamps are storage failures',
    () async {
      await repository.save(_config(enabled: true, minuteOfDays: const [480]));

      for (final testCase in <({String name, String mutation})>[
        (
          name: 'whitespace-only id',
          mutation: "UPDATE habit_reminder_times SET id = '   '",
        ),
        (
          name: 'negative created timestamp',
          mutation: 'UPDATE habit_reminder_times SET created_at_utc = -1',
        ),
        (
          name: 'updated timestamp before created timestamp',
          mutation: '''
          UPDATE habit_reminder_times
          SET created_at_utc = 2, updated_at_utc = 1
        ''',
        ),
      ]) {
        await database.customStatement('PRAGMA ignore_check_constraints = ON');
        try {
          await database.customStatement(testCase.mutation);
        } finally {
          await database.customStatement(
            'PRAGMA ignore_check_constraints = OFF',
          );
        }

        await expectLater(
          repository.load('habit-1'),
          throwsA(isA<StorageFailure>()),
          reason: testCase.name,
        );

        await database.customStatement('PRAGMA ignore_check_constraints = ON');
        try {
          await database.customStatement('''
          UPDATE habit_reminder_times
          SET id = '00000000-0000-4000-8000-000000000001',
              created_at_utc = 1,
              updated_at_utc = 1
        ''');
        } finally {
          await database.customStatement(
            'PRAGMA ignore_check_constraints = OFF',
          );
        }
      }
    },
  );

  test('a non-empty legacy reminder time id remains readable', () async {
    final config = _config(enabled: true, minuteOfDays: const [480]);
    await repository.save(config);
    await database.customStatement(
      "UPDATE habit_reminder_times SET id = 'legacy-reminder-time-id'",
    );

    expect(await repository.load('habit-1'), config);
  });

  test(
    'raw enabled values other than integer zero or one are storage failures',
    () async {
      await _replaceConfigTableWithNullableRawEnabled(database);

      for (final invalid in <Object?>[2, null, 'true']) {
        await database.customStatement(
          'DELETE FROM habit_reminder_configs WHERE habit_id = ?',
          ['habit-1'],
        );
        await database.customStatement(
          '''
        INSERT INTO habit_reminder_configs
          (habit_id, enabled, follow_up_count, follow_up_interval_minutes,
           created_at_utc, updated_at_utc)
        VALUES ('habit-1', ?, 2, 30, 1, 1)
      ''',
          [invalid],
        );

        await expectLater(
          repository.load('habit-1'),
          throwsA(isA<StorageFailure>()),
          reason: 'enabled=$invalid',
        );
        expect(await _rawEnabled(database), invalid);
      }
    },
  );

  test(
    'enabled config with its last time deleted is corrupt storage',
    () async {
      await repository.save(_config(enabled: true, minuteOfDays: const [480]));
      await database.delete(database.habitReminderTimes).go();

      await expectLater(
        repository.load('habit-1'),
        throwsA(isA<StorageFailure>()),
      );
    },
  );

  test(
    'changing the global follow-up default does not rewrite an edit',
    () async {
      final original = _config(
        enabled: true,
        minuteOfDays: const [480],
        followUpCount: 1,
        followUpIntervalMinutes: 10,
      );
      await repository.save(original);

      await DriftAppSettingsRepository(database).setFollowUpDefault(
        const FollowUpDefault(enabled: true, intervalMinutes: 120, count: 3),
      );

      expect(await repository.load('habit-1'), original);
    },
  );

  test('two WAL saves never commit a mixed config and time set', () async {
    await _withWalDatabases((databaseFile) async {
      final bootstrap = AppDatabase(
        NativeDatabase(databaseFile, setup: configureNativeDatabase),
      );
      await _insertHabit(bootstrap);
      await bootstrap.close();

      final firstDatabase = AppDatabase(
        NativeDatabase.createInBackground(
          databaseFile,
          setup: configureNativeDatabase,
        ),
      );
      final secondDatabase = AppDatabase(
        NativeDatabase.createInBackground(
          databaseFile,
          setup: configureNativeDatabase,
        ),
      );
      try {
        await firstDatabase.customSelect('SELECT 1').getSingle();
        await secondDatabase.customSelect('SELECT 1').getSingle();
        final firstRepository = DriftReminderConfigRepository(firstDatabase);
        final secondRepository = DriftReminderConfigRepository(secondDatabase);
        final firstConfig = _config(
          enabled: true,
          minuteOfDays: const [480],
          followUpCount: 1,
          followUpIntervalMinutes: 10,
        );
        final secondConfig = _config(
          enabled: true,
          minuteOfDays: const [600, 720],
          followUpCount: 3,
          followUpIntervalMinutes: 120,
        );

        final barrier = _StartBarrier(2);
        final outcomes = await Future.wait([
          _saveAfterBarrier(firstRepository, firstConfig, barrier),
          _saveAfterBarrier(secondRepository, secondConfig, barrier),
        ]);

        expect(outcomes, everyElement(isNull));
        expect(
          await secondRepository.load('habit-1'),
          anyOf(firstConfig, secondConfig),
        );
      } finally {
        await firstDatabase.close();
        await secondDatabase.close();
      }
    });
  });

  test(
    'WAL save-delete race has a legal serial result with no half state',
    () async {
      await _withWalDatabases((databaseFile) async {
        final bootstrap = AppDatabase(
          NativeDatabase(databaseFile, setup: configureNativeDatabase),
        );
        await _insertHabit(bootstrap);
        await bootstrap.close();

        final saveDatabase = AppDatabase(
          NativeDatabase.createInBackground(
            databaseFile,
            setup: configureNativeDatabase,
          ),
        );
        final deleteDatabase = AppDatabase(
          NativeDatabase.createInBackground(
            databaseFile,
            setup: configureNativeDatabase,
          ),
        );
        try {
          await saveDatabase.customSelect('SELECT 1').getSingle();
          await deleteDatabase.customSelect('SELECT 1').getSingle();
          final repository = DriftReminderConfigRepository(saveDatabase);
          final barrier = _StartBarrier(2);
          final outcomes = await Future.wait([
            _saveAfterBarrier(
              repository,
              _config(enabled: true, minuteOfDays: const [480]),
              barrier,
            ),
            _deleteOwnerAfterBarrier(deleteDatabase, barrier),
          ]);

          expect(outcomes[0], anyOf(isNull, isA<NotFoundFailure>()));
          expect(outcomes[1], isNull);
          expect(await _habitCount(deleteDatabase), 0);
          expect(
            await deleteDatabase
                .select(deleteDatabase.habitReminderConfigs)
                .get(),
            isEmpty,
          );
          expect(
            await deleteDatabase
                .select(deleteDatabase.habitReminderTimes)
                .get(),
            isEmpty,
          );
        } finally {
          await saveDatabase.close();
          await deleteDatabase.close();
        }
      });
    },
  );

  test('WAL save after committed owner deletion returns not found', () async {
    await _withWalDatabases((databaseFile) async {
      final firstDatabase = AppDatabase(
        NativeDatabase.createInBackground(
          databaseFile,
          setup: configureNativeDatabase,
        ),
      );
      final secondDatabase = AppDatabase(
        NativeDatabase.createInBackground(
          databaseFile,
          setup: configureNativeDatabase,
        ),
      );
      try {
        await _insertHabit(firstDatabase);
        await secondDatabase.customStatement(
          "DELETE FROM habits WHERE id = 'habit-1'",
        );

        await expectLater(
          DriftReminderConfigRepository(
            firstDatabase,
          ).save(_config(enabled: true, minuteOfDays: const [480])),
          throwsA(isA<NotFoundFailure>()),
        );
        expect(
          await firstDatabase.select(firstDatabase.habitReminderConfigs).get(),
          isEmpty,
        );
        expect(
          await firstDatabase.select(firstDatabase.habitReminderTimes).get(),
          isEmpty,
        );
      } finally {
        await firstDatabase.close();
        await secondDatabase.close();
      }
    });
  });
}

ReminderConfig _config({
  String habitId = 'habit-1',
  bool enabled = false,
  List<int> minuteOfDays = const [],
  int followUpCount = 2,
  int followUpIntervalMinutes = 30,
}) {
  final result = ReminderConfig.create(
    habitId: habitId,
    enabled: enabled,
    minuteOfDays: minuteOfDays,
    followUpCount: followUpCount,
    followUpIntervalMinutes: followUpIntervalMinutes,
  );
  expect(result, isA<ReminderConfigSuccess>());
  return (result as ReminderConfigSuccess).value;
}

Future<void> _insertHabit(AppDatabase database) async {
  await database
      .into(database.habits)
      .insert(
        HabitsCompanion.insert(
          id: 'habit-1',
          name: 'Read',
          recordType: 'count',
          unit: 'page',
          targetValueMilli: 1000,
          widgetStepMilli: 1000,
          colorToken: 'sage',
          sortOrder: 0,
          status: 'active',
          startsOn: '2026-08-03',
          createdAtUtc: 1,
          updatedAtUtc: 1,
        ),
      );
}

Future<int> _habitCount(AppDatabase database) {
  return database
      .customSelect('SELECT count(*) AS count FROM habits')
      .map((row) => row.read<int>('count'))
      .getSingle();
}

Future<Map<int, ({String id, int createdAtUtc, int updatedAtUtc})>>
_storedTimeIdentities(AppDatabase database) async {
  final rows = await database.customSelect('''
    SELECT id, minute_of_day, created_at_utc, updated_at_utc
    FROM habit_reminder_times
    WHERE habit_id = 'habit-1'
    ORDER BY minute_of_day
  ''').get();
  return {
    for (final row in rows)
      row.read<int>('minute_of_day'): (
        id: row.read<String>('id'),
        createdAtUtc: row.read<int>('created_at_utc'),
        updatedAtUtc: row.read<int>('updated_at_utc'),
      ),
  };
}

Future<int> _storedConfigUpdatedAt(AppDatabase database) => database
    .customSelect('''
      SELECT updated_at_utc
      FROM habit_reminder_configs
      WHERE habit_id = 'habit-1'
    ''')
    .map((row) => row.read<int>('updated_at_utc'))
    .getSingle();

Map<int, String> _stablePrimaryIds(
  Map<int, ({String id, int createdAtUtc, int updatedAtUtc})> identities,
) => {
  for (final entry in identities.entries)
    entry.key: buildStableReminderId(
      ownerType: 'habit',
      ownerId: 'habit-1',
      sourceTimeId: entry.value.id,
      businessDate: BusinessDate.parse('2026-08-03'),
      kindCode: 'primary',
      sequence: 0,
    ),
};

Future<void> _replaceConfigTableWithNullableRawEnabled(
  AppDatabase database,
) async {
  await database.customStatement('DROP TABLE habit_reminder_configs');
  await database.customStatement('''
    CREATE TABLE habit_reminder_configs (
      habit_id TEXT PRIMARY KEY REFERENCES habits(id) ON DELETE CASCADE,
      enabled,
      follow_up_count INTEGER NOT NULL,
      follow_up_interval_minutes INTEGER NOT NULL,
      created_at_utc INTEGER NOT NULL,
      updated_at_utc INTEGER NOT NULL
    )
  ''');
}

Future<Object?> _rawEnabled(AppDatabase database) {
  return database
      .customSelect(
        'SELECT enabled FROM habit_reminder_configs WHERE habit_id = ?',
        variables: [const Variable<String>('habit-1')],
      )
      .map((row) => row.data['enabled'])
      .getSingle();
}

Future<void> _withWalDatabases(
  Future<void> Function(File databaseFile) body,
) async {
  final previous = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final directory = await Directory.systemTemp.createTemp(
    'dailygram-reminder-config-',
  );
  try {
    await body(File('${directory.path}/reminders.sqlite'));
  } finally {
    if (directory.existsSync()) {
      await directory.delete(recursive: true);
    }
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = previous;
  }
}

Future<Object?> _captureFailure(Future<void> operation) async {
  try {
    await operation;
    return null;
  } on Object catch (error) {
    return error;
  }
}

Future<Object?> _saveAfterBarrier(
  DriftReminderConfigRepository repository,
  ReminderConfig config,
  _StartBarrier barrier,
) async {
  await barrier.wait();
  return _captureFailure(repository.save(config));
}

Future<Object?> _deleteOwnerAfterBarrier(
  AppDatabase database,
  _StartBarrier barrier,
) async {
  await barrier.wait();
  return _captureFailure(
    database.customStatement("DELETE FROM habits WHERE id = 'habit-1'"),
  );
}

final class _StartBarrier {
  _StartBarrier(this.expectedArrivals);

  final int expectedArrivals;
  final Completer<void> _ready = Completer<void>();
  int _arrivals = 0;

  Future<void> wait() {
    _arrivals++;
    if (_arrivals == expectedArrivals) {
      _ready.complete();
    }
    return _ready.future;
  }
}
