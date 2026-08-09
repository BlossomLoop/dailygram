import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/features/reminders/domain/reminder_config.dart'
    as domain;
import 'package:dailygram/features/reminders/domain/reminder_config_repository.dart';
import 'package:drift/drift.dart';
import 'package:drift/isolate.dart' show DriftRemoteException;
import 'package:sqlite3/sqlite3.dart';
import 'package:uuid/uuid.dart';

final class DriftReminderConfigRepository implements ReminderConfigRepository {
  DriftReminderConfigRepository(this._database, {DateTime Function()? nowUtc})
    : _nowUtc = nowUtc ?? _systemNowUtc;

  final AppDatabase _database;
  final DateTime Function() _nowUtc;

  static DateTime _systemNowUtc() => DateTime.now().toUtc();

  int _nowMillisecondsUtc() {
    final now = _nowUtc();
    if (!now.isUtc) {
      throw ArgumentError.value(now, 'nowUtc', 'Must return a UTC DateTime.');
    }
    return now.millisecondsSinceEpoch;
  }

  @override
  Future<domain.ReminderConfig> load(String habitId) {
    return _guardRead(() {
      return _database.transaction(() async {
        if (!await _habitExists(habitId)) {
          throw AppFailure.notFound(cause: habitId);
        }

        final stored = await _readStoredConfig(habitId);
        return stored?.config ?? _disabledDefault(habitId);
      });
    });
  }

  @override
  Future<void> save(domain.ReminderConfig config) {
    return _guardWrite(() {
      return _database.transaction(() async {
        if (!await _habitExists(config.habitId)) {
          throw AppFailure.notFound(cause: config.habitId);
        }

        final existing = await _readStoredConfig(config.habitId);
        final now = _nowMillisecondsUtc();
        final createdAtUtc = existing?.createdAtUtc ?? now;
        final lastUpdatedAtUtc = existing?.updatedAtUtc ?? createdAtUtc;
        final updatedAtUtc = now < lastUpdatedAtUtc ? lastUpdatedAtUtc : now;
        await _database
            .into(_database.habitReminderConfigs)
            .insertOnConflictUpdate(
              HabitReminderConfigsCompanion.insert(
                habitId: config.habitId,
                enabled: config.enabled,
                followUpCount: Value(config.followUpCount),
                followUpIntervalMinutes: Value(config.followUpIntervalMinutes),
                createdAtUtc: createdAtUtc,
                updatedAtUtc: updatedAtUtc,
              ),
            );

        final existingTimes = existing?.timesByMinute ?? const {};
        final desiredMinutes = config.minuteOfDays.toSet();
        for (final stored in existingTimes.entries) {
          if (desiredMinutes.contains(stored.key)) {
            continue;
          }
          await (_database.delete(
            _database.habitReminderTimes,
          )..where((row) => row.id.equals(stored.value.id))).go();
        }
        const uuid = Uuid();
        for (final minuteOfDay in config.minuteOfDays) {
          final stored = existingTimes[minuteOfDay];
          if (stored != null) {
            final timeUpdatedAtUtc = now < stored.updatedAtUtc
                ? stored.updatedAtUtc
                : now;
            await (_database.update(
              _database.habitReminderTimes,
            )..where((row) => row.id.equals(stored.id))).write(
              HabitReminderTimesCompanion(
                updatedAtUtc: Value(timeUpdatedAtUtc),
              ),
            );
            continue;
          }
          await _database
              .into(_database.habitReminderTimes)
              .insert(
                HabitReminderTimesCompanion.insert(
                  id: uuid.v4(),
                  habitId: config.habitId,
                  minuteOfDay: minuteOfDay,
                  createdAtUtc: updatedAtUtc,
                  updatedAtUtc: updatedAtUtc,
                ),
              );
        }
      });
    });
  }

