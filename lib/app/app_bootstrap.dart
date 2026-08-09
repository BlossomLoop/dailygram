import 'package:flutter/foundation.dart';

typedef DailyGramAppRunner = void Function();
typedef DailyGramBackgroundInitializer = Future<void> Function();
typedef DailyGramBootstrapErrorReporter =
    void Function(FlutterErrorDetails details);

Future<void> bootstrapDailyGram({
  required DailyGramAppRunner runApplication,
  required DailyGramBackgroundInitializer initializeBackgroundWork,
  required DailyGramBootstrapErrorReporter reportError,
}) async {
  runApplication();
  try {
    await initializeBackgroundWork();
  } on Object catch (error, stackTrace) {
    reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'dailygram bootstrap',
        context: ErrorDescription('initializing background reminder work'),
      ),
    );
  }
}
