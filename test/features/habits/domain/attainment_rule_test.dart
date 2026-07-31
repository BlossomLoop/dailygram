import 'package:dailygram/features/habits/domain/attainment_rule.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const rule = AttainmentRule();

  test('uses one stable boolean completion value', () {
    expect(booleanCompletionValueMilli, 1000);
  });

  test('boolean records use the fixed 1000 threshold', () {
    expect(
      rule.evaluate(
        recordType: RecordType.boolean,
        valueMilli: 999,
        dailyTargetValueMilli: 5000,
        isScheduled: true,
        isPaused: false,
      ),
      const AttainmentResult(isRequired: true, isComplete: false),
    );
    expect(
      rule.evaluate(
        recordType: RecordType.boolean,
        valueMilli: 1000,
        dailyTargetValueMilli: 5000,
        isScheduled: true,
        isPaused: false,
      ),
      const AttainmentResult(isRequired: true, isComplete: true),
    );
  });

  test('count, number, and duration records use the daily target', () {
    for (final recordType in [
      RecordType.count,
      RecordType.number,
      RecordType.duration,
    ]) {
      expect(
        rule
            .evaluate(
              recordType: recordType,
              valueMilli: 4999,
              dailyTargetValueMilli: 5000,
              isScheduled: true,
              isPaused: false,
            )
            .isComplete,
        isFalse,
        reason: recordType.databaseCode,
      );
      expect(
        rule
            .evaluate(
              recordType: recordType,
              valueMilli: 5000,
              dailyTargetValueMilli: 5000,
              isScheduled: true,
              isPaused: false,
            )
            .isComplete,
        isTrue,
        reason: recordType.databaseCode,
      );
      expect(
        rule
            .evaluate(
              recordType: recordType,
              valueMilli: 5001,
              dailyTargetValueMilli: 5000,
              isScheduled: true,
              isPaused: false,
            )
            .isComplete,
        isTrue,
        reason: recordType.databaseCode,
      );
    }
  });

  test('paused records are never required or complete even with a value', () {
    expect(
      rule.evaluate(
        recordType: RecordType.count,
        valueMilli: 10000,
        dailyTargetValueMilli: 5000,
        isScheduled: true,
        isPaused: true,
      ),
      const AttainmentResult(isRequired: false, isComplete: false),
    );
  });

  test('off-schedule records are kept but never count as complete', () {
    expect(
      rule.evaluate(
        recordType: RecordType.count,
        valueMilli: 10000,
        dailyTargetValueMilli: 5000,
        isScheduled: false,
        isPaused: false,
      ),
      const AttainmentResult(isRequired: false, isComplete: false),
    );
  });

  test('rejects negative record values', () {
    expect(
      () => rule.evaluate(
        recordType: RecordType.count,
        valueMilli: -1,
        dailyTargetValueMilli: 5000,
        isScheduled: true,
        isPaused: false,
      ),
      throwsArgumentError,
    );
  });

  test('rejects a non-positive target for non-boolean records', () {
    expect(
      () => rule.evaluate(
        recordType: RecordType.number,
        valueMilli: 0,
        dailyTargetValueMilli: 0,
        isScheduled: true,
        isPaused: false,
      ),
      throwsArgumentError,
    );
  });
}
