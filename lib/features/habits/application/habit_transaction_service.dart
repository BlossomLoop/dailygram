// ignore_for_file: prefer_initializing_formals
// Public named dependency parameters intentionally map to private fields.

import 'dart:async';

import 'package:dailygram/core/database/app_database.dart' show AppDatabase;
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/errors/transaction_failure.dart';
import 'package:dailygram/core/settings/app_settings_repository.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/application/habit_commands.dart';
import 'package:dailygram/features/habits/application/habit_schedule_preview.dart';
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
import 'package:dailygram/features/reminders/domain/reminder_config_repository.dart';
import 'package:sqlite3/sqlite3.dart' show SqliteException;

typedef TransactionFailureMapper =
    FutureOr<AppFailure> Function(TransactionFailure failure);
typedef CurrentBusinessDate = FutureOr<BusinessDate> Function();

final class HabitTransactionService {
  HabitTransactionService({
    required AppDatabase database,
    required AppSettingsRepository settingsRepository,
    required ReminderConfigRepository reminderConfigRepository,
    required habit_repository.HabitRepository habitRepository,
    required PauseRepository pauseRepository,
    required schedule_repository.ScheduleRepository scheduleRepository,
    required RecordRepository recordRepository,
    required DateTime Function() nowUtc,
    required CurrentBusinessDate currentBusinessDate,
    required String Function() nextId,
    TransactionFailureMapper failureMapper = mapTransactionFailure,
  }) : _database = database,
       _settingsRepository = settingsRepository,
       _reminderConfigRepository = reminderConfigRepository,
       _habitRepository = habitRepository,
       _pauseRepository = pauseRepository,
       _scheduleRepository = scheduleRepository,
       _recordRepository = recordRepository,
       _nowUtc = nowUtc,
       _currentBusinessDate = currentBusinessDate,
       _nextId = nextId,
       _failureMapper = failureMapper;

  final AppDatabase _database;
  final AppSettingsRepository _settingsRepository;
  final ReminderConfigRepository _reminderConfigRepository;
  final habit_repository.HabitRepository _habitRepository;
  final PauseRepository _pauseRepository;
  final schedule_repository.ScheduleRepository _scheduleRepository;
  final RecordRepository _recordRepository;
  final DateTime Function() _nowUtc;
  final CurrentBusinessDate _currentBusinessDate;
  final String Function() _nextId;
  final TransactionFailureMapper _failureMapper;

