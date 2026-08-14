import 'dart:async';

import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/application/habit_commands.dart';
import 'package:dailygram/features/habits/application/habit_form_draft.dart';
import 'package:dailygram/features/habits/application/habit_management_controller.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('refresh contract owns an immutable snapshot of habit ids', () {
    final ids = {'habit-1'};
    final refresh = HabitManagementRefresh(habitIds: ids);

    ids.add('habit-2');

    expect(refresh.habitIds, {'habit-1'});
    expect(() => refresh.habitIds.add('habit-3'), throwsUnsupportedError);
  });

  test(
    'allHabitsProvider and habitByIdProvider delegate to repository',
    () async {
      final habit = _habit('habit-1');
      final repository = _HabitRepositoryFake([habit]);
      final container = ProviderContainer.test(
        overrides: [habitRepositoryProvider.overrideWithValue(repository)],
      );

      expect(await container.read(allHabitsProvider.future), [habit]);
      expect(await container.read(habitByIdProvider('habit-1').future), habit);
      expect(await container.read(habitByIdProvider('missing').future), isNull);
    },
  );

  test(
    'default refresh invalidates cached habit list and target detail',
    () async {
      final original = _habit('habit-1');
      final repository = _HabitRepositoryFake([original]);
      final service = _HabitManagementCommandsFake();
      final container = ProviderContainer.test(
        overrides: [
          habitRepositoryProvider.overrideWithValue(repository),
          habitManagementCommandsProvider.overrideWithValue(service),
        ],
      );

      expect(await container.read(allHabitsProvider.future), [original]);
      expect(
        await container.read(habitByIdProvider('habit-1').future),
        original,
      );
      expect(repository.listCalls, 1);
      expect(repository.getByIdCalls, 1);

      final updated = original.copyWith(name: '新名称');
      repository.habits = [updated];
      await container
          .read(habitManagementControllerProvider)
          .edit(habitId: 'habit-1', draft: _draft(), replaceSchedule: false);

      expect(await container.read(allHabitsProvider.future), [updated]);
      expect(
        await container.read(habitByIdProvider('habit-1').future),
        updated,
      );
      expect(repository.listCalls, 2);
      expect(repository.getByIdCalls, 2);
    },
  );

  test('ignores duplicate submissions while one write is loading', () async {
    final service = _HabitManagementCommandsFake();
    final pending = Completer<void>();
    service.createResult = pending.future;
    final refreshes = <HabitManagementRefresh>[];
    final container = _container(service, refreshes.add);
    final controller = container.read(habitManagementControllerProvider);
    final draft = _draft();

    final first = controller.create(draft, sortOrder: 0);
    final second = await controller.create(draft, sortOrder: 0);
    await Future<void>.delayed(Duration.zero);

    expect(service.createCalls, 1);
    expect(second, HabitManagementWriteResult.busy);
    expect(
      container.read(habitManagementControllerProvider).state,
      isA<HabitManagementLoading>(),
    );

    pending.complete();
    expect(await first, HabitManagementWriteResult.success);
    expect(
      container.read(habitManagementControllerProvider).state,
      isA<HabitManagementSuccess>(),
    );
    expect(refreshes, [
      HabitManagementRefresh(
        habitIds: {'created-habit'},
        affectsToday: true,
        projectionChange: HabitManagementProjectionChange.schedule,
        projectionBoundary: draft.startsOn,
      ),
    ]);
  });

  test(
    'keeps caller draft and exposes only AppFailure after a write failure',
    () async {
      const failure = StorageFailure(
        code: 'storage_unavailable',
        userMessage: '暂时无法访问本地数据',
      );
      final service = _HabitManagementCommandsFake()..createError = failure;
      final container = _container(service, (_) {});
      final controller = container.read(habitManagementControllerProvider);
      final draft = _draft().copyWith(name: '保留我');

      final result = await controller.create(draft, sortOrder: 0);

      expect(result, HabitManagementWriteResult.failure);

      expect(
        container.read(habitManagementControllerProvider).state,
        isA<HabitManagementFailure>()
            .having((state) => state.failure, 'failure', same(failure))
            .having((state) => state.draft, 'draft', same(draft)),
      );
    },
  );

  test(
    'maps synchronous draft validation to a safe ValidationFailure',
    () async {
      final service = _HabitManagementCommandsFake();
      final container = _container(service, (_) {});
      final controller = container.read(habitManagementControllerProvider);
      final draft = _draft().copyWith(name: '');

      await controller.create(draft, sortOrder: 0);

      final state = container.read(habitManagementControllerProvider).state;
      expect(service.createCalls, 0);
      expect(
        state,
        isA<HabitManagementFailure>()
            .having((value) => value.draft, 'draft', same(draft))
            .having(
              (value) => value.failure,
              'failure',
              isA<ValidationFailure>(),
            ),
      );
      expect(
        (state as HabitManagementFailure).failure.code,
        'habit_form_invalid',
      );
      expect(state.failure.userMessage, 'Invalid habit form.');
    },
  );

  test('successful combined edit refreshes list and target detail', () async {
    final service = _HabitManagementCommandsFake();
    final refreshes = <HabitManagementRefresh>[];
    final container = _container(service, refreshes.add);
    final controller = container.read(habitManagementControllerProvider);

    await controller.edit(
      habitId: 'habit-1',
      draft: _draft(),
      replaceSchedule: true,
    );

    expect(service.combinedEditCalls, 1);
    expect(refreshes, [
      HabitManagementRefresh(
        habitIds: {'habit-1'},
        affectsToday: true,
        projectionChange: HabitManagementProjectionChange.schedule,
        projectionBoundary: _draft().startsOn,
      ),
    ]);
  });

  test(
    'routes all management commands and emits scoped refresh contracts',
    () async {
      final service = _HabitManagementCommandsFake();
      final refreshes = <HabitManagementRefresh>[];
      final container = _container(service, refreshes.add);
      final controller = container.read(habitManagementControllerProvider);
      final draft = _draft();

      await controller.edit(
        habitId: 'habit-1',
        draft: draft,
        replaceSchedule: true,
      );
      await controller.pause('habit-1');
      await controller.resume('habit-1');
      await controller.archive('habit-1');
      await controller.restore('habit-1');
      await controller.reorder(HabitStatus.active, ['habit-2', 'habit-1']);
      await controller.delete('habit-1');

      expect(service.combinedEditCalls, 1);
      expect(service.pauseCalls, 1);
      expect(service.resumeCalls, 1);
      expect(service.archiveCalls, 1);
      expect(service.restoreCalls, 1);
      expect(service.reorderCalls, 1);
      expect(service.deleteCalls, 1);
      expect(refreshes, [
        HabitManagementRefresh(
          habitIds: {'habit-1'},
          affectsToday: true,
          projectionChange: HabitManagementProjectionChange.schedule,
          projectionBoundary: draft.startsOn,
        ),
        HabitManagementRefresh(
          habitIds: {'habit-1'},
          affectsToday: true,
          projectionChange: HabitManagementProjectionChange.pause,
          pauseProjectionCommit: PauseProjectionCommit(
            habitId: 'habit-1',
            startsOn: BusinessDate(2026, 8, 14),
            previousEndsOn: null,
            currentEndsOn: null,
          ),
        ),
        HabitManagementRefresh(
          habitIds: {'habit-1'},
          affectsToday: true,
          projectionChange: HabitManagementProjectionChange.pause,
          pauseProjectionCommit: PauseProjectionCommit(
            habitId: 'habit-1',
            startsOn: BusinessDate(2026, 8, 14),
            previousEndsOn: null,
            currentEndsOn: BusinessDate(2026, 8, 15),
          ),
        ),
        for (var index = 0; index < 2; index += 1)
          HabitManagementRefresh(
            habitIds: {'habit-1'},
            affectsToday: true,
            projectionChange: HabitManagementProjectionChange.lifecycle,
            projectionBoundary: BusinessDate(2026, 8, 14),
          ),
        HabitManagementRefresh(
          habitIds: {'habit-2', 'habit-1'},
          affectsToday: true,
        ),
        HabitManagementRefresh(
          habitIds: {'habit-1'},
          affectsToday: true,
          projectionChange: HabitManagementProjectionChange.delete,
        ),
      ]);
    },
  );

  test(
    'maps unexpected errors to a safe AppFailure without leaking details',
    () async {
      final service = _HabitManagementCommandsFake()
        ..createError = StateError('/private/database-path leaked');
      final container = _container(service, (_) {});

      await container
          .read(habitManagementControllerProvider)
          .create(_draft(), sortOrder: 0);

      final state =
          container.read(habitManagementControllerProvider).state
              as HabitManagementFailure;
      expect(state.failure, isA<UnexpectedFailure>());
      expect(state.failure.code, 'habit_management_unexpected');
      expect(state.failure.userMessage, 'Habit operation failed.');
      expect(state.failure.userMessage, isNot(contains('database-path')));
    },
  );

  test('refresh failure cannot reclassify a committed write', () async {
    final service = _HabitManagementCommandsFake();
    final container = _container(
      service,
      (_) => throw StateError('private projection failure'),
    );
    final previous = FlutterError.onError;
    FlutterErrorDetails? reported;
    FlutterError.onError = (details) => reported = details;
    addTearDown(() => FlutterError.onError = previous);

    final result = await container
        .read(habitManagementControllerProvider)
        .delete('habit-1');

    expect(result, HabitManagementWriteResult.success);
    expect(service.deleteCalls, 1);
    expect(
      container.read(habitManagementControllerProvider).state,
      isA<HabitManagementSuccess>(),
    );
    expect(reported?.exception, isA<StateError>());
    expect(reported?.library, 'DailyGram habit management');
    expect(reported.toString(), isNot(contains('private projection failure')));
  });

  test('a failed projected write emits no refresh', () async {
    const failure = StorageFailure(
      code: 'pause_failed',
      userMessage: 'Unable to pause habit.',
    );
    final service = _HabitManagementCommandsFake()..pauseError = failure;
    final refreshes = <HabitManagementRefresh>[];
    final container = _container(service, refreshes.add);

    final result = await container
        .read(habitManagementControllerProvider)
        .pause('habit-1');

    expect(result, HabitManagementWriteResult.failure);
    expect(service.pauseCalls, 1);
    expect(refreshes, isEmpty);
  });

  test('failed schedule lifecycle and delete writes emit no refresh', () async {
    const failure = StorageFailure(
      code: 'write_rolled_back',
      userMessage: 'Unable to save habit.',
    );

    Future<void> expectNoRefresh({
      required _HabitManagementCommandsFake service,
      required Future<HabitManagementWriteResult> Function(
        HabitManagementController controller,
      )
      action,
    }) async {
      final refreshes = <HabitManagementRefresh>[];
      final container = _container(service, refreshes.add);
      addTearDown(container.dispose);

      expect(
        await action(container.read(habitManagementControllerProvider)),
        HabitManagementWriteResult.failure,
      );
      expect(refreshes, isEmpty);
    }

    await expectNoRefresh(
      service: _HabitManagementCommandsFake()..editError = failure,
      action: (controller) => controller.edit(
        habitId: 'habit-1',
        draft: _draft(),
        replaceSchedule: true,
      ),
    );
    await expectNoRefresh(
      service: _HabitManagementCommandsFake()..archiveError = failure,
      action: (controller) => controller.archive('habit-1'),
    );
    await expectNoRefresh(
      service: _HabitManagementCommandsFake()..deleteError = failure,
      action: (controller) => controller.delete('habit-1'),
    );
  });
}

