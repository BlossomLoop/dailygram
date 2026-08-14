import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/errors/transaction_failure.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_repository.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/habits/domain/pause_repository.dart';
import 'package:dailygram/features/habits/domain/record_repository.dart';
import 'package:dailygram/features/habits/domain/schedule_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final createdAt = DateTime.utc(2026, 7, 31, 1);
  final updatedAt = DateTime.utc(2026, 7, 31, 2);

  Habit habit({
    String id = 'habit-1',
    String name = 'Read',
    HabitStatus status = HabitStatus.active,
  }) {
    return Habit(
      id: id,
      name: name,
      recordType: RecordType.count,
      unit: 'page',
      targetValueMilli: 10000,
      widgetStepMilli: 1000,
      colorToken: 'sage',
      sortOrder: 0,
      status: status,
      startsOn: BusinessDate.parse('2026-07-28'),
      createdAtUtc: createdAt,
      updatedAtUtc: updatedAt,
    );
  }

  HabitScheduleVersion schedule({
    String id = 'schedule-1',
    String habitId = 'habit-1',
    String effectiveFrom = '2026-07-28',
    String? effectiveUntil,
  }) {
    return HabitScheduleVersion(
      id: id,
      habitId: habitId,
      kind: ScheduleKind.weekdays,
      weekdaysMask: 0x1f,
      weeklyTargetDays: 5,
      dailyTargetValueMilli: 10000,
      effectiveFrom: BusinessDate.parse(effectiveFrom),
      effectiveUntil: effectiveUntil == null
          ? null
          : BusinessDate.parse(effectiveUntil),
      createdAtUtc: createdAt,
    );
  }

  HabitRecord record(String date, int valueMilli) {
    return HabitRecord(
      habitId: 'habit-1',
      businessDate: BusinessDate.parse(date),
      valueMilli: valueMilli,
      isComplete: valueMilli >= 10000,
      timezoneId: 'Asia/Shanghai',
      utcOffsetMinutes: 480,
      createdAtUtc: createdAt,
      updatedAtUtc: updatedAt,
      writeSource: WriteSource.app,
    );
  }

  RecordWriteContext writeContext(String date) {
    return RecordWriteContext(
      habitId: 'habit-1',
      businessDate: BusinessDate.parse(date),
      targetValueMilli: 10000,
      isRequired: true,
      timezoneId: 'Asia/Shanghai',
      utcOffsetMinutes: 480,
      writtenAtUtc: updatedAt,
      writeSource: WriteSource.app,
    );
  }

  group('repository contracts', () {
    test('HabitRepository expresses the complete habit lifecycle', () async {
      final repository = _MemoryHabitRepository();
      final original = habit();

      await repository.create(CreateHabitCommand(habit: original));
      expect(await repository.getById(original.id), original);
      expect(await repository.list(), [original]);

      final renamed = habit(name: 'Read books');
      await repository.update(UpdateHabitCommand(habit: renamed));
      expect(await repository.getById(original.id), renamed);

      await repository.archive(
        ArchiveHabitCommand(habitId: original.id, updatedAtUtc: updatedAt),
      );
      expect(
        (await repository.getById(original.id))?.status,
        HabitStatus.archived,
      );

      await repository.delete(DeleteHabitCommand(habitId: original.id));
      expect(await repository.getById(original.id), isNull);
    });

    test(
      'ScheduleRepository resolves the version effective on a date',
      () async {
        final repository = _MemoryScheduleRepository();
        final july = schedule(effectiveUntil: '2026-08-01');
        final august = schedule(id: 'schedule-2', effectiveFrom: '2026-08-01');

        await repository.create(CreateScheduleCommand(schedule: july));
        await repository.create(CreateScheduleCommand(schedule: august));

        expect(
          await repository.resolveEffective(
            habitId: 'habit-1',
            onDate: BusinessDate.parse('2026-07-31'),
          ),
          july,
        );
        expect(
          await repository.resolveEffective(
            habitId: 'habit-1',
            onDate: BusinessDate.parse('2026-08-01'),
          ),
          august,
        );
      },
    );

    test(
      'ScheduleRepository replaces and closes at one effective boundary',
      () async {
        final repository = _MemoryScheduleRepository();
        final current = schedule();
        final replacement = schedule(
          id: 'schedule-2',
          effectiveFrom: '2026-08-01',
        );
        await repository.create(CreateScheduleCommand(schedule: current));

        await repository.replace(
          ReplaceScheduleCommand(
            currentScheduleId: current.id,
            replacement: replacement,
          ),
        );

        expect(
          await repository.resolveEffective(
            habitId: 'habit-1',
            onDate: BusinessDate.parse('2026-07-31'),
          ),
          current.copyWith(effectiveUntil: replacement.effectiveFrom),
        );
        expect(
          await repository.resolveEffective(
            habitId: 'habit-1',
            onDate: replacement.effectiveFrom,
          ),
          replacement,
        );
      },
    );

    test(
      'ScheduleRepository lists versions intersecting a closed range',
      () async {
        final repository = _MemoryScheduleRepository();
        final before = schedule(
          id: 'schedule-before',
          effectiveFrom: '2026-07-20',
          effectiveUntil: '2026-08-01',
        );
        final first = schedule(
          id: 'schedule-first',
          effectiveFrom: '2026-08-01',
          effectiveUntil: '2026-08-03',
        );
        final middle = schedule(
          id: 'schedule-middle',
          effectiveFrom: '2026-08-03',
          effectiveUntil: '2026-08-07',
        );
        final last = schedule(
          id: 'schedule-last',
          effectiveFrom: '2026-08-07',
          effectiveUntil: '2026-08-10',
        );
        final after = schedule(
          id: 'schedule-after',
          effectiveFrom: '2026-08-10',
        );
        for (final value in [before, first, middle, last, after]) {
          await repository.create(CreateScheduleCommand(schedule: value));
        }

        expect(
          await repository.listInRange(
            habitId: 'habit-1',
            fromInclusive: BusinessDate.parse('2026-08-01'),
            toInclusive: BusinessDate.parse('2026-08-07'),
          ),
          [first, middle, last],
        );
      },
    );

    test('PauseRepository finds the inclusive pause for a date', () async {
      final repository = _MemoryPauseRepository();
      final pause = HabitPause(
        id: 'pause-1',
        habitId: 'habit-1',
        startsOn: BusinessDate.parse('2026-08-01'),
        endsOn: BusinessDate.parse('2026-08-03'),
        createdAtUtc: createdAt,
      );

      await repository.create(CreatePauseCommand(pause: pause));

      expect(
        await repository.findOnDate(
          habitId: 'habit-1',
          onDate: BusinessDate.parse('2026-08-03'),
        ),
        pause,
      );
      expect(
        await repository.findOnDate(
          habitId: 'habit-1',
          onDate: BusinessDate.parse('2026-08-04'),
        ),
        isNull,
      );
    });

    test(
      'PauseRepository closes the only open pause and reads a range',
      () async {
        final repository = _MemoryPauseRepository();
        final openPause = HabitPause(
          id: 'pause-1',
          habitId: 'habit-1',
          startsOn: BusinessDate.parse('2026-08-01'),
          createdAtUtc: createdAt,
        );
        await repository.create(CreatePauseCommand(pause: openPause));

        final closed = await repository.closeOpen(
          CloseOpenPauseCommand(
            habitId: 'habit-1',
            endsOn: BusinessDate.parse('2026-08-03'),
          ),
        );

        expect(
          closed,
          openPause.copyWith(endsOn: BusinessDate.parse('2026-08-03')),
        );
        expect(
          await repository.listInRange(
            habitId: 'habit-1',
            fromInclusive: BusinessDate.parse('2026-07-31'),
            toInclusive: BusinessDate.parse('2026-08-02'),
          ),
          [closed],
        );
      },
    );

    test('PauseRepository counts available days in a Monday week', () async {
      final repository = _MemoryPauseRepository();
      await repository.create(
        CreatePauseCommand(
          pause: HabitPause(
            id: 'pause-available-days',
            habitId: 'habit-1',
            startsOn: BusinessDate.parse('2026-08-06'),
            endsOn: BusinessDate.parse('2026-08-07'),
            createdAtUtc: createdAt,
          ),
        ),
      );

      final count = await repository.countAvailableDaysInWeek(
        habitId: 'habit-1',
        weekStartsOn: BusinessDate.parse('2026-08-03'),
        habitStartsOn: BusinessDate.parse('2026-08-05'),
      );

      expect(count, 3);
    });

    test('PauseRepository rejects zero or multiple open pauses', () async {
      final empty = _MemoryPauseRepository();
      await expectLater(
        empty.closeOpen(
          CloseOpenPauseCommand(
            habitId: 'habit-1',
            endsOn: BusinessDate.parse('2026-08-03'),
          ),
        ),
        throwsA(isA<TransactionNotFoundFailure>()),
      );

      final ambiguous = _MemoryPauseRepository();
      for (final id in ['pause-1', 'pause-2']) {
        await ambiguous.create(
          CreatePauseCommand(
            pause: HabitPause(
              id: id,
              habitId: 'habit-1',
              startsOn: BusinessDate.parse('2026-08-01'),
              createdAtUtc: createdAt,
            ),
          ),
        );
      }
      await expectLater(
        ambiguous.closeOpen(
          CloseOpenPauseCommand(
            habitId: 'habit-1',
            endsOn: BusinessDate.parse('2026-08-03'),
          ),
        ),
        throwsA(isA<TransactionConflictFailure>()),
      );
    });

    test(
      'RecordRepository reads one habit over an inclusive date range',
      () async {
        final repository = _MemoryRecordRepository();
        final before = record('2026-07-30', 1000);
        final first = record('2026-07-31', 2000);
        final last = record('2026-08-02', 3000);
        final after = record('2026-08-03', 4000);
        for (final value in [before, last, first, after]) {
          await repository.setValue(
            SetRecordValueCommand(
              context: writeContext(value.businessDate.toString()),
              valueMilli: value.valueMilli,
            ),
          );
        }

        expect(
          await repository.listInRange(
            habitId: 'habit-1',
            fromInclusive: BusinessDate.parse('2026-07-31'),
            toInclusive: BusinessDate.parse('2026-08-02'),
          ),
          [
            first.copyWith(createdAtUtc: updatedAt),
            last.copyWith(createdAtUtc: updatedAt),
          ],
        );
      },
    );

    test('RecordRepository deletes a row instead of storing zero', () async {
      final repository = _MemoryRecordRepository();
      final context = writeContext('2026-07-31');
      await repository.setValue(
        SetRecordValueCommand(context: context, valueMilli: 5000),
      );

      await repository.delete(
        DeleteRecordCommand(
          habitId: context.habitId,
          businessDate: context.businessDate,
        ),
      );

      expect(
        await repository.listInRange(
          habitId: context.habitId,
          fromInclusive: context.businessDate,
          toInclusive: context.businessDate,
        ),
        isEmpty,
      );
    });

    test('RecordRepository applies each increment operation ID once', () async {
      final repository = _MemoryRecordRepository();
      final context = writeContext('2026-07-31');
      final firstCommand = IncrementRecordValueCommand(
        context: context,
        operationId: 'operation-1',
        incrementMilli: 1000,
      );

      final first = await repository.incrementValue(firstCommand);
      final replay = await repository.incrementValue(firstCommand);
      final second = await repository.incrementValue(
        IncrementRecordValueCommand(
          context: context,
          operationId: 'operation-2',
          incrementMilli: 1000,
        ),
      );

      expect(first.didApply, isTrue);
      expect(first.record!.valueMilli, 1000);
      expect(replay.didApply, isFalse);
      expect(replay.record, first.record);
      expect(second.didApply, isTrue);
      expect(second.record!.valueMilli, 2000);
    });

    test(
      'RecordRepository exposes an idempotent atomic toggle command',
      () async {
        final repository = _MemoryRecordRepository();
        final context = writeContext('2026-07-31');
        final command = ToggleRecordValueCommand(
          context: context,
          operationId: 'operation-toggle',
        );

        final first = await repository.toggleValue(command);
        final replay = await repository.toggleValue(command);

        expect(first.didApply, isTrue);
        expect(first.record!.valueMilli, booleanCompletionValueMilli);
        expect(replay.didApply, isFalse);
        expect(replay.record, first.record);
      },
    );

    test('increment replay does not recreate a later-deleted record', () async {
      final repository = _MemoryRecordRepository();
      final context = writeContext('2026-07-31');
      final command = IncrementRecordValueCommand(
        context: context,
        operationId: 'deleted-increment',
        incrementMilli: 1000,
      );
      final first = await repository.incrementValue(command);
      await repository.delete(
        DeleteRecordCommand(
          habitId: context.habitId,
          businessDate: context.businessDate,
        ),
      );

      final replay = await repository.incrementValue(command);

      expect(first.record, isNotNull);
      expect(replay.didApply, isFalse);
      expect(replay.record, isNull);
      expect(
        await repository.listInRange(
          habitId: context.habitId,
          fromInclusive: context.businessDate,
          toInclusive: context.businessDate,
        ),
        isEmpty,
      );
    });

    test('toggle replay does not recreate a later-deleted record', () async {
      final repository = _MemoryRecordRepository();
      final context = writeContext('2026-07-31');
      final command = ToggleRecordValueCommand(
        context: context,
        operationId: 'deleted-toggle',
      );
      final first = await repository.toggleValue(command);
      await repository.delete(
        DeleteRecordCommand(
          habitId: context.habitId,
          businessDate: context.businessDate,
        ),
      );

      final replay = await repository.toggleValue(command);

      expect(first.record, isNotNull);
      expect(replay.didApply, isFalse);
      expect(replay.record, isNull);
      expect(
        await repository.listInRange(
          habitId: context.habitId,
          fromInclusive: context.businessDate,
          toInclusive: context.businessDate,
        ),
        isEmpty,
      );
    });
  });

  group('transaction failure boundary', () {
    for (final testCase in <({TransactionFailure failure, Type appType})>[
      (
        failure: TransactionFailure.validation(
          cause: ArgumentError('private validation detail'),
        ),
        appType: ValidationFailure,
      ),
      (
        failure: TransactionFailure.notFound(
          cause: StateError('private missing row detail'),
        ),
        appType: NotFoundFailure,
      ),
      (
        failure: TransactionFailure.conflict(
          cause: StateError('private unique index detail'),
        ),
        appType: ConflictFailure,
      ),
      (
        failure: TransactionFailure.storage(
          cause: StateError('private database path'),
        ),
        appType: StorageFailure,
      ),
    ]) {
      test(
        '${testCase.failure.runtimeType} maps only after transaction exit',
        () async {
          var inTransaction = false;
          var mapperCalls = 0;

          final failure = await _runApplicationBoundary(
            transaction: () async {
              inTransaction = true;
              try {
                throw testCase.failure;
              } finally {
                inTransaction = false;
              }
            },
            map: (internalFailure) {
              mapperCalls++;
              expect(inTransaction, isFalse);
              return mapTransactionFailure(internalFailure);
            },
          );

          expect(mapperCalls, 1);
          expect(failure.runtimeType, testCase.appType);
          expect(failure.userMessage, isNot(contains('private')));
          expect(failure.cause, same(testCase.failure.cause));
        },
      );
    }

    test(
      'repositories expose a closed internal failure instead of AppFailure',
      () {
        final repository = _MemoryHabitRepository(failWrites: true);

        expect(
          () => repository.create(CreateHabitCommand(habit: habit())),
          throwsA(isA<TransactionStorageFailure>()),
        );
      },
    );
  });
}

