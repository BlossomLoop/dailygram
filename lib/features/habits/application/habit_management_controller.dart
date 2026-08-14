import 'dart:async';
import 'dart:collection';

import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/application/habit_commands.dart';
import 'package:dailygram/features/habits/application/habit_form_draft.dart';
import 'package:dailygram/features/habits/application/habit_transaction_service.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:flutter/foundation.dart';

abstract interface class HabitManagementCommands {
  Future<HabitReminderWriteMetadata> create(CreateHabitRequest request);
  Future<HabitReminderWriteMetadata> edit(EditHabitRequest request);
  Future<PauseProjectionCommit> pause(PauseHabitRequest request);
  Future<PauseProjectionCommit> resume(ResumeHabitRequest request);
  Future<LifecycleProjectionCommit> archive(ArchiveHabitRequest request);
  Future<LifecycleProjectionCommit> restore(RestoreHabitRequest request);
  Future<void> reorder(ReorderHabitsRequest request);
  Future<void> delete(DeleteHabitRequest request);
}

final class HabitTransactionCommands implements HabitManagementCommands {
  const HabitTransactionCommands(this._service);

  final HabitTransactionService _service;

  @override
  Future<HabitReminderWriteMetadata> create(CreateHabitRequest request) =>
      _service.createHabit(request);

  @override
  Future<HabitReminderWriteMetadata> edit(EditHabitRequest request) =>
      _service.editHabit(request);

  @override
  Future<PauseProjectionCommit> pause(PauseHabitRequest request) =>
      _service.pauseHabitWithProjection(request);

  @override
  Future<PauseProjectionCommit> resume(ResumeHabitRequest request) =>
      _service.resumeHabitWithProjection(request);

  @override
  Future<LifecycleProjectionCommit> archive(ArchiveHabitRequest request) =>
      _service.archiveHabitWithProjection(request);

  @override
  Future<LifecycleProjectionCommit> restore(RestoreHabitRequest request) =>
      _service.restoreHabitWithProjection(request);

  @override
  Future<void> reorder(ReorderHabitsRequest request) =>
      _service.reorderHabits(request);

  @override
  Future<void> delete(DeleteHabitRequest request) =>
      _service.deleteHabit(request);
}

sealed class HabitManagementState {
  const HabitManagementState();
}

final class HabitManagementIdle extends HabitManagementState {
  const HabitManagementIdle();
}

final class HabitManagementLoading extends HabitManagementState {
  const HabitManagementLoading({this.draft});

  final HabitFormDraft? draft;
}

final class HabitManagementSuccess extends HabitManagementState {
  const HabitManagementSuccess({this.reminderWriteMetadata});

  final HabitReminderWriteMetadata? reminderWriteMetadata;
}

final class HabitManagementFailure extends HabitManagementState {
  const HabitManagementFailure({required this.failure, this.draft});

  final AppFailure failure;
  final HabitFormDraft? draft;
}

final class HabitManagementRefresh {
  HabitManagementRefresh({
    Set<String> habitIds = const {},
    this.affectsToday = false,
    this.projectionChange = HabitManagementProjectionChange.none,
    this.projectionBoundary,
    this.pauseProjectionCommit,
  }) : habitIds = UnmodifiableSetView(Set.of(habitIds));

  final Set<String> habitIds;
  final bool affectsToday;
  final HabitManagementProjectionChange projectionChange;
  final BusinessDate? projectionBoundary;
  final PauseProjectionCommit? pauseProjectionCommit;

  @override
  bool operator ==(Object other) {
    return other is HabitManagementRefresh &&
        affectsToday == other.affectsToday &&
        projectionChange == other.projectionChange &&
        projectionBoundary == other.projectionBoundary &&
        pauseProjectionCommit == other.pauseProjectionCommit &&
        setEquals(habitIds, other.habitIds);
  }

  @override
  int get hashCode => Object.hash(
    affectsToday,
    projectionChange,
    projectionBoundary,
    pauseProjectionCommit,
    Object.hashAllUnordered(habitIds),
  );
}

enum HabitManagementProjectionChange {
  none,
  schedule,
  pause,
  lifecycle,
  delete,
}

typedef HabitManagementRefreshCallback =
    void Function(HabitManagementRefresh refresh);

enum HabitManagementWriteResult { success, failure, busy }

final class HabitReminderManagementWriteResult {
  const HabitReminderManagementWriteResult({
    required this.status,
    this.metadata,
  });

  final HabitManagementWriteResult status;
  final HabitReminderWriteMetadata? metadata;
}

final class HabitManagementController extends ChangeNotifier {
  HabitManagementController(this._commands, this._refresh);

  final HabitManagementCommands _commands;
  final HabitManagementRefreshCallback _refresh;
  HabitManagementState _state = const HabitManagementIdle();
  bool _writing = false;

