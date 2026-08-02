import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/presentation/record_value_codec.dart';
import 'package:dailygram/features/records/application/historical_record_controller.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class HistoricalRecordPage extends ConsumerStatefulWidget {
  const HistoricalRecordPage({required this.keyValue, super.key});

  static const valueFieldKey = ValueKey('historical-record-value');

  final HistoricalRecordKey keyValue;

  @override
  ConsumerState<HistoricalRecordPage> createState() =>
      _HistoricalRecordPageState();
}

class _HistoricalRecordPageState extends ConsumerState<HistoricalRecordPage> {
  final TextEditingController _valueController = TextEditingController();
  bool _initialized = false;
  String? _inputError;
  String? _writeFailure;

  @override
  void didUpdateWidget(covariant HistoricalRecordPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.keyValue == widget.keyValue) return;
    _valueController.clear();
    _initialized = false;
    _inputError = null;
    _writeFailure = null;
  }

  @override
  void dispose() {
    _valueController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final habit = ref.watch(habitByIdProvider(widget.keyValue.habitId));
    final record = ref.watch(historicalRecordProvider(widget.keyValue));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.historicalRecordTitle)),
      body: _buildBody(l10n, habit, record),
    );
  }

  Widget _buildBody(
    AppLocalizations l10n,
    AsyncValue<Habit?> habit,
    AsyncValue<HabitRecord?> record,
  ) {
    if (habit.isLoading || record.isLoading) {
      return Center(
        child: Semantics(
          label: l10n.historicalRecordLoading,
          child: const CircularProgressIndicator(),
        ),
      );
    }
    if (habit.hasError || record.hasError) {
      return _HistoricalReadFailure(
        onRetry: () {
          ref.invalidate(habitByIdProvider(widget.keyValue.habitId));
          ref.invalidate(historicalRecordProvider(widget.keyValue));
        },
      );
    }
    final habitValue = habit.value;
    if (habitValue == null) return const _MissingHabit();
    final recordValue = record.value;
    if (!_initialized) {
      _valueController.text = formatRecordValue(
        recordValue?.valueMilli ?? 0,
        habitValue.recordType,
      );
      _initialized = true;
    }
    return _buildEditor(l10n, habitValue, recordValue);
  }

  Widget _buildEditor(AppLocalizations l10n, Habit habit, HabitRecord? record) {
    final controller = ref.watch(historicalRecordControllerProvider);
    final pending = controller.isPending(widget.keyValue);
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Text(habit.name, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 16),
          _MetadataRow(
            label: l10n.historicalRecordDate,
            value: widget.keyValue.businessDate.toString(),
          ),
          _MetadataRow(
            label: l10n.habitDetailType,
            value: _recordTypeLabel(l10n, habit.recordType),
          ),
          _MetadataRow(label: l10n.habitDetailUnit, value: habit.unit),
          if (habit.status == HabitStatus.archived)
            _MetadataRow(
              label: l10n.habitDetailStatus,
              value: l10n.habitStatusArchived,
            ),
          if (record != null)
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 16),
              child: Text(
                l10n.historicalRecordOriginalValue(
                  formatRecordValue(record.valueMilli, habit.recordType),
                  habit.unit,
                ),
              ),
            )
          else
            const SizedBox(height: 16),
          TextField(
            key: HistoricalRecordPage.valueFieldKey,
            controller: _valueController,
            enabled: !pending,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: l10n.historicalRecordValueLabel,
              suffixText: habit.unit,
              errorText: _inputError,
            ),
            onChanged: (_) {
              if (_inputError != null || _writeFailure != null) {
                setState(() {
                  _inputError = null;
                  _writeFailure = null;
                });
              }
            },
          ),
          if (_writeFailure != null) ...[
            const SizedBox(height: 12),
            Text(
              _writeFailure!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: pending ? null : () => _save(habit, controller),
            child: Text(
              pending ? l10n.historicalRecordSaving : l10n.saveAction,
            ),
          ),
          if (record != null) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              onPressed: pending ? null : () => _confirmDelete(controller),
              icon: const Icon(Icons.delete_outline),
              label: Text(l10n.historicalRecordDeleteAction),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _save(Habit habit, HistoricalRecordController controller) async {
    final l10n = AppLocalizations.of(context);
    final value = parseRecordValue(_valueController.text, habit.recordType);
    if (value == null || value < 0) {
      setState(() {
        _inputError = l10n.historicalRecordInvalidValue;
        _writeFailure = null;
      });
      return;
    }
    setState(() {
      _inputError = null;
      _writeFailure = null;
    });
    final result = await controller.setValue(widget.keyValue, value);
    if (!mounted) return;
    _handleWriteResult(result, controller);
  }

  Future<void> _confirmDelete(HistoricalRecordController controller) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.historicalRecordDeleteTitle),
        content: Text(l10n.historicalRecordDeleteMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancelAction),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.historicalRecordDeleteConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _writeFailure = null);
    final result = await controller.delete(widget.keyValue);
    if (!mounted) return;
    if (result == HistoricalRecordWriteResult.success) {
      _valueController.text = '0';
    }
    _handleWriteResult(result, controller);
  }

  void _handleWriteResult(
    HistoricalRecordWriteResult result,
    HistoricalRecordController controller,
  ) {
    if (result == HistoricalRecordWriteResult.busy) return;
    setState(() {
      _writeFailure = result == HistoricalRecordWriteResult.failure
          ? controller.failureFor(widget.keyValue)?.userMessage ??
                AppLocalizations.of(context).historicalRecordWriteFailed
          : null;
    });
  }
}

class InvalidHistoricalRecordDatePage extends StatelessWidget {
  const InvalidHistoricalRecordDatePage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(AppLocalizations.of(context).historicalRecordTitle),
    ),
    body: Center(
      child: Text(AppLocalizations.of(context).historicalRecordInvalidDate),
    ),
  );
}

class _MetadataRow extends StatelessWidget {
  const _MetadataRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: Text(value),
  );
}

class _HistoricalReadFailure extends ConsumerWidget {
  const _HistoricalReadFailure({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(AppLocalizations.of(context).historicalRecordReadFailed),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: onRetry,
          child: Text(AppLocalizations.of(context).retryAction),
        ),
      ],
    ),
  );
}

class _MissingHabit extends StatelessWidget {
  const _MissingHabit();

  @override
  Widget build(BuildContext context) =>
      Center(child: Text(AppLocalizations.of(context).habitNotFound));
}

String _recordTypeLabel(AppLocalizations l10n, RecordType type) =>
    switch (type) {
      RecordType.boolean => l10n.habitRecordBoolean,
      RecordType.count => l10n.habitRecordCount,
      RecordType.number => l10n.habitRecordNumber,
      RecordType.duration => l10n.habitRecordDuration,
    };
