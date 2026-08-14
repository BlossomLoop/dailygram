import 'dart:async';

import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/core/time/device_time_context.dart';
import 'package:dailygram/features/habits/application/habit_commands.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/habits/domain/record_repository.dart';
import 'package:dailygram/features/today/application/today_record_controller.dart';
import 'package:dailygram/features/today/domain/today_habit_item.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TodayRecordController', () {
    test('maps all four record types to their primary action', () async {
      final commands = _FakeCommands();
      final controller = _controller(commands: commands);

      for (final type in RecordType.values) {
        await controller.record(_item(type, id: type.name));
      }

      expect(commands.requests, hasLength(4));
      expect(commands.requests[0].action, isA<TodayToggleValue>());
      expect(
        commands.requests[1].action,
        isA<TodayIncrementValue>().having(
          (action) => action.incrementMilli,
          'incrementMilli',
          1000,
        ),
      );
      for (final request in commands.requests.skip(2)) {
        expect(
          request.action,
          isA<TodayIncrementValue>().having(
            (action) => action.incrementMilli,
            'incrementMilli',
            2500,
          ),
        );
      }
    });

    test(
      'sets an arbitrary non-negative value without an operation id',
      () async {
        final commands = _FakeCommands();
        final controller = _controller(commands: commands);

        await controller.setValue(_item(RecordType.number), 3750);

        expect(
          commands.requests.single.action,
          isA<TodaySetValue>().having(
            (action) => action.valueMilli,
            'valueMilli',
            3750,
          ),
        );
        expect(
          () => controller.setValue(_item(RecordType.number), -1),
          throwsArgumentError,
        );
      },
    );

    test('uses device context and always writes from the app', () async {
      final commands = _FakeCommands();
      final controller = _controller(commands: commands);

      await controller.record(_item(RecordType.boolean));

      expect(
        commands.requests.single,
        isA<TodayRecordRequest>()
            .having((request) => request.timezoneId, 'timezoneId', 'Asia/Tokyo')
            .having(
              (request) => request.utcOffsetMinutes,
              'utcOffsetMinutes',
              540,
            )
            .having(
              (request) => request.writeSource,
              'writeSource',
              WriteSource.app,
            ),
      );
    });

    test('ignores a second action while the same habit is pending', () async {
      final gate = Completer<RecordWriteResult>();
      final commands = _FakeCommands(onRecord: (_) => gate.future);
      var generatedIds = 0;
      final controller = _controller(
        commands: commands,
        nextOperationId: () => 'op-${++generatedIds}',
      );

      final first = controller.record(_item(RecordType.count));
      final second = await controller.record(_item(RecordType.count));

      expect(controller.isPending('habit'), isTrue);
      expect(second, TodayRecordWriteResult.busy);
      expect(commands.requests, hasLength(1));
      expect(generatedIds, 1);
      gate.complete(_writeResult('habit'));
      expect(await first, TodayRecordWriteResult.success);
      expect(controller.isPending('habit'), isFalse);
    });

    test(
      'ignores a rapid repeat after the first write already completed',
      () async {
        var elapsedMilliseconds = 1000;
        final commands = _FakeCommands();
        final controller = _controller(
          commands: commands,
          monotonicMilliseconds: () => elapsedMilliseconds,
        );
        final item = _item(RecordType.duration);

        expect(await controller.record(item), TodayRecordWriteResult.success);
        expect(await controller.record(item), TodayRecordWriteResult.busy);
        expect(commands.requests, hasLength(1));

        elapsedMilliseconds += 400;
        expect(await controller.record(item), TodayRecordWriteResult.success);
        expect(commands.requests, hasLength(2));
      },
    );

    test('allows different habits to write concurrently', () async {
      final gates = <String, Completer<RecordWriteResult>>{};
      final commands = _FakeCommands(
        onRecord: (request) =>
            (gates[request.habitId] ??= Completer<RecordWriteResult>()).future,
      );
      final controller = _controller(commands: commands);

      final first = controller.record(_item(RecordType.count, id: 'one'));
      final second = controller.record(_item(RecordType.count, id: 'two'));
      await Future<void>.delayed(Duration.zero);

      expect(commands.requests.map((request) => request.habitId), {
        'one',
        'two',
      });
      expect(controller.isPending('one'), isTrue);
      expect(controller.isPending('two'), isTrue);
      gates['one']!.complete(_writeResult('one'));
      gates['two']!.complete(_writeResult('two'));
      expect(await first, TodayRecordWriteResult.success);
      expect(await second, TodayRecordWriteResult.success);
    });

    test('generates a unique operation id for each accepted action', () async {
      var id = 0;
      final commands = _FakeCommands();
      final controller = _controller(
        commands: commands,
        nextOperationId: () => 'operation-${++id}',
      );

      await controller.record(_item(RecordType.boolean, id: 'boolean'));
      await controller.record(_item(RecordType.count, id: 'count'));

      final operationIds = commands.requests.map((request) {
        return switch (request.action) {
          TodayToggleValue(:final operationId) => operationId,
          TodayIncrementValue(:final operationId) => operationId,
          TodaySetValue() => fail('set action has no operation id'),
        };
      }).toList();
      expect(operationIds, ['operation-1', 'operation-2']);
      expect(operationIds.toSet(), hasLength(2));
    });

    test(
      'refreshes today, habit, and history callback after success',
      () async {
        final refreshes = <TodayRecordRefresh>[];
        final controller = _controller(
          commands: _FakeCommands(),
          refresh: refreshes.add,
        );

        await controller.record(_item(RecordType.count));

        expect(refreshes, [
          TodayRecordRefresh(
            habitId: 'habit',
            businessDate: _date,
            scheduleKind: ScheduleKind.weekdays,
          ),
        ]);
      },
    );

    test('refresh failure cannot turn a durable write into failure', () async {
      FlutterErrorDetails? reportedError;
      final previousErrorHandler = FlutterError.onError;
      FlutterError.onError = (details) => reportedError = details;
      addTearDown(() => FlutterError.onError = previousErrorHandler);
      final controller = _controller(
        commands: _FakeCommands(),
        refresh: (_) => throw StateError('refresh failed'),
      );

      expect(
        await controller.record(_item(RecordType.count)),
        TodayRecordWriteResult.success,
      );
      expect(controller.failureFor('habit'), isNull);
      expect(controller.isPending('habit'), isFalse);
      expect(reportedError?.exception, isA<StateError>());
    });

    test('replay without a record still refreshes today and habit', () async {
      final refreshes = <TodayRecordRefresh>[];
      final controller = _controller(
        commands: _FakeCommands(
          onRecord: (_) async =>
              const RecordWriteResult(record: null, didApply: false),
        ),
        refresh: refreshes.add,
      );

      expect(
        await controller.record(_item(RecordType.count)),
        TodayRecordWriteResult.success,
      );
      expect(refreshes, [
        TodayRecordRefresh(
          habitId: 'habit',
          businessDate: _date,
          scheduleKind: ScheduleKind.weekdays,
        ),
      ]);
    });

    test(
      'failure keeps old item, releases pending, and permits retry',
      () async {
        const failure = AppFailure.storage(
          code: 'write_failed',
          userMessage: 'Could not save.',
        );
        var attempts = 0;
        final commands = _FakeCommands(
          onRecord: (request) async {
            if (++attempts == 1) throw failure;
            return _writeResult(request.habitId);
          },
        );
        final item = _item(RecordType.count, valueMilli: 2000);
        final refreshes = <TodayRecordRefresh>[];
        final controller = _controller(
          commands: commands,
          refresh: refreshes.add,
        );

        expect(await controller.record(item), TodayRecordWriteResult.failure);
        expect(refreshes, isEmpty);
        expect(controller.failureFor('habit'), same(failure));
        expect(controller.isPending('habit'), isFalse);
        expect(item.valueMilli, 2000);

        expect(await controller.record(item), TodayRecordWriteResult.success);
        expect(refreshes, hasLength(1));
        expect(commands.requests, hasLength(2));
        expect(controller.failureFor('habit'), isNull);
      },
    );

    test('device time failure is safe and never reaches transaction', () async {
      const failure = AppFailure.platform(
        code: 'timezone_unavailable',
        userMessage: 'Time zone unavailable.',
      );
      final commands = _FakeCommands();
      final controller = TodayRecordController(
        commands: commands,
        deviceTimeContextSource: _FakeTimeSource(failure: failure),
        nextOperationId: () => 'unused',
        refresh: (_) {},
      );

      expect(
        await controller.record(_item(RecordType.boolean)),
        TodayRecordWriteResult.failure,
      );
      expect(commands.requests, isEmpty);
      expect(controller.failureFor('habit'), same(failure));
      expect(controller.isPending('habit'), isFalse);
    });

    test('unexpected failures expose only a safe AppFailure', () async {
      final commands = _FakeCommands(
        onRecord: (_) => Future<RecordWriteResult>.error(
          StateError('/private/database-path must not leak'),
        ),
      );
      final controller = _controller(commands: commands);

      expect(
        await controller.record(_item(RecordType.count)),
        TodayRecordWriteResult.failure,
      );

      final failure = controller.failureFor('habit');
      expect(failure, isA<UnexpectedFailure>());
      expect(failure?.code, 'today_record_unexpected');
      expect(failure?.userMessage, '无法保存今天的记录，请重试');
      expect(failure?.userMessage, isNot(contains('database-path')));
      expect(controller.isPending('habit'), isFalse);
    });
  });
}

