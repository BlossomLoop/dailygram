import 'package:dailygram/app/app_bootstrap.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
