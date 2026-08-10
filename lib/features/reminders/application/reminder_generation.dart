const reminderBackgroundMaxGeneration = 0x7FFFFFFFFFFFFFFF;

final class ReminderGenerationOverflow implements Exception {
  const ReminderGenerationOverflow();
}

final class ReminderGenerationConflict implements Exception {
  const ReminderGenerationConflict();
}
