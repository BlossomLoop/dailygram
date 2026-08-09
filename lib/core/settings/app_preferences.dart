enum AppThemePreference { system, light, dark }

enum ReminderPrecisionMode { ordinary, exactPreferred }

final class FollowUpDefault {
  const FollowUpDefault({
    required this.enabled,
    required this.intervalMinutes,
    required this.count,
  });

  static const defaults = FollowUpDefault(
    enabled: true,
    intervalMinutes: 30,
    count: 2,
  );

  final bool enabled;
  final int intervalMinutes;
  final int count;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FollowUpDefault &&
          enabled == other.enabled &&
          intervalMinutes == other.intervalMinutes &&
          count == other.count;

  @override
  int get hashCode => Object.hash(enabled, intervalMinutes, count);
}

/// Immutable runtime preferences shared by persistence and presentation.
final class AppPreferences {
  const AppPreferences({
    required this.themeMode,
    required this.rolloverMinute,
    required this.onboardingComplete,
    this.notificationPrivacy = false,
    this.followUpDefault = FollowUpDefault.defaults,
    this.reminderPrecisionMode = ReminderPrecisionMode.ordinary,
  });

  const AppPreferences.defaults()
    : themeMode = AppThemePreference.system,
      rolloverMinute = 0,
      onboardingComplete = false,
      notificationPrivacy = false,
      followUpDefault = FollowUpDefault.defaults,
      reminderPrecisionMode = ReminderPrecisionMode.ordinary;

  final AppThemePreference themeMode;
  final int rolloverMinute;
  final bool onboardingComplete;
  final bool notificationPrivacy;
  final FollowUpDefault followUpDefault;
  final ReminderPrecisionMode reminderPrecisionMode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppPreferences &&
          themeMode == other.themeMode &&
          rolloverMinute == other.rolloverMinute &&
          onboardingComplete == other.onboardingComplete &&
          notificationPrivacy == other.notificationPrivacy &&
          followUpDefault == other.followUpDefault &&
          reminderPrecisionMode == other.reminderPrecisionMode;

  @override
  int get hashCode => Object.hash(
    themeMode,
    rolloverMinute,
    onboardingComplete,
    notificationPrivacy,
    followUpDefault,
    reminderPrecisionMode,
  );
}
