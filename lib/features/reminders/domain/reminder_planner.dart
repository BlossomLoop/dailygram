import 'dart:collection';
import 'dart:convert';

import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/core/time/business_date_calculator.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_occurrence_service.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary_occurrence.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/reminders/domain/reminder_config.dart';
import 'package:dailygram/features/reminders/domain/reminder_eligibility_evaluator.dart';
import 'package:dailygram/features/reminders/domain/reminder_plan.dart';
import 'package:dailygram/features/reminders/domain/stable_reminder_id.dart';
import 'package:timezone/timezone.dart' as timezone;

final class HabitReminderPlanningSnapshot {
  HabitReminderPlanningSnapshot({
    required this.habit,
    required this.config,
    required List<ReminderSourceTime> sourceTimes,
    required List<HabitScheduleVersion> scheduleVersions,
    required List<HabitPause> pauses,
    required List<HabitRecord> records,
    required this.scheduleRevision,
    required this.anonymousSnapshot,
  }) : sourceTimes = UnmodifiableListView(List.of(sourceTimes)),
       eligibility = ReminderEligibilitySnapshot(
         habit: habit,
         scheduleVersions: scheduleVersions,
         pauses: pauses,
         records: records,
       ) {
    if (config.habitId != habit.id) {
      throw ArgumentError('Reminder config belongs to another habit.');
    }
    if (scheduleRevision < 1) {
      throw ArgumentError.value(scheduleRevision, 'scheduleRevision');
    }
    final sourceIds = <String>{};
    final sourceMinutes = <int>{};
    for (final source in sourceTimes) {
      if (!sourceIds.add(source.id) || !sourceMinutes.add(source.minuteOfDay)) {
        throw StateError('Reminder source times must be unique.');
      }
    }
    if (sourceMinutes.length != config.minuteOfDays.length ||
        !sourceMinutes.containsAll(config.minuteOfDays)) {
      throw StateError('Reminder sources must match the config wall times.');
    }
  }

  final Habit habit;
  final ReminderConfig config;
  final List<ReminderSourceTime> sourceTimes;
  final ReminderEligibilitySnapshot eligibility;
  final int scheduleRevision;
  final bool anonymousSnapshot;
}

final class AnniversaryReminderSource {
  AnniversaryReminderSource({required String id, required this.spec})
    : id = id.trim() {
    if (this.id.isEmpty) {
      throw ArgumentError.value(id, 'id', 'Must not be blank.');
    }
  }

  final String id;
  final AnniversaryReminderSpec spec;
}

final class AnniversaryReminderPlanningSnapshot {
  AnniversaryReminderPlanningSnapshot({
    required this.anniversary,
    required List<AnniversaryReminderSource> reminders,
    required this.scheduleRevision,
    required this.anonymousSnapshot,
  }) : reminders = UnmodifiableListView(List.of(reminders)) {
    if (scheduleRevision < 1) {
      throw ArgumentError.value(scheduleRevision, 'scheduleRevision');
    }
    final ids = <String>{};
    if (this.reminders.any((value) => !ids.add(value.id))) {
      throw StateError('Anniversary reminder source IDs must be unique.');
    }
    final expected = anniversary.reminders.toSet();
    final actual = this.reminders.map((value) => value.spec).toSet();
    if (expected.length != actual.length || !actual.containsAll(expected)) {
      throw StateError('Reminder sources must match the anniversary.');
    }
  }

  final Anniversary anniversary;
  final List<AnniversaryReminderSource> reminders;
  final int scheduleRevision;
  final bool anonymousSnapshot;
}

