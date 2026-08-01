// ignore_for_file: prefer_initializing_formals
// Public named dependency parameters intentionally map to private fields.

import 'dart:async';

import 'package:dailygram/core/database/app_database.dart' show AppDatabase;
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/errors/transaction_failure.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/application/habit_commands.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart'
    show WriteSource;
import 'package:dailygram/features/habits/domain/habit_repository.dart'
    as habit_repository;
import 'package:dailygram/features/habits/domain/pause_repository.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/habits/domain/record_repository.dart';
import 'package:dailygram/features/habits/domain/schedule_repository.dart'
    as schedule_repository;
import 'package:sqlite3/sqlite3.dart' show SqliteException;

typedef TransactionFailureMapper =
    FutureOr<AppFailure> Function(TransactionFailure failure);
typedef CurrentBusinessDate = FutureOr<BusinessDate> Function();

final class HabitTransactionService {
  HabitTransactionService({
    required AppDatabase database,
    required habit_repository.HabitRepository habitRepository,
    required PauseRepository pauseRepository,
    required schedule_repository.ScheduleRepository scheduleRepository,
    required RecordRepository recordRepository,
    required DateTime Function() nowUtc,
    required CurrentBusinessDate currentBusinessDate,
    required String Function() nextId,
    TransactionFailureMapper failureMapper = mapTransactionFailure,
  }) : _database = database,
       _habitRepository = habitRepository,
       _pauseRepository = pauseRepository,
       _scheduleRepository = scheduleRepository,
       _recordRepository = recordRepository,
       _nowUtc = nowUtc,
       _currentBusinessDate = currentBusinessDate,
       _nextId = nextId,
       _failureMapper = failureMapper;

  final AppDatabase _database;
  final habit_repository.HabitRepository _habitRepository;
  final PauseRepository _pauseRepository;
  final schedule_repository.ScheduleRepository _scheduleRepository;
  final RecordRepository _recordRepository;
  final DateTime Function() _nowUtc;
  final CurrentBusinessDate _currentBusinessDate;
  final String Function() _nextId;
  final TransactionFailureMapper _failureMapper;

  Future<void> createHabit(CreateHabitRequest request) {
    return _runTransaction(() async {
      final createdAtUtc = _nowUtc();
      final habitId = _nextId();
      final habit = _validated(
        () => Habit(
          id: habitId,
          name: request.name,
          recordType: request.recordType,
          unit: request.unit,
          targetValueMilli: request.targetValueMilli,
          widgetStepMilli: request.widgetStepMilli,
          colorToken: request.colorToken,
          sortOrder: request.sortOrder,
          status: HabitStatus.active,
          startsOn: request.startsOn,
          createdAtUtc: createdAtUtc,
          updatedAtUtc: createdAtUtc,
        ),
      );
      await _habitRepository.create(
        habit_repository.CreateHabitCommand(habit: habit),
      );

      final schedule = _validated(
        () => HabitScheduleVersion(
          id: _nextId(),
          habitId: habitId,
          kind: ScheduleKind.weekdays,
          weekdaysMask: request.initialSchedule.weekdaysMask,
          weeklyTargetDays: _setBitCount(request.initialSchedule.weekdaysMask),
          dailyTargetValueMilli: request.initialSchedule.dailyTargetValueMilli,
          effectiveFrom: request.startsOn,
          createdAtUtc: createdAtUtc,
        ),
      );
      await _scheduleRepository.create(
        schedule_repository.CreateScheduleCommand(schedule: schedule),
      );
    });
  }

  Future<void> editHabitDetails(EditHabitDetailsRequest request) {
    return _runTransaction(() async {
      final current = await _habitRepository.getById(request.habitId);
      if (current == null) {
        throw TransactionFailure.notFound(cause: request.habitId);
      }
      await _habitRepository.update(
        habit_repository.UpdateHabitCommand(
          habit: _validated(
            () => current.copyWith(
              name: request.name,
              colorToken: request.colorToken,
              updatedAtUtc: _nowUtc(),
            ),
          ),
        ),
      );
    });
  }

