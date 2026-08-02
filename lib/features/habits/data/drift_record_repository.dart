import 'dart:async';

import 'package:dailygram/core/database/app_database.dart' as drift_db;
import 'package:dailygram/core/errors/transaction_failure.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit.dart'
    show booleanCompletionValueMilli;
import 'package:dailygram/features/habits/domain/habit_record.dart' as domain;
import 'package:dailygram/features/habits/domain/record_repository.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

final class DriftRecordRepository implements RecordRepository {
  DriftRecordRepository(this._database) : _afterSetValueUpsert = null;

  @visibleForTesting
  DriftRecordRepository.testing(this._database, this._afterSetValueUpsert);

  final drift_db.AppDatabase _database;
  final FutureOr<void> Function()? _afterSetValueUpsert;

  @override
  Future<domain.HabitRecord?> getByDate({
    required String habitId,
    required BusinessDate businessDate,
  }) {
    return _guard(() {
      if (habitId.trim().isEmpty) {
        throw TransactionFailure.validation(cause: habitId);
      }
      return _getByKey(habitId, businessDate);
    });
  }

  @override
  Future<RecordWriteResult> setValue(SetRecordValueCommand command) {
    return _guard(() async {
      _validateContext(command.context);
      if (command.valueMilli < 0) {
        throw TransactionFailure.validation(cause: command.valueMilli);
      }

      final context = command.context;
      final isComplete =
          context.isRequired && command.valueMilli >= context.targetValueMilli;
      return _database.transaction(() async {
        await _database.customStatement(
          '''
            INSERT INTO habit_records
              (habit_id, business_date, value_milli, is_complete, timezone_id,
               utc_offset_minutes, created_at_utc, updated_at_utc, write_source)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(habit_id, business_date) DO UPDATE SET
              value_milli = excluded.value_milli,
              is_complete = excluded.is_complete,
              timezone_id = excluded.timezone_id,
              utc_offset_minutes = excluded.utc_offset_minutes,
              updated_at_utc = excluded.updated_at_utc,
              write_source = excluded.write_source
          ''',
          [
            context.habitId,
            context.businessDate.toString(),
            command.valueMilli,
            isComplete ? 1 : 0,
            context.timezoneId.trim(),
            context.utcOffsetMinutes,
            context.writtenAtUtc.millisecondsSinceEpoch,
            context.writtenAtUtc.millisecondsSinceEpoch,
            context.writeSource.databaseCode,
          ],
        );
        await _afterSetValueUpsert?.call();
        final record = await _getByKey(context.habitId, context.businessDate);
        if (record == null) {
          throw TransactionFailure.storage(
            cause: (context.habitId, context.businessDate),
          );
        }
        return RecordWriteResult(record: record, didApply: true);
      });
    });
  }

  @override
  Future<RecordWriteResult> incrementValue(
    IncrementRecordValueCommand command,
  ) {
    return _applyOperation(
      context: command.context,
      operationId: command.operationId,
      operationType: _OperationType.increment,
      operandMilli: command.incrementMilli,
    );
  }

  @override
  Future<RecordWriteResult> toggleValue(ToggleRecordValueCommand command) {
    return _applyOperation(
      context: command.context,
      operationId: command.operationId,
      operationType: _OperationType.toggle,
      operandMilli: booleanCompletionValueMilli,
    );
  }

  @override
  Future<void> delete(DeleteRecordCommand command) {
    return _guard(() async {
      if (command.habitId.trim().isEmpty) {
        throw TransactionFailure.validation(cause: command.habitId);
      }
      final statement = _database.delete(_database.habitRecords)
        ..where(
          (row) =>
              row.habitId.equals(command.habitId) &
              row.businessDate.equals(command.businessDate.toString()),
        );
      await statement.go();
    });
  }

  @override
  Future<List<domain.HabitRecord>> listInRange({
    required String habitId,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  }) {
    return _guard(() async {
      if (habitId.trim().isEmpty || toInclusive < fromInclusive) {
        throw TransactionFailure.validation(
          cause: (habitId, fromInclusive, toInclusive),
        );
      }
      final query = _database.select(_database.habitRecords)
        ..where(
          (row) =>
              row.habitId.equals(habitId) &
              row.businessDate.isBiggerOrEqualValue(fromInclusive.toString()) &
              row.businessDate.isSmallerOrEqualValue(toInclusive.toString()),
        )
        ..orderBy([
          (row) => OrderingTerm.asc(row.businessDate),
          (row) => OrderingTerm.asc(row.habitId),
        ]);
      final rows = await query.get();
      return rows.map(_fromRow).toList(growable: false);
    });
  }

  void _validateContext(RecordWriteContext context) {
    if (context.habitId.trim().isEmpty ||
        context.targetValueMilli <= 0 ||
        context.timezoneId.trim().isEmpty ||
        context.utcOffsetMinutes < -840 ||
        context.utcOffsetMinutes > 840 ||
        !context.writtenAtUtc.isUtc ||
        context.writtenAtUtc.millisecondsSinceEpoch < 0) {
      throw TransactionFailure.validation(cause: context);
    }
  }