final class ReminderPlanningSnapshot {
  ReminderPlanningSnapshot({
    required this.capturedAtUtc,
    required String timezoneId,
    required this.rolloverMinute,
    required this.platformCapacity,
    required List<HabitReminderPlanningSnapshot> habits,
    List<AnniversaryReminderPlanningSnapshot> anniversaries = const [],
  }) : timezoneId = timezoneId.trim(),
       habits = UnmodifiableListView(List.of(habits)),
       anniversaries = UnmodifiableListView(List.of(anniversaries)) {
    if (!capturedAtUtc.isUtc) {
      throw ArgumentError.value(capturedAtUtc, 'capturedAtUtc', 'Must be UTC.');
    }
    initializeTimezoneData();
    try {
      timezone.getLocation(_timezoneDatabaseId(this.timezoneId));
    } on timezone.LocationNotFoundException {
      throw ArgumentError.value(
        timezoneId,
        'timezoneId',
        'Must be a known IANA timezone identifier.',
      );
    }
    if (rolloverMinute < 0 || rolloverMinute > 1439) {
      throw ArgumentError.value(rolloverMinute, 'rolloverMinute');
    }
    if (platformCapacity < 0) {
      throw ArgumentError.value(platformCapacity, 'platformCapacity');
    }
    final ids = <String>{};
    for (final habit in habits) {
      if (!ids.add(habit.habit.id)) {
        throw StateError('Planning snapshot contains duplicate habits.');
      }
    }
    final anniversaryIds = <String>{};
    for (final anniversary in anniversaries) {
      if (!anniversaryIds.add(anniversary.anniversary.id)) {
        throw StateError('Planning snapshot contains duplicate anniversaries.');
      }
    }
  }

  final DateTime capturedAtUtc;
  final String timezoneId;
  final int rolloverMinute;
  final int platformCapacity;
  final List<HabitReminderPlanningSnapshot> habits;
  final List<AnniversaryReminderPlanningSnapshot> anniversaries;
}

/// Deterministically produces reminders in seven device-local natural dates.
final class ReminderPlanner {
  const ReminderPlanner({
    this.eligibilityEvaluator = const ReminderEligibilityEvaluator(),
    this.businessDateCalculator = const BusinessDateCalculator(),
    this.anniversaryOccurrenceService,
  });

  final ReminderEligibilityEvaluator eligibilityEvaluator;
  final BusinessDateCalculator businessDateCalculator;
  final AnniversaryOccurrenceService? anniversaryOccurrenceService;

  ReminderPlanningResult plan(ReminderPlanningSnapshot snapshot) {
    initializeTimezoneData();
    final location = _location(snapshot.timezoneId);
    final databaseTimezoneId = _timezoneDatabaseId(snapshot.timezoneId);
    final localCaptured = timezone.TZDateTime.from(
      snapshot.capturedAtUtc,
      location,
    );
    final localToday = BusinessDate(
      localCaptured.year,
      localCaptured.month,
      localCaptured.day,
    );
    final windowEndUtc = _resolveLocal(localToday.addDays(7), 0, location);
    final candidates = <ReminderPlan>[];
    for (final habit in snapshot.habits) {
      if (!habit.config.enabled) {
        continue;
      }
      for (var dayOffset = -1; dayOffset < 7; dayOffset++) {
        final businessDate = localToday.addDays(dayOffset);
        if (!eligibilityEvaluator
            .evaluate(habit.eligibility, businessDate)
            .eligible) {
          continue;
        }
        candidates.addAll(
          _plansForDay(
            habit: habit,
            businessDate: businessDate,
            location: location,
            rolloverMinute: snapshot.rolloverMinute,
            capturedAtUtc: snapshot.capturedAtUtc,
            windowEndUtc: windowEndUtc,
            timezoneId: databaseTimezoneId,
          ),
        );
      }
    }
    if (snapshot.anniversaries.isNotEmpty) {
      final occurrenceService = anniversaryOccurrenceService;
      if (occurrenceService == null) {
        throw StateError(
          'Anniversary planning requires an occurrence service.',
        );
      }
      candidates.addAll(
        _anniversaryPlans(
          anniversaries: snapshot.anniversaries,
          occurrenceService: occurrenceService,
          localToday: localToday,
          location: location,
          capturedAtUtc: snapshot.capturedAtUtc,
        ),
      );
    }
    candidates.sort((left, right) => left.id.compareTo(right.id));
    final selected = _selectWithinCapacity(
      candidates,
      snapshot.platformCapacity,
    )..sort((left, right) => left.id.compareTo(right.id));
    return ReminderPlanningResult(
      candidates: candidates,
      withinCapacity: selected,
    );
  }