Future<AppFailure> _runApplicationBoundary({
  required Future<void> Function() transaction,
  required AppFailure Function(TransactionFailure failure) map,
}) async {
  try {
    await transaction();
  } on TransactionFailure catch (failure) {
    return map(failure);
  }
  throw StateError('Expected transaction to fail.');
}

final class _MemoryHabitRepository implements HabitRepository {
  _MemoryHabitRepository({this.failWrites = false});

  final bool failWrites;
  final Map<String, Habit> _habits = {};

  @override
  Future<void> archive(ArchiveHabitCommand command) async {
    final current = _habits[command.habitId];
    if (current == null) {
      throw const TransactionFailure.notFound();
    }
    _habits[command.habitId] = current.copyWith(
      status: HabitStatus.archived,
      updatedAtUtc: command.updatedAtUtc,
    );
  }

  @override
  Future<void> create(CreateHabitCommand command) async {
    if (failWrites) {
      throw const TransactionFailure.storage();
    }
    if (_habits.containsKey(command.habit.id)) {
      throw const TransactionFailure.conflict();
    }
    _habits[command.habit.id] = command.habit;
  }

  @override
  Future<void> delete(DeleteHabitCommand command) async {
    if (_habits.remove(command.habitId) == null) {
      throw const TransactionFailure.notFound();
    }
  }