  @override
  Future<domain.ReminderConfig> initializeForNewHabit({
    required String habitId,
    required FollowUpDefault followUpDefault,
  }) {
    return _guardWrite(() {
      return _database.transaction(() async {
        final seed = _newHabitConfig(habitId, followUpDefault);

        final now = _nowMillisecondsUtc();
        await _database
            .into(_database.habitReminderConfigs)
            .insert(
              HabitReminderConfigsCompanion.insert(
                habitId: habitId,
                enabled: false,
                followUpCount: Value(seed.followUpCount),
                followUpIntervalMinutes: Value(seed.followUpIntervalMinutes),
                createdAtUtc: now,
                updatedAtUtc: now,
              ),
              mode: InsertMode.insertOrIgnore,
            );
        final winner = await _readStoredConfig(habitId);
        if (winner == null) {
          throw const FormatException(
            'New-habit reminder initialization produced no configuration.',
          );
        }
        return winner.config;
      });
    });
  }

  domain.ReminderConfig _newHabitConfig(
    String habitId,
    FollowUpDefault followUpDefault,
  ) {
    final result = domain.ReminderConfig.forNewHabit(
      habitId: habitId,
      followUpDefault: followUpDefault,
    );
    return switch (result) {
      domain.ReminderConfigSuccess(:final value) => value,
      domain.ReminderConfigFailure(:final failure) => throw failure,
    };
  }

  Future<bool> _habitExists(String habitId) async {
    final query = _database.selectOnly(_database.habits)
      ..addColumns([_database.habits.id])
      ..where(_database.habits.id.equals(habitId));
    return await query.getSingleOrNull() != null;
  }

  Future<
    ({
      domain.ReminderConfig config,
      int createdAtUtc,
      int updatedAtUtc,
      Map<int, _StoredReminderTime> timesByMinute,
    })?
  >
  _readStoredConfig(String habitId) async {
    final configRow = await _database
        .customSelect(
          '''
            SELECT enabled, follow_up_count, follow_up_interval_minutes,
                   created_at_utc, updated_at_utc
            FROM habit_reminder_configs
            WHERE habit_id = ?
          ''',
          variables: [Variable<String>(habitId)],
          readsFrom: {_database.habitReminderConfigs},
        )
        .getSingleOrNull();
    final timeRows = await _database
        .customSelect(
          '''
        SELECT id, minute_of_day, created_at_utc, updated_at_utc
        FROM habit_reminder_times
        WHERE habit_id = ?
        ORDER BY minute_of_day ASC
      ''',
          variables: [Variable<String>(habitId)],
          readsFrom: {_database.habitReminderTimes},
        )
        .get();

    if (configRow == null) {
      if (timeRows.isNotEmpty) {
        throw const FormatException(
          'Reminder times exist without their owner configuration.',
        );
      }
      return null;
    }

    final enabled = configRow.data['enabled'];
    final followUpCount = configRow.data['follow_up_count'];
    final followUpInterval = configRow.data['follow_up_interval_minutes'];
    final createdAtUtc = configRow.data['created_at_utc'];
    final updatedAtUtc = configRow.data['updated_at_utc'];
    final minuteOfDays = <int>[];
    final timesByMinute = <int, _StoredReminderTime>{};
    for (final row in timeRows) {
      final id = row.data['id'];
      final minute = row.data['minute_of_day'];
      final timeCreatedAtUtc = row.data['created_at_utc'];
      final timeUpdatedAtUtc = row.data['updated_at_utc'];
      if (id is! String ||
          id.trim().isEmpty ||
          minute is! int ||
          timeCreatedAtUtc is! int ||
          timeCreatedAtUtc < 0 ||
          timeUpdatedAtUtc is! int ||
          timeUpdatedAtUtc < timeCreatedAtUtc) {
        throw const FormatException(
          'Persisted reminder time has invalid scalar values.',
        );
      }
      minuteOfDays.add(minute);
      timesByMinute[minute] = _StoredReminderTime(
        id: id,
        updatedAtUtc: timeUpdatedAtUtc,
      );
    }
    if (enabled is! int ||
        (enabled != 0 && enabled != 1) ||
        followUpCount is! int ||
        followUpInterval is! int ||
        createdAtUtc is! int ||
        createdAtUtc < 0 ||
        updatedAtUtc is! int ||
        updatedAtUtc < createdAtUtc) {
      throw const FormatException(
        'Persisted reminder configuration has invalid scalar values.',
      );
    }

    final result = domain.ReminderConfig.create(
      habitId: habitId,
      enabled: enabled == 1,
      minuteOfDays: minuteOfDays,
      followUpCount: followUpCount,
      followUpIntervalMinutes: followUpInterval,
    );
    final config = switch (result) {
      domain.ReminderConfigSuccess(:final value) => value,
      domain.ReminderConfigFailure(:final failure) => throw FormatException(
        'Persisted reminder configuration is invalid.',
        failure,
      ),
    };
    return (
      config: config,
      createdAtUtc: createdAtUtc,
      updatedAtUtc: updatedAtUtc,
      timesByMinute: Map<int, _StoredReminderTime>.unmodifiable(timesByMinute),
    );
  }