  Future<RecordWriteResult> _applyOperation({
    required RecordWriteContext context,
    required String operationId,
    required _OperationType operationType,
    required int operandMilli,
  }) {
    return _guard(() async {
      _validateContext(context);
      if (operationId.trim().isEmpty ||
          (operationType == _OperationType.increment && operandMilli <= 0) ||
          context.writeSource == domain.WriteSource.import) {
        throw TransactionFailure.validation(
          cause: (operationId, operationType, operandMilli),
        );
      }

      return _database.transaction(() async {
        final inserted = await _database
            .into(_database.habitRecordOperations)
            .insertReturningOrNull(
              drift_db.HabitRecordOperationsCompanion.insert(
                operationId: operationId,
                habitId: context.habitId,
                businessDate: context.businessDate.toString(),
                operationType: operationType.databaseCode,
                operandMilli: operandMilli,
                appliedAtUtc: context.writtenAtUtc.millisecondsSinceEpoch,
                writeSource: context.writeSource.databaseCode,
              ),
              mode: InsertMode.insertOrIgnore,
            );

        if (inserted == null) {
          final receiptQuery = _database.select(_database.habitRecordOperations)
            ..where((row) => row.operationId.equals(operationId));
          final receipt = await receiptQuery.getSingleOrNull();
          if (receipt == null ||
              receipt.habitId != context.habitId ||
              receipt.businessDate != context.businessDate.toString() ||
              receipt.operationType != operationType.databaseCode ||
              receipt.operandMilli != operandMilli ||
              receipt.writeSource != context.writeSource.databaseCode) {
            throw TransactionFailure.conflict(cause: operationId);
          }
          return RecordWriteResult(
            record: await _getByKey(context.habitId, context.businessDate),
            didApply: false,
          );
        }

        await _writeOperationValue(
          context: context,
          operationType: operationType,
          operandMilli: operandMilli,
        );
        final record = await _getByKey(context.habitId, context.businessDate);
        if (record == null) {
          throw TransactionFailure.storage(cause: operationId);
        }
        return RecordWriteResult(record: record, didApply: true);
      });
    });
  }

  Future<void> _writeOperationValue({
    required RecordWriteContext context,
    required _OperationType operationType,
    required int operandMilli,
  }) {
    final nextValueSql = switch (operationType) {
      _OperationType.increment =>
        'habit_records.value_milli + excluded.value_milli',
      _OperationType.toggle =>
        'CASE WHEN habit_records.value_milli = 0 '
            'THEN excluded.value_milli ELSE 0 END',
    };
    final initialIsComplete =
        context.isRequired && operandMilli >= context.targetValueMilli;
    return _database.customStatement(
      '''
        INSERT INTO habit_records
          (habit_id, business_date, value_milli, is_complete, timezone_id,
           utc_offset_minutes, created_at_utc, updated_at_utc, write_source)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(habit_id, business_date) DO UPDATE SET
          value_milli = $nextValueSql,
          is_complete = CASE
            WHEN ? = 1 AND ($nextValueSql) >= ? THEN 1 ELSE 0 END,
          timezone_id = excluded.timezone_id,
          utc_offset_minutes = excluded.utc_offset_minutes,
          updated_at_utc = excluded.updated_at_utc,
          write_source = excluded.write_source
      ''',
      [
        context.habitId,
        context.businessDate.toString(),
        operandMilli,
        initialIsComplete ? 1 : 0,
        context.timezoneId.trim(),
        context.utcOffsetMinutes,
        context.writtenAtUtc.millisecondsSinceEpoch,
        context.writtenAtUtc.millisecondsSinceEpoch,
        context.writeSource.databaseCode,
        context.isRequired ? 1 : 0,
        context.targetValueMilli,
      ],
    );
  }

  Future<domain.HabitRecord?> _getByKey(
    String habitId,
    BusinessDate businessDate,
  ) async {
    final query = _database.select(_database.habitRecords)
      ..where(
        (row) =>
            row.habitId.equals(habitId) &
            row.businessDate.equals(businessDate.toString()),
      );
    final row = await query.getSingleOrNull();
    return row == null ? null : _fromRow(row);
  }

  domain.HabitRecord _fromRow(drift_db.HabitRecord row) {
    try {
      return domain.HabitRecord(
        habitId: row.habitId,
        businessDate: BusinessDate.parse(row.businessDate),
        valueMilli: row.valueMilli,
        isComplete: row.isComplete,
        timezoneId: row.timezoneId,
        utcOffsetMinutes: row.utcOffsetMinutes,
        createdAtUtc: DateTime.fromMillisecondsSinceEpoch(
          row.createdAtUtc,
          isUtc: true,
        ),
        updatedAtUtc: DateTime.fromMillisecondsSinceEpoch(
          row.updatedAtUtc,
          isUtc: true,
        ),
        writeSource: domain.WriteSource.fromDatabaseCode(row.writeSource),
      );
    } on FormatException catch (error) {
      throw TransactionFailure.storage(cause: error);
    } on ArgumentError catch (error) {
      throw TransactionFailure.storage(cause: error);
    }
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on TransactionFailure {
      rethrow;
    } on Exception catch (error) {
      throw TransactionFailure.storage(cause: error);
    }
  }
}

enum _OperationType {
  increment('increment'),
  toggle('toggle');

  const _OperationType(this.databaseCode);

  final String databaseCode;
}