  Future<void> pauseHabit(PauseHabitRequest request) {
    return _runTransaction(() async {
      final current = await _habitRepository.getById(request.habitId);
      if (current == null) {
        throw TransactionFailure.notFound(cause: request.habitId);
      }
      if (current.status != HabitStatus.active) {
        throw TransactionFailure.conflict(cause: current.status);
      }

      final changedAtUtc = _nowUtc();
      final startsOn = await _currentBusinessDate();
      final pause = _validated(
        () => HabitPause(
          id: _nextId(),
          habitId: current.id,
          startsOn: startsOn,
          createdAtUtc: changedAtUtc,
        ),
      );
      await _habitRepository.update(
        habit_repository.UpdateHabitCommand(
          habit: _validated(
            () => current.copyWith(
              status: HabitStatus.paused,
              updatedAtUtc: changedAtUtc,
            ),
          ),
        ),
      );
      await _pauseRepository.create(CreatePauseCommand(pause: pause));
    });
  }

  Future<void> resumeHabit(ResumeHabitRequest request) {
    return _runTransaction(() async {
      final current = await _habitRepository.getById(request.habitId);
      if (current == null) {
        throw TransactionFailure.notFound(cause: request.habitId);
      }
      if (current.status != HabitStatus.paused) {
        throw TransactionFailure.conflict(cause: current.status);
      }

      final changedAtUtc = _nowUtc();
      await _pauseRepository.closeOpen(
        CloseOpenPauseCommand(
          habitId: current.id,
          endsOn: await _currentBusinessDate(),
        ),
      );
      await _habitRepository.update(
        habit_repository.UpdateHabitCommand(
          habit: _validated(
            () => current.copyWith(
              status: HabitStatus.active,
              updatedAtUtc: changedAtUtc,
            ),
          ),
        ),
      );
    });
  }

  Future<void> archiveHabit(ArchiveHabitRequest request) {
    return _runTransaction(() {
      return _habitRepository.archive(
        habit_repository.ArchiveHabitCommand(
          habitId: request.habitId,
          updatedAtUtc: _nowUtc(),
        ),
      );
    });
  }

  Future<void> deleteHabit(DeleteHabitRequest request) {
    return _runTransaction(() {
      return _habitRepository.delete(
        habit_repository.DeleteHabitCommand(habitId: request.habitId),
      );
    });
  }

  Future<void> replaceWeekdaysSchedule(ReplaceWeekdaysScheduleRequest request) {
    return _runTransaction(() async {
      if (request.effectiveFrom <= await _currentBusinessDate()) {
        throw TransactionFailure.validation(cause: request.effectiveFrom);
      }
      final current = await _resolveCurrentSchedule(
        habitId: request.habitId,
        effectiveFrom: request.effectiveFrom,
      );
      final replacement = _validated(
        () => HabitScheduleVersion(
          id: _nextId(),
          habitId: request.habitId,
          kind: ScheduleKind.weekdays,
          weekdaysMask: request.weekdaysMask,
          weeklyTargetDays: _setBitCount(request.weekdaysMask),
          dailyTargetValueMilli: request.dailyTargetValueMilli,
          effectiveFrom: request.effectiveFrom,
          createdAtUtc: _nowUtc(),
        ),
      );
      await _scheduleRepository.replace(
        schedule_repository.ReplaceScheduleCommand(
          currentScheduleId: current.id,
          replacement: replacement,
        ),
      );
    });
  }

