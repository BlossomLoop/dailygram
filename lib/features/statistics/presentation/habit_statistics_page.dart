import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class HabitStatisticsPage extends StatelessWidget {
  const HabitStatisticsPage({required this.habitId, super.key});

  final String habitId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context).statisticsTab)),
      body: Center(child: Text(AppLocalizations.of(context).statisticsTab)),
    );
  }
}
