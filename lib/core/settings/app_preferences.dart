enum AppThemePreference { system, light, dark }

/// Immutable runtime preferences shared by persistence and presentation.
final class AppPreferences {
  const AppPreferences({
    required this.themeMode,
    required this.rolloverMinute,
    required this.onboardingComplete,
  });

  const AppPreferences.defaults()
    : themeMode = AppThemePreference.system,
      rolloverMinute = 0,
      onboardingComplete = false;

  final AppThemePreference themeMode;
  final int rolloverMinute;
  final bool onboardingComplete;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppPreferences &&
          themeMode == other.themeMode &&
          rolloverMinute == other.rolloverMinute &&
          onboardingComplete == other.onboardingComplete;

  @override
  int get hashCode =>
      Object.hash(themeMode, rolloverMinute, onboardingComplete);
}