  @override
  Future<Habit?> getById(String habitId) async => _habits[habitId];

  @override
  Future<List<Habit>> list() async => List.unmodifiable(_habits.values);

  @override
  Future<void> update(UpdateHabitCommand command) async {
    if (!_habits.containsKey(command.habit.id)) {
      throw const TransactionFailure.notFound();
    }
    _habits[command.habit.id] = command.habit;
  }
}

final class _MemoryScheduleRepository implements ScheduleRepository {
  final List<HabitScheduleVersion> _schedules = [];

  @override
  Future<void> create(CreateScheduleCommand command) async {
    _schedules.add(command.schedule);
  }

  @override
  Future<List<HabitScheduleVersion>> listInRange({
    required String habitId,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  }) async {
    if (habitId.trim().isEmpty || toInclusive < fromInclusive) {
      throw const TransactionFailure.validation();
    }
    final matches =
        _schedules
            .where(
              (value) =>
                  value.habitId == habitId &&
                  value.effectiveFrom <= toInclusive &&
                  (value.effectiveUntil == null ||
                      value.effectiveUntil! > fromInclusive),
            )
            .toList()
          ..sort((left, right) {
            final byStart = left.effectiveFrom.compareTo(right.effectiveFrom);
            return byStart != 0 ? byStart : left.id.compareTo(right.id);
          });
    return List.unmodifiable(matches);
  }

