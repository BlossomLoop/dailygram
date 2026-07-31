import 'package:dailygram/app/view/foundation_placeholder_page.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class StatisticsPage extends StatelessWidget {
  const StatisticsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return FoundationPlaceholderPage(
      title: AppLocalizations.of(context).statisticsTab,
    );
  }
}