  List<ReminderPlan> _anniversaryPlans({
    required List<AnniversaryReminderPlanningSnapshot> anniversaries,
    required AnniversaryOccurrenceService occurrenceService,
    required BusinessDate localToday,
    required timezone.Location location,
    required DateTime capturedAtUtc,
  }) {
    final result = <ReminderPlan>[];
    final horizonUtc = _resolveLocal(localToday.addDays(367), 0, location);
    final today = LocalDate(localToday.year, localToday.month, localToday.day);
    for (final snapshot in anniversaries) {
      if (snapshot.anniversary.status != AnniversaryStatus.active) {
        continue;
      }
      final occurrences = <LocalDate>{};
      var cursor = today;
      for (var iteration = 0; iteration < 2; iteration += 1) {
        final occurrence = occurrenceService
            .project(spec: snapshot.anniversary.dateSpec, today: cursor)
            .next
            ?.localDate;
        if (occurrence == null || today.daysUntil(occurrence) > 366) {
          break;
        }
        occurrences.add(occurrence);
        if (snapshot.anniversary.dateSpec.recurrence ==
            AnniversaryRecurrence.once) {
          break;
        }
        cursor = occurrence.addDays(1);
      }
      for (final occurrence in occurrences) {
        final occurrenceDate = BusinessDate(
          occurrence.year,
          occurrence.month,
          occurrence.day,
        );
        for (final source in snapshot.reminders) {
          if (!source.spec.enabled) continue;
          final fireDate = occurrenceDate.addDays(-source.spec.daysBefore);
          final fireAtUtc = _resolveLocal(
            fireDate,
            source.spec.minuteOfDay,
            location,
          );
          if (!fireAtUtc.isAfter(capturedAtUtc) ||
              !fireAtUtc.isBefore(horizonUtc)) {
            continue;
          }
          final id = buildStableReminderId(
            ownerType: ReminderOwnerType.anniversary.name,
            ownerId: snapshot.anniversary.id,
            sourceTimeId: source.id,
            businessDate: occurrenceDate,
            kindCode: ReminderKind.anniversary.code,
            sequence: 0,
          );
          final payload = jsonEncode({
            'ownerType': ReminderOwnerType.anniversary.name,
            'ownerId': snapshot.anniversary.id,
            'name': snapshot.anonymousSnapshot
                ? null
                : snapshot.anniversary.name,
            'occurrenceDate': occurrenceDate.toString(),
            'payloadVersion': 2,
            'scheduleRevision': snapshot.scheduleRevision,
          });
          if (utf8.encode(payload).length > 1024) {
            throw StateError('Reminder payload exceeds 1 KiB.');
          }
          result.add(
            ReminderPlan(
              id: id,
              owner: ReminderOwner.anniversary(snapshot.anniversary.id),
              sourceTimeId: null,
              businessDate: occurrenceDate,
              fireAtUtc: fireAtUtc,
              expiresAtUtc: fireAtUtc.add(const Duration(minutes: 120)),
              kind: ReminderKind.anniversary,
              sequence: 0,
              scheduleRevision: snapshot.scheduleRevision,
              payloadVersion: 2,
              payloadJson: payload,
            ),
          );
        }
      }
    }
    return result;
  }

  /// Resolves one business-date wall time using the shared DST policy.
  DateTime resolveWallTime({
    required BusinessDate businessDate,
    required int rolloverMinute,
    required int minuteOfDay,
    required String timezoneId,
  }) {
    initializeTimezoneData();
    final location = _location(timezoneId.trim());
    return _wallInstant(businessDate, rolloverMinute, minuteOfDay, location);
  }

