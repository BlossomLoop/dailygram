import 'dart:async';

import 'package:dailygram/features/anniversaries/domain/anniversary.dart';
import 'package:dailygram/features/habits/domain/habit.dart';

typedef NotificationHabitLookup = Future<Habit?> Function(String habitId);
typedef NotificationAnniversaryLookup =
    Future<Anniversary?> Function(String anniversaryId);

enum NotificationLaunchOwnerType { habit, anniversary }

final class NotificationLaunchTarget {
  const NotificationLaunchTarget({
    required this.ownerType,
    required this.ownerId,
    required this.payloadVersion,
  });

  final NotificationLaunchOwnerType ownerType;
  final String ownerId;
  final int payloadVersion;
}

abstract interface class NotificationLaunchSource {
  Stream<void> get pendingTargetAvailable;

  Future<NotificationLaunchTarget?> takePendingTarget();
}

enum NotificationLaunchOutcomeType {
  openHabit,
  openAnniversary,
  todayWithWarning,
}

final class NotificationLaunchOutcome {
  const NotificationLaunchOutcome.openHabit(String targetHabitId)
    : type = NotificationLaunchOutcomeType.openHabit,
      habitId = targetHabitId,
      anniversaryId = null;

  const NotificationLaunchOutcome.openAnniversary(String targetAnniversaryId)
    : type = NotificationLaunchOutcomeType.openAnniversary,
      habitId = null,
      anniversaryId = targetAnniversaryId;

  const NotificationLaunchOutcome.todayWithWarning()
    : type = NotificationLaunchOutcomeType.todayWithWarning,
      habitId = null,
      anniversaryId = null;

  final NotificationLaunchOutcomeType type;
  final String? habitId;
  final String? anniversaryId;

  @override
  bool operator ==(Object other) =>
      other is NotificationLaunchOutcome &&
      other.type == type &&
      other.habitId == habitId &&
      other.anniversaryId == anniversaryId;

  @override
  int get hashCode => Object.hash(type, habitId, anniversaryId);
}

final class PendingNotificationTarget {
  factory PendingNotificationTarget({
    required NotificationLaunchSource source,
    required NotificationHabitLookup habitLookup,
    required NotificationAnniversaryLookup anniversaryLookup,
  }) => PendingNotificationTarget._(source, habitLookup, anniversaryLookup);

  PendingNotificationTarget._(
    this._source,
    this._habitLookup,
    this._anniversaryLookup,
  );

  final NotificationLaunchSource _source;
  final NotificationHabitLookup _habitLookup;
  final NotificationAnniversaryLookup _anniversaryLookup;
  final StreamController<NotificationLaunchOutcome> _outcomes =
      StreamController.broadcast();
  StreamSubscription<void>? _subscription;
  Future<void> _pullQueue = Future.value();
  NotificationLaunchTarget? _pendingTarget;
  int _generation = 0;
  int? _resolvingGeneration;
  bool _navigationReady = false;
  bool _started = false;
  bool _disposed = false;

  Stream<NotificationLaunchOutcome> get outcomes => _outcomes.stream;

  bool get hasPendingTarget => _pendingTarget != null;

  Future<void> start() async {
    if (_started || _disposed) return;
    _started = true;
    _subscription ??= _source.pendingTargetAvailable.listen((_) {
      _enqueuePull();
    });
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
    NotificationLaunchTarget? target;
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

  Future<void> _resolve(NotificationLaunchTarget target, int generation) async {
    final outcome = await _resolveOutcome(target);
    if (_disposed || generation != _generation) return;
    _resolvingGeneration = null;
    if (!_navigationReady) return;
    _pendingTarget = null;
    _outcomes.add(outcome);
  }

  Future<NotificationLaunchOutcome> _resolveOutcome(
    NotificationLaunchTarget target,
  ) async {
    if (target.ownerId.trim().isEmpty) {
      return const NotificationLaunchOutcome.todayWithWarning();
    }
    return switch (target.ownerType) {
      NotificationLaunchOwnerType.habit => _resolveHabit(target),
      NotificationLaunchOwnerType.anniversary => _resolveAnniversary(target),
    };
  }

  Future<NotificationLaunchOutcome> _resolveHabit(
    NotificationLaunchTarget target,
  ) async {
    if (target.payloadVersion != 1) {
      return const NotificationLaunchOutcome.todayWithWarning();
    }
    try {
      final habit = await _habitLookup(target.ownerId);
      if (habit == null || habit.status == HabitStatus.archived) {
        return const NotificationLaunchOutcome.todayWithWarning();
      }
      return NotificationLaunchOutcome.openHabit(habit.id);
    } on Object {
      return const NotificationLaunchOutcome.todayWithWarning();
    }
  }

  Future<NotificationLaunchOutcome> _resolveAnniversary(
    NotificationLaunchTarget target,
  ) async {
    if (target.payloadVersion != 2) {
      return const NotificationLaunchOutcome.todayWithWarning();
    }
    try {
      final anniversary = await _anniversaryLookup(target.ownerId);
      if (anniversary == null ||
          anniversary.status == AnniversaryStatus.archived) {
        return const NotificationLaunchOutcome.todayWithWarning();
      }
      return NotificationLaunchOutcome.openAnniversary(anniversary.id);
    } on Object {
      return const NotificationLaunchOutcome.todayWithWarning();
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
