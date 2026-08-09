import 'dart:async';
import 'dart:io';

import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/database/database_connection.dart';
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/core/settings/app_settings_repository.dart';
import 'package:dailygram/core/settings/drift_app_settings_repository.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late AppSettingsRepository repository;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    repository = DriftAppSettingsRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  group('AppPreferences', () {
    test('defaults are immutable values with stable equality', () {
      const first = AppPreferences.defaults();
      const second = AppPreferences(
        themeMode: AppThemePreference.system,
        rolloverMinute: 0,
        onboardingComplete: false,
        notificationPrivacy: false,
        followUpDefault: FollowUpDefault.defaults,
        reminderPrecisionMode: ReminderPrecisionMode.ordinary,
      );

      expect(first, second);
      expect(first.hashCode, second.hashCode);
      expect(first.themeMode, AppThemePreference.system);
      expect(first.rolloverMinute, 0);
      expect(first.onboardingComplete, isFalse);
      expect(first.notificationPrivacy, isFalse);
      expect(first.followUpDefault, FollowUpDefault.defaults);
      expect(first.reminderPrecisionMode, ReminderPrecisionMode.ordinary);
    });
  });

  group('load', () {
    test('uses domain defaults when all three settings are missing', () async {
      await _deleteRuntimeSettings(database);

      expect(await repository.load(), const AppPreferences.defaults());
    });

    test(
      'uses defaults only for settings missing from a partial row set',
      () async {
        await _deleteRuntimeSettings(database);
        await _insertSetting(database, key: 'theme_mode', valueJson: '"dark"');

        expect(
          await repository.load(),
          const AppPreferences(
            themeMode: AppThemePreference.dark,
            rolloverMinute: 0,
            onboardingComplete: false,
          ),
        );
      },
    );

    test('reads all runtime settings with one SELECT snapshot', () async {
      final counter = _StatementCountingInterceptor();
      final countedDatabase = AppDatabase(
        NativeDatabase.memory().interceptWith(counter),
      );
      addTearDown(countedDatabase.close);
      final countedRepository = DriftAppSettingsRepository(countedDatabase);
      await countedDatabase.customSelect('SELECT 1').getSingle();
      counter.selectedStatements.clear();

      expect(await countedRepository.load(), const AppPreferences.defaults());

      expect(counter.selectedStatements, hasLength(1));
      expect(
        counter.selectedStatements.single.toLowerCase(),
        contains('app_settings'),
      );
    });
  });

  group('watch', () {
    test(
      'emits an initial complete snapshot, direct database changes, and each '
      'setter result',
      () async {
        await _deleteRuntimeSettings(database);
        final iterator = StreamIterator(repository.watch());
        addTearDown(iterator.cancel);

        expect(await iterator.moveNext(), isTrue);
        expect(iterator.current, const AppPreferences.defaults());

        await database
            .into(database.appSettings)
            .insertOnConflictUpdate(
              AppSettingsCompanion.insert(
                key: 'theme_mode',
                valueJson: '"light"',
                updatedAtUtc: 1,
              ),
            );
        expect(await iterator.moveNext(), isTrue);
        expect(
          iterator.current,
          const AppPreferences(
            themeMode: AppThemePreference.light,
            rolloverMinute: 0,
            onboardingComplete: false,
          ),
        );

        await repository.setThemeMode(AppThemePreference.dark);
        expect(await iterator.moveNext(), isTrue);
        expect(
          iterator.current,
          const AppPreferences(
            themeMode: AppThemePreference.dark,
            rolloverMinute: 0,
            onboardingComplete: false,
          ),
        );

        await repository.setRolloverMinute(1439);
        expect(await iterator.moveNext(), isTrue);
        expect(
          iterator.current,
          const AppPreferences(
            themeMode: AppThemePreference.dark,
            rolloverMinute: 1439,
            onboardingComplete: false,
          ),
        );

        await repository.setOnboardingComplete(true);
        expect(await iterator.moveNext(), isTrue);
        expect(
          iterator.current,
          const AppPreferences(
            themeMode: AppThemePreference.dark,
            rolloverMinute: 1439,
            onboardingComplete: true,
          ),
        );
      },
    );

    test(
      'maps one source error and keeps the same subscription recoverable',
      () async {
        final interceptor = _OneShotStorageFailureInterceptor();
        final interceptedDatabase = AppDatabase(
          NativeDatabase.memory().interceptWith(interceptor),
        );
        addTearDown(interceptedDatabase.close);
        final interceptedRepository = DriftAppSettingsRepository(
          interceptedDatabase,
        );
        await interceptedRepository.load();
        interceptor.failNextAppSettingsSelect = true;

        final emissions = <AppPreferences>[];
        final streamFailures = <({Object error, StackTrace stack})>[];
        final failureReceived = Completer<void>();
        final recoveryReceived = Completer<void>();
        var streamCompleted = false;
        final subscription = interceptedRepository.watch().listen(
          (preferences) {
            emissions.add(preferences);
            if (!recoveryReceived.isCompleted) {
              recoveryReceived.complete();
            }
          },
          onError: (Object error, StackTrace stack) {
            streamFailures.add((error: error, stack: stack));
            if (!failureReceived.isCompleted) {
              failureReceived.complete();
            }
          },
          onDone: () => streamCompleted = true,
        );
        try {
          await failureReceived.future.timeout(const Duration(seconds: 2));
          expect(streamFailures, hasLength(1));
          expect(
            streamFailures.single.error,
            isA<StorageFailure>()
                .having(
                  (failure) => failure.code,
                  'code',
                  'settings_read_failed',
                )
                .having(
                  (failure) => failure.cause,
                  'cause',
                  same(interceptor.error),
                ),
          );
          expect(
            streamFailures.single.stack.toString(),
            contains(_OneShotStorageFailureInterceptor.selectStackMarker),
          );

          await interceptedRepository.setThemeMode(AppThemePreference.light);
          await recoveryReceived.future.timeout(const Duration(seconds: 2));

          expect(streamCompleted, isFalse);
          expect(streamFailures, hasLength(1));
          expect(emissions, [
            const AppPreferences(
              themeMode: AppThemePreference.light,
              rolloverMinute: 0,
              onboardingComplete: false,
            ),
          ]);
        } finally {
          await subscription.cancel();
        }
      },
    );
  });

  group('writes', () {
    test(
      'round-trips reminder settings through their existing JSON keys',
      () async {
        const followUpDefault = FollowUpDefault(
          enabled: false,
          intervalMinutes: 120,
          count: 3,
        );

        await repository.setNotificationPrivacy(true);
        await repository.setFollowUpDefault(followUpDefault);
        await repository.setReminderPrecisionMode(
          ReminderPrecisionMode.exactPreferred,
        );

        final preferences = await repository.load();
        expect(preferences.notificationPrivacy, isTrue);
        expect(preferences.followUpDefault, followUpDefault);
        expect(
          preferences.reminderPrecisionMode,
          ReminderPrecisionMode.exactPreferred,
        );

        final rows = await database.select(database.appSettings).get();
        final byKey = {for (final row in rows) row.key: row.valueJson};
        expect(byKey['notification_privacy'], 'true');
        expect(
          byKey['follow_up_default'],
          '{"enabled":false,"interval_minutes":120,"count":3}',
        );
        expect(byKey['reminder_precision_mode'], '"exact_preferred"');
      },
    );

    test('round-trips all three theme preferences', () async {
      for (final themeMode in AppThemePreference.values) {
        await repository.setThemeMode(themeMode);

        expect((await repository.load()).themeMode, themeMode);
      }
    });

    test('accepts rollover minute boundaries 0 and 1439', () async {
      for (final minute in [0, 1439]) {
        await repository.setRolloverMinute(minute);

        expect((await repository.load()).rolloverMinute, minute);
      }
    });

    test(
      'rejects rollover minutes outside 0 through 1439 before SQL',
      () async {
        for (final minute in [-1, 1440]) {
          await expectLater(
            repository.setRolloverMinute(minute),
            throwsArgumentError,
          );
        }
      },
    );

    test('round-trips both onboarding completion values', () async {
      for (final value in [true, false]) {
        await repository.setOnboardingComplete(value);

        expect((await repository.load()).onboardingComplete, value);
      }
    });

    test(
      'rejects invalid follow-up defaults before changing storage',
      () async {
        final before = await _settingJson(database, 'follow_up_default');

        for (final invalid in const [
          FollowUpDefault(enabled: true, intervalMinutes: 20, count: 2),
          FollowUpDefault(enabled: true, intervalMinutes: 30, count: -1),
          FollowUpDefault(enabled: true, intervalMinutes: 30, count: 4),
        ]) {
          await expectLater(
            repository.setFollowUpDefault(invalid),
            throwsArgumentError,
          );
          expect(await _settingJson(database, 'follow_up_default'), before);
        }
      },
    );

    test(
      'stores JSON through one upsert path with UTC millisecond timestamps',
      () async {
        final before = DateTime.now().toUtc().millisecondsSinceEpoch;

        await repository.setThemeMode(AppThemePreference.dark);
        await repository.setRolloverMinute(1439);
        await repository.setOnboardingComplete(true);

        final after = DateTime.now().toUtc().millisecondsSinceEpoch;
        final rows = await database.select(database.appSettings).get();
        final byKey = {for (final row in rows) row.key: row};
        expect(byKey['theme_mode']?.valueJson, '"dark"');
        expect(byKey['rollover_minute']?.valueJson, '1439');
        expect(byKey['onboarding_complete']?.valueJson, 'true');
        for (final key in _runtimeSettingKeys) {
          expect(byKey[key]?.updatedAtUtc, inInclusiveRange(before, after));
        }
      },
    );

    test(
      'does not translate a programming argument error to storage',
      () async {
        final interceptor = _FailingWriteInterceptor(
          ArgumentError('private programming error'),
        );
        final interceptedDatabase = AppDatabase(
          NativeDatabase.memory().interceptWith(interceptor),
        );
        addTearDown(interceptedDatabase.close);
        final interceptedRepository = DriftAppSettingsRepository(
          interceptedDatabase,
        );
        await interceptedRepository.load();
        interceptor.failAppSettingsWrites = true;

        await expectLater(
          interceptedRepository.setThemeMode(AppThemePreference.dark),
          throwsA(same(interceptor.error)),
        );
      },
    );

    test(
      'does not translate a Drift wrapper around a programming error',
      () async {
        final wrappedError = DriftWrappedException(
          message: 'Drift API was misused.',
          cause: ArgumentError('private wrapped programming error'),
        );
        final interceptor = _FailingWriteInterceptor(wrappedError);
        final interceptedDatabase = AppDatabase(
          NativeDatabase.memory().interceptWith(interceptor),
        );
        addTearDown(interceptedDatabase.close);
        final interceptedRepository = DriftAppSettingsRepository(
          interceptedDatabase,
        );
        await interceptedRepository.load();
        interceptor.failAppSettingsWrites = true;

        await expectLater(
          interceptedRepository.setThemeMode(AppThemePreference.dark),
          throwsA(same(wrappedError)),
        );
      },
    );
  });

  group('strict persisted JSON', () {
    for (final testCase in <({String name, String key, String valueJson})>[
      (name: 'malformed JSON', key: 'theme_mode', valueJson: 'not-json'),
      (name: 'null theme', key: 'theme_mode', valueJson: 'null'),
      (name: 'numeric theme', key: 'theme_mode', valueJson: '1'),
      (name: 'boolean theme', key: 'theme_mode', valueJson: 'true'),
      (name: 'unknown theme', key: 'theme_mode', valueJson: '"sepia"'),
      (name: 'double rollover', key: 'rollover_minute', valueJson: '1.0'),
      (name: 'boolean rollover', key: 'rollover_minute', valueJson: 'true'),
      (name: 'string rollover', key: 'rollover_minute', valueJson: '"1"'),
      (name: 'negative rollover', key: 'rollover_minute', valueJson: '-1'),
      (name: 'large rollover', key: 'rollover_minute', valueJson: '1440'),
      (name: 'numeric onboarding', key: 'onboarding_complete', valueJson: '0'),
      (
        name: 'string onboarding',
        key: 'onboarding_complete',
        valueJson: '"true"',
      ),
      (name: 'null onboarding', key: 'onboarding_complete', valueJson: 'null'),
      (
        name: 'numeric notification privacy',
        key: 'notification_privacy',
        valueJson: '1',
      ),
      (
        name: 'string notification privacy',
        key: 'notification_privacy',
        valueJson: '"true"',
      ),
      (
        name: 'null notification privacy',
        key: 'notification_privacy',
        valueJson: 'null',
      ),
      (
        name: 'follow-up default missing enabled',
        key: 'follow_up_default',
        valueJson: '{"interval_minutes":30,"count":2}',
      ),
      (
        name: 'follow-up default has an extra field',
        key: 'follow_up_default',
        valueJson: '{"enabled":true,"interval_minutes":30,"count":2,"extra":0}',
      ),
      (
        name: 'follow-up default has a string enabled flag',
        key: 'follow_up_default',
        valueJson: '{"enabled":"true","interval_minutes":30,"count":2}',
      ),
      (
        name: 'follow-up default has an invalid interval',
        key: 'follow_up_default',
        valueJson: '{"enabled":true,"interval_minutes":20,"count":2}',
      ),
      (
        name: 'follow-up default has an invalid count',
        key: 'follow_up_default',
        valueJson: '{"enabled":true,"interval_minutes":30,"count":4}',
      ),
      (
        name: 'numeric reminder precision mode',
        key: 'reminder_precision_mode',
        valueJson: '1',
      ),
      (
        name: 'unknown reminder precision mode',
        key: 'reminder_precision_mode',
        valueJson: '"exact"',
      ),
      (
        name: 'null reminder precision mode',
        key: 'reminder_precision_mode',
        valueJson: 'null',
      ),
    ]) {
      test('${testCase.name} is a safe settings_read_failed failure', () async {
        await _replaceSettingIgnoringChecks(
          database,
          key: testCase.key,
          valueJson: testCase.valueJson,
        );

        final failureMatcher = isA<StorageFailure>()
            .having((failure) => failure.code, 'code', 'settings_read_failed')
            .having(
              (failure) => failure.userMessage,
              'userMessage',
              allOf(isNotEmpty, isNot(contains(testCase.valueJson))),
            )
            .having((failure) => failure.cause, 'diagnostic cause', isNotNull);
        await expectLater(repository.load(), throwsA(failureMatcher));
        await expectLater(repository.watch(), emitsError(failureMatcher));
      });
    }

    test(
      'watch maps corrupt persisted JSON through the read boundary',
      () async {
        await _replaceSettingIgnoringChecks(
          database,
          key: 'theme_mode',
          valueJson: '"private-unknown-theme"',
        );

        await expectLater(
          repository.watch(),
          emitsError(
            isA<StorageFailure>()
                .having(
                  (failure) => failure.code,
                  'code',
                  'settings_read_failed',
                )
                .having(
                  (failure) => failure.userMessage,
                  'userMessage',
                  isNot(contains('private-unknown-theme')),
                )
                .having(
                  (failure) => failure.cause,
                  'diagnostic cause',
                  isNotNull,
                ),
          ),
        );
      },
    );
  });

  group('storage failures', () {
    test('background load maps remote SQLite failures', () async {
      await _withBackgroundSettingsRepository(
        prepare: (bootstrap) =>
            bootstrap.customStatement('DROP TABLE app_settings'),
        verify: (backgroundRepository) async {
          await expectLater(
            backgroundRepository.load(),
            throwsA(
              isA<StorageFailure>().having(
                (failure) => failure.code,
                'code',
                'settings_read_failed',
              ),
            ),
          );
        },
      );
    });

    test('background watch maps remote SQLite failures', () async {
      await _withBackgroundSettingsRepository(
        prepare: (bootstrap) =>
            bootstrap.customStatement('DROP TABLE app_settings'),
        verify: (backgroundRepository) async {
          await expectLater(
            backgroundRepository.watch(),
            emitsError(
              isA<StorageFailure>().having(
                (failure) => failure.code,
                'code',
                'settings_read_failed',
              ),
            ),
          );
        },
      );
    });

    test('background write maps remote SQLite failures', () async {
      await _withBackgroundSettingsRepository(
        prepare: (bootstrap) => bootstrap.customStatement('''
          CREATE TRIGGER fail_background_settings_write
          BEFORE INSERT ON app_settings
          BEGIN
            SELECT RAISE(ABORT, 'private background settings write failure');
          END
        '''),
        verify: (backgroundRepository) async {
          await expectLater(
            backgroundRepository.setThemeMode(AppThemePreference.dark),
            throwsA(
              isA<StorageFailure>().having(
                (failure) => failure.code,
                'code',
                'settings_write_failed',
              ),
            ),
          );
        },
      );
    });

    test('load preserves the original SQLite failure stack', () async {
      final interceptor = _OneShotStorageFailureInterceptor();
      final interceptedDatabase = AppDatabase(
        NativeDatabase.memory().interceptWith(interceptor),
      );
      addTearDown(interceptedDatabase.close);
      final interceptedRepository = DriftAppSettingsRepository(
        interceptedDatabase,
      );
      await interceptedRepository.load();
      interceptor.failNextAppSettingsSelect = true;

      final failure = await _captureFailure(interceptedRepository.load);

      expect(
        failure.error,
        isA<StorageFailure>()
            .having((mapped) => mapped.code, 'code', 'settings_read_failed')
            .having((mapped) => mapped.cause, 'cause', same(interceptor.error)),
      );
      expect(
        failure.stack.toString(),
        contains(_OneShotStorageFailureInterceptor.selectStackMarker),
      );
    });

    test('write preserves the original SQLite failure stack', () async {
      final interceptor = _OneShotStorageFailureInterceptor();
      final interceptedDatabase = AppDatabase(
        NativeDatabase.memory().interceptWith(interceptor),
      );
      addTearDown(interceptedDatabase.close);
      final interceptedRepository = DriftAppSettingsRepository(
        interceptedDatabase,
      );
      await interceptedRepository.load();
      interceptor.failNextAppSettingsInsert = true;

      final failure = await _captureFailure(
        () => interceptedRepository.setThemeMode(AppThemePreference.dark),
      );

      expect(
        failure.error,
        isA<StorageFailure>()
            .having((mapped) => mapped.code, 'code', 'settings_write_failed')
            .having((mapped) => mapped.cause, 'cause', same(interceptor.error)),
      );
      expect(
        failure.stack.toString(),
        contains(_OneShotStorageFailureInterceptor.insertStackMarker),
      );
    });

    test(
      'maps an actual SQLite read failure without leaking its text',
      () async {
        await database.customStatement('DROP TABLE app_settings');

        await expectLater(
          repository.load(),
          throwsA(
            isA<StorageFailure>()
                .having(
                  (failure) => failure.code,
                  'code',
                  'settings_read_failed',
                )
                .having(
                  (failure) => failure.userMessage,
                  'userMessage',
                  allOf(isNotEmpty, isNot(contains('app_settings'))),
                )
                .having(
                  (failure) => failure.cause,
                  'diagnostic cause',
                  isA<SqliteException>(),
                ),
          ),
        );
      },
    );

    test('maps only the failed SQLite write and emits no fake state', () async {
      final emissions = <AppPreferences>[];
      final streamErrors = <Object>[];
      final initialEmission = Completer<void>();
      final recoveredEmission = Completer<void>();
      final subscription = repository.watch().listen((preferences) {
        emissions.add(preferences);
        if (!initialEmission.isCompleted) {
          initialEmission.complete();
        } else if (!recoveredEmission.isCompleted) {
          recoveredEmission.complete();
        }
      }, onError: streamErrors.add);
      try {
        await initialEmission.future;
        await database.customStatement('''
          CREATE TRIGGER fail_theme_setting_write
          BEFORE INSERT ON app_settings
          WHEN NEW."key" = 'theme_mode'
          BEGIN
            SELECT RAISE(FAIL, 'private settings write failure');
          END
        ''');

        await expectLater(
          repository.setThemeMode(AppThemePreference.dark),
          throwsA(
            isA<StorageFailure>()
                .having(
                  (failure) => failure.code,
                  'code',
                  'settings_write_failed',
                )
                .having(
                  (failure) => failure.userMessage,
                  'userMessage',
                  allOf(
                    isNotEmpty,
                    isNot(contains('private settings write failure')),
                  ),
                )
                .having(
                  (failure) => failure.cause,
                  'diagnostic cause',
                  isA<SqliteException>(),
                ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(emissions, [const AppPreferences.defaults()]);
        expect(streamErrors, isEmpty);

        await database.customStatement('DROP TRIGGER fail_theme_setting_write');
        await repository.setThemeMode(AppThemePreference.light);
        await recoveredEmission.future.timeout(const Duration(seconds: 2));

        expect(emissions, [
          const AppPreferences.defaults(),
          const AppPreferences(
            themeMode: AppThemePreference.light,
            rolloverMinute: 0,
            onboardingComplete: false,
          ),
        ]);
        expect(streamErrors, isEmpty);
      } finally {
        await subscription.cancel();
      }
    });
  });
}

const _runtimeSettingKeys = [
  'theme_mode',
  'rollover_minute',
  'onboarding_complete',
  'notification_privacy',
  'follow_up_default',
  'reminder_precision_mode',
];

Future<({Object error, StackTrace stack})> _captureFailure<T>(
  Future<T> Function() action,
) async {
  try {
    await action();
  } catch (error, stack) {
    return (error: error, stack: stack);
  }
  throw StateError('Expected the asynchronous action to fail.');
}

Future<void> _deleteRuntimeSettings(AppDatabase database) async {
  await database.customStatement(
    'DELETE FROM app_settings WHERE "key" IN (?, ?, ?, ?, ?, ?)',
    _runtimeSettingKeys,
  );
}

Future<void> _insertSetting(
  AppDatabase database, {
  required String key,
  required String valueJson,
}) async {
  await database
      .into(database.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(
          key: key,
          valueJson: valueJson,
          updatedAtUtc: 1,
        ),
      );
}

Future<String?> _settingJson(AppDatabase database, String key) {
  return (database.select(database.appSettings)
        ..where((row) => row.key.equals(key)))
      .map((row) => row.valueJson)
      .getSingleOrNull();
}

Future<void> _replaceSettingIgnoringChecks(
  AppDatabase database, {
  required String key,
  required String valueJson,
}) async {
  await database.customStatement('PRAGMA ignore_check_constraints = ON');
  try {
    await database.customStatement(
      '''
        INSERT OR REPLACE INTO app_settings ("key", value_json, updated_at_utc)
        VALUES (?, ?, 1)
      ''',
      [key, valueJson],
    );
  } finally {
    await database.customStatement('PRAGMA ignore_check_constraints = OFF');
  }
}

Future<void> _withBackgroundSettingsRepository({
  required Future<void> Function(AppDatabase database) prepare,
  required Future<void> Function(AppSettingsRepository repository) verify,
}) async {
  final previous = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final directory = await Directory.systemTemp.createTemp(
    'dailygram-background-settings-',
  );
  final databaseFile = File('${directory.path}/settings.sqlite');
  try {
    final bootstrap = AppDatabase(
      NativeDatabase(databaseFile, setup: configureNativeDatabase),
    );
    try {
      await bootstrap.customSelect('SELECT 1').getSingle();
      await prepare(bootstrap);
    } finally {
      await bootstrap.close();
    }

    final backgroundDatabase = AppDatabase(
      NativeDatabase.createInBackground(
        databaseFile,
        setup: configureNativeDatabase,
      ),
    );
    try {
      await verify(DriftAppSettingsRepository(backgroundDatabase));
    } finally {
      await backgroundDatabase.close();
    }
  } finally {
    if (directory.existsSync()) {
      await directory.delete(recursive: true);
    }
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = previous;
  }
}

final class _StatementCountingInterceptor extends QueryInterceptor {
  final selectedStatements = <String>[];

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    selectedStatements.add(statement);
    return super.runSelect(executor, statement, args);
  }
}

final class _FailingWriteInterceptor extends QueryInterceptor {
  _FailingWriteInterceptor(this.error);

  final Object error;
  bool failAppSettingsWrites = false;

  void _throwForAppSettingsWrite(String statement) {
    if (failAppSettingsWrites &&
        statement.toLowerCase().contains('app_settings')) {
      throw error;
    }
  }

  @override
  Future<void> runCustom(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    _throwForAppSettingsWrite(statement);
    return super.runCustom(executor, statement, args);
  }

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    _throwForAppSettingsWrite(statement);
    return super.runInsert(executor, statement, args);
  }

  @override
  Future<int> runUpdate(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    _throwForAppSettingsWrite(statement);
    return super.runUpdate(executor, statement, args);
  }
}

final class _OneShotStorageFailureInterceptor extends QueryInterceptor {
  static const selectStackMarker = 'settings-select-source-stack';
  static const insertStackMarker = 'settings-insert-source-stack';

  final error = SqliteException(
    extendedResultCode: 1,
    message: 'private intercepted SQLite failure',
  );
  final _selectStack = StackTrace.fromString(selectStackMarker);
  final _insertStack = StackTrace.fromString(insertStackMarker);

  bool failNextAppSettingsSelect = false;
  bool failNextAppSettingsInsert = false;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (failNextAppSettingsSelect &&
        statement.toLowerCase().contains('app_settings')) {
      failNextAppSettingsSelect = false;
      return Future.error(error, _selectStack);
    }
    return super.runSelect(executor, statement, args);
  }

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (failNextAppSettingsInsert &&
        statement.toLowerCase().contains('app_settings')) {
      failNextAppSettingsInsert = false;
      return Future.error(error, _insertStack);
    }
    return super.runInsert(executor, statement, args);
  }
}
