import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/core/time/device_time_context.dart';
import 'package:dailygram/features/habits/application/habit_commands.dart';
import 'package:dailygram/features/habits/application/habit_transaction_service.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:flutter/foundation.dart';

final class HistoricalRecordKey {
  const HistoricalRecordKey({
    required this.habitId,
    required this.businessDate,
  });

  final String habitId;
  final BusinessDate businessDate;

  @override
  bool operator ==(Object other) {
    return other is HistoricalRecordKey &&
        habitId == other.habitId &&
        businessDate == other.businessDate;
  }

  @override
  int get hashCode => Object.hash(habitId, businessDate);
}

abstract interface class HistoricalRecordCommands {
  Future<RecordProjectionCommit> record(HistoricalRecordRequest request);
}

final class HabitTransactionHistoricalRecordCommands
    implements HistoricalRecordCommands {
  const HabitTransactionHistoricalRecordCommands(this._service);

  final HabitTransactionService _service;

  @override
  Future<RecordProjectionCommit> record(HistoricalRecordRequest request) =>
      _service.recordHistoricalWithProjection(request);
}

final class HistoricalRecordRefresh {
  const HistoricalRecordRefresh({required this.key, this.scheduleKind});

  final HistoricalRecordKey key;
  final ScheduleKind? scheduleKind;

  @override
  bool operator ==(Object other) {
    return other is HistoricalRecordRefresh &&
        key == other.key &&
        scheduleKind == other.scheduleKind;
  }

  @override
  int get hashCode => Object.hash(key, scheduleKind);
}

typedef HistoricalRecordRefreshCallback =
    void Function(HistoricalRecordRefresh refresh);

enum HistoricalRecordWriteResult { success, failure, busy }

final class HistoricalRecordController extends ChangeNotifier {
  factory HistoricalRecordController({
    required HistoricalRecordCommands commands,
    required DeviceTimeContextSource deviceTimeContextSource,
    required HistoricalRecordRefreshCallback refresh,
  }) {
    return HistoricalRecordController._(
      commands,
      deviceTimeContextSource,
      refresh,
    );
  }

  HistoricalRecordController._(
    this._commands,
    this._deviceTimeContextSource,
    this._refresh,
  );

  final HistoricalRecordCommands _commands;
  final DeviceTimeContextSource _deviceTimeContextSource;
  final HistoricalRecordRefreshCallback _refresh;
  final Set<HistoricalRecordKey> _pending = <HistoricalRecordKey>{};
  final Map<HistoricalRecordKey, AppFailure> _failures =
      <HistoricalRecordKey, AppFailure>{};

  bool isPending(HistoricalRecordKey key) => _pending.contains(key);

  AppFailure? failureFor(HistoricalRecordKey key) => _failures[key];

  Future<HistoricalRecordWriteResult> setValue(
    HistoricalRecordKey key,
    int valueMilli,
  ) {
    if (valueMilli < 0) {
      throw ArgumentError.value(
        valueMilli,
        'valueMilli',
        'Must not be negative.',
      );
    }
    return _write(
      key,
      action: () => HistoricalSetValue(valueMilli: valueMilli),
    );
  }

  Future<HistoricalRecordWriteResult> delete(HistoricalRecordKey key) {
    return _write(key, action: HistoricalDelete.new);
  }

  Future<HistoricalRecordWriteResult> _write(
    HistoricalRecordKey key, {
    required HistoricalRecordAction Function() action,
  }) async {
    if (!_pending.add(key)) return HistoricalRecordWriteResult.busy;
    _failures.remove(key);
    notifyListeners();

    try {
      final deviceTime = await _deviceTimeContextSource.current();
      final commit = await _commands.record(
        HistoricalRecordRequest(
          habitId: key.habitId,
          businessDate: key.businessDate,
          timezoneId: deviceTime.timezoneId,
          utcOffsetMinutes: deviceTime.utcOffsetMinutes,
          writeSource: WriteSource.app,
          action: action(),
        ),
      );
      try {
        _refresh(
          HistoricalRecordRefresh(key: key, scheduleKind: commit.scheduleKind),
        );
      } catch (error, stackTrace) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'DailyGram historical records',
            context: ErrorDescription('while refreshing a durable record'),
          ),
        );
      }
      return HistoricalRecordWriteResult.success;
    } on AppFailure catch (failure) {
      _failures[key] = failure;
      return HistoricalRecordWriteResult.failure;
    } catch (error) {
      _failures[key] = UnexpectedFailure(
        code: 'historical_record_unexpected',
        userMessage: '无法保存这一天的记录，请重试',
        cause: error,
      );
      return HistoricalRecordWriteResult.failure;
    } finally {
      _pending.remove(key);
      notifyListeners();
    }
  }
}