ProviderContainer _container(
  HabitManagementCommands service,
  void Function(HabitManagementRefresh refresh) onRefresh,
) {
  return ProviderContainer.test(
    overrides: [
      habitManagementCommandsProvider.overrideWithValue(service),
      habitManagementRefreshProvider.overrideWithValue(onRefresh),
    ],
  );
}

HabitFormDraft _draft() => HabitFormDraft.defaults(
  recordType: RecordType.count,
  unit: 'repetitions',
  startsOn: BusinessDate.parse('2026-08-03'),
).copyWith(name: '喝水');

Habit _habit(String id) => Habit(
  id: id,
  name: '喝水',
  recordType: RecordType.count,
  unit: '次',
  targetValueMilli: 1000,
  widgetStepMilli: 1000,
  colorToken: 'blue',
  sortOrder: 0,
  status: HabitStatus.active,
  startsOn: BusinessDate.parse('2026-08-01'),
  createdAtUtc: DateTime.parse('2026-08-01T00:00:00Z'),
  updatedAtUtc: DateTime.parse('2026-08-01T00:00:00Z'),
);

final class _HabitRepositoryFake implements HabitRepository {
  _HabitRepositoryFake(this.habits);

  List<Habit> habits;
  var listCalls = 0;
  var getByIdCalls = 0;