  @override
  Future<HabitScheduleVersion> resolveEffective({
    required String habitId,
    required BusinessDate onDate,
  }) async {
    final matches = _schedules.where(
      (value) =>
          value.habitId == habitId &&
          value.effectiveFrom <= onDate &&
          (value.effectiveUntil == null || onDate < value.effectiveUntil!),
    );
    if (matches.length != 1) {
      throw const TransactionFailure.notFound();
    }
    return matches.single;
  }

  @override
  Future<void> replace(ReplaceScheduleCommand command) async {
    final index = _schedules.indexWhere(
      (value) => value.id == command.currentScheduleId,
    );
    if (index == -1) {
      throw const TransactionFailure.notFound();
    }
    _schedules[index] = _schedules[index].copyWith(
      effectiveUntil: command.replacement.effectiveFrom,
    );
    _schedules.add(command.replacement);
  }
}

final class _MemoryPauseRepository implements PauseRepository {
  final List<HabitPause> _pauses = [];

  @override
  Future<int> countAvailableDaysInWeek({
    required String habitId,
    required BusinessDate weekStartsOn,
    required BusinessDate habitStartsOn,
  }) async {
    if (habitId.trim().isEmpty || weekStartsOn.weekday != DateTime.monday) {
      throw const TransactionFailure.validation();
    }
    final weekEndsOn = weekStartsOn.addDays(6);
    if (habitStartsOn > weekEndsOn) {
      return 0;
    }
    final firstHabitDay = habitStartsOn > weekStartsOn
        ? habitStartsOn
        : weekStartsOn;
    var availableDays = 0;
    for (var day = firstHabitDay; day <= weekEndsOn; day = day.addDays(1)) {
      final isPaused = _pauses.any(
        (pause) =>
            pause.habitId == habitId &&
            pause.startsOn <= day &&
            (pause.endsOn == null || day <= pause.endsOn!),
      );
      if (!isPaused) {
        availableDays++;
      }
    }
    return availableDays;
  }

