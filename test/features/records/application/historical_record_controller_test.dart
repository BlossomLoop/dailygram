import 'dart:async';

import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/core/time/device_time_context.dart';
import 'package:dailygram/features/habits/application/habit_commands.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/habits/domain/record_repository.dart';
import 'package:dailygram/features/records/application/historical_record_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HistoricalRecordController', () {
    test(
      'sets arbitrary non-negative values with device write context',
      () async {
        final commands = _CommandsFake();
        final controller = _controller(commands);

        for (final value in [0, 3750]) {
          expect(
            await controller.setValue(_key, value),
            HistoricalRecordWriteResult.success,
          );
        }

        expect(commands.requests, hasLength(2));
        expect(
          commands.requests.first,
          isA<HistoricalRecordRequest>()
              .having((request) => request.habitId, 'habitId', 'habit-1')
              .having((request) => request.businessDate, 'businessDate', _date)
              .having(
                (request) => request.timezoneId,
                'timezoneId',
                'Asia/Tokyo',
              )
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
        expect(commands.requests.map((request) => request.action), [
          isA<HistoricalSetValue>().having(
            (action) => action.valueMilli,
            'valueMilli',
            0,
          ),
          isA<HistoricalSetValue>().having(
            (action) => action.valueMilli,
            'valueMilli',
            3750,
          ),
        ]);
        expect(() => controller.setValue(_key, -1), throwsArgumentError);
      },
    );

    test('deletes the selected date and refreshes its projections', () async {
      final commands = _CommandsFake(onRecord: (_) async => null);
      final refreshes = <HistoricalRecordRefresh>[];
      final controller = _controller(commands, refresh: refreshes.add);

      expect(
        await controller.delete(_key),
        HistoricalRecordWriteResult.success,
      );

      expect(commands.requests.single.action, isA<HistoricalDelete>());
      expect(refreshes, [
        HistoricalRecordRefresh(key: _key, scheduleKind: ScheduleKind.weekdays),
      ]);
    });

    test('ignores a duplicate write while the same date is pending', () async {
      final gate = Completer<RecordWriteResult?>();
      final commands = _CommandsFake(onRecord: (_) => gate.future);
      final controller = _controller(commands);

      final first = controller.setValue(_key, 1000);
      final second = await controller.delete(_key);

      expect(second, HistoricalRecordWriteResult.busy);
      expect(controller.isPending(_key), isTrue);
      expect(commands.requests, hasLength(1));
      gate.complete(_writeResult());
      expect(await first, HistoricalRecordWriteResult.success);
      expect(controller.isPending(_key), isFalse);
    });

    test(
      'failure preserves identity, releases pending, and permits retry',
      () async {
        const failure = AppFailure.storage(
          code: 'history_write_failed',
          userMessage: '没有保存成功',
        );
        var attempts = 0;
        final commands = _CommandsFake(
          onRecord: (_) async {
            if (++attempts == 1) throw failure;
            return _writeResult();
          },
        );
        final refreshes = <HistoricalRecordRefresh>[];
        final controller = _controller(commands, refresh: refreshes.add);

        expect(
          await controller.setValue(_key, 2000),
          HistoricalRecordWriteResult.failure,
        );
        expect(refreshes, isEmpty);
        expect(controller.failureFor(_key), same(failure));
        expect(controller.isPending(_key), isFalse);

        expect(
          await controller.setValue(_key, 2000),
          HistoricalRecordWriteResult.success,
        );
        expect(refreshes, hasLength(1));
        expect(controller.failureFor(_key), isNull);
      },
    );

    test('device time failure never reaches the transaction', () async {
      const failure = AppFailure.platform(
        code: 'timezone_unavailable',
        userMessage: '无法读取时区',
      );
      final commands = _CommandsFake();
      final controller = HistoricalRecordController(
        commands: commands,
        deviceTimeContextSource: const _TimeSource(failure: failure),
        refresh: (_) {},
      );

      expect(
        await controller.setValue(_key, 1000),
        HistoricalRecordWriteResult.failure,
      );
      expect(commands.requests, isEmpty);
      expect(controller.failureFor(_key), same(failure));
    });
  });
}

final _date = BusinessDate(2026, 8, 1);
final _key = HistoricalRecordKey(habitId: 'habit-1', businessDate: _date);

HistoricalRecordController _controller(
  HistoricalRecordCommands commands, {
  HistoricalRecordRefreshCallback? refresh,
}) {
  return HistoricalRecordController(
    commands: commands,
    deviceTimeContextSource: const _TimeSource(),
    refresh: refresh ?? (_) {},
  );
}

RecordWriteResult _writeResult() {
  final now = DateTime.utc(2026, 8, 1);
  return RecordWriteResult(
    record: HabitRecord(
      habitId: 'habit-1',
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

final class _CommandsFake implements HistoricalRecordCommands {
  _CommandsFake({this.onRecord});

  final Future<RecordWriteResult?> Function(HistoricalRecordRequest request)?
  onRecord;
  final List<HistoricalRecordRequest> requests = [];

  @override
  Future<RecordProjectionCommit> record(HistoricalRecordRequest request) async {
    requests.add(request);
    final result =
        await (onRecord?.call(request) ?? Future.value(_writeResult()));
    return RecordProjectionCommit(
      habitId: request.habitId,
      businessDate: request.businessDate,
      scheduleKind: ScheduleKind.weekdays,
      writeResult: result,
    );
  }
}

final class _TimeSource implements DeviceTimeContextSource {
  const _TimeSource({this.failure});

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