  HabitManagementState get state => _state;

  Future<HabitManagementWriteResult> create(
    HabitFormDraft draft, {
    required int sortOrder,
  }) async {
    return (await createWithReminderResult(draft, sortOrder: sortOrder)).status;
  }

  Future<HabitReminderManagementWriteResult> createWithReminderResult(
    HabitFormDraft draft, {
    required int sortOrder,
  }) {
    return _writeReminder(
      draft: draft,
      action: () {
        final request = draft.toCreateRequest(sortOrder: sortOrder);
        return _commands.create(request);
      },
      refresh: (metadata) => HabitManagementRefresh(
        habitIds: {?metadata.habitId},
        affectsToday: true,
        projectionChange: HabitManagementProjectionChange.schedule,
        projectionBoundary: metadata.scheduleEffectiveFrom ?? draft.startsOn,
      ),
    );
  }

  Future<HabitManagementWriteResult> edit({
    required String habitId,
    required HabitFormDraft draft,
    required bool replaceSchedule,
  }) async {
    return (await editWithReminderResult(
      habitId: habitId,
      draft: draft,
      replaceSchedule: replaceSchedule,
    )).status;
  }

  Future<HabitReminderManagementWriteResult> editWithReminderResult({
    required String habitId,
    required HabitFormDraft draft,
    required bool replaceSchedule,
  }) {
    return _writeReminder(
      draft: draft,
      action: () {
        _validateDraft(draft);
        final details = EditHabitDetailsRequest(
          habitId: habitId,
          name: draft.name.trim(),
          unit: draft.unit.trim(),
          widgetStepMilli: draft.widgetStepMilli,
          colorToken: draft.colorToken.trim(),
        );
        final scheduleReplacement = replaceSchedule
            ? switch (draft.scheduleKind) {
                HabitScheduleDraftKind.weekdays =>
                  ReplaceWeekdaysScheduleRequest(
                    habitId: habitId,
                    effectiveFrom: draft.startsOn,
                    weekdaysMask: draft.weekdaysMask,
                    dailyTargetValueMilli: draft.targetValueMilli,
                  ),
                HabitScheduleDraftKind.weeklyQuota =>
                  ReplaceWeeklyQuotaScheduleRequest(
                    habitId: habitId,
                    weeklyTargetDays: draft.weeklyTargetDays,
                    dailyTargetValueMilli: draft.targetValueMilli,
                  ),
              }
            : null;
        final request = EditHabitRequest(
          details: details,
          scheduleReplacement: scheduleReplacement,
          reminder: draft.reminder,
        );
        return _commands.edit(request);
      },
      refresh: (metadata) => HabitManagementRefresh(
        habitIds: {habitId},
        affectsToday: true,
        projectionChange: replaceSchedule
            ? HabitManagementProjectionChange.schedule
            : HabitManagementProjectionChange.none,
        projectionBoundary: replaceSchedule
            ? metadata.scheduleEffectiveFrom ?? draft.startsOn
            : null,
      ),
    );
  }

  Future<HabitManagementWriteResult> pause(String habitId) => _writeProjected(
    action: () async {
      final commit = await _commands.pause(PauseHabitRequest(habitId: habitId));
      return HabitManagementRefresh(
        habitIds: {habitId},
        affectsToday: true,
        projectionChange: HabitManagementProjectionChange.pause,
        pauseProjectionCommit: commit,
      );
    },
  );

  Future<HabitManagementWriteResult> resume(String habitId) => _writeProjected(
    action: () async {
      final commit = await _commands.resume(
        ResumeHabitRequest(habitId: habitId),
      );
      return HabitManagementRefresh(
        habitIds: {habitId},
        affectsToday: true,
        projectionChange: HabitManagementProjectionChange.pause,
        pauseProjectionCommit: commit,
      );
    },
  );

  Future<HabitManagementWriteResult> archive(String habitId) => _writeProjected(
    action: () async {
      final commit = await _commands.archive(
        ArchiveHabitRequest(habitId: habitId),
      );
      return HabitManagementRefresh(
        habitIds: {habitId},
        affectsToday: true,
        projectionChange: commit.didMutate
            ? HabitManagementProjectionChange.lifecycle
            : HabitManagementProjectionChange.none,
        projectionBoundary: commit.from,
      );
    },
  );

  Future<HabitManagementWriteResult> restore(String habitId) => _writeProjected(
    action: () async {
      final commit = await _commands.restore(
        RestoreHabitRequest(habitId: habitId),
      );
      return HabitManagementRefresh(
        habitIds: {habitId},
        affectsToday: true,
        projectionChange: commit.didMutate
            ? HabitManagementProjectionChange.lifecycle
            : HabitManagementProjectionChange.none,
        projectionBoundary: commit.from,
      );
    },
  );

