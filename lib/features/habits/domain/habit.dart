import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/domain_validation.dart';

const int booleanCompletionValueMilli = 1000;

enum RecordType {
  boolean('boolean'),
  count('count'),
  number('number'),
  duration('duration');

  const RecordType(this.databaseCode);

  final String databaseCode;

  static RecordType fromDatabaseCode(String code) {
    for (final value in values) {
      if (value.databaseCode == code) {
        return value;
      }
    }
    throw FormatException('Unknown record type database code: $code');
  }
}

enum HabitStatus {
  active('active'),
  paused('paused'),
  archived('archived');

  const HabitStatus(this.databaseCode);

  final String databaseCode;

  static HabitStatus fromDatabaseCode(String code) {
    for (final value in values) {
      if (value.databaseCode == code) {
        return value;
      }
    }
    throw FormatException('Unknown habit status database code: $code');
  }
}

/// Immutable habit configuration shared by persistence and domain rules.
final class Habit {
  factory Habit({
    required String id,
    required String name,
    required RecordType recordType,
    required String unit,
    required int targetValueMilli,
    required int widgetStepMilli,
    required String colorToken,
    required int sortOrder,
    required HabitStatus status,
    required BusinessDate startsOn,
    required DateTime createdAtUtc,
    required DateTime updatedAtUtc,
  }) {
    final normalizedId = requireNonBlank(id, 'id');
    final normalizedName = name.trim();
    final normalizedUnit = requireNonBlank(unit, 'unit');
    final normalizedColorToken = requireNonBlank(colorToken, 'colorToken');
    final nameLength = normalizedName.runes.length;
    if (nameLength < 1 || nameLength > 60) {
      throw ArgumentError.value(
        name,
        'name',
        'Must contain between 1 and 60 characters after trimming.',
      );
    }
    if (sortOrder < 0) {
      throw ArgumentError.value(
        sortOrder,
        'sortOrder',
        'Must be non-negative.',
      );
    }
    if (targetValueMilli <= 0) {
      throw ArgumentError.value(
        targetValueMilli,
        'targetValueMilli',
        'Must be positive.',
      );
    }
    if (recordType == RecordType.boolean &&
        targetValueMilli != booleanCompletionValueMilli) {
      throw ArgumentError.value(
        targetValueMilli,
        'targetValueMilli',
        'Boolean habits must use the fixed 1000 target.',
      );
    }
    if (widgetStepMilli <= 0) {
      throw ArgumentError.value(
        widgetStepMilli,
        'widgetStepMilli',
        'Must be positive.',
      );
    }
    requireChronologicalUtcTimestamps(
      createdAtUtc: createdAtUtc,
      updatedAtUtc: updatedAtUtc,
    );

    return Habit._(
      id: normalizedId,
      name: normalizedName,
      recordType: recordType,
      unit: normalizedUnit,
      targetValueMilli: targetValueMilli,
      widgetStepMilli: widgetStepMilli,
      colorToken: normalizedColorToken,
      sortOrder: sortOrder,
      status: status,
      startsOn: startsOn,
      createdAtUtc: createdAtUtc,
      updatedAtUtc: updatedAtUtc,
    );
  }

  const Habit._({
    required this.id,
    required this.name,
    required this.recordType,
    required this.unit,
    required this.targetValueMilli,
    required this.widgetStepMilli,
    required this.colorToken,
    required this.sortOrder,
    required this.status,
    required this.startsOn,
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });

  final String id;
  final String name;
  final RecordType recordType;
  final String unit;
  final int targetValueMilli;
  final int widgetStepMilli;
  final String colorToken;
  final int sortOrder;
  final HabitStatus status;
  final BusinessDate startsOn;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;

  Habit copyWith({
    String? id,
    String? name,
    RecordType? recordType,
    String? unit,
    int? targetValueMilli,
    int? widgetStepMilli,
    String? colorToken,
    int? sortOrder,
    HabitStatus? status,
    BusinessDate? startsOn,
    DateTime? createdAtUtc,
    DateTime? updatedAtUtc,
  }) {
    return Habit(
      id: id ?? this.id,
      name: name ?? this.name,
      recordType: recordType ?? this.recordType,
      unit: unit ?? this.unit,
      targetValueMilli: targetValueMilli ?? this.targetValueMilli,
      widgetStepMilli: widgetStepMilli ?? this.widgetStepMilli,
      colorToken: colorToken ?? this.colorToken,
      sortOrder: sortOrder ?? this.sortOrder,
      status: status ?? this.status,
      startsOn: startsOn ?? this.startsOn,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Habit &&
          id == other.id &&
          name == other.name &&
          recordType == other.recordType &&
          unit == other.unit &&
          targetValueMilli == other.targetValueMilli &&
          widgetStepMilli == other.widgetStepMilli &&
          colorToken == other.colorToken &&
          sortOrder == other.sortOrder &&
          status == other.status &&
          startsOn == other.startsOn &&
          createdAtUtc == other.createdAtUtc &&
          updatedAtUtc == other.updatedAtUtc;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    recordType,
    unit,
    targetValueMilli,
    widgetStepMilli,
    colorToken,
    sortOrder,
    status,
    startsOn,
    createdAtUtc,
    updatedAtUtc,
  );
}
