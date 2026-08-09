import 'dart:async';
import 'dart:io';

import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/database/database_connection.dart';
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/core/settings/app_settings_repository.dart';
import 'package:dailygram/core/settings/drift_app_settings_repository.dart';
import 'package:dailygram/features/reminders/application/reminder_config_initializer.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_config_repository.dart';
import 'package:dailygram/features/reminders/domain/reminder_config.dart';
import 'package:drift/drift.dart'
    show
        ApplyInterceptor,
        QueryExecutor,
        QueryInterceptor,
        Variable,
        driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late AppSettingsRepository settings;
  late DriftReminderConfigRepository configs;
  late ReminderConfigInitializer initializer;

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory());
    settings = DriftAppSettingsRepository(database);
    configs = DriftReminderConfigRepository(database);
    initializer = ReminderConfigInitializer(
      settingsRepository: settings,
      configRepository: configs,
    );
    await _insertHabit(database, 'habit-1');
  });

  tearDown(() => database.close());

  test(
    'reads the current global default and persists it for a new habit',
    () async {
      await settings.setFollowUpDefault(
        const FollowUpDefault(enabled: true, intervalMinutes: 120, count: 3),
      );

      final initialized = await initializer.initialize('habit-1');

      expect(
        initialized,
        _config(followUpCount: 3, followUpIntervalMinutes: 120),
      );
      expect(await configs.load('habit-1'), initialized);
      expect(await _configCount(database, 'habit-1'), 1);
    },
  );

  test(
    'repeated initialization is idempotent and never overwrites edits',
    () async {
      final edited = _config(
        enabled: true,
        minuteOfDays: const [480],
        followUpCount: 1,
        followUpIntervalMinutes: 10,
      );
      await configs.save(edited);
      await settings.setFollowUpDefault(
        const FollowUpDefault(enabled: true, intervalMinutes: 120, count: 3),
      );

      final first = await initializer.initialize('habit-1');
      final second = await initializer.initialize('habit-1');

      expect(first, edited);
      expect(second, edited);
      expect(await configs.load('habit-1'), edited);
      expect(await _configCount(database, 'habit-1'), 1);
    },
  );

  test(
    'two WAL initializers with different defaults both return one winner',
    () async {
      await _withWalDatabases((databaseFile) async {
        final bootstrap = AppDatabase(
          NativeDatabase(databaseFile, setup: configureNativeDatabase),
        );
        await _insertHabit(bootstrap, 'habit-1');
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
          final settingsBarrier = _StartBarrier(2);
          final firstInitializer = ReminderConfigInitializer(
            settingsRepository: _BarrierSettingsRepository(
              _preferences(
                const FollowUpDefault(
                  enabled: true,
                  intervalMinutes: 120,
                  count: 3,
                ),
              ),
              settingsBarrier,
            ),
            configRepository: DriftReminderConfigRepository(firstDatabase),
          );
          final secondInitializer = ReminderConfigInitializer(
            settingsRepository: _BarrierSettingsRepository(
              _preferences(
                const FollowUpDefault(
                  enabled: true,
                  intervalMinutes: 10,
                  count: 1,
                ),
              ),
              settingsBarrier,
            ),
            configRepository: DriftReminderConfigRepository(secondDatabase),
          );

          final outcomes = await Future.wait([
            _capture(() => firstInitializer.initialize('habit-1')),
            _capture(() => secondInitializer.initialize('habit-1')),
          ]);

          expect(outcomes, everyElement(isA<ReminderConfig>()));
          expect(outcomes[1], outcomes[0]);
          final persisted = await DriftReminderConfigRepository(
            firstDatabase,
          ).load('habit-1');
          expect(persisted, outcomes[0]);
          expect(
            persisted,
            anyOf(
              _config(followUpCount: 3, followUpIntervalMinutes: 120),
              _config(followUpCount: 1, followUpIntervalMinutes: 10),
            ),
          );
          expect(await _configCount(firstDatabase, 'habit-1'), 1);
        } finally {
          await firstDatabase.close();
          await secondDatabase.close();
        }
      });
    },
  );

  test(
    'configuration insert is the first SQL operation in initialization',
    () async {
      final recorder = _ReminderStatementRecorder();
      final interceptedDatabase = AppDatabase(
        NativeDatabase.memory().interceptWith(recorder),
      );
      addTearDown(interceptedDatabase.close);
      await _insertHabit(interceptedDatabase, 'habit-2');
      recorder.operations.clear();
      final interceptedInitializer = ReminderConfigInitializer(
        settingsRepository: _BarrierSettingsRepository(
          _preferences(FollowUpDefault.defaults),
          _StartBarrier(1),
        ),
        configRepository: DriftReminderConfigRepository(interceptedDatabase),
      );

      await interceptedInitializer.initialize('habit-2');

      expect(recorder.operations, isNotEmpty);
      expect(recorder.operations.first.kind, 'insert');
      expect(
        recorder.operations.first.statement,
        contains('habit_reminder_configs'),
      );
    },
  );

  test('WAL initialization-owner race leaves no half state', () async {
    await _withWalDatabases((databaseFile) async {
      final bootstrap = AppDatabase(
        NativeDatabase(databaseFile, setup: configureNativeDatabase),
      );
      await _insertHabit(bootstrap, 'habit-1');
      await DriftAppSettingsRepository(bootstrap).setFollowUpDefault(
        const FollowUpDefault(enabled: true, intervalMinutes: 120, count: 3),
      );
      await bootstrap.close();

      final initializeDatabase = AppDatabase(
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
        await initializeDatabase.customSelect('SELECT 1').getSingle();
        await deleteDatabase.customSelect('SELECT 1').getSingle();
        final walInitializer = ReminderConfigInitializer(
          settingsRepository: DriftAppSettingsRepository(initializeDatabase),
          configRepository: DriftReminderConfigRepository(initializeDatabase),
        );
        final barrier = _StartBarrier(2);
        final outcomes = await Future.wait([
          _afterBarrier(barrier, () => walInitializer.initialize('habit-1')),
          _afterBarrier(barrier, () async {
            await deleteDatabase.customStatement(
              "DELETE FROM habits WHERE id = 'habit-1'",
            );
            return null;
          }),
        ]);

        expect(
          outcomes[0],
          anyOf(isA<ReminderConfig>(), isA<NotFoundFailure>()),
        );
        expect(outcomes[1], isNull);
        expect(await _configCount(initializeDatabase, 'habit-1'), 0);
        expect(
          await initializeDatabase
              .select(initializeDatabase.habitReminderTimes)
              .get(),
          isEmpty,
        );
      } finally {
        await initializeDatabase.close();
        await deleteDatabase.close();
      }
    });
  });
}

