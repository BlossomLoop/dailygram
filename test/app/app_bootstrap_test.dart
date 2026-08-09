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
        reportError: (_) => events.add('report'),
      );

      expect(events, ['run', 'initialize']);
      await initialization;
      expect(initializeCalls, 1);
      expect(events, ['run', 'initialize']);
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
}
