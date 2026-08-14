import 'dart:io';

import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/database/database_connection.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/core/settings/drift_app_settings_repository.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/application/habit_commands.dart';
import 'package:dailygram/features/habits/application/habit_transaction_service.dart';
import 'package:dailygram/features/habits/application/history_projection_service.dart';
import 'package:dailygram/features/habits/data/drift_habit_repository.dart';
import 'package:dailygram/features/habits/data/drift_pause_repository.dart';
import 'package:dailygram/features/habits/data/drift_record_repository.dart';
import 'package:dailygram/features/habits/data/drift_schedule_repository.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_config_repository.dart';
import 'package:dailygram/features/today/application/today_projection_service.dart';
import 'package:dailygram/features/today/data/drift_today_read_repository.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'M3 file database flow survives restart and preserves projections',
    () async {
      final temporaryDirectory = await Directory.systemTemp.createTemp(
        'dailygram-m3-flow-',
      );
      AppDatabase? activeDatabase;
      addTearDown(() async {
        await activeDatabase?.close();
        if (temporaryDirectory.existsSync()) {
          await temporaryDirectory.delete(recursive: true);
        }
      });
      final databaseFile = File('${temporaryDirectory.path}/dailygram.sqlite');
      final today = BusinessDate(2026, 8, 2);
      final historyDate = today.addDays(-1);
      final habitStartsOn = BusinessDate(2026, 7, 27);
      final ids = _IdSequence();

      var database = _open(databaseFile);
      activeDatabase = database;
      var graph = _Graph(database, today: today, nextId: ids.next);
      await graph.settings.setOnboardingComplete(true);
      await graph.settings.setThemeMode(AppThemePreference.dark);
      await graph.settings.setRolloverMinute(240);

      final specifications = [
        (
          name: '晨间拉伸',
          type: RecordType.boolean,
          unit: '次',
          target: 1000,
          step: 1000,
        ),
        (
          name: '深蹲',
          type: RecordType.count,
          unit: '次',
          target: 2000,
          step: 1000,
        ),
        (
          name: '饮水',
          type: RecordType.number,
          unit: '升',
          target: 5000,
          step: 2500,
        ),
        (
          name: '冥想',
          type: RecordType.duration,
          unit: '分钟',
          target: 1800000,
          step: 900000,
        ),
      ];
      for (final (index, specification) in specifications.indexed) {
        printOnFailure('creating ${specification.name}');
        await graph.transactions.createHabit(
          _createRequest(
            specification: specification,
            sortOrder: index,
            startsOn: habitStartsOn,
          ),
        );
      }

      const booleanId = 'entity-1';
      const countId = 'entity-3';
      const numberId = 'entity-5';
      const durationId = 'entity-7';
      printOnFailure('recording boolean today');
      final booleanWrite = await graph.transactions.recordToday(
        _todayRequest(
          booleanId,
          const TodayToggleValue(
            operationId: '00000000-0000-4000-8000-000000000001',
          ),
        ),
      );
      printOnFailure('recording count first and replay');
      final countFirst = await graph.transactions.recordToday(
        _todayRequest(
          countId,
          const TodayIncrementValue(
            operationId: '00000000-0000-4000-8000-000000000002',
            incrementMilli: 1000,
          ),
        ),
      );
      final countReplay = await graph.transactions.recordToday(
        _todayRequest(
          countId,
          const TodayIncrementValue(
            operationId: '00000000-0000-4000-8000-000000000002',
            incrementMilli: 1000,
          ),
        ),
      );
      final countSecond = await graph.transactions.recordToday(
        _todayRequest(
          countId,
          const TodayIncrementValue(
            operationId: '00000000-0000-4000-8000-000000000003',
            incrementMilli: 1000,
          ),
        ),
      );
      printOnFailure('recording number today');
      await graph.transactions.recordToday(
        _todayRequest(
          numberId,
          const TodayIncrementValue(
            operationId: '00000000-0000-4000-8000-000000000004',
            incrementMilli: 2500,
          ),
        ),
      );
      printOnFailure('recording duration today');
      await graph.transactions.recordToday(
        _todayRequest(
          durationId,
          const TodayIncrementValue(
            operationId: '00000000-0000-4000-8000-000000000005',
            incrementMilli: 900000,
          ),
        ),
      );
      printOnFailure('recording historical count');
      await graph.transactions.recordHistorical(
        HistoricalRecordRequest(
          habitId: countId,
          businessDate: historyDate,
          timezoneId: 'Asia/Shanghai',
          utcOffsetMinutes: 480,
          writeSource: WriteSource.app,
          action: const HistoricalSetValue(valueMilli: 5000),
        ),
      );

      expect(booleanWrite.record?.isComplete, isTrue);
      expect(countFirst.record?.valueMilli, 1000);
      expect(countReplay.didApply, isFalse);
      expect(countReplay.record?.valueMilli, 1000);
      expect(countSecond.record?.valueMilli, 2000);

      printOnFailure('closing and reopening database');
      await database.close();
      activeDatabase = null;
      database = _open(databaseFile);
      activeDatabase = database;
      graph = _Graph(database, today: today, nextId: ids.next);

      expect(
        await graph.settings.load(),
        const AppPreferences(
          themeMode: AppThemePreference.dark,
          rolloverMinute: 240,
          onboardingComplete: true,
        ),
      );
      final habits = await graph.habits.list();
      expect(habits.map((habit) => habit.id), [
        booleanId,
        countId,
        numberId,
        durationId,
      ]);
      for (final habit in habits) {
        final schedule = await graph.schedules.resolveEffective(
          habitId: habit.id,
          onDate: today,
        );
        expect(schedule.kind, ScheduleKind.weekdays);
        expect(schedule.dailyTargetValueMilli, habit.targetValueMilli);
      }

      expect(
        (await graph.records.getByDate(
          habitId: booleanId,
          businessDate: today,
        ))?.valueMilli,
        1000,
      );
      expect(
        (await graph.records.getByDate(
          habitId: countId,
          businessDate: today,
        ))?.valueMilli,
        2000,
      );
      expect(
        (await graph.records.getByDate(
          habitId: countId,
          businessDate: historyDate,
        ))?.valueMilli,
        5000,
      );

      final weekStartsOn = today.addDays(1 - today.weekday);
      final slice = await graph.todayReads.loadWeek(
        weekStartsOn: weekStartsOn,
        weekEndsOn: weekStartsOn.addDays(6),
      );
      final todayItems = const TodayProjectionService().project(
        businessDate: today,
        habits: slice.habits,
        schedules: slice.schedules,
        pauses: slice.pauses,
        records: slice.records,
      );
      expect(
        {for (final item in todayItems) item.habit.id: item.valueMilli},
        {booleanId: 1000, countId: 2000, numberId: 2500, durationId: 900000},
      );
      final history =
          await HistoryProjectionService(
            scheduleRepository: graph.schedules,
            pauseRepository: graph.pauses,
            recordRepository: graph.records,
          ).projectDailyRange(
            habitId: countId,
            habitStartsOn: habitStartsOn,
            fromInclusive: historyDate,
            toInclusive: historyDate,
          );
      expect(history.single.record?.valueMilli, 5000);
      expect(history.single.record?.isComplete, isTrue);

      printOnFailure('archiving and deleting duration habit');
      await graph.transactions.archiveHabit(
        const ArchiveHabitRequest(habitId: durationId),
      );
      await graph.transactions.deleteHabit(
        const DeleteHabitRequest(habitId: durationId),
      );
      expect(await graph.habits.getById(durationId), isNull);
      expect(
        await _rowCount(database, 'habit_schedule_versions', durationId),
        0,
      );
      expect(await _rowCount(database, 'habit_records', durationId), 0);
      expect(
        await _rowCount(database, 'habit_record_operations', durationId),
        0,
      );
    },
  );
}

