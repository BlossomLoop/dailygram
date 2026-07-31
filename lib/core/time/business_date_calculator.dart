import 'package:dailygram/core/time/business_date.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

/// Owns timezone database initialization without coupling it to application UI.
final class TimezoneDataInitializer {
  TimezoneDataInitializer({void Function()? initialize})
    : _initialize = initialize ?? timezone_data.initializeTimeZones;

  final void Function() _initialize;
  bool _isInitialized = false;

  void ensureInitialized() {
    if (_isInitialized) {
      return;
    }
    _initialize();
    _isInitialized = true;
  }
}

final TimezoneDataInitializer _timezoneDataInitializerForProcess =
    TimezoneDataInitializer();

/// Initializes bundled IANA timezone data once for the process.
///
/// Application startup may call this function before constructing services.
/// Tests can initialize data directly without starting Flutter UI.
void initializeTimezoneData() {
  _timezoneDataInitializerForProcess.ensureInitialized();
}

/// Converts UTC instants to immutable business dates using IANA timezone data.
final class BusinessDateCalculator {
  const BusinessDateCalculator({this.timezoneDataInitializer});

  final TimezoneDataInitializer? timezoneDataInitializer;

  BusinessDate fromUtc({
    required DateTime utc,
    required String timezoneId,
    required int rolloverMinute,
  }) {
    if (!utc.isUtc) {
      throw ArgumentError.value(utc, 'utc', 'Must be a UTC DateTime.');
    }
    if (rolloverMinute < 0 || rolloverMinute > 1439) {
      throw ArgumentError.value(
        rolloverMinute,
        'rolloverMinute',
        'Must be between 0 and 1439.',
      );
    }

    (timezoneDataInitializer ?? _timezoneDataInitializerForProcess)
        .ensureInitialized();

    final timezone.Location location;
    try {
      location = timezone.getLocation(timezoneId);
    } on timezone.LocationNotFoundException {
      throw ArgumentError.value(
        timezoneId,
        'timezoneId',
        'Must be a known IANA timezone identifier.',
      );
    }

    final local = timezone.TZDateTime.from(utc, location);
    final localDate = BusinessDate(local.year, local.month, local.day);
    final localMinute = local.hour * Duration.minutesPerHour + local.minute;
    return localMinute < rolloverMinute ? localDate.addDays(-1) : localDate;
  }
}
