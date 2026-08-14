// ignore_for_file: prefer_initializing_formals
// Public named dependency parameters intentionally map to private fields.

import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/daily_requirement_projector.dart';
import 'package:dailygram/features/habits/domain/pause_repository.dart';
import 'package:dailygram/features/habits/domain/record_repository.dart';
import 'package:dailygram/features/habits/domain/schedule_repository.dart';

/// Reads one bounded history slice and delegates projection to domain rules.
final class HistoryProjectionService {
  const HistoryProjectionService({
    required ScheduleRepository scheduleRepository,
    required PauseRepository pauseRepository,
    required RecordRepository recordRepository,
  }) : _scheduleRepository = scheduleRepository,
       _pauseRepository = pauseRepository,
       _recordRepository = recordRepository;

  final ScheduleRepository _scheduleRepository;
  final PauseRepository _pauseRepository;
  final RecordRepository _recordRepository;

  Future<List<DailyRequirement>> projectDailyRange({
    required String habitId,
    required BusinessDate habitStartsOn,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  }) async {
    if (habitId.trim().isEmpty) {
      throw ArgumentError.value(habitId, 'habitId', 'Must not be blank.');
    }
    if (toInclusive < fromInclusive) {
      return const <DailyRequirement>[];
    }

    final scheduleToInclusive = habitStartsOn > toInclusive
        ? habitStartsOn
        : toInclusive;
    final schedules = await _scheduleRepository.listInRange(
      habitId: habitId,
      fromInclusive: fromInclusive,
      toInclusive: scheduleToInclusive,
    );
    final pauses = await _pauseRepository.listInRange(
      habitId: habitId,
      fromInclusive: fromInclusive,
      toInclusive: toInclusive,
    );
    final records = await _recordRepository.listInRange(
      habitId: habitId,
      fromInclusive: fromInclusive,
      toInclusive: toInclusive,
    );
    return const DailyRequirementProjector().project(
      habitId: habitId,
      habitStartsOn: habitStartsOn,
      from: fromInclusive,
      to: toInclusive,
      scheduleVersions: schedules,
      pauses: pauses,
      records: records,
    );
  }
}
