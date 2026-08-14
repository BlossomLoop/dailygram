import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/core/time/device_time_context.dart';
import 'package:dailygram/features/habits/application/habit_commands.dart';
import 'package:dailygram/features/habits/application/habit_transaction_service.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/today/domain/today_habit_item.dart';
import 'package:flutter/foundation.dart';

abstract interface class TodayRecordCommands {
  Future<RecordProjectionCommit> record(TodayRecordRequest request);
}

final class HabitTransactionTodayRecordCommands implements TodayRecordCommands {
  const HabitTransactionTodayRecordCommands(this._service);

  final HabitTransactionService _service;

  @override
  Future<RecordProjectionCommit> record(TodayRecordRequest request) =>
      _service.recordTodayWithProjection(request);
}

final class TodayRecordRefresh {
  const TodayRecordRefresh({
    required this.habitId,
    this.businessDate,
    this.scheduleKind,
  });

  final String habitId;
  final BusinessDate? businessDate;
  final ScheduleKind? scheduleKind;

  @override
  bool operator ==(Object other) {
    return other is TodayRecordRefresh &&
        habitId == other.habitId &&
        businessDate == other.businessDate &&
        scheduleKind == other.scheduleKind;
  }

  @override
  int get hashCode => Object.hash(habitId, businessDate, scheduleKind);
}

typedef TodayRecordRefreshCallback = void Function(TodayRecordRefresh refresh);

enum TodayRecordWriteResult { success, failure, busy }

final class TodayRecordController extends ChangeNotifier {
  factory TodayRecordController({
    required TodayRecordCommands commands,
    required DeviceTimeContextSource deviceTimeContextSource,
    required String Function() nextOperationId,
    required TodayRecordRefreshCallback refresh,
    int Function()? monotonicMilliseconds,
  }) {
    final stopwatch = Stopwatch()..start();
    return TodayRecordController._(
      commands,
      deviceTimeContextSource,
      nextOperationId,
      refresh,
      monotonicMilliseconds ?? (() => stopwatch.elapsedMilliseconds),
    );
  }

  TodayRecordController._(
    this._commands,
    this._deviceTimeContextSource,
    this._nextOperationId,
    this._refresh,
    this._monotonicMilliseconds,
  );

  static const _rapidRepeatWindow = Duration(milliseconds: 400);

  final TodayRecordCommands _commands;
  final DeviceTimeContextSource _deviceTimeContextSource;
  final String Function() _nextOperationId;
  final TodayRecordRefreshCallback _refresh;
  final int Function() _monotonicMilliseconds;
  final Set<String> _pendingHabitIds = <String>{};
  final Map<String, AppFailure> _failures = <String, AppFailure>{};
  final Map<String, int> _lastSuccessfulWriteMilliseconds = <String, int>{};

  bool isPending(String habitId) => _pendingHabitIds.contains(habitId);

  AppFailure? failureFor(String habitId) => _failures[habitId];

  Future<TodayRecordWriteResult> record(TodayHabitItem item) {
    return _write(
      item.habit.id,
      action: () => switch (item.habit.recordType) {
        RecordType.boolean => TodayToggleValue(operationId: _nextOperationId()),
        RecordType.count => TodayIncrementValue(
          operationId: _nextOperationId(),
          incrementMilli: 1000,
        ),
        RecordType.number || RecordType.duration => TodayIncrementValue(
          operationId: _nextOperationId(),
          incrementMilli: item.habit.widgetStepMilli,
        ),
      },
    );
  }

  Future<TodayRecordWriteResult> setValue(TodayHabitItem item, int valueMilli) {
    if (valueMilli < 0) {
      throw ArgumentError.value(
        valueMilli,
        'valueMilli',
        'Must not be negative.',
      );
    }
    return _write(
      item.habit.id,
      action: () => TodaySetValue(valueMilli: valueMilli),
    );
  }

  Future<TodayRecordWriteResult> _write(
    String habitId, {
    required TodayRecordAction Function() action,
  }) async {
    final now = _monotonicMilliseconds();
    final lastSuccessfulWrite = _lastSuccessfulWriteMilliseconds[habitId];
    if (lastSuccessfulWrite != null &&
        now >= lastSuccessfulWrite &&
        now - lastSuccessfulWrite < _rapidRepeatWindow.inMilliseconds) {
      return TodayRecordWriteResult.busy;
    }
    if (!_pendingHabitIds.add(habitId)) {
      return TodayRecordWriteResult.busy;
    }
    _failures.remove(habitId);
    notifyListeners();

    try {
      final recordAction = action();
      final deviceTime = await _deviceTimeContextSource.current();
      final result = await _commands.record(
        TodayRecordRequest(
          habitId: habitId,
          timezoneId: deviceTime.timezoneId,
          utcOffsetMinutes: deviceTime.utcOffsetMinutes,
          writeSource: WriteSource.app,
          action: recordAction,
        ),
      );
      try {
        _refresh(
          TodayRecordRefresh(
            habitId: habitId,
            businessDate: result.businessDate,
            scheduleKind: result.scheduleKind,
          ),
        );
      } catch (error, stackTrace) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'DailyGram today records',
            context: ErrorDescription('while refreshing a durable record'),
          ),
        );
      }
      _lastSuccessfulWriteMilliseconds[habitId] = _monotonicMilliseconds();
      return TodayRecordWriteResult.success;
    } on AppFailure catch (failure) {
      _failures[habitId] = failure;
      return TodayRecordWriteResult.failure;
    } catch (error) {
      _failures[habitId] = UnexpectedFailure(
        code: 'today_record_unexpected',
        userMessage: '无法保存今天的记录，请重试',
        cause: error,
      );
      return TodayRecordWriteResult.failure;
    } finally {
      _pendingHabitIds.remove(habitId);
      notifyListeners();
    }
  }
}
