import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class RecordTypeSelector extends StatelessWidget {
  const RecordTypeSelector({
    required this.value,
    required this.enabled,
    required this.onChanged,
    super.key,
  });

  final RecordType value;
  final bool enabled;
  final ValueChanged<RecordType> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final labels = {
      RecordType.boolean: l10n.habitRecordBoolean,
      RecordType.count: l10n.habitRecordCount,
      RecordType.number: l10n.habitRecordNumber,
      RecordType.duration: l10n.habitRecordDuration,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.habitRecordTypeLabel),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: RecordType.values
              .map(
                (type) => ChoiceChip(
                  label: Text(labels[type]!),
                  selected: value == type,
                  onSelected: enabled ? (_) => onChanged(type) : null,
                ),
              )
              .toList(growable: false),
        ),
        if (!enabled) ...[
          const SizedBox(height: 8),
          Text(
            l10n.habitRecordTypeLocked,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}
