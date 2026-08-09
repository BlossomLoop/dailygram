import 'dart:collection';

import 'package:dailygram/core/time/business_date.dart';

enum ReminderKind {
  primary('primary'),
  followUp('follow_up');

  const ReminderKind(this.code);
  final String code;
}

final class ReminderSourceTime {
  ReminderSourceTime({required String id, required this.minuteOfDay})
    : id = id.trim() {
    if (this.id.isEmpty) {
      throw ArgumentError.value(id, 'id', 'Must not be blank.');
    }
    if (minuteOfDay < 0 || minuteOfDay > 1439) {
      throw ArgumentError.value(
        minuteOfDay,
        'minuteOfDay',
        'Must be between 0 and 1439.',
      );
    }
  }

  final String id;
  final int minuteOfDay;
}

final class ReminderPlan {
  ReminderPlan({
    required this.id,
    required this.habitId,
    required this.sourceTimeId,
    required this.businessDate,
    required this.fireAtUtc,
    required this.expiresAtUtc,
    required this.kind,
    required this.sequence,
    required this.scheduleRevision,
    required this.payloadVersion,
    required this.payloadJson,
  }) {
    if (!fireAtUtc.isUtc || !expiresAtUtc.isUtc) {
      throw ArgumentError('Reminder plan instants must be UTC.');
    }
    if (!expiresAtUtc.isAfter(fireAtUtc)) {
      throw ArgumentError('Reminder expiry must be after its fire instant.');
    }
    if (scheduleRevision < 1 || payloadVersion < 1) {
      throw ArgumentError('Reminder versions must be positive.');
    }
    if ((kind == ReminderKind.primary && sequence != 0) ||
        (kind == ReminderKind.followUp && (sequence < 1 || sequence > 3))) {
      throw ArgumentError('Reminder kind and sequence do not match.');
    }
  }

  final String id;
  final String habitId;
  final String sourceTimeId;
  final BusinessDate businessDate;
  final DateTime fireAtUtc;
  final DateTime expiresAtUtc;
  final ReminderKind kind;
  final int sequence;
  final int scheduleRevision;
  final int payloadVersion;
  final String payloadJson;
}

final class ReminderPlanningResult {
  ReminderPlanningResult({
    required List<ReminderPlan> candidates,
    required List<ReminderPlan> withinCapacity,
  }) : candidates = UnmodifiableListView(List.of(candidates)),
       withinCapacity = UnmodifiableListView(List.of(withinCapacity));

  final List<ReminderPlan> candidates;
  final List<ReminderPlan> withinCapacity;
  int get deferredCount => candidates.length - withinCapacity.length;
}
