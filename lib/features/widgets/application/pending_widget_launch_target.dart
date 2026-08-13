import 'dart:async';

import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/widgets/domain/widget_launch_target.dart';

typedef WidgetHabitLookup = Future<Habit?> Function(String habitId);

abstract interface class WidgetLaunchSource {
  Stream<void> get pendingTargetAvailable;

  Future<WidgetLaunchTarget?> takePendingTarget();
}

enum WidgetLaunchOutcomeType { openToday, openHabit, todayWithWarning }

final class WidgetLaunchOutcome {
  const WidgetLaunchOutcome.openToday()
    : type = WidgetLaunchOutcomeType.openToday,
      habitId = null;

  const WidgetLaunchOutcome.openHabit(String targetHabitId)
    : type = WidgetLaunchOutcomeType.openHabit,
      habitId = targetHabitId;

  const WidgetLaunchOutcome.todayWithWarning()
    : type = WidgetLaunchOutcomeType.todayWithWarning,
      habitId = null;

  final WidgetLaunchOutcomeType type;
  final String? habitId;

  @override
  bool operator ==(Object other) =>
      other is WidgetLaunchOutcome &&
      other.type == type &&
      other.habitId == habitId;

  @override
  int get hashCode => Object.hash(type, habitId);
}

final class PendingWidgetLaunchTarget {
  factory PendingWidgetLaunchTarget({
    required WidgetLaunchSource source,
    required WidgetHabitLookup habitLookup,
  }) => PendingWidgetLaunchTarget._(source, habitLookup);

  PendingWidgetLaunchTarget._(this._source, this._habitLookup);

  final WidgetLaunchSource _source;
  final WidgetHabitLookup _habitLookup;
  final StreamController<WidgetLaunchOutcome> _outcomes =
      StreamController.broadcast();
  StreamSubscription<void>? _subscription;
  Future<void> _pullQueue = Future.value();
  WidgetLaunchTarget? _pendingTarget;
  int _generation = 0;
  int? _resolvingGeneration;
  bool _navigationReady = false;
  bool _started = false;
  bool _disposed = false;

  Stream<WidgetLaunchOutcome> get outcomes => _outcomes.stream;

  Future<void> start() async {
    if (_started || _disposed) return;
    _started = true;
    _subscription ??= _source.pendingTargetAvailable.listen(
      (_) => _enqueuePull(),
    );
    await _enqueuePull();
  }

  void setNavigationReady(bool ready) {
    if (_disposed) return;
    _navigationReady = ready;
    if (ready) _resolvePendingTarget();
  }

  Future<void> _enqueuePull() {
    _pullQueue = _pullQueue.then((_) => _readPendingTarget());
    return _pullQueue;
  }

  Future<void> _readPendingTarget() async {
    if (_disposed) return;
    WidgetLaunchTarget? target;
    try {
      target = await _source.takePendingTarget();
    } on Object {
      return;
    }
    if (_disposed || target == null) return;
    _pendingTarget = target;
    _generation += 1;
    if (_navigationReady) _resolvePendingTarget();
  }

  void _resolvePendingTarget() {
    final target = _pendingTarget;
    final generation = _generation;
    if (!_navigationReady ||
        target == null ||
        _resolvingGeneration == generation) {
      return;
    }
    _resolvingGeneration = generation;
    unawaited(_resolve(target, generation));
  }

  Future<void> _resolve(WidgetLaunchTarget target, int generation) async {
    final outcome = await _resolveOutcome(target);
    if (_disposed || generation != _generation) return;
    _resolvingGeneration = null;
    if (!_navigationReady) return;
    _pendingTarget = null;
    _outcomes.add(outcome);
  }

  Future<WidgetLaunchOutcome> _resolveOutcome(WidgetLaunchTarget target) async {
    if (target.payloadVersion != 1) {
      return const WidgetLaunchOutcome.todayWithWarning();
    }
    if (target.kind == WidgetLaunchTargetKind.today) {
      return const WidgetLaunchOutcome.openToday();
    }
    final habitId = target.habitId;
    if (habitId == null || habitId.trim().isEmpty) {
      return const WidgetLaunchOutcome.todayWithWarning();
    }
    try {
      final habit = await _habitLookup(habitId);
      if (habit == null || habit.status == HabitStatus.archived) {
        return const WidgetLaunchOutcome.todayWithWarning();
      }
      return WidgetLaunchOutcome.openHabit(habit.id);
    } on Object {
      return const WidgetLaunchOutcome.todayWithWarning();
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _subscription?.cancel();
    await _pullQueue;
    await _outcomes.close();
  }
}