  Future<HabitManagementWriteResult> reorder(
    HabitStatus status,
    List<String> orderedHabitIds,
  ) => _write(
    action: () => _commands.reorder(
      ReorderHabitsRequest(status: status, orderedHabitIds: orderedHabitIds),
    ),
    refresh: HabitManagementRefresh(
      habitIds: orderedHabitIds.toSet(),
      affectsToday: true,
    ),
  );

  Future<HabitManagementWriteResult> delete(String habitId) => _write(
    action: () => _commands.delete(DeleteHabitRequest(habitId: habitId)),
    refresh: HabitManagementRefresh(
      habitIds: {habitId},
      affectsToday: true,
      projectionChange: HabitManagementProjectionChange.delete,
    ),
  );

  Future<HabitManagementWriteResult> _write({
    required Future<void> Function() action,
    required HabitManagementRefresh refresh,
    HabitFormDraft? draft,
  }) => _writeProjected(
    action: () async {
      await action();
      return refresh;
    },
    draft: draft,
  );

  Future<HabitManagementWriteResult> _writeProjected({
    required Future<HabitManagementRefresh> Function() action,
    HabitFormDraft? draft,
  }) async {
    if (_writing) return HabitManagementWriteResult.busy;
    _writing = true;
    _setState(HabitManagementLoading(draft: draft));
    try {
      final refresh = await action();
      _setState(const HabitManagementSuccess());
      _refreshBestEffort(refresh);
      return HabitManagementWriteResult.success;
    } on HabitFormValidationException catch (error) {
      _setState(
        HabitManagementFailure(
          failure: ValidationFailure(
            code: 'habit_form_invalid',
            userMessage: 'Invalid habit form.',
            cause: error.errors,
          ),
          draft: draft,
        ),
      );
      return HabitManagementWriteResult.failure;
    } on AppFailure catch (failure) {
      _setState(HabitManagementFailure(failure: failure, draft: draft));
      return HabitManagementWriteResult.failure;
    } catch (error) {
      _setState(
        HabitManagementFailure(
          failure: UnexpectedFailure(
            code: 'habit_management_unexpected',
            userMessage: 'Habit operation failed.',
            cause: error,
          ),
          draft: draft,
        ),
      );
      return HabitManagementWriteResult.failure;
    } finally {
      _writing = false;
    }
  }

  Future<HabitReminderManagementWriteResult> _writeReminder({
    required Future<HabitReminderWriteMetadata> Function() action,
    required HabitManagementRefresh Function(HabitReminderWriteMetadata)
    refresh,
    required HabitFormDraft draft,
  }) async {
    if (_writing) {
      return const HabitReminderManagementWriteResult(
        status: HabitManagementWriteResult.busy,
      );
    }
    _writing = true;
    _setState(HabitManagementLoading(draft: draft));
    try {
      final metadata = await action();
      _setState(HabitManagementSuccess(reminderWriteMetadata: metadata));
      _refreshBestEffort(refresh(metadata));
      return HabitReminderManagementWriteResult(
        status: HabitManagementWriteResult.success,
        metadata: metadata,
      );
    } on HabitFormValidationException catch (error) {
      _setState(
        HabitManagementFailure(
          failure: ValidationFailure(
            code: 'habit_form_invalid',
            userMessage: 'Invalid habit form.',
            cause: error.errors,
          ),
          draft: draft,
        ),
      );
      return const HabitReminderManagementWriteResult(
        status: HabitManagementWriteResult.failure,
      );
    } on AppFailure catch (failure) {
      _setState(HabitManagementFailure(failure: failure, draft: draft));
      return const HabitReminderManagementWriteResult(
        status: HabitManagementWriteResult.failure,
      );
    } catch (error) {
      _setState(
        HabitManagementFailure(
          failure: UnexpectedFailure(
            code: 'habit_management_unexpected',
            userMessage: 'Habit operation failed.',
            cause: error,
          ),
          draft: draft,
        ),
      );
      return const HabitReminderManagementWriteResult(
        status: HabitManagementWriteResult.failure,
      );
    } finally {
      _writing = false;
    }
  }

  void _refreshBestEffort(HabitManagementRefresh refresh) {
    try {
      _refresh(refresh);
    } catch (_, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: StateError('Habit projection refresh failed.'),
          stack: stackTrace,
          library: 'DailyGram habit management',
          context: ErrorDescription('while refreshing a committed habit'),
        ),
      );
    }
  }

  void _validateDraft(HabitFormDraft draft) {
    final errors = draft.validate();
    if (errors.isNotEmpty) throw HabitFormValidationException(errors);
  }

  void _setState(HabitManagementState value) {
    _state = value;
    notifyListeners();
  }
}