  Future<void> replaceWeeklyQuotaSchedule(
    ReplaceWeeklyQuotaScheduleRequest request,
  ) {
    return _runTransaction(() async {
      final today = await _currentBusinessDate();
      final thisMonday = today.addDays(1 - today.weekday);
      var effectiveFrom = thisMonday.addDays(7);
      if (today.weekday == DateTime.monday) {
        final records = await _recordRepository.listInRange(
          habitId: request.habitId,
          fromInclusive: thisMonday,
          toInclusive: thisMonday.addDays(6),
        );
        if (records.isEmpty) {
          effectiveFrom = today;
        }
      }

      final current = await _resolveCurrentSchedule(
        habitId: request.habitId,
        effectiveFrom: effectiveFrom,
      );
      final replacement = _validated(
        () => HabitScheduleVersion(
          id: _nextId(),
          habitId: request.habitId,
          kind: ScheduleKind.weeklyQuota,
          weekdaysMask: 0,
          weeklyTargetDays: request.weeklyTargetDays,
          dailyTargetValueMilli: request.dailyTargetValueMilli,
          effectiveFrom: effectiveFrom,
          createdAtUtc: _nowUtc(),
        ),
      );
      await _scheduleRepository.replace(
        schedule_repository.ReplaceScheduleCommand(
          currentScheduleId: current.id,
          replacement: replacement,
        ),
      );
    });
  }

  Future<RecordWriteResult> recordToday(TodayRecordRequest request) {
    return _runTransaction(() async {
      if (request.writeSource == WriteSource.import) {
        throw TransactionFailure.validation(cause: request.writeSource);
      }
      final businessDate = await _currentBusinessDate();
      final habit = await _habitRepository.getById(request.habitId);
      if (habit == null) {
        throw TransactionFailure.notFound(cause: request.habitId);
      }
      if (habit.status != HabitStatus.active || habit.startsOn > businessDate) {
        throw TransactionFailure.conflict(cause: habit.status);
      }
      final schedule = await _scheduleRepository.resolveEffective(
        habitId: habit.id,
        onDate: businessDate,
      );
      final pause = await _pauseRepository.findOnDate(
        habitId: habit.id,
        onDate: businessDate,
      );
      if (pause != null || !_isScheduled(schedule, businessDate)) {
        throw TransactionFailure.conflict(cause: businessDate);
      }

      final context = RecordWriteContext(
        habitId: habit.id,
        businessDate: businessDate,
        targetValueMilli: _completionTarget(habit, schedule),
        isRequired: true,
        timezoneId: request.timezoneId,
        utcOffsetMinutes: request.utcOffsetMinutes,
        writtenAtUtc: _nowUtc(),
        writeSource: request.writeSource,
      );
      return switch (request.action) {
        TodaySetValue(:final valueMilli) => _recordRepository.setValue(
          SetRecordValueCommand(context: context, valueMilli: valueMilli),
        ),
        TodayIncrementValue(:final operationId, :final incrementMilli) =>
          _incrementRecord(
            context: context,
            recordType: habit.recordType,
            operationId: operationId,
            incrementMilli: incrementMilli,
          ),
        TodayToggleValue(:final operationId) => _toggleRecord(
          context: context,
          recordType: habit.recordType,
          operationId: operationId,
        ),
      };
    });
  }

  Future<RecordWriteResult?> recordHistorical(HistoricalRecordRequest request) {
    return _runTransaction(() async {
      if (request.writeSource == WriteSource.widget) {
        throw TransactionFailure.validation(
          cause: (request.writeSource, request.businessDate),
        );
      }
      if (request.businessDate > await _currentBusinessDate()) {
        throw TransactionFailure.validation(
          cause: (request.writeSource, request.businessDate),
        );
      }
      final habit = await _habitRepository.getById(request.habitId);
      if (habit == null) {
        throw TransactionFailure.notFound(cause: request.habitId);
      }
      if (habit.status == HabitStatus.archived) {
        throw TransactionFailure.conflict(cause: habit.status);
      }

      if (request.action case HistoricalDelete()) {
        await _recordRepository.delete(
          DeleteRecordCommand(
            habitId: habit.id,
            businessDate: request.businessDate,
          ),
        );
        return null;
      }

      final schedule = await _scheduleRepository.resolveEffective(
        habitId: habit.id,
        onDate: request.businessDate,
      );
      final pause = await _pauseRepository.findOnDate(
        habitId: habit.id,
        onDate: request.businessDate,
      );
      final context = RecordWriteContext(
        habitId: habit.id,
        businessDate: request.businessDate,
        targetValueMilli: _completionTarget(habit, schedule),
        isRequired:
            pause == null && _isScheduled(schedule, request.businessDate),
        timezoneId: request.timezoneId,
        utcOffsetMinutes: request.utcOffsetMinutes,
        writtenAtUtc: _nowUtc(),
        writeSource: request.writeSource,
      );
      return switch (request.action) {
        HistoricalSetValue(:final valueMilli) => _recordRepository.setValue(
          SetRecordValueCommand(context: context, valueMilli: valueMilli),
        ),
        HistoricalIncrementValue(:final operationId, :final incrementMilli) =>
          _incrementRecord(
            context: context,
            recordType: habit.recordType,
            operationId: operationId,
            incrementMilli: incrementMilli,
          ),
        HistoricalDelete() => throw StateError('handled above'),
      };
    });
  }