  @override
  Future<List<Habit>> list() async {
    listCalls += 1;
    return habits;
  }

  @override
  Future<Habit?> getById(String habitId) async {
    getByIdCalls += 1;
    return habits.where((habit) => habit.id == habitId).firstOrNull;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _HabitManagementCommandsFake implements HabitManagementCommands {
  Future<void>? createResult;
  Object? createError;
  Object? editError;
  Object? pauseError;
  Object? archiveError;
  Object? deleteError;
  var createCalls = 0;
  var combinedEditCalls = 0;
  var pauseCalls = 0;
  var resumeCalls = 0;
  var archiveCalls = 0;
  var restoreCalls = 0;
  var reorderCalls = 0;
  var deleteCalls = 0;

  @override
  Future<HabitReminderWriteMetadata> create(CreateHabitRequest request) async {
    createCalls += 1;
    if (createError case final error?) throw error;
    await createResult;
    return HabitReminderWriteMetadata(
      shouldRequestNotificationPermission: false,
      generation: 0,
      habitId: 'created-habit',
      scheduleEffectiveFrom: BusinessDate(2026, 8, 3),
    );
  }

  @override
  Future<HabitReminderWriteMetadata> edit(EditHabitRequest request) async {
    combinedEditCalls += 1;
    if (editError case final error?) throw error;
    return HabitReminderWriteMetadata(
      shouldRequestNotificationPermission: false,
      generation: 0,
      habitId: 'habit-1',
      scheduleEffectiveFrom: BusinessDate(2026, 8, 3),
    );
  }

  @override
  Future<PauseProjectionCommit> pause(PauseHabitRequest request) async {
    pauseCalls += 1;
    if (pauseError case final error?) throw error;
    return PauseProjectionCommit(
      habitId: request.habitId,
      startsOn: BusinessDate(2026, 8, 14),
      previousEndsOn: null,
      currentEndsOn: null,
    );
  }

  @override
  Future<PauseProjectionCommit> resume(ResumeHabitRequest request) async {
    resumeCalls += 1;
    return PauseProjectionCommit(
      habitId: request.habitId,
      startsOn: BusinessDate(2026, 8, 14),
      previousEndsOn: null,
      currentEndsOn: BusinessDate(2026, 8, 15),
    );
  }

  @override
  Future<LifecycleProjectionCommit> archive(ArchiveHabitRequest request) async {
    archiveCalls += 1;
    if (archiveError case final error?) throw error;
    return LifecycleProjectionCommit(
      habitId: request.habitId,
      from: BusinessDate(2026, 8, 14),
      didMutate: true,
    );
  }

  @override
  Future<LifecycleProjectionCommit> restore(RestoreHabitRequest request) async {
    restoreCalls += 1;
    return LifecycleProjectionCommit(
      habitId: request.habitId,
      from: BusinessDate(2026, 8, 14),
      didMutate: true,
    );
  }

  @override
  Future<void> reorder(ReorderHabitsRequest request) async => reorderCalls += 1;

  @override
  Future<void> delete(DeleteHabitRequest request) async {
    deleteCalls += 1;
    if (deleteError case final error?) throw error;
  }
}