  List<ReminderPlan> _plansForDay({
    required HabitReminderPlanningSnapshot habit,
    required BusinessDate businessDate,
    required timezone.Location location,
    required int rolloverMinute,
    required DateTime capturedAtUtc,
    required DateTime windowEndUtc,
    required String timezoneId,
  }) {
    final raw = <_RawPlan>[];
    final sourceTimes = habit.sourceTimes.toList()
      ..sort((left, right) => left.minuteOfDay.compareTo(right.minuteOfDay));
    for (final source in sourceTimes) {
      raw.add(
        _RawPlan(
          source: source,
          fireAtUtc: _wallInstant(
            businessDate,
            rolloverMinute,
            source.minuteOfDay,
            location,
          ),
          kind: ReminderKind.primary,
          sequence: 0,
        ),
      );
    }
    raw.sort(_compareRaw);
    final lastPrimary = raw.last;
    for (var sequence = 1; sequence <= habit.config.followUpCount; sequence++) {
      final fireAtUtc = lastPrimary.fireAtUtc.add(
        Duration(minutes: habit.config.followUpIntervalMinutes * sequence),
      );
      if (businessDateCalculator.fromUtc(
            utc: fireAtUtc,
            timezoneId: timezoneId,
            rolloverMinute: rolloverMinute,
          ) !=
          businessDate) {
        break;
      }
      raw.add(
        _RawPlan(
          source: lastPrimary.source,
          fireAtUtc: fireAtUtc,
          kind: ReminderKind.followUp,
          sequence: sequence,
        ),
      );
    }
    raw.sort(_compareRaw);
    final businessDayEnd = _resolveLocal(
      businessDate.addDays(1),
      rolloverMinute,
      location,
    );
    final result = <ReminderPlan>[];
    for (var index = 0; index < raw.length; index++) {
      final item = raw[index];
      if (!item.fireAtUtc.isAfter(capturedAtUtc) ||
          !item.fireAtUtc.isBefore(windowEndUtc)) {
        continue;
      }
      DateTime? nextStrictlyLater;
      for (var laterIndex = index + 1; laterIndex < raw.length; laterIndex++) {
        if (raw[laterIndex].fireAtUtc.isAfter(item.fireAtUtc)) {
          nextStrictlyLater = raw[laterIndex].fireAtUtc;
          break;
        }
      }
      final expiryCandidates = <DateTime>[
        item.fireAtUtc.add(const Duration(minutes: 120)),
        businessDayEnd,
        ?nextStrictlyLater,
      ]..sort();
      final expiresAtUtc = expiryCandidates.first;
      if (!expiresAtUtc.isAfter(item.fireAtUtc)) {
        continue;
      }
      final id = buildStableReminderId(
        ownerType: 'habit',
        ownerId: habit.habit.id,
        sourceTimeId: item.source.id,
        businessDate: businessDate,
        kindCode: item.kind.code,
        sequence: item.sequence,
      );
      final payload = jsonEncode({
        'id': id,
        'habit_id': habit.habit.id,
        'habit_name': habit.anonymousSnapshot ? null : habit.habit.name,
        'kind': item.kind.code,
        'business_date': businessDate.toString(),
        'payload_version': 1,
        'schedule_revision': habit.scheduleRevision,
      });
      if (utf8.encode(payload).length > 1024) {
        throw StateError('Reminder payload exceeds 1 KiB.');
      }
      result.add(
        ReminderPlan(
          id: id,
          habitId: habit.habit.id,
          sourceTimeId: item.source.id,
          businessDate: businessDate,
          fireAtUtc: item.fireAtUtc,
          expiresAtUtc: expiresAtUtc,
          kind: item.kind,
          sequence: item.sequence,
          scheduleRevision: habit.scheduleRevision,
          payloadVersion: 1,
          payloadJson: payload,
        ),
      );
    }
    return result;
  }