final _date = BusinessDate(2026, 8, 2);

TodayRecordController _controller({
  required TodayRecordCommands commands,
  String Function()? nextOperationId,
  TodayRecordRefreshCallback? refresh,
  int Function()? monotonicMilliseconds,
}) {
  return TodayRecordController(
    commands: commands,
    deviceTimeContextSource: const _FakeTimeSource(),
    nextOperationId: nextOperationId ?? () => 'generated-operation-id',
    refresh: refresh ?? (_) {},
    monotonicMilliseconds: monotonicMilliseconds,
  );
}

TodayHabitItem _item(
  RecordType type, {
  String id = 'habit',
  int valueMilli = 0,
}) {
  final now = DateTime.utc(2026, 1, 1);
  return TodayHabitItem(
    habit: Habit(
      id: id,
      name: id,
      recordType: type,
      unit: type == RecordType.duration ? 'minute' : 'times',
      targetValueMilli: type == RecordType.boolean ? 1000 : 10000,
      widgetStepMilli: type == RecordType.boolean ? 1000 : 2500,
      colorToken: 'blue',
      sortOrder: 0,
      status: HabitStatus.active,
      startsOn: BusinessDate(2026, 1, 1),
      createdAtUtc: now,
      updatedAtUtc: now,
    ),
    valueMilli: valueMilli,
    targetValueMilli: type == RecordType.boolean ? 1000 : 10000,
    isComplete: false,
    weeklyCompletedDays: 0,
    weeklyTargetDays: 7,
  );
}

