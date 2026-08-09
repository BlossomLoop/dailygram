import 'dart:async';
import 'dart:convert';

import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/core/settings/app_settings_repository.dart';
import 'package:drift/drift.dart';
import 'package:drift/isolate.dart' show DriftRemoteException;
import 'package:sqlite3/sqlite3.dart' show SqliteException;

final class DriftAppSettingsRepository implements AppSettingsRepository {
  DriftAppSettingsRepository(this._database);

  static const _themeModeKey = 'theme_mode';
  static const _rolloverMinuteKey = 'rollover_minute';
  static const _onboardingCompleteKey = 'onboarding_complete';
  static const _notificationPrivacyKey = 'notification_privacy';
  static const _followUpDefaultKey = 'follow_up_default';
  static const _reminderPrecisionModeKey = 'reminder_precision_mode';
  static const _runtimeSettingKeys = [
    _themeModeKey,
    _rolloverMinuteKey,
    _onboardingCompleteKey,
    _notificationPrivacyKey,
    _followUpDefaultKey,
    _reminderPrecisionModeKey,
  ];

  final AppDatabase _database;

  @override
  Future<AppPreferences> load() async {
    try {
      return _decodeRows(await _runtimeSettingsQuery().get());
    } on FormatException catch (error, stack) {
      Error.throwWithStackTrace(_readFailure(error), stack);
    } catch (error, stack) {
      final sqliteFailure = _sqliteFailure(error, stack);
      if (sqliteFailure == null) {
        rethrow;
      }
      Error.throwWithStackTrace(
        _readFailure(sqliteFailure.cause),
        sqliteFailure.stack,
      );
    }
  }

  @override
  Stream<AppPreferences> watch() {
    return _runtimeSettingsQuery()
        .watch()
        .map(_decodeRows)
        .transform(
          StreamTransformer<AppPreferences, AppPreferences>.fromHandlers(
            handleError: (error, stack, sink) {
              final mapped = _mapReadStreamError(error, stack);
              sink.addError(mapped.error, mapped.stack);
            },
          ),
        );
  }

  @override
  Future<void> setThemeMode(AppThemePreference value) {
    return _upsertJson(_themeModeKey, value.name);
  }

  @override
  Future<void> setRolloverMinute(int minuteOfDay) async {
    if (minuteOfDay < 0 || minuteOfDay > 1439) {
      throw ArgumentError.value(
        minuteOfDay,
        'minuteOfDay',
        'Must be between 0 and 1439 inclusive.',
      );
    }
    await _upsertJson(_rolloverMinuteKey, minuteOfDay);
  }

  @override
  Future<void> setOnboardingComplete(bool value) {
    return _upsertJson(_onboardingCompleteKey, value);
  }

  @override
  Future<void> setNotificationPrivacy(bool value) {
    return _upsertJson(_notificationPrivacyKey, value);
  }

  @override
  Future<void> setFollowUpDefault(FollowUpDefault value) async {
    if (value.count < 0 ||
        value.count > 3 ||
        !const {10, 30, 60, 120}.contains(value.intervalMinutes)) {
      throw ArgumentError.value(
        value,
        'value',
        'Count must be 0 through 3 and interval must be 10, 30, 60, or 120.',
      );
    }
    await _upsertJson(_followUpDefaultKey, <String, Object>{
      'enabled': value.enabled,
      'interval_minutes': value.intervalMinutes,
      'count': value.count,
    });
  }

  @override
  Future<void> setReminderPrecisionMode(ReminderPrecisionMode value) {
    final databaseCode = switch (value) {
      ReminderPrecisionMode.ordinary => 'ordinary',
      ReminderPrecisionMode.exactPreferred => 'exact_preferred',
    };
    return _upsertJson(_reminderPrecisionModeKey, databaseCode);
  }

  SimpleSelectStatement<$AppSettingsTable, AppSetting> _runtimeSettingsQuery() {
    return _database.select(_database.appSettings)
      ..where((row) => row.key.isIn(_runtimeSettingKeys));
  }

  AppPreferences _decodeRows(List<AppSetting> rows) {
    final valueJsonByKey = {for (final row in rows) row.key: row.valueJson};
    final defaults = const AppPreferences.defaults();
    final themeJson = valueJsonByKey[_themeModeKey];
    final rolloverJson = valueJsonByKey[_rolloverMinuteKey];
    final onboardingJson = valueJsonByKey[_onboardingCompleteKey];
    final privacyJson = valueJsonByKey[_notificationPrivacyKey];
    final followUpJson = valueJsonByKey[_followUpDefaultKey];
    final precisionJson = valueJsonByKey[_reminderPrecisionModeKey];

    return AppPreferences(
      themeMode: themeJson == null
          ? defaults.themeMode
          : _decodeThemeMode(themeJson),
      rolloverMinute: rolloverJson == null
          ? defaults.rolloverMinute
          : _decodeRolloverMinute(rolloverJson),
      onboardingComplete: onboardingJson == null
          ? defaults.onboardingComplete
          : _decodeOnboardingComplete(onboardingJson),
      notificationPrivacy: privacyJson == null
          ? defaults.notificationPrivacy
          : _decodeBoolean(privacyJson, 'Notification privacy'),
      followUpDefault: followUpJson == null
          ? defaults.followUpDefault
          : _decodeFollowUpDefault(followUpJson),
      reminderPrecisionMode: precisionJson == null
          ? defaults.reminderPrecisionMode
          : _decodeReminderPrecisionMode(precisionJson),
    );
  }

