import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/time/business_date_calculator.dart';
import 'package:dailygram/core/time/device_time_context.dart';
import 'package:dailygram/core/time/method_channel_device_time_context_source.dart';
import 'package:timezone/timezone.dart' as timezone;

typedef AppDatabaseMigrationFactory =
    AppDatabase Function(DatabaseMigrationContext context);
typedef ProductionDatabaseOpener = Future<AppDatabase> Function();

Future<AppDatabase> openProductionDatabaseForDevice({
  DeviceTimeContextSource deviceTimeSource =
      const MethodChannelDeviceTimeContextSource(),
  DateTime Function()? nowUtc,
  AppDatabaseMigrationFactory? databaseFactory,
}) async {
  final deviceTime = await deviceTimeSource.current();
  return openProductionDatabaseForTimezone(
    timezoneId: deviceTime.timezoneId,
    nowUtc: nowUtc,
    databaseFactory: databaseFactory,
  );
}

Future<AppDatabase> openProductionDatabaseForTimezone({
  required String timezoneId,
  DateTime Function()? nowUtc,
  AppDatabaseMigrationFactory? databaseFactory,
}) async {
  initializeTimezoneData();
  final normalizedTimezoneId = timezoneId.trim();
  if (normalizedTimezoneId.isEmpty) {
    throw ArgumentError.value(timezoneId, 'timezoneId');
  }
  try {
    timezone.getLocation(
      normalizedTimezoneId == 'UTC' ? 'Etc/UTC' : normalizedTimezoneId,
    );
  } on timezone.LocationNotFoundException {
    throw ArgumentError.value(
      timezoneId,
      'timezoneId',
      'Must be a known IANA timezone identifier.',
    );
  }
  final migratedAtUtc = (nowUtc ?? _systemNowUtc)();
  if (!migratedAtUtc.isUtc) {
    throw ArgumentError.value(migratedAtUtc, 'nowUtc');
  }
  final context = DatabaseMigrationContext(
    timezoneId: normalizedTimezoneId,
    migratedAtUtc: migratedAtUtc,
  );
  return (databaseFactory ?? _productionDatabaseFactory)(context);
}

DateTime _systemNowUtc() => DateTime.now().toUtc();

AppDatabase _productionDatabaseFactory(DatabaseMigrationContext context) =>
    AppDatabase.production(migrationContext: context);