  @override
  Future<void> create(CreatePauseCommand command) async {
    _pauses.add(command.pause);
  }

  @override
  Future<HabitPause> closeOpen(CloseOpenPauseCommand command) async {
    final open = await getOpen(habitId: command.habitId);
    final index = _pauses.indexWhere((pause) => pause.id == open.id);
    final closed = open.copyWith(endsOn: command.endsOn);
    _pauses[index] = closed;
    return closed;
  }

  @override
  Future<HabitPause> reopenClosed(ReopenClosedPauseCommand command) async {
    final index = _pauses.indexWhere(
      (pause) =>
          pause.id == command.pauseId &&
          pause.habitId == command.habitId &&
          pause.endsOn == command.expectedEndsOn,
    );
    if (index == -1) {
      throw const TransactionFailure.conflict();
    }
    final reopened = _pauses[index].copyWith(endsOn: null);
    _pauses[index] = reopened;
    return reopened;
  }

  @override
  Future<HabitPause> getOpen({required String habitId}) async {
    final matches = _pauses
        .where((pause) => pause.habitId == habitId && pause.endsOn == null)
        .toList();
    if (matches.isEmpty) {
      throw const TransactionFailure.notFound();
    }
    if (matches.length > 1) {
      throw const TransactionFailure.conflict();
    }
    return matches.single;
  }