  Future<HabitReminderWriteMetadata> createHabit(
    CreateHabitRequest request,
  ) async {
    final followUpDefault = request.reminder == null
        ? (await _settingsRepository.load()).followUpDefault
        : null;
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

      final schedule = _validated(() {
        return switch (request.initialSchedule) {
          WeekdaysScheduleDraft(:final weekdaysMask) => HabitScheduleVersion(
            id: _nextId(),
            habitId: habitId,
            kind: ScheduleKind.weekdays,
            weekdaysMask: weekdaysMask,
            weeklyTargetDays: _setBitCount(weekdaysMask),
            dailyTargetValueMilli:
                request.initialSchedule.dailyTargetValueMilli,
            effectiveFrom: request.startsOn,
            createdAtUtc: createdAtUtc,
          ),
          WeeklyQuotaScheduleDraft(:final weeklyTargetDays) =>
            HabitScheduleVersion(
              id: _nextId(),
              habitId: habitId,
              kind: ScheduleKind.weeklyQuota,
              weekdaysMask: 0,
              weeklyTargetDays: weeklyTargetDays,
              dailyTargetValueMilli:
                  request.initialSchedule.dailyTargetValueMilli,
              effectiveFrom: request.startsOn.addDays(
                1 - request.startsOn.weekday,
              ),
              createdAtUtc: createdAtUtc,
            ),
        };
      });
      await _scheduleRepository.create(
        schedule_repository.CreateScheduleCommand(schedule: schedule),
      );
      final reminder = request.reminder;
      if (reminder == null) {
        await _reminderConfigRepository.initializeForNewHabit(
          habitId: habitId,
          followUpDefault: followUpDefault!,
        );
      } else {
        await _reminderConfigRepository.save(
          reminder.toConfig(habitId: habitId),
        );
      }
      return HabitReminderWriteMetadata(
        shouldRequestNotificationPermission: reminder?.enabled ?? false,
        generation: await _requestedGeneration(),
        habitId: habitId,
        scheduleEffectiveFrom: schedule.effectiveFrom,
      );
    });
  }

  Future<void> editHabitDetails(EditHabitDetailsRequest request) {
    return _runTransaction(() => _editHabitDetails(request));
  }

  Future<HabitReminderWriteMetadata> editHabit(EditHabitRequest request) {
    return _runTransaction(() async {
      final scheduleReplacement = request.scheduleReplacement;
      if (scheduleReplacement != null &&
          scheduleReplacement.habitId != request.details.habitId) {
        throw TransactionFailure.validation(cause: scheduleReplacement);
      }
      await _editHabitDetails(request.details);
      final scheduleEffectiveFrom = await switch (scheduleReplacement) {
        null => Future<BusinessDate?>.value(),
        ReplaceWeekdaysScheduleRequest() => _replaceWeekdaysSchedule(
          scheduleReplacement,
        ),
        ReplaceWeeklyQuotaScheduleRequest() => _replaceWeeklyQuotaSchedule(
          scheduleReplacement,
        ),
      };
      final reminder = request.reminder;
      var shouldRequestNotificationPermission = false;
      if (reminder != null) {
        final previous = await _reminderConfigRepository.load(
          request.details.habitId,
        );
        shouldRequestNotificationPermission =
            !previous.enabled && reminder.enabled;
        await _reminderConfigRepository.save(
          reminder.toConfig(habitId: request.details.habitId),
        );
      }
      return HabitReminderWriteMetadata(
        shouldRequestNotificationPermission:
            shouldRequestNotificationPermission,
        generation: await _requestedGeneration(),
        habitId: request.details.habitId,
        scheduleEffectiveFrom: scheduleEffectiveFrom,
      );
    });
  }

  Future<void> pauseHabit(PauseHabitRequest request) async {
    await pauseHabitWithProjection(request);
  }

  Future<PauseProjectionCommit> pauseHabitWithProjection(
    PauseHabitRequest request,
  ) {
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
      return PauseProjectionCommit(
        habitId: current.id,
        startsOn: startsOn,
        previousEndsOn: null,
        currentEndsOn: null,
      );
    });
  }

  Future<void> resumeHabit(ResumeHabitRequest request) async {
    await resumeHabitWithProjection(request);
  }

  Future<PauseProjectionCommit> resumeHabitWithProjection(
    ResumeHabitRequest request,
  ) {
    return _runTransaction(() async {
      final current = await _habitRepository.getById(request.habitId);
      if (current == null) {
        throw TransactionFailure.notFound(cause: request.habitId);
      }
      if (current.status != HabitStatus.paused) {
        throw TransactionFailure.conflict(cause: current.status);
      }

      final changedAtUtc = _nowUtc();
      final openPause = await _pauseRepository.getOpen(habitId: current.id);
      final endsOn = await _currentBusinessDate();
      await _pauseRepository.closeOpen(
        CloseOpenPauseCommand(habitId: current.id, endsOn: endsOn),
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
      return PauseProjectionCommit(
        habitId: current.id,
        startsOn: openPause.startsOn,
        previousEndsOn: openPause.endsOn,
        currentEndsOn: endsOn,
      );
    });
  }

  Future<void> archiveHabit(ArchiveHabitRequest request) async {
    await archiveHabitWithProjection(request);
  }

  Future<LifecycleProjectionCommit> archiveHabitWithProjection(
    ArchiveHabitRequest request,
  ) {
    return _runTransaction(() async {
      final current = await _habitRepository.getById(request.habitId);
      if (current == null) {
        throw TransactionFailure.notFound(cause: request.habitId);
      }
      final changedAtUtc = _nowUtc();
      final businessDate = await _currentBusinessDate();
      if (current.status == HabitStatus.archived) {
        final openPause = await _pauseRepository.getOpen(habitId: current.id);
        if (openPause.startsOn > businessDate) {
          throw TransactionFailure.conflict(cause: openPause);
        }
        return LifecycleProjectionCommit(
          habitId: current.id,
          from: null,
          didMutate: false,
        );
      }
      if (current.status == HabitStatus.active) {
        final coveringPause = await _pauseRepository.findOnDate(
          habitId: current.id,
          onDate: businessDate,
        );
        if (coveringPause == null) {
          await _pauseRepository.create(
            CreatePauseCommand(
              pause: _validated(
                () => HabitPause(
                  id: _nextId(),
                  habitId: current.id,
                  startsOn: businessDate,
                  createdAtUtc: changedAtUtc,
                ),
              ),
            ),
          );
        } else if (coveringPause.endsOn == businessDate) {
          await _pauseRepository.reopenClosed(
            ReopenClosedPauseCommand(
              pauseId: coveringPause.id,
              habitId: current.id,
              expectedEndsOn: businessDate,
            ),
          );
        } else {
          throw TransactionFailure.conflict(cause: coveringPause);
        }
      } else {
        final openPause = await _pauseRepository.getOpen(habitId: current.id);
        if (openPause.startsOn > businessDate) {
          throw TransactionFailure.conflict(cause: openPause);
        }
      }
      await _habitRepository.archive(
        habit_repository.ArchiveHabitCommand(
          habitId: request.habitId,
          updatedAtUtc: changedAtUtc,
        ),
      );
      return LifecycleProjectionCommit(
        habitId: current.id,
        from: businessDate,
        didMutate: true,
      );
    });
  }

  Future<void> restoreHabit(RestoreHabitRequest request) async {
    await restoreHabitWithProjection(request);
  }

  Future<LifecycleProjectionCommit> restoreHabitWithProjection(
    RestoreHabitRequest request,
  ) {
    return _runTransaction(() async {
      final current = await _habitRepository.getById(request.habitId);
      if (current == null) {
        throw TransactionFailure.notFound(cause: request.habitId);
      }
      if (current.status == HabitStatus.active) {
        try {
          final openPause = await _pauseRepository.getOpen(habitId: current.id);
          throw TransactionFailure.conflict(cause: openPause);
        } on TransactionNotFoundFailure {
          return LifecycleProjectionCommit(
            habitId: current.id,
            from: null,
            didMutate: false,
          );
        }
      }
      if (current.status != HabitStatus.archived) {
        throw TransactionFailure.conflict(cause: current.status);
      }
      final changedAtUtc = _nowUtc();
      final businessDate = await _currentBusinessDate();
      await _pauseRepository.closeOpen(
        CloseOpenPauseCommand(habitId: current.id, endsOn: businessDate),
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
      return LifecycleProjectionCommit(
        habitId: current.id,
        from: businessDate,
        didMutate: true,
      );
    });
  }

  Future<void> reorderHabits(ReorderHabitsRequest request) {
    return _runTransaction(() async {
      final orderedIds = request.orderedHabitIds;
      if (orderedIds.toSet().length != orderedIds.length) {
        throw TransactionFailure.validation(cause: orderedIds);
      }

      final statusGroup = (await _habitRepository.list())
          .where((habit) => habit.status == request.status)
          .toList(growable: false);
      final habitsById = {for (final habit in statusGroup) habit.id: habit};
      if (habitsById.length != orderedIds.length ||
          orderedIds.any((habitId) => !habitsById.containsKey(habitId))) {
        throw TransactionFailure.conflict(cause: (request.status, orderedIds));
      }

      for (final (sortOrder, habitId) in orderedIds.indexed) {
        await _habitRepository.update(
          habit_repository.UpdateHabitCommand(
            habit: _validated(
              () => habitsById[habitId]!.copyWith(sortOrder: sortOrder),
            ),
          ),
        );
      }
    });
  }

  Future<void> deleteHabit(DeleteHabitRequest request) {
    return _runTransaction(() async {
      final current = await _habitRepository.getById(request.habitId);
      if (current == null) {
        throw TransactionFailure.notFound(cause: request.habitId);
      }
      if (current.status != HabitStatus.archived) {
        throw TransactionFailure.conflict(cause: current.status);
      }
      await _habitRepository.delete(
        habit_repository.DeleteHabitCommand(habitId: request.habitId),
      );
    });
  }

  Future<void> replaceWeekdaysSchedule(ReplaceWeekdaysScheduleRequest request) {
    return _runTransaction(() async {
      await _replaceWeekdaysSchedule(request);
    });
  }

  Future<BusinessDate> _replaceWeekdaysSchedule(
    ReplaceWeekdaysScheduleRequest request,
  ) async {
    final today = await _currentBusinessDate();
    final habit = await _habitRepository.getById(request.habitId);
    if (habit == null) {
      throw TransactionFailure.notFound(cause: request.habitId);
    }
    final currentSchedule = await _scheduleRepository.resolveEffective(
      habitId: request.habitId,
      onDate: habit.startsOn > today ? habit.startsOn : today,
    );
    final earliestEffectiveDate = previewScheduleEffectiveDate(
      today: today,
      habitStartsOn: habit.startsOn,
      from: currentSchedule.kind,
      to: ScheduleKind.weekdays,
      hasCurrentWeekRecord: false,
      currentScheduleEffectiveFrom: currentSchedule.effectiveFrom,
    );
    final requiresWeeklyBoundary =
        currentSchedule.kind == ScheduleKind.weeklyQuota;
    if (requiresWeeklyBoundary
        ? request.effectiveFrom != earliestEffectiveDate
        : request.effectiveFrom < earliestEffectiveDate) {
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
    return replacement.effectiveFrom;
  }

  Future<void> replaceWeeklyQuotaSchedule(
    ReplaceWeeklyQuotaScheduleRequest request,
  ) {
    return _runTransaction(() async {
      await _replaceWeeklyQuotaSchedule(request);
    });
  }

  Future<BusinessDate> _replaceWeeklyQuotaSchedule(
    ReplaceWeeklyQuotaScheduleRequest request,
  ) async {
    final today = await _currentBusinessDate();
    final habit = await _habitRepository.getById(request.habitId);
    if (habit == null) {
      throw TransactionFailure.notFound(cause: request.habitId);
    }
    final currentSchedule = await _scheduleRepository.resolveEffective(
      habitId: request.habitId,
      onDate: habit.startsOn > today ? habit.startsOn : today,
    );
    final thisMonday = today.addDays(1 - today.weekday);
    var hasCurrentWeekRecord = false;
    if (today.weekday == DateTime.monday) {
      final records = await _recordRepository.listInRange(
        habitId: request.habitId,
        fromInclusive: thisMonday,
        toInclusive: thisMonday.addDays(6),
      );
      hasCurrentWeekRecord = records.isNotEmpty;
    }
    final effectiveFrom = previewWeeklyQuotaEffectiveDate(
      today: today,
      habitStartsOn: habit.startsOn,
      currentSchedule: currentSchedule,
      hasCurrentWeekRecord: hasCurrentWeekRecord,
    );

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
    return replacement.effectiveFrom;
  }

  Future<void> _editHabitDetails(EditHabitDetailsRequest request) async {
    final current = await _habitRepository.getById(request.habitId);
    if (current == null) {
      throw TransactionFailure.notFound(cause: request.habitId);
    }
    await _habitRepository.update(
      habit_repository.UpdateHabitCommand(
        habit: _validated(
          () => current.copyWith(
            name: request.name,
            unit: request.unit,
            widgetStepMilli: request.widgetStepMilli,
            colorToken: request.colorToken,
            updatedAtUtc: _nowUtc(),
          ),
        ),
      ),
    );
  }

  Future<RecordWriteResult> recordToday(TodayRecordRequest request) async {
    return (await recordTodayWithProjection(request)).writeResult!;
  }

  Future<RecordProjectionCommit> recordTodayWithProjection(
    TodayRecordRequest request,
  ) {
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
      final writeResult = await switch (request.action) {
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
      return RecordProjectionCommit(
        habitId: habit.id,
        businessDate: businessDate,
        scheduleKind: schedule.kind,
        writeResult: writeResult,
      );
    });
  }

  Future<RecordWriteResult?> recordHistorical(
    HistoricalRecordRequest request,
  ) async {
    return (await recordHistoricalWithProjection(request)).writeResult;
  }

  Future<RecordProjectionCommit> recordHistoricalWithProjection(
    HistoricalRecordRequest request,
  ) {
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
      if (request.action case HistoricalDelete()) {
        ScheduleKind? scheduleKind;
        try {
          scheduleKind = (await _scheduleRepository.resolveEffective(
            habitId: habit.id,
            onDate: request.businessDate,
          )).kind;
        } on TransactionNotFoundFailure {
          scheduleKind = null;
        }
        await _recordRepository.delete(
          DeleteRecordCommand(
            habitId: habit.id,
            businessDate: request.businessDate,
          ),
        );
        return RecordProjectionCommit(
          habitId: habit.id,
          businessDate: request.businessDate,
          scheduleKind: scheduleKind,
          writeResult: null,
        );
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
      final writeResult = await switch (request.action) {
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
      return RecordProjectionCommit(
        habitId: habit.id,
        businessDate: request.businessDate,
        scheduleKind: schedule.kind,
        writeResult: writeResult,
      );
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

  Future<int> _requestedGeneration() {
    return _database
        .customSelect(
          'SELECT requested_generation FROM reminder_runtime_state '
          'WHERE singleton_id = 1',
        )
        .map((row) => row.read<int>('requested_generation'))
        .getSingle();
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
