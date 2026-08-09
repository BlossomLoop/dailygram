import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/features/reminders/domain/reminder_config.dart';

abstract interface class ReminderConfigRepository {
  Future<ReminderConfig> load(String habitId);

  Future<void> save(ReminderConfig config);

  Future<ReminderConfig> initializeForNewHabit({
    required String habitId,
    required FollowUpDefault followUpDefault,
  });
}
