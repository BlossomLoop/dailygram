import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class FoundationPlaceholderPage extends StatelessWidget {
  const FoundationPlaceholderPage({required this.title, super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Text(AppLocalizations.of(context).foundationPlaceholder),
      ),
    );
  }
}