  AppThemePreference _decodeThemeMode(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! String) {
      throw const FormatException('Theme preference must be a JSON string.');
    }
    return switch (decoded) {
      'system' => AppThemePreference.system,
      'light' => AppThemePreference.light,
      'dark' => AppThemePreference.dark,
      _ => throw FormatException('Unknown theme preference: $decoded'),
    };
  }

  int _decodeRolloverMinute(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! int || decoded < 0 || decoded > 1439) {
      throw const FormatException(
        'Rollover preference must be a JSON integer from 0 through 1439.',
      );
    }
    return decoded;
  }

  bool _decodeOnboardingComplete(String source) {
    return _decodeBoolean(source, 'Onboarding preference');
  }

  bool _decodeBoolean(String source, String name) {
    final decoded = jsonDecode(source);
    if (decoded is! bool) {
      throw FormatException('$name must be a JSON boolean.');
    }
    return decoded;
  }

  FollowUpDefault _decodeFollowUpDefault(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic> ||
        decoded.length != 3 ||
        !decoded.containsKey('enabled') ||
        !decoded.containsKey('interval_minutes') ||
        !decoded.containsKey('count')) {
      throw const FormatException(
        'Follow-up default must be the expected JSON object.',
      );
    }
    final enabled = decoded['enabled'];
    final interval = decoded['interval_minutes'];
    final count = decoded['count'];
    if (enabled is! bool ||
        interval is! int ||
        !const {10, 30, 60, 120}.contains(interval) ||
        count is! int ||
        count < 0 ||
        count > 3) {
      throw const FormatException('Follow-up default values are invalid.');
    }
    return FollowUpDefault(
      enabled: enabled,
      intervalMinutes: interval,
      count: count,
    );
  }

  ReminderPrecisionMode _decodeReminderPrecisionMode(String source) {
    final decoded = jsonDecode(source);
    return switch (decoded) {
      'ordinary' => ReminderPrecisionMode.ordinary,
      'exact_preferred' => ReminderPrecisionMode.exactPreferred,
      _ => throw const FormatException('Reminder precision mode is invalid.'),
    };
  }

  Future<void> _upsertJson(String key, Object value) async {
    try {
      await _database
          .into(_database.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: key,
              valueJson: jsonEncode(value),
              updatedAtUtc: DateTime.now().toUtc().millisecondsSinceEpoch,
            ),
          );
    } catch (error, stack) {
      final sqliteFailure = _sqliteFailure(error, stack);
      if (sqliteFailure == null) {
        rethrow;
      }
      Error.throwWithStackTrace(
        _writeFailure(sqliteFailure.cause),
        sqliteFailure.stack,
      );
    }
  }

  ({Object error, StackTrace stack}) _mapReadStreamError(
    Object error,
    StackTrace stack,
  ) {
    if (error is FormatException) {
      return (error: _readFailure(error), stack: stack);
    }
    final sqliteFailure = _sqliteFailure(error, stack);
    if (sqliteFailure != null) {
      return (
        error: _readFailure(sqliteFailure.cause),
        stack: sqliteFailure.stack,
      );
    }
    return (error: error, stack: stack);
  }

  ({Object cause, StackTrace stack})? _sqliteFailure(
    Object error,
    StackTrace stack,
  ) {
    if (error is SqliteException) {
      return (cause: error, stack: stack);
    }
    if (error is DriftWrappedException && error.cause is SqliteException) {
      return (cause: error, stack: stack);
    }
    if (error is DriftRemoteException && error.remoteCause is SqliteException) {
      return (cause: error, stack: error.remoteStackTrace ?? stack);
    }
    return null;
  }

  AppFailure _readFailure(Object cause) {
    return AppFailure.storage(
      code: 'settings_read_failed',
      userMessage: '暂时无法读取应用设置，请稍后重试',
      cause: cause,
    );
  }

  AppFailure _writeFailure(Object cause) {
    return AppFailure.storage(
      code: 'settings_write_failed',
      userMessage: '暂时无法保存应用设置，请稍后重试',
      cause: cause,
    );
  }
}
