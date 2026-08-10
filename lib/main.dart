import 'dart:async';

import 'package:dailygram/app/app.dart';
import 'package:dailygram/app/app_bootstrap.dart';
import 'package:dailygram/core/time/business_date_calculator.dart';
import 'package:dailygram/features/reminders/application/reminder_background_dispatcher.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:workmanager/workmanager.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  initializeTimezoneData();
  final reminderWorkRequests = ReminderWorkRequestService.production();
  unawaited(
    bootstrapDailyGram(
      runApplication: () => runApp(const ProviderScope(child: DailyGramApp())),
      initializeBackgroundWork: () =>
          Workmanager().initialize(reminderBackgroundDispatcher),
      registerPeriodicWork: reminderWorkRequests.registerPeriodicSafetyNet,
      enqueueCurrentBackgroundWork:
          reminderWorkRequests.enqueueCurrentGeneration,
      reportError: FlutterError.reportError,
    ),
  );
}