  domain.ReminderConfig _disabledDefault(String habitId) {
    final result = domain.ReminderConfig.create(habitId: habitId);
    return (result as domain.ReminderConfigSuccess).value;
  }

  Future<T> _guardRead<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AppFailure {
      rethrow;
    } on FormatException catch (error, stack) {
      Error.throwWithStackTrace(_readFailure(error), stack);
    } on SqliteException catch (error, stack) {
      Error.throwWithStackTrace(_readFailure(error), stack);
    } on DriftWrappedException catch (error, stack) {
      if (error.cause is! SqliteException) {
        rethrow;
      }
      Error.throwWithStackTrace(_readFailure(error), stack);
    } on DriftRemoteException catch (error, stack) {
      if (error.remoteCause is! SqliteException) {
        rethrow;
      }
      Error.throwWithStackTrace(
        _readFailure(error),
        error.remoteStackTrace ?? stack,
      );
    }
  }

  Future<T> _guardWrite<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AppFailure {
      rethrow;
    } on FormatException catch (error, stack) {
      Error.throwWithStackTrace(_writeFailure(error), stack);
    } on SqliteException catch (error, stack) {
      final failure = _isForeignKeyFailure(error)
          ? AppFailure.notFound(cause: error)
          : _writeFailure(error);
      Error.throwWithStackTrace(failure, stack);
    } on DriftWrappedException catch (error, stack) {
      final cause = error.cause;
      if (cause is! SqliteException) {
        rethrow;
      }
      final failure = _isForeignKeyFailure(cause)
          ? AppFailure.notFound(cause: cause)
          : _writeFailure(error);
      Error.throwWithStackTrace(failure, stack);
    } on DriftRemoteException catch (error, stack) {
      final cause = error.remoteCause;
      if (cause is! SqliteException) {
        rethrow;
      }
      final failure = _isForeignKeyFailure(cause)
          ? AppFailure.notFound(cause: cause)
          : _writeFailure(error);
      Error.throwWithStackTrace(failure, error.remoteStackTrace ?? stack);
    }
  }

  bool _isForeignKeyFailure(SqliteException error) {
    return error.extendedResultCode ==
        SqlExtendedError.SQLITE_CONSTRAINT_FOREIGNKEY;
  }

  AppFailure _readFailure(Object cause) => AppFailure.storage(
    code: 'reminder_config_read_failed',
    userMessage: '暂时无法读取提醒配置，请稍后重试',
    cause: cause,
  );

  AppFailure _writeFailure(Object cause) => AppFailure.storage(
    code: 'reminder_config_write_failed',
    userMessage: '暂时无法保存提醒配置，请稍后重试',
    cause: cause,
  );
}

final class _StoredReminderTime {
  const _StoredReminderTime({required this.id, required this.updatedAtUtc});

  final String id;
  final int updatedAtUtc;
}