  @override
  Future<HabitPause?> findOnDate({
    required String habitId,
    required BusinessDate onDate,
  }) async {
    return _pauses.cast<HabitPause?>().firstWhere(
      (value) =>
          value!.habitId == habitId &&
          value.startsOn <= onDate &&
          (value.endsOn == null || onDate <= value.endsOn!),
      orElse: () => null,
    );
  }

  @override
  Future<List<HabitPause>> listInRange({
    required String habitId,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  }) async {
    return List.unmodifiable(
      _pauses.where(
        (value) =>
            value.habitId == habitId &&
            value.startsOn <= toInclusive &&
            (value.endsOn == null || value.endsOn! >= fromInclusive),
      ),
    );
  }
}

final class _MemoryRecordRepository implements RecordRepository {
  final Map<(String, BusinessDate), HabitRecord> _records = {};
  final Set<String> _operationIds = {};

  @override
  Future<HabitRecord?> getByDate({
    required String habitId,
    required BusinessDate businessDate,
  }) async => _records[(habitId, businessDate)];

  @override
  Future<void> delete(DeleteRecordCommand command) async {
    _records.remove((command.habitId, command.businessDate));
  }

  @override
  Future<RecordWriteResult> incrementValue(
    IncrementRecordValueCommand command,
  ) async {
    return _applyOperation(
      context: command.context,
      operationId: command.operationId,
      update: (current) => current + command.incrementMilli,
    );
  }

  @override
  Future<List<HabitRecord>> listInRange({
    required String habitId,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  }) async {
    final values =
        _records.values
            .where(
              (value) =>
                  value.habitId == habitId &&
                  value.businessDate >= fromInclusive &&
                  value.businessDate <= toInclusive,
            )
            .toList()
          ..sort(
            (left, right) => left.businessDate.compareTo(right.businessDate),
          );
    return List.unmodifiable(values);
  }

  @override
  Future<RecordWriteResult> setValue(SetRecordValueCommand command) async {
    final value = _recordFor(command.context, command.valueMilli);
    _records[(value.habitId, value.businessDate)] = value;
    return RecordWriteResult(record: value, didApply: true);
  }

  @override
  Future<RecordWriteResult> toggleValue(
    ToggleRecordValueCommand command,
  ) async {
    return _applyOperation(
      context: command.context,
      operationId: command.operationId,
      update: (current) => current == 0 ? booleanCompletionValueMilli : 0,
    );
  }

  RecordWriteResult _applyOperation({
    required RecordWriteContext context,
    required String operationId,
    required int Function(int current) update,
  }) {
    final key = (context.habitId, context.businessDate);
    final current = _records[key];
    if (!_operationIds.add(operationId)) {
      return RecordWriteResult(record: current, didApply: false);
    }
    final value = _recordFor(context, update(current?.valueMilli ?? 0));
    _records[key] = value;
    return RecordWriteResult(record: value, didApply: true);
  }

  HabitRecord _recordFor(RecordWriteContext context, int valueMilli) {
    final key = (context.habitId, context.businessDate);
    final current = _records[key];
    return HabitRecord(
      habitId: context.habitId,
      businessDate: context.businessDate,
      valueMilli: valueMilli,
      isComplete: context.isRequired && valueMilli >= context.targetValueMilli,
      timezoneId: context.timezoneId,
      utcOffsetMinutes: context.utcOffsetMinutes,
      createdAtUtc: current?.createdAtUtc ?? context.writtenAtUtc,
      updatedAtUtc: context.writtenAtUtc,
      writeSource: context.writeSource,
    );
  }
}