AppDatabase _open(File databaseFile) =>
    AppDatabase(NativeDatabase(databaseFile, setup: configureNativeDatabase));

final class _Graph {
  _Graph(
    AppDatabase database, {
    required BusinessDate today,
    required String Function() nextId,
  }) : settings = DriftAppSettingsRepository(database),
       habits = DriftHabitRepository(database),
       schedules = DriftScheduleRepository(database),
       pauses = DriftPauseRepository(database),
       records = DriftRecordRepository(database),
       todayReads = DriftTodayReadRepository(database),
       transactions = HabitTransactionService(
         database: database,
         settingsRepository: DriftAppSettingsRepository(database),
         reminderConfigRepository: DriftReminderConfigRepository(database),
         habitRepository: DriftHabitRepository(database),
         scheduleRepository: DriftScheduleRepository(database),
         pauseRepository: DriftPauseRepository(database),
         recordRepository: DriftRecordRepository(database),
         nowUtc: () => DateTime.utc(2026, 8, 2, 2),
         currentBusinessDate: () => today,
         nextId: nextId,
       );

  final DriftAppSettingsRepository settings;
  final DriftHabitRepository habits;
  final DriftScheduleRepository schedules;
  final DriftPauseRepository pauses;
  final DriftRecordRepository records;
  final DriftTodayReadRepository todayReads;
  final HabitTransactionService transactions;
}

final class _IdSequence {
  var _value = 0;

  String next() => 'entity-${++_value}';
}

CreateHabitRequest _createRequest({
  required ({String name, RecordType type, String unit, int target, int step})
  specification,
  required int sortOrder,
  required BusinessDate startsOn,
}) {
  return CreateHabitRequest(
    name: specification.name,
    recordType: specification.type,
    unit: specification.unit,
    targetValueMilli: specification.target,
    widgetStepMilli: specification.step,
    colorToken: 'blue',
    sortOrder: sortOrder,
    startsOn: startsOn,
    initialSchedule: WeekdaysScheduleDraft(
      weekdaysMask: 0x7f,
      dailyTargetValueMilli: specification.target,
    ),
  );
}

TodayRecordRequest _todayRequest(String habitId, TodayRecordAction action) {
  return TodayRecordRequest(
    habitId: habitId,
    timezoneId: 'Asia/Shanghai',
    utcOffsetMinutes: 480,
    writeSource: WriteSource.app,
    action: action,
  );
}

Future<int> _rowCount(
  AppDatabase database,
  String table,
  String habitId,
) async {
  final row = await database
      .customSelect(
        'SELECT COUNT(*) AS count FROM $table WHERE habit_id = ?',
        variables: [Variable.withString(habitId)],
      )
      .getSingle();
  return row.read<int>('count');
}
