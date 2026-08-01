import 'package:dailygram/core/settings/app_preferences.dart';

abstract interface class AppSettingsRepository {
  Future<AppPreferences> load();

  Stream<AppPreferences> watch();

  Future<void> setThemeMode(AppThemePreference value);

  Future<void> setRolloverMinute(int minuteOfDay);

  Future<void> setOnboardingComplete(bool value);
}