ReminderConfig _config({
  bool enabled = false,
  List<int> minuteOfDays = const [],
  int followUpCount = 2,
  int followUpIntervalMinutes = 30,
}) {
  final result = ReminderConfig.create(
    habitId: 'habit-1',
    enabled: enabled,
    minuteOfDays: minuteOfDays,
    followUpCount: followUpCount,
    followUpIntervalMinutes: followUpIntervalMinutes,
  );
  return (result as ReminderConfigSuccess).value;
}

Future<void> _insertHabit(AppDatabase database, String id) {
  return database.customStatement(
    '''
    INSERT INTO habits
      (id, name, record_type, unit, target_value_milli, widget_step_milli,
       color_token, sort_order, status, starts_on, created_at_utc,
       updated_at_utc)
    VALUES (?, 'Read', 'count', 'page', 1000, 1000, 'sage', 0, 'active',
            '2026-08-03', 1, 1)
  ''',
    [id],
  );
}

Future<int> _configCount(AppDatabase database, String habitId) {
  return database
      .customSelect(
        'SELECT count(*) AS count FROM habit_reminder_configs '
        'WHERE habit_id = ?',
        variables: [Variable<String>(habitId)],
      )
      .map((row) => row.read<int>('count'))
      .getSingle();
}

Future<void> _withWalDatabases(
  Future<void> Function(File databaseFile) body,
) async {
  final previous = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final directory = await Directory.systemTemp.createTemp(
    'dailygram-reminder-initializer-',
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

Future<Object?> _afterBarrier(
  _StartBarrier barrier,
  Future<Object?> Function() action,
) async {
  await barrier.wait();
  try {
    return await action();
  } on Object catch (error) {
    return error;
  }
}

Future<Object> _capture(Future<Object> Function() action) async {
  try {
    return await action();
  } on Object catch (error) {
    return error;
  }
}

AppPreferences _preferences(FollowUpDefault followUpDefault) {
  return AppPreferences(
    themeMode: AppThemePreference.system,
    rolloverMinute: 0,
    onboardingComplete: false,
    followUpDefault: followUpDefault,
  );
}

final class _BarrierSettingsRepository implements AppSettingsRepository {
  _BarrierSettingsRepository(this._value, this._barrier);

  AppPreferences _value;
  final _StartBarrier _barrier;

  @override
  Future<AppPreferences> load() async {
    await _barrier.wait();
    return _value;
  }

  @override
  Stream<AppPreferences> watch() => Stream.value(_value);

  @override
  Future<void> setFollowUpDefault(FollowUpDefault value) async {
    _value = AppPreferences(
      themeMode: _value.themeMode,
      rolloverMinute: _value.rolloverMinute,
      onboardingComplete: _value.onboardingComplete,
      notificationPrivacy: _value.notificationPrivacy,
      followUpDefault: value,
      reminderPrecisionMode: _value.reminderPrecisionMode,
    );
  }

  @override
  Future<void> setNotificationPrivacy(bool value) async {}

  @override
  Future<void> setOnboardingComplete(bool value) async {}

  @override
  Future<void> setReminderPrecisionMode(ReminderPrecisionMode value) async {}

  @override
  Future<void> setRolloverMinute(int minute) async {}

  @override
  Future<void> setThemeMode(AppThemePreference mode) async {}
}

final class _ReminderStatementRecorder extends QueryInterceptor {
  final List<({String kind, String statement})> operations = [];

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    operations.add((kind: 'insert', statement: statement));
    return super.runInsert(executor, statement, args);
  }

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    operations.add((kind: 'select', statement: statement));
    return super.runSelect(executor, statement, args);
  }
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
