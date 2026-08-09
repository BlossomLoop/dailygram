import 'package:dailygram/core/settings/app_settings_repository.dart';
import 'package:dailygram/features/reminders/domain/reminder_config.dart';
import 'package:dailygram/features/reminders/domain/reminder_config_repository.dart';

final class ReminderConfigInitializer {
  const ReminderConfigInitializer({
    required this.settingsRepository,
    required this.configRepository,
  });

  final AppSettingsRepository settingsRepository;
  final ReminderConfigRepository configRepository;

  Future<ReminderConfig> initialize(String habitId) async {
    final preferences = await settingsRepository.load();
    return configRepository.initializeForNewHabit(
      habitId: habitId,
      followUpDefault: preferences.followUpDefault,
    );
  }
}
