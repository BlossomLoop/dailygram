const reminderNowMillisecondsExpression =
    "(CAST(strftime('%s', 'now') AS INTEGER) * 1000) "
    "+ CAST(substr(strftime('%f', 'now'), 4, 3) AS INTEGER)";

final List<String> reminderDatabaseTriggerStatements =
    buildReminderDatabaseTriggerStatements();

List<String> buildReminderDatabaseTriggerStatements({
  String nowMillisecondsExpression = reminderNowMillisecondsExpression,
}) {
  final futurePredicate = 'fire_at_utc > ($nowMillisecondsExpression)';
  return [
    ..._reminderTimeLimitTriggers,
    ..._habitInvalidationTriggers(futurePredicate),
    ..._scheduleVersionInvalidationTriggers(futurePredicate),
    ..._pauseInvalidationTriggers(futurePredicate),
    ..._recordInvalidationTriggers(futurePredicate),
    ..._reminderConfigInvalidationTriggers(futurePredicate),
    ..._reminderTimeInvalidationTriggers(futurePredicate),
    ..._settingInvalidationTriggers(futurePredicate),
  ];
}

const _reminderTimeLimitTriggers = <String>[
  '''
    CREATE TRIGGER IF NOT EXISTS trg_habit_reminder_times_limit_insert
    BEFORE INSERT ON habit_reminder_times
    WHEN (SELECT COUNT(*) FROM habit_reminder_times
          WHERE habit_id = NEW.habit_id) >= 3
    BEGIN
      SELECT RAISE(ABORT, 'A habit supports at most three reminder times');
    END
  ''',
  '''
    CREATE TRIGGER IF NOT EXISTS trg_habit_reminder_times_limit_update
    BEFORE UPDATE OF habit_id ON habit_reminder_times
    WHEN NEW.habit_id <> OLD.habit_id
     AND (SELECT COUNT(*) FROM habit_reminder_times
          WHERE habit_id = NEW.habit_id) >= 3
    BEGIN
      SELECT RAISE(ABORT, 'A habit supports at most three reminder times');
    END
  ''',
];

List<String> _habitInvalidationTriggers(String futurePredicate) => [
  _invalidationTrigger(
    name: 'trg_habits_reminders_insert',
    operation: 'INSERT',
    tableName: 'habits',
    futurePredicate: futurePredicate,
    projectionPredicate: "owner_type = 'habit' AND owner_id = NEW.id",
  ),
  _invalidationTrigger(
    name: 'trg_habits_reminders_update',
    operation: 'UPDATE',
    tableName: 'habits',
    futurePredicate: futurePredicate,
    projectionPredicate:
        "owner_type = 'habit' AND owner_id IN (OLD.id, NEW.id)",
  ),
  _invalidationTrigger(
    name: 'trg_habits_reminders_delete',
    operation: 'DELETE',
    tableName: 'habits',
    futurePredicate: futurePredicate,
    projectionPredicate: "owner_type = 'habit' AND owner_id = OLD.id",
  ),
];

List<String> _scheduleVersionInvalidationTriggers(String futurePredicate) => [
  _invalidationTrigger(
    name: 'trg_habit_schedule_versions_reminders_insert',
    operation: 'INSERT',
    tableName: 'habit_schedule_versions',
    futurePredicate: futurePredicate,
    projectionPredicate: _scheduleVersionPredicate('NEW'),
  ),
  _invalidationTrigger(
    name: 'trg_habit_schedule_versions_reminders_update',
    operation: 'UPDATE',
    tableName: 'habit_schedule_versions',
    futurePredicate: futurePredicate,
    projectionPredicate:
        '(${_scheduleVersionPredicate('OLD')}) '
        'OR (${_scheduleVersionPredicate('NEW')})',
  ),
  _invalidationTrigger(
    name: 'trg_habit_schedule_versions_reminders_delete',
    operation: 'DELETE',
    tableName: 'habit_schedule_versions',
    futurePredicate: futurePredicate,
    when: _ownerStillExists('OLD.habit_id'),
    projectionPredicate: _scheduleVersionPredicate('OLD'),
  ),
];

String _scheduleVersionPredicate(String row) =>
    "owner_type = 'habit' AND owner_id = $row.habit_id "
    'AND business_date >= $row.effective_from '
    'AND ($row.effective_until IS NULL '
    'OR business_date < $row.effective_until)';

List<String> _pauseInvalidationTriggers(String futurePredicate) => [
  _invalidationTrigger(
    name: 'trg_habit_pauses_reminders_insert',
    operation: 'INSERT',
    tableName: 'habit_pauses',
    futurePredicate: futurePredicate,
    projectionPredicate: _pausePredicate('NEW'),
  ),
  _invalidationTrigger(
    name: 'trg_habit_pauses_reminders_update',
    operation: 'UPDATE',
    tableName: 'habit_pauses',
    futurePredicate: futurePredicate,
    projectionPredicate:
        '(${_pausePredicate('OLD')}) OR (${_pausePredicate('NEW')})',
  ),
  _invalidationTrigger(
    name: 'trg_habit_pauses_reminders_delete',
    operation: 'DELETE',
    tableName: 'habit_pauses',
    futurePredicate: futurePredicate,
    when: _ownerStillExists('OLD.habit_id'),
    projectionPredicate: _pausePredicate('OLD'),
  ),
];