  List<ReminderPlan> _selectWithinCapacity(
    List<ReminderPlan> candidates,
    int capacity,
  ) {
    if (capacity == 0 || candidates.isEmpty) {
      return <ReminderPlan>[];
    }
    final byOwner = <ReminderOwner, List<ReminderPlan>>{};
    for (final plan in candidates) {
      byOwner.putIfAbsent(plan.owner, () => <ReminderPlan>[]).add(plan);
    }
    final nearest = <ReminderPlan>[];
    for (final plans in byOwner.values) {
      plans.sort(_compareFireThenId);
      nearest.add(plans.first);
    }
    nearest.sort(_compareFireThenId);
    final selected = <ReminderPlan>[];
    final selectedIds = <String>{};
    for (final plan in nearest) {
      if (selected.length == capacity) {
        return selected;
      }
      selected.add(plan);
      selectedIds.add(plan.id);
    }
    final remaining =
        candidates.where((plan) => !selectedIds.contains(plan.id)).toList()
          ..sort(_compareFireThenId);
    for (final plan in remaining) {
      if (selected.length == capacity) {
        break;
      }
      selected.add(plan);
    }
    return selected;
  }

  DateTime _wallInstant(
    BusinessDate businessDate,
    int rolloverMinute,
    int minuteOfDay,
    timezone.Location location,
  ) {
    if (minuteOfDay < 0 ||
        minuteOfDay > 1439 ||
        rolloverMinute < 0 ||
        rolloverMinute > 1439) {
      throw ArgumentError('Wall-clock minutes must be between 0 and 1439.');
    }
    final calendarDate = minuteOfDay < rolloverMinute
        ? businessDate.addDays(1)
        : businessDate;
    return _resolveLocal(calendarDate, minuteOfDay, location);
  }

  DateTime _resolveLocal(
    BusinessDate calendarDate,
    int minuteOfDay,
    timezone.Location location,
  ) {
    var wall = DateTime.utc(
      calendarDate.year,
      calendarDate.month,
      calendarDate.day,
      minuteOfDay ~/ 60,
      minuteOfDay % 60,
    );
    for (var shiftedMinutes = 0; shiftedMinutes <= 1440; shiftedMinutes++) {
      final offsets = <Duration>{};
      for (var hours = -48; hours <= 48; hours += 6) {
        offsets.add(
          timezone.TZDateTime.from(
            wall.add(Duration(hours: hours)),
            location,
          ).timeZoneOffset,
        );
      }
      final matches = <DateTime>[];
      for (final offset in offsets) {
        final candidate = wall.subtract(offset);
        final local = timezone.TZDateTime.from(candidate, location);
        if (local.year == wall.year &&
            local.month == wall.month &&
            local.day == wall.day &&
            local.hour == wall.hour &&
            local.minute == wall.minute) {
          matches.add(candidate);
        }
      }
      if (matches.isNotEmpty) {
        matches.sort();
        return matches.first;
      }
      wall = wall.add(const Duration(minutes: 1));
    }
    throw StateError('No valid local instant exists within one calendar day.');
  }

  timezone.Location _location(String timezoneId) {
    try {
      return timezone.getLocation(_timezoneDatabaseId(timezoneId));
    } on timezone.LocationNotFoundException {
      throw ArgumentError.value(timezoneId, 'timezoneId', 'Unknown IANA ID.');
    }
  }

  static int _compareRaw(_RawPlan left, _RawPlan right) {
    final fire = left.fireAtUtc.compareTo(right.fireAtUtc);
    if (fire != 0) return fire;
    final source = left.source.id.compareTo(right.source.id);
    if (source != 0) return source;
    return left.sequence.compareTo(right.sequence);
  }

  static int _compareFireThenId(ReminderPlan left, ReminderPlan right) {
    final fire = left.fireAtUtc.compareTo(right.fireAtUtc);
    return fire != 0 ? fire : left.id.compareTo(right.id);
  }
}

String _timezoneDatabaseId(String timezoneId) =>
    timezoneId == 'UTC' ? 'Etc/UTC' : timezoneId;

final class _RawPlan {
  const _RawPlan({
    required this.source,
    required this.fireAtUtc,
    required this.kind,
    required this.sequence,
  });

  final ReminderSourceTime source;
  final DateTime fireAtUtc;
  final ReminderKind kind;
  final int sequence;
}
