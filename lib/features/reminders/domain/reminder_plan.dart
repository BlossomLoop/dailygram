import 'dart:collection';

import 'package:dailygram/core/time/business_date.dart';

enum ReminderKind {
  primary('primary'),
  followUp('follow_up'),
  anniversary('anniversary');

  const ReminderKind(this.code);
  final String code;
}

enum ReminderOwnerType { habit, anniversary }

final class ReminderOwner {
  const ReminderOwner.habit(String id) : this._(ReminderOwnerType.habit, id);

  const ReminderOwner.anniversary(String id)
    : this._(ReminderOwnerType.anniversary, id);

  const ReminderOwner._(this.type, this.id);

  final ReminderOwnerType type;
  final String id;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReminderOwner && type == other.type && id == other.id;

  @override
  int get hashCode => Object.hash(type, id);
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
    ReminderOwner? owner,
    String? habitId,
    required this.sourceTimeId,
    required this.businessDate,
    required this.fireAtUtc,
    required this.expiresAtUtc,
    required this.kind,
    required this.sequence,
    required this.scheduleRevision,
    required this.payloadVersion,
    required this.payloadJson,
  }) : owner = owner ?? ReminderOwner.habit(habitId ?? '') {
    if (owner != null && habitId != null) {
      throw ArgumentError('Specify either owner or habitId, not both.');
    }
    if (this.owner.id.trim().isEmpty) {
      throw ArgumentError.value(
        this.owner.id,
        'owner.id',
        'Must not be blank.',
      );
    }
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
        (kind == ReminderKind.followUp && (sequence < 1 || sequence > 3)) ||
        (kind == ReminderKind.anniversary && sequence != 0)) {
      throw ArgumentError('Reminder kind and sequence do not match.');
    }
    if ((this.owner.type == ReminderOwnerType.anniversary) !=
        (kind == ReminderKind.anniversary)) {
      throw ArgumentError('Reminder owner and kind do not match.');
    }
    if (this.owner.type == ReminderOwnerType.habit &&
        (sourceTimeId == null || sourceTimeId!.trim().isEmpty)) {
      throw ArgumentError('Habit reminders require a source time.');
    }
    if (this.owner.type == ReminderOwnerType.anniversary &&
        sourceTimeId != null) {
      throw ArgumentError('Anniversary reminders must not store source time.');
    }
  }

  final String id;
  final ReminderOwner owner;
  final String? sourceTimeId;
  final BusinessDate businessDate;
  final DateTime fireAtUtc;
  final DateTime expiresAtUtc;
  final ReminderKind kind;
  final int sequence;
  final int scheduleRevision;
  final int payloadVersion;
  final String payloadJson;

  String get habitId {
    if (owner.type != ReminderOwnerType.habit) {
      throw StateError('The reminder owner is not a habit.');
    }
    return owner.id;
  }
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
