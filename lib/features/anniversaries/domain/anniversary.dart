enum AnniversaryCalendarType { gregorian, lunar }

enum AnniversaryStatus { active, archived }

enum AnniversaryRecurrence { once, yearly }

abstract final class AnniversaryColorTokens {
  static const values = {'rose', 'blue', 'green', 'orange', 'purple'};

  static String normalize(String value) {
    final normalized = value.trim();
    return values.contains(normalized) ? normalized : 'rose';
  }
}

final class AnniversaryDateSpec {
  factory AnniversaryDateSpec.gregorian({
    int? year,
    required int month,
    required int day,
    bool leapMonth = false,
    required AnniversaryRecurrence recurrence,
  }) {
    _requireYearForOnce(year, recurrence);
    if (leapMonth) {
      throw ArgumentError.value(
        leapMonth,
        'leapMonth',
        'Gregorian dates cannot use a lunar leap month.',
      );
    }
    final validationYear = year ?? 2000;
    if (!_isValidGregorianDate(validationYear, month, day)) {
      throw ArgumentError.value(
        '$validationYear-$month-$day',
        'date',
        'Must be a valid Gregorian date.',
      );
    }
    return AnniversaryDateSpec._(
      calendarType: AnniversaryCalendarType.gregorian,
      year: year,
      month: month,
      day: day,
      leapMonth: false,
      recurrence: recurrence,
    );
  }

  factory AnniversaryDateSpec.lunar({
    int? year,
    required int month,
    required int day,
    required bool leapMonth,
    required AnniversaryRecurrence recurrence,
  }) {
    _requireYearForOnce(year, recurrence);
    if (year != null && (year < 1900 || year > 2100)) {
      throw ArgumentError.value(
        year,
        'year',
        'Lunar years must be between 1900 and 2100.',
      );
    }
    if (month < 1 || month > 12 || day < 1 || day > 30) {
      throw ArgumentError.value(
        '$month-$day',
        'date',
        'Lunar month and day must be within 1..12 and 1..30.',
      );
    }
    return AnniversaryDateSpec._(
      calendarType: AnniversaryCalendarType.lunar,
      year: year,
      month: month,
      day: day,
      leapMonth: leapMonth,
      recurrence: recurrence,
    );
  }

  const AnniversaryDateSpec._({
    required this.calendarType,
    required this.year,
    required this.month,
    required this.day,
    required this.leapMonth,
    required this.recurrence,
  });

  final AnniversaryCalendarType calendarType;
  final int? year;
  final int month;
  final int day;
  final bool leapMonth;
  final AnniversaryRecurrence recurrence;

  static void _requireYearForOnce(int? year, AnniversaryRecurrence recurrence) {
    if (recurrence == AnniversaryRecurrence.once && year == null) {
      throw ArgumentError.value(
        year,
        'year',
        'A one-time anniversary requires a year.',
      );
    }
  }

  static bool _isValidGregorianDate(int year, int month, int day) {
    if (year < 1 || year > 9999 || month < 1 || month > 12 || day < 1) {
      return false;
    }
    final candidate = DateTime.utc(year, month, day);
    return candidate.year == year &&
        candidate.month == month &&
        candidate.day == day;
  }
}

final class AnniversaryReminderSpec {
  factory AnniversaryReminderSpec({
    required int daysBefore,
    required int minuteOfDay,
    bool enabled = true,
  }) {
    if (daysBefore < 0 || daysBefore > 365) {
      throw ArgumentError.value(
        daysBefore,
        'daysBefore',
        'Must be between 0 and 365.',
      );
    }
    if (minuteOfDay < 0 || minuteOfDay > 1439) {
      throw ArgumentError.value(
        minuteOfDay,
        'minuteOfDay',
        'Must be between 0 and 1439.',
      );
    }
    return AnniversaryReminderSpec._(
      daysBefore: daysBefore,
      minuteOfDay: minuteOfDay,
      enabled: enabled,
    );
  }

  const AnniversaryReminderSpec._({
    required this.daysBefore,
    required this.minuteOfDay,
    required this.enabled,
  });

  final int daysBefore;
  final int minuteOfDay;
  final bool enabled;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AnniversaryReminderSpec &&
          daysBefore == other.daysBefore &&
          minuteOfDay == other.minuteOfDay;

  @override
  int get hashCode => Object.hash(daysBefore, minuteOfDay);
}

final class Anniversary {
  factory Anniversary({
    required String id,
    required String name,
    required AnniversaryDateSpec dateSpec,
    required String colorToken,
    required int sortOrder,
    required AnniversaryStatus status,
    required List<AnniversaryReminderSpec> reminders,
  }) {
    final normalizedId = id.trim();
    final normalizedName = name.trim();
    final normalizedColorToken = colorToken.trim();
    if (normalizedId.isEmpty) {
      throw ArgumentError.value(id, 'id', 'Must not be blank.');
    }
    if (normalizedName.isEmpty || normalizedName.length > 60) {
      throw ArgumentError.value(
        name,
        'name',
        'Trimmed name length must be between 1 and 60.',
      );
    }
    if (!AnniversaryColorTokens.values.contains(normalizedColorToken)) {
      throw ArgumentError.value(
        colorToken,
        'colorToken',
        'Must be a supported anniversary color token.',
      );
    }
    if (sortOrder < 0) {
      throw ArgumentError.value(
        sortOrder,
        'sortOrder',
        'Must be non-negative.',
      );
    }
    final frozenReminders = List<AnniversaryReminderSpec>.unmodifiable(
      reminders,
    );
    if (frozenReminders.toSet().length != frozenReminders.length) {
      throw ArgumentError.value(
        reminders,
        'reminders',
        'Reminder day and time combinations must be unique.',
      );
    }
    if (frozenReminders.where((value) => value.enabled).length > 5) {
      throw ArgumentError.value(
        reminders,
        'reminders',
        'At most five reminders may be enabled.',
      );
    }
    return Anniversary._(
      id: normalizedId,
      name: normalizedName,
      dateSpec: dateSpec,
      colorToken: normalizedColorToken,
      sortOrder: sortOrder,
      status: status,
      reminders: frozenReminders,
    );
  }

  const Anniversary._({
    required this.id,
    required this.name,
    required this.dateSpec,
    required this.colorToken,
    required this.sortOrder,
    required this.status,
    required this.reminders,
  });

  final String id;
  final String name;
  final AnniversaryDateSpec dateSpec;
  final String colorToken;
  final int sortOrder;
  final AnniversaryStatus status;
  final List<AnniversaryReminderSpec> reminders;
}
