import 'package:dailygram/features/anniversaries/application/anniversary_projection_service.dart';
import 'package:dailygram/features/anniversaries/presentation/widgets/anniversary_presentation_format.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class AnniversaryCard extends StatelessWidget {
  const AnniversaryCard({
    required this.value,
    required this.onTap,
    this.trailing,
    super.key,
  });

  final AnniversaryProjection value;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        minVerticalPadding: 12,
        title: Text(value.anniversary.name),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            '${anniversaryDateText(value.anniversary.dateSpec)} · '
            '${anniversaryDaysText(l10n, value)}',
          ),
        ),
        trailing: trailing ?? const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