  Future<T> _runTransaction<T>(Future<T> Function() action) async {
    try {
      return await _database.transaction(action);
    } on TransactionFailure catch (failure) {
      throw await _failureMapper(failure);
    } on SqliteException catch (error) {
      throw await _failureMapper(TransactionFailure.storage(cause: error));
    }
  }

  bool _isScheduled(HabitScheduleVersion schedule, BusinessDate businessDate) {
    return switch (schedule.kind) {
      ScheduleKind.weekdays =>
        schedule.weekdaysMask & (1 << (businessDate.weekday - 1)) != 0,
      ScheduleKind.weeklyQuota => true,
    };
  }

  int _completionTarget(Habit habit, HabitScheduleVersion schedule) {
    return habit.recordType == RecordType.boolean
        ? booleanCompletionValueMilli
        : schedule.dailyTargetValueMilli;
  }

  Future<RecordWriteResult> _incrementRecord({
    required RecordWriteContext context,
    required RecordType recordType,
    required String operationId,
    required int incrementMilli,
  }) {
    if (recordType == RecordType.boolean) {
      throw TransactionFailure.validation(cause: recordType);
    }
    _validateOperationId(operationId);
    return _recordRepository.incrementValue(
      IncrementRecordValueCommand(
        context: context,
        operationId: operationId,
        incrementMilli: incrementMilli,
      ),
    );
  }

  Future<RecordWriteResult> _toggleRecord({
    required RecordWriteContext context,
    required RecordType recordType,
    required String operationId,
  }) {
    if (recordType != RecordType.boolean) {
      throw TransactionFailure.validation(cause: recordType);
    }
    _validateOperationId(operationId);
    return _recordRepository.toggleValue(
      ToggleRecordValueCommand(context: context, operationId: operationId),
    );
  }

  void _validateOperationId(String operationId) {
    if (!_uuidPattern.hasMatch(operationId)) {
      throw TransactionFailure.validation(cause: operationId);
    }
  }

  static final RegExp _uuidPattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
  );

  Future<HabitScheduleVersion> _resolveCurrentSchedule({
    required String habitId,
    required BusinessDate effectiveFrom,
  }) async {
    try {
      final onBoundary = await _scheduleRepository.resolveEffective(
        habitId: habitId,
        onDate: effectiveFrom,
      );
      if (onBoundary.effectiveFrom == effectiveFrom) {
        return onBoundary;
      }
    } on TransactionNotFoundFailure {
      // Fall through so damaged schedule gaps retain the previous conflict
      // behavior instead of being mistaken for an exact-boundary replacement.
    }
    return _scheduleRepository.resolveEffective(
      habitId: habitId,
      onDate: effectiveFrom.addDays(-1),
    );
  }

  T _validated<T>(T Function() build) {
    try {
      return build();
    } on ArgumentError catch (error) {
      throw TransactionFailure.validation(cause: error);
    }
  }

  int _setBitCount(int value) {
    if (value < 1 || value > 0x7f) {
      throw TransactionFailure.validation(cause: value);
    }
    var remaining = value;
    var count = 0;
    while (remaining != 0) {
      count += remaining & 1;
      remaining >>= 1;
    }
    return count;
  }
}
