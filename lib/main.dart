import 'package:dailygram/app/app.dart';
import 'package:dailygram/core/time/business_date_calculator.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  initializeTimezoneData();
  runApp(const ProviderScope(child: DailyGramApp()));
}
