import 'package:dailygram/core/database/app_database.dart';
import 'package:flutter/material.dart';

typedef DailyGramAppRunner = void Function();
typedef DailyGramBackgroundInitializer = Future<void> Function();
typedef DailyGramBackgroundRegistrar = Future<void> Function();
typedef DailyGramBootstrapErrorReporter =
    void Function(FlutterErrorDetails details);
typedef AppDatabaseOpener = Future<AppDatabase> Function();
typedef AppDatabaseWidgetBuilder = Widget Function(AppDatabase database);
typedef AppDatabaseOpenedCallback = void Function(AppDatabase database);

final class AppDatabaseBootstrapGate extends StatefulWidget {
  const AppDatabaseBootstrapGate({
    required this.openDatabase,
    required this.builder,
    this.onDatabaseOpened,
    super.key,
  });

  final AppDatabaseOpener openDatabase;
  final AppDatabaseWidgetBuilder builder;
  final AppDatabaseOpenedCallback? onDatabaseOpened;

  @override
  State<AppDatabaseBootstrapGate> createState() =>
      _AppDatabaseBootstrapGateState();
}

final class _AppDatabaseBootstrapGateState
    extends State<AppDatabaseBootstrapGate> {
  late Future<AppDatabase> _database;

  @override
  void initState() {
    super.initState();
    _open();
  }

  void _open() {
    _database = widget.openDatabase().then((database) {
      widget.onDatabaseOpened?.call(database);
      return database;
    });
  }

  void _retry() {
    setState(_open);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppDatabase>(
      future: _database,
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return widget.builder(snapshot.requireData);
        }
        if (snapshot.hasError) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            home: Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('无法启动 DailyGram，请重试'),
                    const SizedBox(height: 16),
                    FilledButton(onPressed: _retry, child: const Text('重试')),
                  ],
                ),
              ),
            ),
          );
        }
        return const MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(body: Center(child: CircularProgressIndicator())),
        );
      },
    );
  }
}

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
