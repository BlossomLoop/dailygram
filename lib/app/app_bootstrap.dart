import 'package:flutter/foundation.dart';

typedef DailyGramAppRunner = void Function();
typedef DailyGramBackgroundInitializer = Future<void> Function();
typedef DailyGramBackgroundRegistrar = Future<void> Function();
typedef DailyGramBootstrapErrorReporter =
    void Function(FlutterErrorDetails details);

Future<void> bootstrapDailyGram({
  required DailyGramAppRunner runApplication,
  required DailyGramBackgroundInitializer initializeBackgroundWork,
  required DailyGramBackgroundRegistrar registerPeriodicWork,
  required DailyGramBackgroundRegistrar enqueueRecoveryBackgroundWork,
  required DailyGramBootstrapErrorReporter reportError,
}) async {
  runApplication();
  try {
    await initializeBackgroundWork();
  } on Object catch (error, stackTrace) {
    _reportBootstrapError(reportError, error, stackTrace);
    return;
  }
  await _runFailOpen(registerPeriodicWork, reportError);
  await _runFailOpen(enqueueRecoveryBackgroundWork, reportError);
}

Future<void> _runFailOpen(
  DailyGramBackgroundRegistrar operation,
  DailyGramBootstrapErrorReporter reportError,
) async {
  try {
    await operation();
  } on Object catch (error, stackTrace) {
    _reportBootstrapError(reportError, error, stackTrace);
  }
}

void _reportBootstrapError(
  DailyGramBootstrapErrorReporter reportError,
  Object error,
  StackTrace stackTrace,
) {
  reportError(
    FlutterErrorDetails(
      exception: error,
      stack: stackTrace,
      library: 'dailygram bootstrap',
      context: ErrorDescription('initializing background reminder work'),
    ),
  );
}