String _pausePredicate(String row) =>
    "owner_type = 'habit' AND owner_id = $row.habit_id "
    'AND business_date >= $row.starts_on '
    'AND ($row.ends_on IS NULL OR business_date <= $row.ends_on)';

List<String> _recordInvalidationTriggers(String futurePredicate) => [
  _invalidationTrigger(
    name: 'trg_habit_records_reminders_insert',
    operation: 'INSERT',
    tableName: 'habit_records',
    futurePredicate: futurePredicate,
    projectionPredicate: _recordPredicate('NEW'),
  ),
  _invalidationTrigger(
    name: 'trg_habit_records_reminders_update',
    operation: 'UPDATE',
    tableName: 'habit_records',
    futurePredicate: futurePredicate,
    projectionPredicate:
        '(${_recordPredicate('OLD')}) OR (${_recordPredicate('NEW')})',
  ),
  _invalidationTrigger(
    name: 'trg_habit_records_reminders_delete',
    operation: 'DELETE',
    tableName: 'habit_records',
    futurePredicate: futurePredicate,
    when: _ownerStillExists('OLD.habit_id'),
    projectionPredicate: _recordPredicate('OLD'),
  ),
];

String _recordPredicate(String row) =>
    "owner_type = 'habit' AND owner_id = $row.habit_id "
    'AND business_date = $row.business_date';

List<String> _reminderConfigInvalidationTriggers(String futurePredicate) => [
  _invalidationTrigger(
    name: 'trg_habit_reminder_configs_reminders_insert',
    operation: 'INSERT',
    tableName: 'habit_reminder_configs',
    futurePredicate: futurePredicate,
    projectionPredicate: "owner_type = 'habit' AND owner_id = NEW.habit_id",
  ),
  _invalidationTrigger(
    name: 'trg_habit_reminder_configs_reminders_update',
    operation: 'UPDATE',
    tableName: 'habit_reminder_configs',
    futurePredicate: futurePredicate,
    projectionPredicate:
        "owner_type = 'habit' "
        'AND owner_id IN (OLD.habit_id, NEW.habit_id)',
  ),
  _invalidationTrigger(
    name: 'trg_habit_reminder_configs_reminders_delete',
    operation: 'DELETE',
    tableName: 'habit_reminder_configs',
    futurePredicate: futurePredicate,
    when: _ownerStillExists('OLD.habit_id'),
    projectionPredicate: "owner_type = 'habit' AND owner_id = OLD.habit_id",
  ),
];

List<String> _reminderTimeInvalidationTriggers(String futurePredicate) => [
  _invalidationTrigger(
    name: 'trg_habit_reminder_times_reminders_insert',
    operation: 'INSERT',
    tableName: 'habit_reminder_times',
    futurePredicate: futurePredicate,
    projectionPredicate: 'source_time_id = NEW.id',
  ),
  _invalidationTrigger(
    name: 'trg_habit_reminder_times_reminders_update',
    operation: 'UPDATE',
    tableName: 'habit_reminder_times',
    futurePredicate: futurePredicate,
    projectionPredicate: 'source_time_id IN (OLD.id, NEW.id)',
  ),
  _invalidationTrigger(
    name: 'trg_habit_reminder_times_reminders_delete',
    operation: 'DELETE',
    tableName: 'habit_reminder_times',
    futurePredicate: futurePredicate,
    when: _ownerStillExists('OLD.habit_id'),
    projectionPredicate: 'source_time_id = OLD.id',
  ),
];

List<String> _settingInvalidationTriggers(String futurePredicate) {
  const relevantKeys =
      "'rollover_minute', 'language', "
      "'notification_privacy', 'reminder_precision_mode', "
      "'follow_up_default'";
  return [
    _invalidationTrigger(
      name: 'trg_app_settings_reminders_insert',
      operation: 'INSERT',
      tableName: 'app_settings',
      futurePredicate: futurePredicate,
      when: 'NEW."key" IN ($relevantKeys)',
      projectionPredicate: '1 = 1',
    ),
    _invalidationTrigger(
      name: 'trg_app_settings_reminders_update',
      operation: 'UPDATE',
      tableName: 'app_settings',
      futurePredicate: futurePredicate,
      when:
          'OLD."key" IN ($relevantKeys) '
          'OR NEW."key" IN ($relevantKeys)',
      projectionPredicate: '1 = 1',
    ),
    _invalidationTrigger(
      name: 'trg_app_settings_reminders_delete',
      operation: 'DELETE',
      tableName: 'app_settings',
      futurePredicate: futurePredicate,
      when: 'OLD."key" IN ($relevantKeys)',
      projectionPredicate: '1 = 1',
    ),
  ];
}

String _ownerStillExists(String ownerExpression) =>
    'EXISTS (SELECT 1 FROM habits WHERE id = $ownerExpression)';

String _invalidationTrigger({
  required String name,
  required String operation,
  required String tableName,
  required String futurePredicate,
  required String projectionPredicate,
  String? when,
}) {
  final whenClause = when == null ? '' : 'WHEN $when';
  return '''
    CREATE TRIGGER IF NOT EXISTS $name
    AFTER $operation ON $tableName
    $whenClause
    BEGIN
      UPDATE scheduled_notifications
      SET status = 'cancel_pending'
      WHERE status = 'scheduled'
        AND $futurePredicate
        AND ($projectionPredicate);
      UPDATE reminder_runtime_state
      SET requested_generation = requested_generation + 1
      WHERE singleton_id = 1;
    END
  ''';
}
