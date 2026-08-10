import 'dart:async';

import 'package:dailygram/app/app.dart';
import 'package:dailygram/app/app_bootstrap.dart';
import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/time/business_date_calculator.dart';
import 'package:dailygram/features/reminders/application/reminder_background_dispatcher.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:workmanager/workmanager.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  initializeTimezoneData();
  final database = AppDatabase.production();
  final reminderWorkRequests = ReminderWorkRequestService.production(
    database: database,
  );
  unawaited(
    bootstrapDailyGram(
      runApplication: () => runApp(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(database)],
          child: const DailyGramApp(),
        ),
      ),
      initializeBackgroundWork: () =>
          Workmanager().initialize(reminderBackgroundDispatcher),
      registerPeriodicWork: reminderWorkRequests.registerPeriodicSafetyNet,
      enqueueRecoveryBackgroundWork:
          reminderWorkRequests.enqueueRecoveryGeneration,
      reportError: FlutterError.reportError,
    ),
  );
}