RecordWriteResult _writeResult(String habitId) {
  final now = DateTime.utc(2026, 8, 2);
  return RecordWriteResult(
    record: HabitRecord(
      habitId: habitId,
      businessDate: _date,
      valueMilli: 1000,
      isComplete: false,
      timezoneId: 'Asia/Tokyo',
      utcOffsetMinutes: 540,
      createdAtUtc: now,
      updatedAtUtc: now,
      writeSource: WriteSource.app,
    ),
    didApply: true,
  );
}

final class _FakeCommands implements TodayRecordCommands {
  _FakeCommands({this.onRecord});

  final Future<RecordWriteResult> Function(TodayRecordRequest request)?
  onRecord;
  final List<TodayRecordRequest> requests = [];

  @override
  Future<RecordProjectionCommit> record(TodayRecordRequest request) async {
    requests.add(request);
    final result =
        await (onRecord?.call(request) ??
            Future.value(_writeResult(request.habitId)));
    return RecordProjectionCommit(
      habitId: request.habitId,
      businessDate: result.record?.businessDate ?? _date,
      scheduleKind: ScheduleKind.weekdays,
      writeResult: result,
    );
  }
}

final class _FakeTimeSource implements DeviceTimeContextSource {
  const _FakeTimeSource({this.failure});

  final AppFailure? failure;

  @override
  Future<DeviceTimeContext> current() async {
    final currentFailure = failure;
    if (currentFailure != null) throw currentFailure;
    return const DeviceTimeContext(
      timezoneId: 'Asia/Tokyo',
      utcOffsetMinutes: 540,
    );
  }
}
