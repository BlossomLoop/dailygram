import 'package:dailygram/core/settings/app_preferences.dart';

abstract interface class AppSettingsRepository {
  Future<AppPreferences> load();

  Stream<AppPreferences> watch();

  Future<void> setThemeMode(AppThemePreference value);

  Future<void> setRolloverMinute(int minuteOfDay);

  Future<void> setOnboardingComplete(bool value);

  Future<void> setNotificationPrivacy(bool value);

  Future<void> setFollowUpDefault(FollowUpDefault value);

  Future<void> setReminderPrecisionMode(ReminderPrecisionMode value);
}
