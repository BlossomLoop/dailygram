import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/features/habits/application/habit_management_controller.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/presentation/widgets/habit_status_section.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class HabitsPage extends ConsumerStatefulWidget {
  const HabitsPage({super.key});

  @override
  ConsumerState<HabitsPage> createState() => _HabitsPageState();
}

class _HabitsPageState extends ConsumerState<HabitsPage> {
  List<Habit>? _activeOverride;
  bool _reordering = false;
  String? _errorMessage;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final habits = ref.watch(allHabitsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.habitsTitle),
        actions: [
          IconButton(
            tooltip: l10n.createHabitTitle,
            onPressed: () => context.push('/habits/new'),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: habits.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => _SafeState(
          message: l10n.habitReadFailed,
          onRetry: () => ref.invalidate(allHabitsProvider),
        ),
        data: (value) => _buildHabits(l10n, value),
      ),
    );
  }

  Widget _buildHabits(AppLocalizations l10n, List<Habit> habits) {
    final active = _activeOverride ?? _ofStatus(habits, HabitStatus.active);
    final paused = _ofStatus(habits, HabitStatus.paused);
    final archived = _ofStatus(habits, HabitStatus.archived);
    if (active.isEmpty && paused.isEmpty && archived.isEmpty) {
      return _SafeState(
        message: l10n.habitsEmpty,
        actionLabel: l10n.createHabitTitle,
        onRetry: () => context.push('/habits/new'),
      );
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        if (_errorMessage != null)
          Semantics(
            liveRegion: true,
            child: MaterialBanner(
              content: Text(_errorMessage!),
              actions: [
                TextButton(
                  onPressed: () => setState(() => _errorMessage = null),
                  child: Text(l10n.confirmAction),
                ),
              ],
            ),
          ),
        if (active.isNotEmpty)
          HabitStatusSection(
            title: l10n.habitStatusActive,
            initiallyExpanded: true,
            sectionKey: const PageStorageKey('active-habits'),
            children: [
              ReorderableListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                itemCount: active.length,
                onReorderItem: (oldIndex, newIndex) =>
                    _reorderActive(active, oldIndex, newIndex),
                itemBuilder: (context, index) => _HabitTile(
                  key: ValueKey(active[index].id),
                  habit: active[index],
                  reorderIndex: index,
                ),
              ),
            ],
          ),
        if (paused.isNotEmpty)
          HabitStatusSection(
            title: l10n.habitStatusPaused,
            initiallyExpanded: false,
            sectionKey: const PageStorageKey('paused-habits'),
            children: paused
                .map(
                  (habit) => _HabitTile(key: ValueKey(habit.id), habit: habit),
                )
                .toList(),
          ),
        if (archived.isNotEmpty)
          HabitStatusSection(
            title: l10n.habitStatusArchived,
            initiallyExpanded: false,
            sectionKey: const PageStorageKey('archived-habits'),
            children: archived
                .map(
                  (habit) => _HabitTile(key: ValueKey(habit.id), habit: habit),
                )
                .toList(),
          ),
      ],
    );
  }

  Future<void> _reorderActive(
    List<Habit> active,
    int oldIndex,
    int newIndex,
  ) async {
    if (_reordering || oldIndex == newIndex) return;
    final reordered = List<Habit>.of(active);
    final moved = reordered.removeAt(oldIndex);
    reordered.insert(newIndex, moved);
    setState(() {
      _reordering = true;
      _activeOverride = reordered;
      _errorMessage = null;
    });
    final controller = ref.read(habitManagementControllerProvider);
    final result = await controller.reorder(
      HabitStatus.active,
      reordered.map((habit) => habit.id).toList(growable: false),
    );
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _reordering = false;
      _activeOverride = null;
      _errorMessage = switch (result) {
        HabitManagementWriteResult.success => null,
        HabitManagementWriteResult.failure => l10n.habitOperationFailed,
        HabitManagementWriteResult.busy => l10n.habitOperationBusy,
      };
    });
    if (result != HabitManagementWriteResult.success) {
      ref.invalidate(allHabitsProvider);
    }
  }

  List<Habit> _ofStatus(List<Habit> habits, HabitStatus status) {
    final result = habits.where((habit) => habit.status == status).toList();
    result.sort((left, right) {
      final order = left.sortOrder.compareTo(right.sortOrder);
      return order != 0 ? order : left.id.compareTo(right.id);
    });
    return result;
  }
}

class _HabitTile extends StatelessWidget {
  const _HabitTile({required this.habit, this.reorderIndex, super.key});

  final Habit habit;
  final int? reorderIndex;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(habit.name),
      trailing: reorderIndex == null
          ? const Icon(Icons.chevron_right)
          : ReorderableDragStartListener(
              key: ValueKey('habit-drag-${habit.id}'),
              index: reorderIndex!,
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: Icon(Icons.drag_handle),
              ),
            ),
      onTap: () => context.push('/habits/${habit.id}'),
    );
  }
}

class _SafeState extends StatelessWidget {
  const _SafeState({required this.message, this.onRetry, this.actionLabel});

  final String message;
  final VoidCallback? onRetry;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              FilledButton(
                onPressed: onRetry,
                child: Text(
                  actionLabel ?? AppLocalizations.of(context).retryAction,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
