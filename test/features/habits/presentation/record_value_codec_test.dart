import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/presentation/record_value_codec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('record value codec', () {
    test('parses boolean history values as regular milli values', () {
      expect(parseRecordValue('0', RecordType.boolean), 0);
      expect(parseRecordValue('1', RecordType.boolean), 1000);
      expect(parseRecordValue('2.5', RecordType.boolean), 2500);
    });

    test('can preserve the fixed boolean target used by the habit form', () {
      expect(
        parseRecordValue('0', RecordType.boolean, fixedBooleanValue: true),
        booleanCompletionValueMilli,
      );
    });

    test('uses minutes for duration and base units for numeric values', () {
      expect(parseRecordValue('1.5', RecordType.duration), 90000);
      expect(parseRecordValue('1.5', RecordType.number), 1500);
      expect(formatRecordValue(90000, RecordType.duration), '1.5');
      expect(formatRecordValue(1500, RecordType.count), '1.5');
    });
  });
}
