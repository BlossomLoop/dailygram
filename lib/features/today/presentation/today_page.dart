import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_projection_service.dart';
import 'package:dailygram/features/today/application/today_record_controller.dart';
import 'package:dailygram/features/anniversaries/presentation/widgets/today_anniversaries_section.dart';
import 'package:dailygram/features/today/domain/today_habit_item.dart';
import 'package:dailygram/features/today/presentation/widgets/today_empty_state.dart';
import 'package:dailygram/features/today/presentation/widgets/today_habit_card.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderException;
import 'package:go_router/go_router.dart';

class TodayPage extends ConsumerStatefulWidget {
  const TodayPage({super.key});

  static const habitsButtonKey = ValueKey('today-all-habits');
  static const createHabitButtonKey = ValueKey('today-create-habit');
  static const anniversariesButtonKey = ValueKey('today-anniversaries');

  @override
  ConsumerState<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends ConsumerState<TodayPage> {
  final Map<String, String> _writeFailureMessages = <String, String>{};

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final items = ref.watch(todayItemsProvider);
    final anniversaries = ref.watch(todayAnniversaryProjectionProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.todayTab),
        actions: [
          IconButton(
            key: TodayPage.anniversariesButtonKey,
            tooltip: l10n.anniversaryTitle,
            onPressed: () => context.push('/anniversaries'),
            icon: const Icon(Icons.event_outlined),
          ),
          IconButton(
            key: TodayPage.createHabitButtonKey,
            tooltip: l10n.createHabitTitle,
            onPressed: () => context.push('/habits/new'),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: items.when(
        loading: () => Center(
          child: Semantics(
            label: l10n.todayLoadingLabel,
            child: const CircularProgressIndicator(),
          ),
        ),
        error: (error, _) => _TodayFailureState(
          message: _readFailureMessage(l10n, error),
          onRetry: () => ref.invalidate(todayItemsProvider),
        ),
        data: (value) => value.isEmpty && anniversaries.value?.isEmpty == true
            ? TodayEmptyState(
                onCreateHabit: () => context.push('/habits/new'),
                onOpenHabits: () => context.push('/habits'),
                onCreateAnniversary: () => context.push('/anniversaries/new'),
                allHabitsButtonKey: TodayPage.habitsButtonKey,
              )
            : _buildItems(
                value,
                ref.watch(todayRecordControllerProvider),
                anniversaries,
              ),
      ),
    );
  }

  Widget _buildItems(
    List<TodayHabitItem> items,
    TodayRecordController controller,
    AsyncValue<List<AnniversaryProjection>> anniversaries,
  ) {
    final completed = items.where((item) => item.isComplete).length;
    final allComplete = completed == items.length;
    return CustomScrollView(
      slivers: [
        if (items.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            sliver: SliverToBoxAdapter(
              child: _TodaySummary(
                completed: completed,
                total: items.length,
                allComplete: allComplete,
              ),
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          sliver: SliverToBoxAdapter(
            child: anniversaries.when(
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(),
                ),
              ),
              error: (_, _) => TodayAnniversariesFailure(
                onRetry: () =>
                    ref.invalidate(todayAnniversaryProjectionProvider),
              ),
              data: (values) => TodayAnniversariesSection(
                values: values,
                onOpen: (id) => context.push('/anniversaries/$id'),
                onOpenAll: () => context.push('/anniversaries'),
                onCreate: () => context.push('/anniversaries/new'),
              ),
            ),
          ),
        ),
        if (items.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            sliver: SliverToBoxAdapter(
              child: OutlinedButton.icon(
                onPressed: () => context.push('/habits/new'),
                icon: const Icon(Icons.add),
                label: Text(AppLocalizations.of(context).todayCreateFirstHabit),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            sliver: SliverList.separated(
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final item = items[index];
                return TodayHabitCard(
                  item: item,
                  pending: controller.isPending(item.habit.id),
                  failureMessage: _writeFailureMessages[item.habit.id],
                  onRecord: () => _record(item, controller),
                  onOpenDetails: () => context.push('/habits/${item.habit.id}'),
                );
              },
            ),
          ),
      ],
    );
  }

  Future<void> _record(
    TodayHabitItem item,
    TodayRecordController controller,
  ) async {
    setState(() => _writeFailureMessages.remove(item.habit.id));
    final result = await controller.record(item);
    if (!mounted || result == TodayRecordWriteResult.busy) return;
    setState(() {
      if (result == TodayRecordWriteResult.failure) {
        final message = controller.failureFor(item.habit.id)?.userMessage;
        if (message != null) {
          _writeFailureMessages[item.habit.id] = message;
        }
      } else {
        _writeFailureMessages.remove(item.habit.id);
      }
    });
  }
}

class _TodaySummary extends StatelessWidget {
  const _TodaySummary({
    required this.completed,
    required this.total,
    required this.allComplete,
  });

  final int completed;
  final int total;
  final bool allComplete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              allComplete ? l10n.todayAllComplete : l10n.todayKeepGoing,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              l10n.todayCompletedSummary(completed, total),
              style: theme.textTheme.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }
}

class _TodayFailureState extends StatelessWidget {
  const _TodayFailureState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onRetry,
              child: Text(AppLocalizations.of(context).retryAction),
            ),
          ],
        ),
      ),
    );
  }
}

String _readFailureMessage(AppLocalizations l10n, Object error) {
  var cause = error;
  while (cause is ProviderException) {
    cause = cause.exception;
  }
  return cause is AppFailure ? cause.userMessage : l10n.todayUnknownReadFailure;
}
