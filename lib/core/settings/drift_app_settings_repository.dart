import 'dart:async';
import 'dart:convert';

import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/core/settings/app_settings_repository.dart';
import 'package:drift/drift.dart';
import 'package:sqlite3/sqlite3.dart' show SqliteException;

final class DriftAppSettingsRepository implements AppSettingsRepository {
  DriftAppSettingsRepository(this._database);

  static const _themeModeKey = 'theme_mode';
  static const _rolloverMinuteKey = 'rollover_minute';
  static const _onboardingCompleteKey = 'onboarding_complete';
  static const _runtimeSettingKeys = [
    _themeModeKey,
    _rolloverMinuteKey,
    _onboardingCompleteKey,
  ];

  final AppDatabase _database;

  @override
  Future<AppPreferences> load() async {
    try {
      return _decodeRows(await _runtimeSettingsQuery().get());
    } on FormatException catch (error, stack) {
      Error.throwWithStackTrace(_readFailure(error), stack);
    } on SqliteException catch (error, stack) {
      Error.throwWithStackTrace(_readFailure(error), stack);
    } on DriftWrappedException catch (error, stack) {
      if (error.cause is! SqliteException) {
        rethrow;
      }
      Error.throwWithStackTrace(_readFailure(error), stack);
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
              sink.addError(_mapReadStreamError(error), stack);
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
    final decoded = jsonDecode(source);
    if (decoded is! bool) {
      throw const FormatException(
        'Onboarding preference must be a JSON boolean.',
      );
    }
    return decoded;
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
    } on SqliteException catch (error, stack) {
      Error.throwWithStackTrace(_writeFailure(error), stack);
    } on DriftWrappedException catch (error, stack) {
      if (error.cause is! SqliteException) {
        rethrow;
      }
      Error.throwWithStackTrace(_writeFailure(error), stack);
    }
  }

  Object _mapReadStreamError(Object error) {
    if (error is FormatException ||
        error is SqliteException ||
        error is DriftWrappedException && error.cause is SqliteException) {
      return _readFailure(error);
    }
    return error;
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
