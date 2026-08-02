import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';

abstract interface class RecordRepository {
  Future<HabitRecord?> getByDate({
    required String habitId,
    required BusinessDate businessDate,
  });

  Future<RecordWriteResult> setValue(SetRecordValueCommand command);

  Future<RecordWriteResult> incrementValue(IncrementRecordValueCommand command);

  Future<RecordWriteResult> toggleValue(ToggleRecordValueCommand command);

  Future<void> delete(DeleteRecordCommand command);

  Future<List<HabitRecord>> listInRange({
    required String habitId,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  });
}

/// Domain-only metadata shared by atomic record writes.
final class RecordWriteContext {
  const RecordWriteContext({
    required this.habitId,
    required this.businessDate,
    required this.targetValueMilli,
    required this.isRequired,
    required this.timezoneId,
    required this.utcOffsetMinutes,
    required this.writtenAtUtc,
    required this.writeSource,
  });

  final String habitId;
  final BusinessDate businessDate;
  final int targetValueMilli;
  final bool isRequired;
  final String timezoneId;
  final int utcOffsetMinutes;
  final DateTime writtenAtUtc;
  final WriteSource writeSource;
}

final class SetRecordValueCommand {
  const SetRecordValueCommand({
    required this.context,
    required this.valueMilli,
  });

  final RecordWriteContext context;
  final int valueMilli;
}

final class IncrementRecordValueCommand {
  const IncrementRecordValueCommand({
    required this.context,
    required this.operationId,
    required this.incrementMilli,
  });

  final RecordWriteContext context;
  final String operationId;
  final int incrementMilli;
}

final class ToggleRecordValueCommand {
  const ToggleRecordValueCommand({
    required this.context,
    required this.operationId,
  });

  final RecordWriteContext context;
  final String operationId;
}

final class DeleteRecordCommand {
  const DeleteRecordCommand({
    required this.habitId,
    required this.businessDate,
  });

  final String habitId;
  final BusinessDate businessDate;
}

/// The current record and whether this invocation applied a new mutation.
///
/// [record] is non-null whenever [didApply] is true. It can be null for an
/// operation replay when its receipt still exists but the record was deleted.
final class RecordWriteResult {
  const RecordWriteResult({required this.record, required this.didApply})
    : assert(!didApply || record != null);

  final HabitRecord? record;
  final bool didApply;
}
