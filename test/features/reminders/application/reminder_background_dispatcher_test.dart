import 'dart:io';

import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/database/database_connection.dart';
import 'package:dailygram_reminder_android/dailygram_reminder_android.dart';
import 'package:dailygram/features/reminders/application/reminder_background_dispatcher.dart';
import 'package:dailygram/features/reminders/application/reminder_headless_composition_root.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('reminder background contract', () {
    test('uses stable task, unique work and generation input names', () {
      expect(reminderBackgroundTaskName, 'dailygram.reminder.reconcile.v1');
      expect(reminderBackgroundUniqueWorkName, 'dailygram-reminder-reconcile');
      expect(
        reminderBackgroundPeriodicTaskName,
        'dailygram.reminder.reconcile.periodic.v1',
      );
      expect(
        reminderBackgroundPeriodicUniqueWorkName,
        'dailygram-reminder-reconcile-periodic',
      );
      expect(reminderBackgroundGenerationInputKey, 'generation');
    });

    test('dispatcher is a VM entry point and registers Dart plugins', () async {
      final source = await File(
        'lib/features/reminders/application/reminder_background_dispatcher.dart',
      ).readAsString();

      expect(source, contains("@pragma('vm:entry-point')"));
      expect(source, contains('DartPluginRegistrant.ensureInitialized()'));
    });

    test(
      'production composition migrates periodic work with the headless timezone',
      () async {
        final temporaryDirectory = await Directory.systemTemp.createTemp(
          'dailygram-headless-periodic-',
        );
        addTearDown(() => temporaryDirectory.delete(recursive: true));
        final fixture = File('${temporaryDirectory.path}/schema_v4.sqlite');
        await File(
          'test/fixtures/database/schema_v4.sqlite',
        ).copy(fixture.path);
        final raw = sqlite.sqlite3.open(fixture.path);
        try {
          raw.execute('''
            UPDATE app_settings
            SET value_json = '240'
            WHERE "key" = 'rollover_minute'
          ''');
          raw.execute(
            '''
            UPDATE habits
            SET status = 'archived', updated_at_utc = ?
            WHERE id = 'fixture-habit'
          ''',
            [DateTime.utc(2026, 8, 12, 20).millisecondsSinceEpoch],
          );
        } finally {
          raw.close();
        }
        final platform = _FixedHeadlessPlatform('Asia/Shanghai');
        final requests = <ReminderBackgroundWorkRequest>[];
        final runner = createReminderBackgroundTaskRunner(
          platform: platform,
          nowUtc: () => DateTime.utc(2026, 8, 14),
          migrationDatabaseFactory: (context) => AppDatabase(
            NativeDatabase(fixture, setup: configureNativeDatabase),
            migrationContext: context,
          ),
          registerOneOff: (request) async => requests.add(request),
          registerPeriodic: (_) async {},
        );

        expect(
          await runner.run(reminderBackgroundPeriodicTaskName, const {}),
          ReminderHeadlessRunResult.success,
        );
        expect(platform.probeCalls, 1);
        expect(requests, hasLength(1));
        final migrated = sqlite.sqlite3.open(fixture.path);
        try {
          expect(migrated.userVersion, 5);
          expect(
            migrated.select('''
              SELECT schema_version, minimum_reader_version
              FROM schema_metadata
              WHERE singleton_id = 1
            ''').single,
            {'schema_version': 5, 'minimum_reader_version': 5},
          );
          expect(
            migrated.select('''
              SELECT starts_on, ends_on
              FROM habit_pauses
              WHERE habit_id = 'fixture-habit'
                AND ends_on IS NULL
            ''').single,
            {'starts_on': '2026-08-13', 'ends_on': null},
          );
        } finally {
          migrated.close();
        }
      },
    );

    test(
      'invalid headless timezone cannot open or enqueue periodic work',
      () async {
        var databaseOpens = 0;
        final requests = <ReminderBackgroundWorkRequest>[];
        final runner = createReminderBackgroundTaskRunner(
          platform: _FixedHeadlessPlatform('Mars/Olympus_Mons'),
          migrationDatabaseFactory: (_) {
            databaseOpens++;
            throw StateError('Database must not open for an invalid timezone.');
          },
          registerOneOff: (request) async => requests.add(request),
          registerPeriodic: (_) async {},
        );

        expect(
          await runner.run(reminderBackgroundPeriodicTaskName, const {}),
          ReminderHeadlessRunResult.failure,
        );
        expect(databaseOpens, 0);
        expect(requests, isEmpty);
      },
    );

    test(
      'headless composition root cannot import Riverpod UI providers',
      () async {
        final source = await File(
          'lib/features/reminders/application/reminder_headless_composition_root.dart',
        ).readAsString();

        expect(source, isNot(contains('flutter_riverpod')));
        expect(source, isNot(contains('app/providers/app_providers.dart')));
      },
    );

    test(
      'enqueue uses one stable work identity and closed generation input',
      () async {
        final requests = <ReminderBackgroundWorkRequest>[];

        await enqueueReminderBackgroundWork(
          generation: 9,
          register: (request) async => requests.add(request),
        );
        await enqueueReminderBackgroundWork(
          generation: 10,
          register: (request) async => requests.add(request),
        );

        expect(requests, hasLength(2));
        expect(
          requests.every(
            (request) =>
                request.uniqueName == reminderBackgroundUniqueWorkName &&
                request.taskName == reminderBackgroundTaskName &&
                request.updateExisting,
          ),
          isTrue,
        );
        expect(requests.map((request) => request.inputData), [
          const {reminderBackgroundGenerationInputKey: 9},
          const {reminderBackgroundGenerationInputKey: 10},
        ]);
      },
    );

    test('rejects generations outside the signed 64-bit contract', () async {
      expect(
        () => enqueueReminderBackgroundWork(
          generation: reminderBackgroundMaxGeneration + 1,
          register: (_) async {},
        ),
        throwsArgumentError,
      );
    });
  });

  group('ReminderBackgroundTaskRunner', () {
    test(
      'periodic task advances generation without running reconcile',
      () async {
        var reconcileCalls = 0;
        var periodicCalls = 0;
        final runner = ReminderBackgroundTaskRunner(
          run: (_) async {
            reconcileCalls++;
            return ReminderHeadlessRunResult.success;
          },
          runPeriodic: () async {
            periodicCalls++;
            return ReminderHeadlessRunResult.success;
          },
        );

        expect(
          await runner.run(reminderBackgroundPeriodicTaskName, const {}),
          ReminderHeadlessRunResult.success,
        );
        expect(periodicCalls, 1);
        expect(reconcileCalls, 0);
      },
    );

    test('periodic task rejects missing or unexpected input', () async {
      var calls = 0;
      final runner = ReminderBackgroundTaskRunner(
        run: (_) async => ReminderHeadlessRunResult.success,
        runPeriodic: () async {
          calls++;
          return ReminderHeadlessRunResult.success;
        },
      );

      expect(
        await runner.run(reminderBackgroundPeriodicTaskName, null),
        ReminderHeadlessRunResult.failure,
      );
      expect(
        await runner.run(reminderBackgroundPeriodicTaskName, const {
          reminderBackgroundGenerationInputKey: 1,
        }),
        ReminderHeadlessRunResult.failure,
      );
      expect(calls, 0);
    });

    test('returns success for a completed reconcile', () async {
      var widgetRefreshes = 0;
      final runner = ReminderBackgroundTaskRunner(
        run: (_) async => ReminderHeadlessRunResult.success,
        onReconciled: () async => widgetRefreshes += 1,
      );

      expect(
        await runner.run(reminderBackgroundTaskName, const {
          reminderBackgroundGenerationInputKey: 3,
        }),
        ReminderHeadlessRunResult.success,
      );
      expect(widgetRefreshes, 1);
    });

    test(
      'widget refresh failure cannot change a completed reconcile',
      () async {
        final runner = ReminderBackgroundTaskRunner(
          run: (_) async => ReminderHeadlessRunResult.success,
          onReconciled: () async => throw StateError('platform unavailable'),
        );

        expect(
          await runner.run(reminderBackgroundTaskName, const {
            reminderBackgroundGenerationInputKey: 3,
          }),
          ReminderHeadlessRunResult.success,
        );
      },
    );

    test('preserves the closed retry and failure outcomes', () async {
      for (final outcome in const [
        ReminderHeadlessRunResult.retry,
        ReminderHeadlessRunResult.failure,
      ]) {
        final runner = ReminderBackgroundTaskRunner(run: (_) async => outcome);

        expect(
          await runner.run(reminderBackgroundTaskName, const {
            reminderBackgroundGenerationInputKey: 4,
          }),
          outcome,
        );
      }
    });

    test('maps unknown exceptions to retry without escaping', () async {
      final runner = ReminderBackgroundTaskRunner(
        run: (_) async => throw StateError('database is busy'),
      );

      expect(
        await runner.run(reminderBackgroundTaskName, const {
          reminderBackgroundGenerationInputKey: 5,
        }),
        ReminderHeadlessRunResult.retry,
      );
    });

    test(
      'rejects unknown tasks and malformed generations as failure',
      () async {
        var calls = 0;
        final runner = ReminderBackgroundTaskRunner(
          run: (_) async {
            calls++;
            return ReminderHeadlessRunResult.success;
          },
        );

        expect(
          await runner.run('unknown', const {
            reminderBackgroundGenerationInputKey: 1,
          }),
          ReminderHeadlessRunResult.failure,
        );
        expect(
          await runner.run(reminderBackgroundTaskName, const {
            reminderBackgroundGenerationInputKey: '1',
          }),
          ReminderHeadlessRunResult.failure,
        );
        expect(
          await runner.run(reminderBackgroundTaskName, const {
            reminderBackgroundGenerationInputKey: -1,
          }),
          ReminderHeadlessRunResult.failure,
        );
        expect(
          await runner.run(reminderBackgroundTaskName, {
            reminderBackgroundGenerationInputKey:
                reminderBackgroundMaxGeneration + 1,
          }),
          ReminderHeadlessRunResult.failure,
        );
        expect(calls, 0);
      },
    );
  });

  group('DailygramReminderAndroid', () {
    const channel = MethodChannel('com.dailygram.reminder/methods');
    const plugin = DailygramReminderAndroid();

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('decodes the closed probe and capacity contract', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            return switch (call.method) {
              'probe' => <String, Object?>{'timezoneId': 'Asia/Shanghai'},
              'capacity' => 128,
              _ => throw MissingPluginException(),
            };
          });

      expect((await plugin.probe()).timezoneId, 'Asia/Shanghai');
      expect(await plugin.capacity(), 128);
    });

    test('rejects unknown probe fields', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            channel,
            (_) async => <String, Object?>{
              'timezoneId': 'Etc/UTC',
              'unexpected': true,
            },
          );

      await expectLater(plugin.probe(), throwsFormatException);
    });

    test('schedules then cancels one canary for the generation', () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return null;
          });

      await plugin.runCanary(generation: 7);

      expect(calls.map((call) => call.method), [
        'scheduleCanary',
        'cancelCanary',
      ]);
      expect(calls.every((call) => call.arguments['generation'] == 7), isTrue);
    });

    test('rejects canary generations outside signed 64-bit', () async {
      var calls = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async {
            calls++;
            return null;
          });

      await expectLater(
        plugin.runCanary(generation: reminderBackgroundMaxGeneration + 1),
        throwsArgumentError,
      );
      expect(calls, 0);
    });
  });
}

final class _FixedHeadlessPlatform implements ReminderHeadlessPlatform {
  _FixedHeadlessPlatform(this.timezoneId);

  final String timezoneId;
  int probeCalls = 0;

  @override
  Future<int> capacity() async => 128;

  @override
  Future<ReminderHeadlessPlatformProbe> probe() async {
    probeCalls++;
    return ReminderHeadlessPlatformProbe(timezoneId: timezoneId);
  }

  @override
  Future<void> runCanary({required int generation}) async {}
}
