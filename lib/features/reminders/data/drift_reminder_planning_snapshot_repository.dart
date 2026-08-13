import 'dart:convert';

import 'package:dailygram/core/database/app_database.dart' as drift_db;
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/core/time/business_date_calculator.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_occurrence_service.dart';
import 'package:dailygram/features/anniversaries/data/lunar_calendar_adapter.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary.dart';
import 'package:dailygram/features/habits/data/habit_row_mapper.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart' as domain;
import 'package:dailygram/features/habits/domain/habit_record.dart' as domain;
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart'
    as domain;
import 'package:dailygram/features/reminders/domain/reminder_config.dart';
import 'package:dailygram/features/reminders/domain/reminder_plan.dart';
import 'package:dailygram/features/reminders/domain/reminder_planner.dart';
import 'package:drift/drift.dart';
import 'package:timezone/timezone.dart' as timezone;

/// Reads one bounded, transactionally consistent input for reminder planning.
final class DriftReminderPlanningSnapshotRepository {
  const DriftReminderPlanningSnapshotRepository(this._database);

  final drift_db.AppDatabase _database;
  static const HabitRowMapper _habitMapper = HabitRowMapper();

  Future<ReminderPlanningSnapshot> load({
    required DateTime capturedAtUtc,
    required String timezoneId,
    required int platformCapacity,
  }) {
    if (!capturedAtUtc.isUtc) {
      throw ArgumentError.value(capturedAtUtc, 'capturedAtUtc', 'Must be UTC.');
    }
    if (platformCapacity < 0) {
      throw ArgumentError.value(platformCapacity, 'platformCapacity');
    }
    final normalizedTimezoneId = timezoneId.trim();
    initializeTimezoneData();
    final location = timezone.getLocation(
      normalizedTimezoneId == 'UTC' ? 'Etc/UTC' : normalizedTimezoneId,
    );
    final localNow = timezone.TZDateTime.from(capturedAtUtc, location);
    final localToday = BusinessDate(
      localNow.year,
      localNow.month,
      localNow.day,
    );
    final firstCandidateDate = localToday.addDays(-1);
    final lastCandidateDate = localToday.addDays(6);
    final lowerBound = firstCandidateDate.addDays(
      1 - firstCandidateDate.weekday,
    );
    final upperBound = lastCandidateDate.addDays(7 - lastCandidateDate.weekday);

    return _database.transaction(() async {
      final settings = await _database
          .customSelect(
            '''
          SELECT "key", value_json, updated_at_utc
          FROM app_settings
          WHERE "key" IN ('rollover_minute', 'notification_privacy')
        ''',
            readsFrom: {_database.appSettings},
          )
          .get();
      final settingValues = {
        for (final row in settings)
          row.read<String>('key'): jsonDecode(row.read<String>('value_json')),
      };
      final settingsRevision = settings.fold<int>(1, (current, row) {
        final value = row.read<int>('updated_at_utc');
        return value > current ? value : current;
      });
      final rolloverMinute = settingValues['rollover_minute'] as int? ?? 0;
      final anonymousSnapshot =
          settingValues['notification_privacy'] as bool? ?? false;

      final joinedRows = await _database
          .customSelect(
            '''
          SELECT h.*, c.enabled, c.follow_up_count,
                 c.follow_up_interval_minutes,
                 c.updated_at_utc AS config_updated_at_utc,
                 t.id AS reminder_time_id, t.minute_of_day,
                 t.updated_at_utc AS reminder_time_updated_at_utc
          FROM habits h
          INNER JOIN habit_reminder_configs c ON c.habit_id = h.id
          LEFT JOIN habit_reminder_times t ON t.habit_id = h.id
          WHERE h.status <> 'archived'
          ORDER BY h.sort_order ASC, h.id ASC, t.minute_of_day ASC
        ''',
            readsFrom: {
              _database.habits,
              _database.habitReminderConfigs,
              _database.habitReminderTimes,
            },
          )
          .get();

      final anniversaryRows = await _database
          .customSelect(
            '''
          SELECT id, name, calendar_type, year, month, day, is_leap_month,
                 repeat_yearly, color_token, sort_order, status,
                 created_at_utc, updated_at_utc
          FROM anniversaries
          WHERE status = 'active'
          ORDER BY sort_order ASC, id ASC
        ''',
            readsFrom: {_database.anniversaries},
          )
          .get();
      final activeAnniversaryIds = anniversaryRows
          .map((row) => row.read<String>('id'))
          .toList(growable: false);
      if (activeAnniversaryIds.length > 500) {
        throw const FormatException(
          'Active anniversary owner count exceeds the contract limit.',
        );
      }
      final anniversaryReminderRows = activeAnniversaryIds.isEmpty
          ? const <QueryRow>[]
          : await _database
                .customSelect(
                  '''
          SELECT id, anniversary_id, days_before, minute_of_day, enabled,
                 created_at_utc, updated_at_utc
          FROM anniversary_reminders
          WHERE anniversary_id IN (SELECT value FROM json_each(?))
            AND enabled = 1
          ORDER BY anniversary_id ASC, id ASC
        ''',
                  variables: [
                    Variable<String>(jsonEncode(activeAnniversaryIds)),
                  ],
                  readsFrom: {_database.anniversaryReminders},
                )
                .get();

      final scheduleRows = await _database
          .customSelect(
            '''
          SELECT s.*
          FROM habit_schedule_versions s
          INNER JOIN habit_reminder_configs c ON c.habit_id = s.habit_id
          INNER JOIN habits h ON h.id = s.habit_id
          WHERE h.status <> 'archived' AND c.enabled = 1
            AND s.effective_from <= ?
            AND (s.effective_until IS NULL OR s.effective_until > ?)
          ORDER BY s.habit_id ASC, s.effective_from ASC
        ''',
            variables: [
              Variable<String>(upperBound.toString()),
              Variable<String>(lowerBound.toString()),
            ],
            readsFrom: {
              _database.habitScheduleVersions,
              _database.habitReminderConfigs,
              _database.habits,
            },
          )
          .get();
      final pauseRows = await _database
          .customSelect(
            '''
          SELECT p.*
          FROM habit_pauses p
          INNER JOIN habit_reminder_configs c ON c.habit_id = p.habit_id
          INNER JOIN habits h ON h.id = p.habit_id
          WHERE h.status <> 'archived' AND c.enabled = 1
            AND p.starts_on <= ?
            AND (p.ends_on IS NULL OR p.ends_on >= ?)
          ORDER BY p.habit_id ASC, p.starts_on ASC
        ''',
            variables: [
              Variable<String>(upperBound.toString()),
              Variable<String>(lowerBound.toString()),
            ],
            readsFrom: {
              _database.habitPauses,
              _database.habitReminderConfigs,
              _database.habits,
            },
          )
          .get();
      final recordRows = await _database
          .customSelect(
            '''
          SELECT r.*
          FROM habit_records r
          INNER JOIN habit_reminder_configs c ON c.habit_id = r.habit_id
          INNER JOIN habits h ON h.id = r.habit_id
          WHERE h.status <> 'archived' AND c.enabled = 1
            AND r.business_date BETWEEN ? AND ?
          ORDER BY r.habit_id ASC, r.business_date ASC
        ''',
            variables: [
              Variable<String>(lowerBound.toString()),
              Variable<String>(upperBound.toString()),
            ],
            readsFrom: {
              _database.habitRecords,
              _database.habitReminderConfigs,
              _database.habits,
            },
          )
          .get();
      final projectionRevisionRows = await _database
          .customSelect(
            '''
          SELECT id, owner_type, owner_id, source_time_id, business_date, fire_at_utc,
                 expires_at_utc, kind, sequence, schedule_revision,
                 payload_version, payload
          FROM scheduled_notifications current_projection
          WHERE owner_type IN ('habit', 'anniversary')
            AND schedule_revision = (
              SELECT MAX(candidate.schedule_revision)
              FROM scheduled_notifications candidate
              WHERE candidate.owner_type = current_projection.owner_type
                AND candidate.owner_id = current_projection.owner_id
            )
        ''',
            readsFrom: {_database.scheduledNotifications},
          )
          .get();
      final projectionRowsByHabit = <String, List<QueryRow>>{};
      final projectionRowsByAnniversary = <String, List<QueryRow>>{};
      for (final row in projectionRevisionRows) {
        final target = switch (row.read<String>('owner_type')) {
          'habit' => projectionRowsByHabit,
          'anniversary' => projectionRowsByAnniversary,
          _ => throw const FormatException(
            'Persisted reminder owner type is invalid.',
          ),
        };
        target.putIfAbsent(row.read<String>('owner_id'), () => []).add(row);
      }

      final schedulesByHabit = <String, List<domain.HabitScheduleVersion>>{};
      final scheduleRevisionByHabit = <String, int>{};
      for (final row in scheduleRows) {
        final habitId = row.read<String>('habit_id');
        final scheduleCreatedAtUtc = row.read<int>('created_at_utc');
        if (scheduleCreatedAtUtc > (scheduleRevisionByHabit[habitId] ?? 1)) {
          scheduleRevisionByHabit[habitId] = scheduleCreatedAtUtc;
        }
        schedulesByHabit
            .putIfAbsent(habitId, () => [])
            .add(
              domain.HabitScheduleVersion(
                id: row.read<String>('id'),
                habitId: habitId,
                kind: domain.ScheduleKind.fromDatabaseCode(
                  row.read<String>('kind'),
                ),
                weekdaysMask: row.read<int>('weekdays_mask'),
                weeklyTargetDays: row.read<int>('weekly_target_days'),
                dailyTargetValueMilli: row.read<int>(
                  'daily_target_value_milli',
                ),
                effectiveFrom: BusinessDate.parse(
                  row.read<String>('effective_from'),
                ),
                effectiveUntil: _nullableBusinessDate(
                  row.readNullable<String>('effective_until'),
                ),
                createdAtUtc: _utc(scheduleCreatedAtUtc),
              ),
            );
      }
      final pausesByHabit = <String, List<domain.HabitPause>>{};
      for (final row in pauseRows) {
        final habitId = row.read<String>('habit_id');
        pausesByHabit
            .putIfAbsent(habitId, () => [])
            .add(
              domain.HabitPause(
                id: row.read<String>('id'),
                habitId: habitId,
                startsOn: BusinessDate.parse(row.read<String>('starts_on')),
                endsOn: _nullableBusinessDate(
                  row.readNullable<String>('ends_on'),
                ),
                createdAtUtc: _utc(row.read<int>('created_at_utc')),
              ),
            );
      }
      final recordsByHabit = <String, List<domain.HabitRecord>>{};
      for (final row in recordRows) {
        final habitId = row.read<String>('habit_id');
        recordsByHabit
            .putIfAbsent(habitId, () => [])
            .add(
              domain.HabitRecord(
                habitId: habitId,
                businessDate: BusinessDate.parse(
                  row.read<String>('business_date'),
                ),
                valueMilli: row.read<int>('value_milli'),
                isComplete: row.read<int>('is_complete') == 1,
                timezoneId: row.read<String>('timezone_id'),
                utcOffsetMinutes: row.read<int>('utc_offset_minutes'),
                createdAtUtc: _utc(row.read<int>('created_at_utc')),
                updatedAtUtc: _utc(row.read<int>('updated_at_utc')),
                writeSource: domain.WriteSource.fromDatabaseCode(
                  row.read<String>('write_source'),
                ),
              ),
            );
      }

      final groups = <String, List<QueryRow>>{};
      for (final row in joinedRows) {
        groups.putIfAbsent(row.read<String>('id'), () => []).add(row);
      }
      final habits = <HabitReminderPlanningSnapshot>[];
      for (final entry in groups.entries) {
        final rows = entry.value;
        final first = rows.first;
        final rawEnabled = first.data['enabled'];
        if (rawEnabled is! int || (rawEnabled != 0 && rawEnabled != 1)) {
          throw const FormatException(
            'Persisted reminder enabled flag is invalid.',
          );
        }
        if (rawEnabled == 0) {
          continue;
        }
        final habit = _habitMapper.fromRow(
          drift_db.Habit(
            id: first.read<String>('id'),
            name: first.read<String>('name'),
            recordType: first.read<String>('record_type'),
            unit: first.read<String>('unit'),
            targetValueMilli: first.read<int>('target_value_milli'),
            widgetStepMilli: first.read<int>('widget_step_milli'),
            colorToken: first.read<String>('color_token'),
            sortOrder: first.read<int>('sort_order'),
            status: first.read<String>('status'),
            startsOn: first.read<String>('starts_on'),
            createdAtUtc: first.read<int>('created_at_utc'),
            updatedAtUtc: first.read<int>('updated_at_utc'),
          ),
        );
        final configResult = ReminderConfig.create(
          habitId: habit.id,
          enabled: true,
          minuteOfDays: [
            for (final row in rows) ?row.readNullable<int>('minute_of_day'),
          ],
          followUpCount: first.read<int>('follow_up_count'),
          followUpIntervalMinutes: first.read<int>(
            'follow_up_interval_minutes',
          ),
        );
        final config = switch (configResult) {
          ReminderConfigSuccess(:final value) => value,
          ReminderConfigFailure(:final failure) => throw FormatException(
            'Persisted reminder configuration is invalid.',
            failure,
          ),
        };
        final sourceTimes = [
          for (final row in rows)
            if (row.readNullable<String>('reminder_time_id') case final id?)
              ReminderSourceTime(
                id: id,
                minuteOfDay: row.read<int>('minute_of_day'),
              ),
        ];
        final storedRows = projectionRowsByHabit[habit.id] ?? const [];
        final storedRevision = storedRows.fold<int>(1, (current, row) {
          final value = row.read<int>('schedule_revision');
          return value > current ? value : current;
        });
        var scheduleRevision = settingsRevision;
        for (final candidate in <int>[
          first.read<int>('updated_at_utc'),
          first.read<int>('config_updated_at_utc'),
          scheduleRevisionByHabit[habit.id] ?? 1,
          storedRevision,
          for (final row in rows)
            ?row.readNullable<int>('reminder_time_updated_at_utc'),
        ]) {
          if (candidate > scheduleRevision) {
            scheduleRevision = candidate;
          }
        }
        habits.add(
          HabitReminderPlanningSnapshot(
            habit: habit,
            config: config,
            sourceTimes: sourceTimes,
            scheduleVersions: schedulesByHabit[habit.id] ?? const [],
            pauses: pausesByHabit[habit.id] ?? const [],
            records: recordsByHabit[habit.id] ?? const [],
            scheduleRevision: scheduleRevision,
            anonymousSnapshot: anonymousSnapshot,
          ),
        );
      }
      final anniversaryRemindersByOwner = <String, List<QueryRow>>{};
      for (final row in anniversaryReminderRows) {
        anniversaryRemindersByOwner
            .putIfAbsent(row.read<String>('anniversary_id'), () => [])
            .add(row);
      }
      final anniversaries = <AnniversaryReminderPlanningSnapshot>[];
      for (final first in anniversaryRows) {
        final reminderRows =
            anniversaryRemindersByOwner[first.read<String>('id')] ?? const [];
        final recurrence = switch (first.read<int>('repeat_yearly')) {
          0 => AnniversaryRecurrence.once,
          1 => AnniversaryRecurrence.yearly,
          _ => throw const FormatException(
            'Persisted anniversary recurrence flag is invalid.',
          ),
        };
        final dateSpec = switch (first.read<String>('calendar_type')) {
          'gregorian' => AnniversaryDateSpec.gregorian(
            year: first.readNullable<int>('year'),
            month: first.read<int>('month'),
            day: first.read<int>('day'),
            recurrence: recurrence,
          ),
          'lunar' => AnniversaryDateSpec.lunar(
            year: first.readNullable<int>('year'),
            month: first.read<int>('month'),
            day: first.read<int>('day'),
            leapMonth: switch (first.read<int>('is_leap_month')) {
              0 => false,
              1 => true,
              _ => throw const FormatException(
                'Persisted anniversary leap-month flag is invalid.',
              ),
            },
            recurrence: recurrence,
          ),
          _ => throw const FormatException(
            'Persisted anniversary calendar type is invalid.',
          ),
        };
        final reminderSources = <AnniversaryReminderSource>[];
        for (final row in reminderRows) {
          final enabled = switch (row.read<int>('enabled')) {
            0 => false,
            1 => true,
            _ => throw const FormatException(
              'Persisted anniversary reminder enabled flag is invalid.',
            ),
          };
          reminderSources.add(
            AnniversaryReminderSource(
              id: row.read<String>('id'),
              spec: AnniversaryReminderSpec(
                daysBefore: row.read<int>('days_before'),
                minuteOfDay: row.read<int>('minute_of_day'),
                enabled: enabled,
              ),
            ),
          );
        }
        final anniversary = Anniversary(
          id: first.read<String>('id'),
          name: first.read<String>('name'),
          dateSpec: dateSpec,
          colorToken: AnniversaryColorTokens.normalize(
            first.read<String>('color_token'),
          ),
          sortOrder: first.read<int>('sort_order'),
          status: switch (first.read<String>('status')) {
            'active' => AnniversaryStatus.active,
            'archived' => AnniversaryStatus.archived,
            _ => throw const FormatException(
              'Persisted anniversary status is invalid.',
            ),
          },
          reminders: reminderSources.map((value) => value.spec).toList(),
        );
        var scheduleRevision = settingsRevision;
        for (final candidate in <int>[
          first.read<int>('updated_at_utc'),
          for (final row in reminderRows) row.read<int>('updated_at_utc'),
          for (final row
              in projectionRowsByAnniversary[anniversary.id] ??
                  const <QueryRow>[])
            row.read<int>('schedule_revision'),
        ]) {
          if (candidate > scheduleRevision) scheduleRevision = candidate;
        }
        anniversaries.add(
          AnniversaryReminderPlanningSnapshot(
            anniversary: anniversary,
            reminders: reminderSources,
            scheduleRevision: scheduleRevision,
            anonymousSnapshot: anonymousSnapshot,
          ),
        );
      }
      final provisionalSnapshot = ReminderPlanningSnapshot(
        capturedAtUtc: capturedAtUtc,
        timezoneId: normalizedTimezoneId,
        rolloverMinute: rolloverMinute,
        platformCapacity: platformCapacity,
        habits: habits,
        anniversaries: anniversaries,
      );
      final provisionalById = {
        for (final plan in const ReminderPlanner(
          anniversaryOccurrenceService: AnniversaryOccurrenceService(
            lunarCalendar: LunarCalendarAdapter(),
          ),
        ).plan(provisionalSnapshot).candidates)
          plan.id: plan,
      };
      final bumpedRevisions = <String, int>{};
      for (final habit in habits) {
        final storedRows = projectionRowsByHabit[habit.habit.id] ?? const [];
        if (storedRows.isEmpty) {
          continue;
        }
        final storedRevision = storedRows.first.read<int>('schedule_revision');
        if (habit.scheduleRevision > storedRevision) {
          continue;
        }
        final hasSemanticDrift = storedRows.any((stored) {
          final desired = provisionalById[stored.read<String>('id')];
          return desired != null && !_matchesProjection(stored, desired);
        });
        if (hasSemanticDrift) {
          bumpedRevisions[habit.habit.id] = storedRevision + 1;
        }
      }
      final bumpedAnniversaryRevisions = <String, int>{};
      for (final anniversary in anniversaries) {
        final storedRows =
            projectionRowsByAnniversary[anniversary.anniversary.id] ?? const [];
        if (storedRows.isEmpty) continue;
        final storedRevision = storedRows.first.read<int>('schedule_revision');
        if (anniversary.scheduleRevision > storedRevision) continue;
        final hasSemanticDrift = storedRows.any((stored) {
          final desired = provisionalById[stored.read<String>('id')];
          return desired != null && !_matchesProjection(stored, desired);
        });
        if (hasSemanticDrift) {
          bumpedAnniversaryRevisions[anniversary.anniversary.id] =
              storedRevision + 1;
        }
      }
      if (bumpedRevisions.isEmpty && bumpedAnniversaryRevisions.isEmpty) {
        return provisionalSnapshot;
      }
      return ReminderPlanningSnapshot(
        capturedAtUtc: capturedAtUtc,
        timezoneId: normalizedTimezoneId,
        rolloverMinute: rolloverMinute,
        platformCapacity: platformCapacity,
        habits: [
          for (final habit in habits)
            switch (bumpedRevisions[habit.habit.id]) {
              final revision? => HabitReminderPlanningSnapshot(
                habit: habit.habit,
                config: habit.config,
                sourceTimes: habit.sourceTimes,
                scheduleVersions: habit.eligibility.scheduleVersions,
                pauses: habit.eligibility.pauses,
                records: habit.eligibility.records,
                scheduleRevision: revision,
                anonymousSnapshot: habit.anonymousSnapshot,
              ),
              null => habit,
            },
        ],
        anniversaries: [
          for (final anniversary in anniversaries)
            switch (bumpedAnniversaryRevisions[anniversary.anniversary.id]) {
              final revision? => AnniversaryReminderPlanningSnapshot(
                anniversary: anniversary.anniversary,
                reminders: anniversary.reminders,
                scheduleRevision: revision,
                anonymousSnapshot: anniversary.anonymousSnapshot,
              ),
              null => anniversary,
            },
        ],
      );
    });
  }

  static bool _matchesProjection(QueryRow stored, ReminderPlan desired) =>
      stored.read<String>('owner_type') == desired.owner.type.name &&
      stored.read<String>('owner_id') == desired.owner.id &&
      stored.readNullable<String>('source_time_id') == desired.sourceTimeId &&
      stored.read<String>('business_date') == desired.businessDate.toString() &&
      stored.read<int>('fire_at_utc') ==
          desired.fireAtUtc.millisecondsSinceEpoch &&
      stored.read<int>('expires_at_utc') ==
          desired.expiresAtUtc.millisecondsSinceEpoch &&
      stored.read<String>('kind') == desired.kind.code &&
      stored.read<int>('sequence') == desired.sequence &&
      stored.read<int>('schedule_revision') == desired.scheduleRevision &&
      stored.read<int>('payload_version') == desired.payloadVersion &&
      stored.read<String>('payload') == desired.payloadJson;

  static DateTime _utc(int milliseconds) =>
      DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);

  static BusinessDate? _nullableBusinessDate(String? value) =>
      value == null ? null : BusinessDate.parse(value);
}
