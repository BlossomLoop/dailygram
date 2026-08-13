import 'dart:async';

import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/widgets/application/pending_widget_launch_target.dart';
import 'package:dailygram/features/widgets/domain/widget_launch_target.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('today waits for navigation readiness and is consumed once', () async {
    final source = _Source([const WidgetLaunchTarget.today(payloadVersion: 1)]);
    final pending = PendingWidgetLaunchTarget(
      source: source,
      habitLookup: (_) async => null,
    );
    final outcomes = <WidgetLaunchOutcome>[];
    final subscription = pending.outcomes.listen(outcomes.add);

    await pending.start();
    expect(outcomes, isEmpty);
    pending.setNavigationReady(true);
    await pumpEventQueue();
    expect(outcomes, [const WidgetLaunchOutcome.openToday()]);
    pending.setNavigationReady(true);
    await pumpEventQueue();
    expect(outcomes, hasLength(1));

    await subscription.cancel();
    await pending.dispose();
  });

  test('habit opens only when current habit is not archived', () async {
    for (final status in [HabitStatus.active, HabitStatus.paused]) {
      final source = _Source([
        const WidgetLaunchTarget.habit(habitId: 'habit', payloadVersion: 1),
      ]);
      final pending = PendingWidgetLaunchTarget(
        source: source,
        habitLookup: (_) async => _habit(status),
      );
      final outcome = pending.outcomes.first;
      pending.setNavigationReady(true);
      await pending.start();
      expect(await outcome, const WidgetLaunchOutcome.openHabit('habit'));
      await pending.dispose();
    }

    for (final lookup in <WidgetHabitLookup>[
      (_) async => _habit(HabitStatus.archived),
      (_) async => null,
      (_) => Future<Habit?>.error(StateError('busy')),
    ]) {
      final source = _Source([
        const WidgetLaunchTarget.habit(habitId: 'habit', payloadVersion: 1),
      ]);
      final pending = PendingWidgetLaunchTarget(
        source: source,
        habitLookup: lookup,
      );
      final outcome = pending.outcomes.first;
      pending.setNavigationReady(true);
      await pending.start();
      expect(await outcome, const WidgetLaunchOutcome.todayWithWarning());
      await pending.dispose();
    }
  });

  test('newer hot target fences an older async habit lookup', () async {
    final oldLookup = Completer<Habit?>();
    final source = _Source([
      const WidgetLaunchTarget.habit(habitId: 'old', payloadVersion: 1),
    ]);
    final pending = PendingWidgetLaunchTarget(
      source: source,
      habitLookup: (id) => id == 'old'
          ? oldLookup.future
          : Future.value(_habit(HabitStatus.active, id)),
    );
    final outcomes = <WidgetLaunchOutcome>[];
    final subscription = pending.outcomes.listen(outcomes.add);
    pending.setNavigationReady(true);
    await pending.start();
    source.emit(
      const WidgetLaunchTarget.habit(habitId: 'new', payloadVersion: 1),
    );
    await pumpEventQueue();
    oldLookup.complete(_habit(HabitStatus.active, 'old'));
    await pumpEventQueue();

    expect(outcomes, [const WidgetLaunchOutcome.openHabit('new')]);
    await subscription.cancel();
    await pending.dispose();
  });
}

final class _Source implements WidgetLaunchSource {
  _Source([List<WidgetLaunchTarget> pending = const []])
    : _pending = [...pending];

  final List<WidgetLaunchTarget> _pending;
  final StreamController<void> _availability = StreamController.broadcast();

  @override
  Stream<void> get pendingTargetAvailable => _availability.stream;

  @override
  Future<WidgetLaunchTarget?> takePendingTarget() async =>
      _pending.isEmpty ? null : _pending.removeAt(0);

  void emit(WidgetLaunchTarget target) {
    _pending.add(target);
    _availability.add(null);
  }
}

Habit _habit(HabitStatus status, [String id = 'habit']) => Habit(
  id: id,
  name: 'Habit',
  recordType: RecordType.boolean,
  unit: 'times',
  targetValueMilli: 1000,
  widgetStepMilli: 1000,
  colorToken: 'blue',
  sortOrder: 0,
  status: status,
  startsOn: BusinessDate.parse('2026-01-01'),
  createdAtUtc: DateTime.utc(2026),
  updatedAtUtc: DateTime.utc(2026),
);
