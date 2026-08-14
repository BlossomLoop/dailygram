import 'package:dailygram/app/app_bootstrap.dart';
import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/database/production_database_opener.dart';
import 'package:dailygram/core/time/device_time_context.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('database opens with the captured device timezone', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    DatabaseMigrationContext? capturedContext;

    final result = await openProductionDatabaseForDevice(
      deviceTimeSource: const _DeviceTimeSource(),
      nowUtc: () => DateTime.utc(2026, 8, 14, 2, 30),
      databaseFactory: (context) {
        capturedContext = context;
        return database;
      },
    );

    expect(result, same(database));
    expect(capturedContext?.timezoneId, 'Asia/Shanghai');
    expect(capturedContext?.migratedAtUtc, DateTime.utc(2026, 8, 14, 2, 30));
  });

  testWidgets('database bootstrap failure renders a retry path', (
    tester,
  ) async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    var attempts = 0;

    await tester.pumpWidget(
      AppDatabaseBootstrapGate(
        openDatabase: () async {
          attempts++;
          if (attempts == 1) throw StateError('sensitive platform failure');
          return database;
        },
        builder: (_) => const MaterialApp(home: Text('ready')),
      ),
    );
    await tester.pump();

    expect(find.text('无法启动 DailyGram，请重试'), findsOneWidget);
    expect(find.text('sensitive platform failure'), findsNothing);
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();

    expect(find.text('ready'), findsOneWidget);
    expect(attempts, 2);
  });

  test(
    'app runner executes before a successful background initializer',
    () async {
      final events = <String>[];
      var initializeCalls = 0;

      final initialization = bootstrapDailyGram(
        runApplication: () => events.add('run'),
        initializeBackgroundWork: () async {
          initializeCalls++;
          events.add('initialize');
        },
        registerPeriodicWork: () async => events.add('periodic'),
        enqueueRecoveryBackgroundWork: () async => events.add('recovery'),
        reportError: (_) => events.add('report'),
      );

      expect(events, ['run', 'initialize']);
      await initialization;
      expect(initializeCalls, 1);
      expect(events, ['run', 'initialize', 'periodic', 'recovery']);
    },
  );

  test('initializer failure is reported without blocking the app', () async {
    final events = <String>[];
    Object? reportedError;

    final initialization = bootstrapDailyGram(
      runApplication: () => events.add('run'),
      initializeBackgroundWork: () async {
        events.add('initialize');
        throw StateError('workmanager unavailable');
      },
      registerPeriodicWork: () async => events.add('periodic'),
      enqueueRecoveryBackgroundWork: () async => events.add('recovery'),
      reportError: (details) {
        events.add('report');
        reportedError = details.exception;
      },
    );

    expect(events.first, 'run');
    await expectLater(initialization, completes);
    expect(events, ['run', 'initialize', 'report']);
    expect(reportedError, isA<StateError>());
  });

  test('periodic registration failure is fail-open and reported', () async {
    final events = <String>[];

    await bootstrapDailyGram(
      runApplication: () => events.add('run'),
      initializeBackgroundWork: () async => events.add('initialize'),
      registerPeriodicWork: () async {
        events.add('periodic');
        throw StateError('periodic unavailable');
      },
      enqueueRecoveryBackgroundWork: () async => events.add('recovery'),
      reportError: (_) => events.add('report'),
    );

    expect(events, ['run', 'initialize', 'periodic', 'report', 'recovery']);
  });

  test('startup recovery enqueue failure is fail-open and reported', () async {
    final events = <String>[];

    await bootstrapDailyGram(
      runApplication: () => events.add('run'),
      initializeBackgroundWork: () async => events.add('initialize'),
      registerPeriodicWork: () async => events.add('periodic'),
      enqueueRecoveryBackgroundWork: () async {
        events.add('recovery');
        throw StateError('one-off unavailable');
      },
      reportError: (_) => events.add('report'),
    );

    expect(events, ['run', 'initialize', 'periodic', 'recovery', 'report']);
  });
}

final class _DeviceTimeSource implements DeviceTimeContextSource {
  const _DeviceTimeSource();

  @override
  Future<DeviceTimeContext> current() async => const DeviceTimeContext(
    timezoneId: 'Asia/Shanghai',
    utcOffsetMinutes: 480,
  );
}
