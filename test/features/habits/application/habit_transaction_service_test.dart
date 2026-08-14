import 'dart:async';
import 'dart:io';

import 'package:dailygram/core/database/app_database.dart' show AppDatabase;
import 'package:dailygram/core/database/database_connection.dart';
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/errors/transaction_failure.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/core/settings/drift_app_settings_repository.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/application/habit_commands.dart';
import 'package:dailygram/features/habits/application/habit_form_draft.dart';
import 'package:dailygram/features/habits/application/habit_management_controller.dart';
import 'package:dailygram/features/habits/application/habit_transaction_service.dart';
import 'package:dailygram/features/habits/data/drift_habit_repository.dart';
import 'package:dailygram/features/habits/data/drift_pause_repository.dart';
import 'package:dailygram/features/habits/data/drift_record_repository.dart';
import 'package:dailygram/features/habits/data/drift_schedule_repository.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart';
import 'package:dailygram/features/habits/domain/habit_repository.dart'
    as habit_repository;
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/habits/domain/pause_repository.dart';
import 'package:dailygram/features/habits/domain/record_repository.dart';
import 'package:dailygram/features/habits/domain/schedule_repository.dart'
    as schedule_repository;
import 'package:dailygram/features/reminders/data/drift_reminder_config_repository.dart';
import 'package:dailygram/features/reminders/application/reminder_form_draft.dart';
import 'package:dailygram/features/reminders/domain/reminder_config.dart';
import 'package:drift/drift.dart' show Variable, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/common.dart' show CommonDatabase;
import 'package:sqlite3/sqlite3.dart' show sqlite3;

void main() {
  late AppDatabase database;
  late DriftHabitRepository habitRepository;
  late DriftPauseRepository pauseRepository;
  late DriftScheduleRepository scheduleRepository;
  late DriftAppSettingsRepository settingsRepository;
  late DriftReminderConfigRepository reminderConfigRepository;
  late HabitTransactionService service;

  final nowUtc = DateTime.utc(2026, 8, 3, 1);
  final today = BusinessDate.parse('2026-08-03');

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    habitRepository = DriftHabitRepository(database);
    pauseRepository = DriftPauseRepository(database);
    scheduleRepository = DriftScheduleRepository(database);
    settingsRepository = DriftAppSettingsRepository(database);
    reminderConfigRepository = DriftReminderConfigRepository(database);
    service = HabitTransactionService(
      database: database,
      settingsRepository: settingsRepository,
      reminderConfigRepository: reminderConfigRepository,
      habitRepository: habitRepository,
      pauseRepository: pauseRepository,
      scheduleRepository: scheduleRepository,
      recordRepository: DriftRecordRepository(database),
      nowUtc: () => nowUtc,
      currentBusinessDate: () => today,
      nextId: _IdQueue(['habit-1', 'schedule-1', 'schedule-2']).next,
    );
  });

  tearDown(() async {
    await database.close();
  });

  test('create stores the habit and its initial schedule atomically', () async {
    await service.createHabit(
      CreateHabitRequest(
        name: 'Read',
        recordType: RecordType.count,
        unit: 'pages',
        targetValueMilli: 10000,
        widgetStepMilli: 1000,
        colorToken: 'blue',
        sortOrder: 0,
        startsOn: today,
        initialSchedule: const WeekdaysScheduleDraft(
          weekdaysMask: 0x1f,
          dailyTargetValueMilli: 10000,
        ),
      ),
    );

    final habit = await habitRepository.getById('habit-1');
    expect(habit?.name, 'Read');
    expect(habit?.createdAtUtc, nowUtc);
    expect(habit?.updatedAtUtc, nowUtc);

    final schedule = await scheduleRepository.resolveEffective(
      habitId: 'habit-1',
      onDate: today,
    );
    expect(schedule.id, 'schedule-1');
    expect(schedule.weekdaysMask, 0x1f);
    expect(schedule.createdAtUtc, nowUtc);
  });

  test(
    'create persists the current follow-up default in the same flow',
    () async {
      await settingsRepository.setFollowUpDefault(
        const FollowUpDefault(enabled: true, intervalMinutes: 120, count: 3),
      );

      await service.createHabit(_createRequest(startsOn: today));

      final config = await reminderConfigRepository.load('habit-1');
      expect(config.enabled, isFalse);
      expect(config.minuteOfDays, isEmpty);
      expect(config.followUpCount, 3);
      expect(config.followUpIntervalMinutes, 120);
    },
  );

  test(
    'create atomically saves explicit reminder times and returns final generation',
    () async {
      final result = await service.createHabit(
        _createRequest(startsOn: today, reminder: _enabledReminderDraft()),
      );

      expect(
        await reminderConfigRepository.load('habit-1'),
        _enabledReminderDraft().toConfig(habitId: 'habit-1'),
      );
      expect(result.shouldRequestNotificationPermission, isTrue);
      expect(result.generation, await _requestedGeneration(database));
      expect(result.generation, greaterThan(0));
      expect(result.habitId, 'habit-1');
      expect(result.scheduleEffectiveFrom, today);
    },
  );

  test('reminder time SQL failure rolls habit and schedule back', () async {
    await database.customStatement('''
      CREATE TRIGGER fail_new_habit_reminder_time
      BEFORE INSERT ON habit_reminder_times
      BEGIN
        SELECT RAISE(ABORT, 'forced reminder time failure');
      END
    ''');

    await expectLater(
      service.createHabit(
        _createRequest(startsOn: today, reminder: _enabledReminderDraft()),
      ),
      throwsA(isA<StorageFailure>()),
    );

    expect(await _countRows(database, 'habits'), 0);
    expect(await _countRows(database, 'habit_schedule_versions'), 0);
    expect(await _countRows(database, 'habit_reminder_configs'), 0);
    expect(await _countRows(database, 'habit_reminder_times'), 0);
  });

  test(
    'edit saves its explicit reminder without reapplying global defaults',
    () async {
      await service.createHabit(_createRequest(startsOn: today));
      await settingsRepository.setFollowUpDefault(
        const FollowUpDefault(enabled: true, intervalMinutes: 120, count: 3),
      );
      final reminder = _enabledReminderDraft();

      final result = await service.editHabit(
        EditHabitRequest(
          details: const EditHabitDetailsRequest(
            habitId: 'habit-1',
            name: 'Read more',
            unit: 'pages',
            widgetStepMilli: 1000,
            colorToken: 'green',
          ),
          reminder: reminder,
        ),
      );

      expect(
        await reminderConfigRepository.load('habit-1'),
        reminder.toConfig(habitId: 'habit-1'),
      );
      expect(result.shouldRequestNotificationPermission, isTrue);
      expect(result.generation, await _requestedGeneration(database));
      expect(result.habitId, 'habit-1');
      expect(result.scheduleEffectiveFrom, isNull);
    },
  );

  test('controller returns committed reminder metadata', () async {
    final controller = HabitManagementController(
      HabitTransactionCommands(service),
      (_) {},
    );
    final draft = HabitFormDraft.defaults(
      recordType: RecordType.count,
      unit: 'pages',
      startsOn: today,
    ).copyWith(name: 'Read', reminder: _enabledReminderDraft());

    final result = await controller.createWithReminderResult(
      draft,
      sortOrder: 0,
    );

    expect(result.status, HabitManagementWriteResult.success);
    expect(result.metadata?.shouldRequestNotificationPermission, isTrue);
    expect(result.metadata?.generation, await _requestedGeneration(database));
    expect(
      (controller.state as HabitManagementSuccess).reminderWriteMetadata,
      same(result.metadata),
    );
    expect((await reminderConfigRepository.load('habit-1')).enabled, isTrue);
  });

  test(
    'recordToday returns only after reminder invalidation is committed',
    () async {
      await service.createHabit(_createRequest(startsOn: today));
      await database.customStatement(
        '''
          INSERT INTO scheduled_notifications
            (id, owner_type, owner_id, source_time_id, business_date,
             fire_at_utc, expires_at_utc, kind, sequence, status,
             schedule_revision, terminal_reason, scheduled_mode,
             payload_version, payload, updated_at_utc)
          VALUES ('service-trigger-plan', 'habit', 'habit-1', 'time-1', ?,
                  ?, ?, 'primary', 0, 'scheduled', 1, NULL, 'ordinary',
                  1, '{}', 1)
        ''',
        [
          today.toString(),
          DateTime.utc(2035, 1, 1).millisecondsSinceEpoch,
          DateTime.utc(2035, 1, 1, 1).millisecondsSinceEpoch,
        ],
      );
      final generationBefore = await database
          .customSelect(
            'SELECT requested_generation FROM reminder_runtime_state '
            'WHERE singleton_id = 1',
          )
          .map((row) => row.read<int>('requested_generation'))
          .getSingle();

      final commit = await service.recordTodayWithProjection(
        _todaySetRequest('habit-1', valueMilli: 10000),
      );
      final result = commit.writeResult!;

      expect(result.record?.isComplete, isTrue);
      expect(commit.businessDate, today);
      expect(commit.scheduleKind, ScheduleKind.weekdays);
      expect(
        await database
            .customSelect(
              "SELECT status FROM scheduled_notifications WHERE id = 'service-trigger-plan'",
            )
            .map((row) => row.read<String>('status'))
            .getSingle(),
        'cancel_pending',
      );
      expect(
        await database
            .customSelect(
              'SELECT requested_generation FROM reminder_runtime_state '
              'WHERE singleton_id = 1',
            )
            .map((row) => row.read<int>('requested_generation'))
            .getSingle(),
        generationBefore + 1,
      );
    },
  );

  test(
    'create maps a background settings read failure before starting writes',
    () async {
      final temporaryDirectory = await Directory.systemTemp.createTemp(
        'dailygram-create-settings-read-',
      );
      final databaseFile = File('${temporaryDirectory.path}/dailygram.sqlite');
      final previousWarningSetting =
          driftRuntimeOptions.dontWarnAboutMultipleDatabases;
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final bootstrap = AppDatabase(
        NativeDatabase(databaseFile, setup: configureNativeDatabase),
      );
      await bootstrap.customSelect('SELECT 1').getSingle();
      await bootstrap.customStatement('DROP TABLE app_settings');
      await bootstrap.close();

      final backgroundDatabase = AppDatabase(
        NativeDatabase.createInBackground(
          databaseFile,
          setup: configureNativeDatabase,
        ),
      );
      final backgroundService = HabitTransactionService(
        database: backgroundDatabase,
        settingsRepository: DriftAppSettingsRepository(backgroundDatabase),
        reminderConfigRepository: DriftReminderConfigRepository(
          backgroundDatabase,
        ),
        habitRepository: DriftHabitRepository(backgroundDatabase),
        pauseRepository: DriftPauseRepository(backgroundDatabase),
        scheduleRepository: DriftScheduleRepository(backgroundDatabase),
        recordRepository: DriftRecordRepository(backgroundDatabase),
        nowUtc: () => nowUtc,
        currentBusinessDate: () => today,
        nextId: _IdQueue(['habit-1', 'schedule-1']).next,
      );
      try {
        await expectLater(
          backgroundService.createHabit(_createRequest(startsOn: today)),
          throwsA(
            isA<StorageFailure>().having(
              (failure) => failure.code,
              'code',
              'settings_read_failed',
            ),
          ),
        );
        expect(await _countRows(backgroundDatabase, 'habits'), 0);
      } finally {
        await backgroundDatabase.close();
        if (temporaryDirectory.existsSync()) {
          await temporaryDirectory.delete(recursive: true);
        }
        driftRuntimeOptions.dontWarnAboutMultipleDatabases =
            previousWarningSetting;
      }
    },
  );

  test('reminder seed failure rolls the habit and schedule back', () async {
    await database.customStatement('''
      CREATE TRIGGER fail_new_habit_reminder_seed
      BEFORE INSERT ON habit_reminder_configs
      BEGIN
        SELECT RAISE(ABORT, 'forced reminder seed failure');
      END
    ''');

    await expectLater(
      service.createHabit(_createRequest(startsOn: today)),
      throwsA(isA<StorageFailure>()),
    );

    expect(await _countRows(database, 'habits'), 0);
    expect(await _countRows(database, 'habit_schedule_versions'), 0);
    expect(await _countRows(database, 'habit_reminder_configs'), 0);
  });

  test('editing a habit never reapplies the global reminder seed', () async {
    await settingsRepository.setFollowUpDefault(
      const FollowUpDefault(enabled: true, intervalMinutes: 120, count: 3),
    );
    await service.createHabit(_createRequest(startsOn: today));
    final editedResult = ReminderConfig.create(
      habitId: 'habit-1',
      enabled: true,
      minuteOfDays: const [480],
      followUpCount: 1,
      followUpIntervalMinutes: 10,
    );
    final edited = (editedResult as ReminderConfigSuccess).value;
    await reminderConfigRepository.save(edited);
    await settingsRepository.setFollowUpDefault(
      const FollowUpDefault(enabled: true, intervalMinutes: 60, count: 2),
    );

    await service.editHabitDetails(
      const EditHabitDetailsRequest(
        habitId: 'habit-1',
        name: 'Read more',
        unit: 'pages',
        widgetStepMilli: 1000,
        colorToken: 'green',
      ),
    );

    expect(await reminderConfigRepository.load('habit-1'), edited);
  });

  test(
    'create stores a weekly quota from its week Monday without moving startsOn',
    () async {
      final startsOn = BusinessDate.parse('2026-08-05');

      await service.createHabit(
        CreateHabitRequest(
          name: 'Exercise',
          recordType: RecordType.duration,
          unit: 'minutes',
          targetValueMilli: 30000,
          widgetStepMilli: 5000,
          colorToken: 'orange',
          sortOrder: 0,
          startsOn: startsOn,
          initialSchedule: const WeeklyQuotaScheduleDraft(
            weeklyTargetDays: 3,
            dailyTargetValueMilli: 30000,
          ),
        ),
      );

      final habit = await habitRepository.getById('habit-1');
      expect(habit?.startsOn, startsOn);
      final schedule = await scheduleRepository.resolveEffective(
        habitId: 'habit-1',
        onDate: startsOn,
      );
      expect(schedule.kind, ScheduleKind.weeklyQuota);
      expect(schedule.weekdaysMask, 0);
      expect(schedule.weeklyTargetDays, 3);
      expect(schedule.dailyTargetValueMilli, 30000);
      expect(schedule.effectiveFrom, BusinessDate.parse('2026-08-03'));
    },
  );

  test(
    'today set writes the current business date with schedule context',
    () async {
      await service.createHabit(_createRequest(startsOn: today));

      await service.recordToday(
        const TodayRecordRequest(
          habitId: 'habit-1',
          timezoneId: 'Asia/Shanghai',
          utcOffsetMinutes: 480,
          writeSource: WriteSource.app,
          action: TodaySetValue(valueMilli: 10000),
        ),
      );

      final records = await DriftRecordRepository(database).listInRange(
        habitId: 'habit-1',
        fromInclusive: today,
        toInclusive: today,
      );
      expect(records, hasLength(1));
      expect(records.single.businessDate, today);
      expect(records.single.valueMilli, 10000);
      expect(records.single.isComplete, isTrue);
      expect(records.single.timezoneId, 'Asia/Shanghai');
      expect(records.single.utcOffsetMinutes, 480);
      expect(records.single.updatedAtUtc, nowUtc);
      expect(records.single.writeSource, WriteSource.app);
    },
  );

  test('today rejects paused and archived habit statuses', () async {
    for (final status in [HabitStatus.paused, HabitStatus.archived]) {
      final habit = _habit(
        id: 'today-${status.databaseCode}',
        startsOn: today,
      ).copyWith(status: status);
      await habitRepository.create(
        habit_repository.CreateHabitCommand(habit: habit),
      );
      await scheduleRepository.create(
        schedule_repository.CreateScheduleCommand(
          schedule: _schedule(
            id: 'schedule-${status.databaseCode}',
            habitId: habit.id,
            effectiveFrom: today,
          ),
        ),
      );

      await expectLater(
        service.recordToday(_todaySetRequest(habit.id)),
        throwsA(isA<ConflictFailure>()),
        reason: status.databaseCode,
      );
    }

    expect(await _countRows(database, 'habit_records'), 0);
  });

  test('today rejects an active habit paused on the business date', () async {
    final habit = _habit(id: 'today-paused-date', startsOn: today);
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: habit),
    );
    await scheduleRepository.create(
      schedule_repository.CreateScheduleCommand(
        schedule: _schedule(
          id: 'today-paused-schedule',
          habitId: habit.id,
          effectiveFrom: today,
        ),
      ),
    );
    await pauseRepository.create(
      CreatePauseCommand(
        pause: HabitPause(
          id: 'today-pause',
          habitId: habit.id,
          startsOn: today,
          createdAtUtc: nowUtc,
        ),
      ),
    );

    await expectLater(
      service.recordToday(_todaySetRequest(habit.id)),
      throwsA(isA<ConflictFailure>()),
    );
    expect(await _countRows(database, 'habit_records'), 0);
  });

  test('today rejects habits that have not started', () async {
    final habit = _habit(id: 'today-not-started', startsOn: today.addDays(1));
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: habit),
    );
    await scheduleRepository.create(
      schedule_repository.CreateScheduleCommand(
        schedule: _schedule(
          id: 'today-not-started-schedule',
          habitId: habit.id,
          effectiveFrom: today.addDays(1),
        ),
      ),
    );

    await expectLater(
      service.recordToday(_todaySetRequest(habit.id)),
      throwsA(isA<ConflictFailure>()),
    );
    expect(await _countRows(database, 'habit_records'), 0);
  });

  test('today rejects a weekday outside the effective mask', () async {
    final habit = _habit(id: 'today-off-schedule', startsOn: today);
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: habit),
    );
    await scheduleRepository.create(
      schedule_repository.CreateScheduleCommand(
        schedule: HabitScheduleVersion(
          id: 'today-off-schedule-version',
          habitId: habit.id,
          kind: ScheduleKind.weekdays,
          weekdaysMask: 1 << (DateTime.tuesday - 1),
          weeklyTargetDays: 1,
          dailyTargetValueMilli: 10000,
          effectiveFrom: today,
          createdAtUtc: nowUtc,
        ),
      ),
    );

    await expectLater(
      service.recordToday(_todaySetRequest(habit.id)),
      throwsA(isA<ConflictFailure>()),
    );
    expect(await _countRows(database, 'habit_records'), 0);
  });

  test('today rejects missing and duplicate effective schedules', () async {
    final missing = _habit(id: 'today-missing-schedule', startsOn: today);
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: missing),
    );
    await expectLater(
      service.recordToday(_todaySetRequest(missing.id)),
      throwsA(isA<NotFoundFailure>()),
    );

    final duplicate = _habit(id: 'today-duplicate-schedule', startsOn: today);
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: duplicate),
    );
    await _insertRawSchedule(
      database,
      _schedule(
        id: 'today-duplicate-a',
        habitId: duplicate.id,
        effectiveFrom: today,
      ),
    );
    await _insertRawSchedule(
      database,
      _schedule(
        id: 'today-duplicate-b',
        habitId: duplicate.id,
        effectiveFrom: today,
      ),
    );
    await expectLater(
      service.recordToday(_todaySetRequest(duplicate.id)),
      throwsA(isA<ConflictFailure>()),
    );
    expect(await _countRows(database, 'habit_records'), 0);
  });

  test('today weekly quota is required and uses its daily target', () async {
    final habit = _habit(id: 'today-quota', startsOn: today);
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: habit),
    );
    await scheduleRepository.create(
      schedule_repository.CreateScheduleCommand(
        schedule: HabitScheduleVersion(
          id: 'today-quota-schedule',
          habitId: habit.id,
          kind: ScheduleKind.weeklyQuota,
          weekdaysMask: 0,
          weeklyTargetDays: 3,
          dailyTargetValueMilli: 12000,
          effectiveFrom: today,
          createdAtUtc: nowUtc,
        ),
      ),
    );

    await service.recordToday(
      TodayRecordRequest(
        habitId: habit.id,
        timezoneId: 'Asia/Shanghai',
        utcOffsetMinutes: 480,
        writeSource: WriteSource.widget,
        action: const TodaySetValue(valueMilli: 11999),
      ),
    );

    final record = (await DriftRecordRepository(database).listInRange(
      habitId: habit.id,
      fromInclusive: today,
      toInclusive: today,
    )).single;
    expect(record.isComplete, isFalse);
    expect(record.writeSource, WriteSource.widget);
  });

  test('today rejects import writes', () async {
    await service.createHabit(_createRequest(startsOn: today));

    await expectLater(
      service.recordToday(
        const TodayRecordRequest(
          habitId: 'habit-1',
          timezoneId: 'Asia/Shanghai',
          utcOffsetMinutes: 480,
          writeSource: WriteSource.import,
          action: TodaySetValue(valueMilli: 1000),
        ),
      ),
      throwsA(isA<ValidationFailure>()),
    );
    expect(await _countRows(database, 'habit_records'), 0);
  });

  test('historical set keeps an off-schedule record incomplete', () async {
    final saturday = BusinessDate.parse('2026-08-01');
    final habit = _habit(id: 'history-off-schedule', startsOn: saturday);
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: habit),
    );
    await scheduleRepository.create(
      schedule_repository.CreateScheduleCommand(
        schedule: _schedule(
          id: 'history-off-schedule-version',
          habitId: habit.id,
          effectiveFrom: saturday,
        ),
      ),
    );

    await service.recordHistorical(
      _historicalSetRequest(
        habit.id,
        businessDate: saturday,
        valueMilli: 10000,
      ),
    );

    final record = (await DriftRecordRepository(database).listInRange(
      habitId: habit.id,
      fromInclusive: saturday,
      toInclusive: saturday,
    )).single;
    expect(record.valueMilli, 10000);
    expect(record.isComplete, isFalse);
  });

  test('historical set keeps a paused-date record incomplete', () async {
    final past = today.addDays(-1);
    final habit = _habit(id: 'history-paused-date', startsOn: past);
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: habit),
    );
    await scheduleRepository.create(
      schedule_repository.CreateScheduleCommand(
        schedule: _schedule(
          id: 'history-paused-version',
          habitId: habit.id,
          effectiveFrom: past,
        ),
      ),
    );
    await pauseRepository.create(
      CreatePauseCommand(
        pause: HabitPause(
          id: 'history-pause',
          habitId: habit.id,
          startsOn: past,
          endsOn: past,
          createdAtUtc: nowUtc,
        ),
      ),
    );

    await service.recordHistorical(
      _historicalSetRequest(habit.id, businessDate: past, valueMilli: 10000),
    );

    final record = (await DriftRecordRepository(database).listInRange(
      habitId: habit.id,
      fromInclusive: past,
      toInclusive: past,
    )).single;
    expect(record.isComplete, isFalse);
  });

  test('historical set can modify and then zero a record', () async {
    await service.createHabit(_createRequest(startsOn: today));

    for (final value in [1000, 7000, 0]) {
      await service.recordHistorical(
        _historicalSetRequest(
          'habit-1',
          businessDate: today,
          valueMilli: value,
        ),
      );
    }

    final record = (await DriftRecordRepository(database).listInRange(
      habitId: 'habit-1',
      fromInclusive: today,
      toInclusive: today,
    )).single;
    expect(record.valueMilli, 0);
    expect(record.isComplete, isFalse);
  });

  test('historical delete removes the selected aggregate record', () async {
    await service.createHabit(_createRequest(startsOn: today));
    await service.recordHistorical(
      _historicalSetRequest('habit-1', businessDate: today, valueMilli: 1000),
    );

    await service.recordHistorical(
      HistoricalRecordRequest(
        habitId: 'habit-1',
        businessDate: today,
        timezoneId: 'Asia/Shanghai',
        utcOffsetMinutes: 480,
        writeSource: WriteSource.app,
        action: HistoricalDelete(),
      ),
    );

    expect(await _countRows(database, 'habit_records'), 0);
  });

  test('historical delete removes an anomalous pre-schedule record', () async {
    await service.createHabit(_createRequest(startsOn: today));
    final anomalousDate = today.addDays(-1);
    await database.customStatement(
      '''
        INSERT INTO habit_records
          (habit_id, business_date, value_milli, is_complete, timezone_id,
           utc_offset_minutes, created_at_utc, updated_at_utc, write_source)
        VALUES ('habit-1', ?, 1000, 1, 'Asia/Shanghai', 480, 1, 1, 'import')
      ''',
      [anomalousDate.toString()],
    );

    final commit = await service.recordHistoricalWithProjection(
      HistoricalRecordRequest(
        habitId: 'habit-1',
        businessDate: anomalousDate,
        timezoneId: 'Asia/Shanghai',
        utcOffsetMinutes: 480,
        writeSource: WriteSource.app,
        action: HistoricalDelete(),
      ),
    );

    expect(commit.scheduleKind, isNull);
    expect(commit.businessDate, anomalousDate);
    expect(await _countRows(database, 'habit_records'), 0);
  });

  test('historical future date is rejected without writes', () async {
    await service.createHabit(_createRequest(startsOn: today));

    await expectLater(
      service.recordHistorical(
        _historicalSetRequest(
          'habit-1',
          businessDate: today.addDays(1),
          valueMilli: 1000,
        ),
      ),
      throwsA(isA<ValidationFailure>()),
    );
    expect(await _countRows(database, 'habit_records'), 0);
  });

  test(
    'historical import set is allowed with explicit write context',
    () async {
      await service.createHabit(_createRequest(startsOn: today));

      await service.recordHistorical(
        _historicalSetRequest(
          'habit-1',
          businessDate: today,
          valueMilli: 10000,
          writeSource: WriteSource.import,
        ),
      );

      final record = (await DriftRecordRepository(database).listInRange(
        habitId: 'habit-1',
        fromInclusive: today,
        toInclusive: today,
      )).single;
      expect(record.writeSource, WriteSource.import);
      expect(record.timezoneId, 'Asia/Shanghai');
      expect(record.utcOffsetMinutes, 480);
      expect(record.isComplete, isTrue);
    },
  );

  test(
    'historical edit of an unpaused past date allows paused status',
    () async {
      final past = today.addDays(-3);
      final habit = _habit(
        id: 'history-paused-status',
        startsOn: past,
      ).copyWith(status: HabitStatus.paused);
      await habitRepository.create(
        habit_repository.CreateHabitCommand(habit: habit),
      );
      await scheduleRepository.create(
        schedule_repository.CreateScheduleCommand(
          schedule: _schedule(
            id: 'history-paused-status-version',
            habitId: habit.id,
            effectiveFrom: past,
          ),
        ),
      );

      final result = await service.recordHistorical(
        _historicalSetRequest(habit.id, businessDate: past, valueMilli: 10000),
      );

      expect(result?.record?.isComplete, isTrue);
    },
  );

  test('historical allows archived habits and rejects widget writes', () async {
    final archived = _habit(
      id: 'history-archived',
      startsOn: today,
    ).copyWith(status: HabitStatus.archived);
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: archived),
    );
    await scheduleRepository.create(
      schedule_repository.CreateScheduleCommand(
        schedule: _schedule(
          id: 'history-archived-version',
          habitId: archived.id,
          effectiveFrom: today,
        ),
      ),
    );
    final archivedResult = await service.recordHistorical(
      _historicalSetRequest(archived.id, businessDate: today, valueMilli: 1000),
    );
    expect(archivedResult?.record?.valueMilli, 1000);

    await service.createHabit(_createRequest(startsOn: today));
    await expectLater(
      service.recordHistorical(
        HistoricalRecordRequest(
          habitId: 'habit-1',
          businessDate: today,
          timezoneId: 'Asia/Shanghai',
          utcOffsetMinutes: 480,
          writeSource: WriteSource.widget,
          action: HistoricalSetValue(valueMilli: 1000),
        ),
      ),
      throwsA(isA<ValidationFailure>()),
    );
    expect(await _countRows(database, 'habit_records'), 1);
  });

  test('today increment applies each operation id exactly once', () async {
    await service.createHabit(_createRequest(startsOn: today));
    final firstRequest = TodayRecordRequest(
      habitId: 'habit-1',
      timezoneId: 'Asia/Shanghai',
      utcOffsetMinutes: 480,
      writeSource: WriteSource.widget,
      action: const TodayIncrementValue(
        operationId: '00000000-0000-4000-8000-000000000001',
        incrementMilli: 2000,
      ),
    );

    final first = await service.recordToday(firstRequest);
    final replay = await service.recordToday(firstRequest);
    final second = await service.recordToday(
      const TodayRecordRequest(
        habitId: 'habit-1',
        timezoneId: 'Asia/Shanghai',
        utcOffsetMinutes: 480,
        writeSource: WriteSource.widget,
        action: TodayIncrementValue(
          operationId: '00000000-0000-4000-8000-000000000002',
          incrementMilli: 2000,
        ),
      ),
    );

    expect(first.didApply, isTrue);
    expect(first.record?.valueMilli, 2000);
    expect(replay.didApply, isFalse);
    expect(replay.record?.valueMilli, 2000);
    expect(second.didApply, isTrue);
    expect(second.record?.valueMilli, 4000);
    expect(await _countRows(database, 'habit_record_operations'), 2);
  });

  test('today toggle replay does not toggle a boolean record twice', () async {
    final habit = _booleanHabit(id: 'today-toggle', startsOn: today);
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: habit),
    );
    await scheduleRepository.create(
      schedule_repository.CreateScheduleCommand(
        schedule: HabitScheduleVersion(
          id: 'today-toggle-schedule',
          habitId: habit.id,
          kind: ScheduleKind.weekdays,
          weekdaysMask: 0x1f,
          weeklyTargetDays: 5,
          dailyTargetValueMilli: 5000,
          effectiveFrom: today,
          createdAtUtc: nowUtc,
        ),
      ),
    );
    const operationId = '00000000-0000-4000-8000-000000000003';
    final request = TodayRecordRequest(
      habitId: habit.id,
      timezoneId: 'Asia/Shanghai',
      utcOffsetMinutes: 480,
      writeSource: WriteSource.app,
      action: const TodayToggleValue(operationId: operationId),
    );

    final first = await service.recordToday(request);
    final replay = await service.recordToday(request);
    final second = await service.recordToday(
      TodayRecordRequest(
        habitId: habit.id,
        timezoneId: 'Asia/Shanghai',
        utcOffsetMinutes: 480,
        writeSource: WriteSource.app,
        action: const TodayToggleValue(
          operationId: '00000000-0000-4000-8000-000000000004',
        ),
      ),
    );

    expect(first.record?.valueMilli, booleanCompletionValueMilli);
    expect(first.record?.isComplete, isTrue);
    expect(replay.didApply, isFalse);
    expect(replay.record?.valueMilli, booleanCompletionValueMilli);
    expect(second.record?.valueMilli, 0);
    expect(second.record?.isComplete, isFalse);
  });

  test('set is naturally idempotent without operation receipts', () async {
    await service.createHabit(_createRequest(startsOn: today));
    final request = _historicalSetRequest(
      'habit-1',
      businessDate: today,
      valueMilli: 7000,
    );

    await service.recordHistorical(request);
    await service.recordHistorical(request);

    expect(await _countRows(database, 'habit_records'), 1);
    expect(await _countRows(database, 'habit_record_operations'), 0);
    final record = (await DriftRecordRepository(database).listInRange(
      habitId: 'habit-1',
      fromInclusive: today,
      toInclusive: today,
    )).single;
    expect(record.valueMilli, 7000);
  });

  test('historical increment persists off-schedule but incomplete', () async {
    final saturday = BusinessDate.parse('2026-08-01');
    final habit = _habit(id: 'history-increment', startsOn: saturday);
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: habit),
    );
    await scheduleRepository.create(
      schedule_repository.CreateScheduleCommand(
        schedule: _schedule(
          id: 'history-increment-schedule',
          habitId: habit.id,
          effectiveFrom: saturday,
        ),
      ),
    );

    final result = await service.recordHistorical(
      HistoricalRecordRequest(
        habitId: habit.id,
        businessDate: saturday,
        timezoneId: 'Asia/Shanghai',
        utcOffsetMinutes: 480,
        writeSource: WriteSource.app,
        action: const HistoricalIncrementValue(
          operationId: '00000000-0000-4000-8000-000000000005',
          incrementMilli: 10000,
        ),
      ),
    );

    expect(result?.record?.valueMilli, 10000);
    expect(result?.record?.isComplete, isFalse);
  });

  test('operation id reuse with different payload changes nothing', () async {
    await service.createHabit(_createRequest(startsOn: today));
    const operationId = '00000000-0000-4000-8000-000000000006';
    await service.recordToday(
      const TodayRecordRequest(
        habitId: 'habit-1',
        timezoneId: 'Asia/Shanghai',
        utcOffsetMinutes: 480,
        writeSource: WriteSource.app,
        action: TodayIncrementValue(
          operationId: operationId,
          incrementMilli: 1000,
        ),
      ),
    );

    await expectLater(
      service.recordToday(
        const TodayRecordRequest(
          habitId: 'habit-1',
          timezoneId: 'Asia/Shanghai',
          utcOffsetMinutes: 480,
          writeSource: WriteSource.app,
          action: TodayIncrementValue(
            operationId: operationId,
            incrementMilli: 2000,
          ),
        ),
      ),
      throwsA(isA<ConflictFailure>()),
    );

    final record = (await DriftRecordRepository(database).listInRange(
      habitId: 'habit-1',
      fromInclusive: today,
      toInclusive: today,
    )).single;
    expect(record.valueMilli, 1000);
    expect(await _countRows(database, 'habit_record_operations'), 1);
  });

  test(
    'failed operation rolls back receipt and record before mapping once',
    () async {
      await service.createHabit(_createRequest(startsOn: today));
      await service.recordToday(_todaySetRequest('habit-1', valueMilli: 1000));
      await _installFailRecordUpdateTrigger(database);
      var mapperCalls = 0;
      service = HabitTransactionService(
        database: database,
        settingsRepository: settingsRepository,
        reminderConfigRepository: reminderConfigRepository,
        habitRepository: habitRepository,
        pauseRepository: pauseRepository,
        scheduleRepository: scheduleRepository,
        recordRepository: DriftRecordRepository(database),
        nowUtc: () => nowUtc,
        currentBusinessDate: () => today,
        nextId: _IdQueue(const []).next,
        failureMapper: (failure) async {
          mapperCalls++;
          expect(await _countRows(database, 'habit_record_operations'), 0);
          final record = (await DriftRecordRepository(database).listInRange(
            habitId: 'habit-1',
            fromInclusive: today,
            toInclusive: today,
          )).single;
          expect(record.valueMilli, 1000);
          return mapTransactionFailure(failure);
        },
      );

      await expectLater(
        service.recordToday(
          const TodayRecordRequest(
            habitId: 'habit-1',
            timezoneId: 'Asia/Shanghai',
            utcOffsetMinutes: 480,
            writeSource: WriteSource.app,
            action: TodayIncrementValue(
              operationId: '00000000-0000-4000-8000-000000000007',
              incrementMilli: 1000,
            ),
          ),
        ),
        throwsA(isA<StorageFailure>()),
      );
      expect(mapperCalls, 1);
    },
  );

  test('increment and toggle reject malformed operation ids', () async {
    await service.createHabit(_createRequest(startsOn: today));

    for (final action in <TodayRecordAction>[
      const TodayIncrementValue(operationId: 'not-a-uuid', incrementMilli: 1),
      const TodayToggleValue(operationId: ''),
    ]) {
      await expectLater(
        service.recordToday(
          TodayRecordRequest(
            habitId: 'habit-1',
            timezoneId: 'Asia/Shanghai',
            utcOffsetMinutes: 480,
            writeSource: WriteSource.app,
            action: action,
          ),
        ),
        throwsA(isA<ValidationFailure>()),
      );
    }
    expect(await _countRows(database, 'habit_record_operations'), 0);
    expect(await _countRows(database, 'habit_records'), 0);
  });

  test('today rejects operations incompatible with the record type', () async {
    final countHabit = _habit(id: 'count-action', startsOn: today);
    final booleanHabit = _booleanHabit(id: 'boolean-action', startsOn: today);
    for (final habit in [countHabit, booleanHabit]) {
      await habitRepository.create(
        habit_repository.CreateHabitCommand(habit: habit),
      );
      await scheduleRepository.create(
        schedule_repository.CreateScheduleCommand(
          schedule: _schedule(
            id: '${habit.id}-schedule',
            habitId: habit.id,
            effectiveFrom: today,
          ),
        ),
      );
    }

    await expectLater(
      service.recordToday(
        TodayRecordRequest(
          habitId: countHabit.id,
          timezoneId: 'Asia/Shanghai',
          utcOffsetMinutes: 480,
          writeSource: WriteSource.app,
          action: const TodayToggleValue(
            operationId: '00000000-0000-4000-8000-000000000008',
          ),
        ),
      ),
      throwsA(isA<ValidationFailure>()),
    );
    await expectLater(
      service.recordToday(
        TodayRecordRequest(
          habitId: booleanHabit.id,
          timezoneId: 'Asia/Shanghai',
          utcOffsetMinutes: 480,
          writeSource: WriteSource.app,
          action: const TodayIncrementValue(
            operationId: '00000000-0000-4000-8000-000000000009',
            incrementMilli: 1000,
          ),
        ),
      ),
      throwsA(isA<ValidationFailure>()),
    );
    expect(await _countRows(database, 'habit_record_operations'), 0);
    expect(await _countRows(database, 'habit_records'), 0);
  });

  test('create rolls back the habit when the schedule write fails', () async {
    final existingHabit = _habit(id: 'habit-existing', startsOn: today);
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: existingHabit),
    );
    await scheduleRepository.create(
      schedule_repository.CreateScheduleCommand(
        schedule: _schedule(
          id: 'schedule-1',
          habitId: existingHabit.id,
          effectiveFrom: today,
        ),
      ),
    );

    await expectLater(
      service.createHabit(_createRequest(startsOn: today)),
      throwsA(isA<ConflictFailure>()),
    );

    expect(await habitRepository.getById('habit-1'), isNull);
    expect(
      await _countRows(
        database,
        'habit_schedule_versions',
        where: "habit_id = 'habit-1'",
      ),
      0,
    );
    expect(
      await scheduleRepository.resolveEffective(
        habitId: existingHabit.id,
        onDate: today,
      ),
      _schedule(
        id: 'schedule-1',
        habitId: existingHabit.id,
        effectiveFrom: today,
      ),
    );
  });

  test('create rejects invalid weekday masks without leaving rows', () async {
    for (final (index, mask) in [-1, 0, 128].indexed) {
      final habitId = 'habit-invalid-mask-$index';
      service = HabitTransactionService(
        database: database,
        settingsRepository: settingsRepository,
        reminderConfigRepository: reminderConfigRepository,
        habitRepository: habitRepository,
        pauseRepository: pauseRepository,
        scheduleRepository: scheduleRepository,
        recordRepository: DriftRecordRepository(database),
        nowUtc: () => nowUtc,
        currentBusinessDate: () => today,
        nextId: _IdQueue([habitId, 'schedule-invalid-mask-$index']).next,
      );

      await expectLater(
        service.createHabit(
          _createRequest(startsOn: today, weekdaysMask: mask),
        ),
        throwsA(isA<ValidationFailure>()),
        reason: 'mask $mask',
      );
      expect(await habitRepository.getById(habitId), isNull);
      expect(
        await _countRows(
          database,
          'habit_schedule_versions',
          where: "habit_id = '$habitId'",
        ),
        0,
      );
    }
  });

  test(
    'edit details updates only the habit and preserves schedule history',
    () async {
      await service.createHabit(_createRequest(startsOn: today));
      final scheduleBefore = await scheduleRepository.resolveEffective(
        habitId: 'habit-1',
        onDate: today,
      );
      final scheduleCountBefore = await _countRows(
        database,
        'habit_schedule_versions',
      );
      final editedAt = DateTime.utc(2026, 8, 3, 2);
      service = HabitTransactionService(
        database: database,
        settingsRepository: settingsRepository,
        reminderConfigRepository: reminderConfigRepository,
        habitRepository: habitRepository,
        pauseRepository: pauseRepository,
        scheduleRepository: scheduleRepository,
        recordRepository: DriftRecordRepository(database),
        nowUtc: () => editedAt,
        currentBusinessDate: () => today,
        nextId: _IdQueue(const []).next,
      );

      await service.editHabitDetails(
        const EditHabitDetailsRequest(
          habitId: 'habit-1',
          name: 'Read deeply',
          unit: 'chapters',
          widgetStepMilli: 2000,
          colorToken: 'violet',
        ),
      );

      final edited = await habitRepository.getById('habit-1');
      expect(edited?.name, 'Read deeply');
      expect(edited?.unit, 'chapters');
      expect(edited?.widgetStepMilli, 2000);
      expect(edited?.colorToken, 'violet');
      expect(edited?.recordType, RecordType.count);
      expect(edited?.targetValueMilli, 10000);
      expect(edited?.updatedAtUtc, editedAt);
      expect(
        await scheduleRepository.resolveEffective(
          habitId: 'habit-1',
          onDate: today,
        ),
        scheduleBefore,
      );
      expect(
        await _countRows(database, 'habit_schedule_versions'),
        scheduleCountBefore,
      );
    },
  );

  test(
    'combined edit rolls back details when schedule replacement fails',
    () async {
      await service.createHabit(_createRequest(startsOn: today));
      final habitBefore = await habitRepository.getById('habit-1');
      final scheduleBefore = await scheduleRepository.resolveEffective(
        habitId: 'habit-1',
        onDate: today,
      );
      await database.customStatement('''
      CREATE TRIGGER fail_combined_edit_schedule
      BEFORE INSERT ON habit_schedule_versions
      WHEN NEW.id = 'schedule-2'
      BEGIN
        SELECT RAISE(ABORT, 'forced combined edit failure');
      END
    ''');

      await expectLater(
        service.editHabit(
          EditHabitRequest(
            details: const EditHabitDetailsRequest(
              habitId: 'habit-1',
              name: 'Changed name',
              unit: 'chapters',
              widgetStepMilli: 2000,
              colorToken: 'violet',
            ),
            scheduleReplacement: ReplaceWeekdaysScheduleRequest(
              habitId: 'habit-1',
              effectiveFrom: today.addDays(1),
              weekdaysMask: 0x15,
              dailyTargetValueMilli: 12000,
            ),
          ),
        ),
        throwsA(isA<StorageFailure>()),
      );

      expect(await habitRepository.getById('habit-1'), habitBefore);
      expect(
        await scheduleRepository.resolveEffective(
          habitId: 'habit-1',
          onDate: today,
        ),
        scheduleBefore,
      );
      expect(await _countRows(database, 'habit_schedule_versions'), 1);
    },
  );

  test('weekdays replacement starts on the requested future date', () async {
    await service.createHabit(_createRequest(startsOn: today));
    final effectiveFrom = BusinessDate.parse('2026-08-06');

    await service.replaceWeekdaysSchedule(
      ReplaceWeekdaysScheduleRequest(
        habitId: 'habit-1',
        effectiveFrom: effectiveFrom,
        weekdaysMask: 0x15,
        dailyTargetValueMilli: 12000,
      ),
    );

    final before = await scheduleRepository.resolveEffective(
      habitId: 'habit-1',
      onDate: BusinessDate.parse('2026-08-05'),
    );
    expect(before.id, 'schedule-1');
    expect(before.effectiveUntil, effectiveFrom);

    final replacement = await scheduleRepository.resolveEffective(
      habitId: 'habit-1',
      onDate: effectiveFrom,
    );
    expect(replacement.id, 'schedule-2');
    expect(replacement.effectiveFrom, effectiveFrom);
    expect(replacement.weekdaysMask, 0x15);
    expect(replacement.weeklyTargetDays, 3);
    expect(replacement.dailyTargetValueMilli, 12000);
  });

  test(
    'future habit weekdays replacement cannot precede habit startsOn',
    () async {
      final startsOn = BusinessDate.parse('2026-08-10');
      await service.createHabit(_createRequest(startsOn: startsOn));

      await expectLater(
        service.replaceWeekdaysSchedule(
          ReplaceWeekdaysScheduleRequest(
            habitId: 'habit-1',
            effectiveFrom: today.addDays(1),
            weekdaysMask: 0x15,
            dailyTargetValueMilli: 12000,
          ),
        ),
        throwsA(isA<ValidationFailure>()),
      );

      expect(
        (await scheduleRepository.resolveEffective(
          habitId: 'habit-1',
          onDate: startsOn,
        )).id,
        'schedule-1',
      );
    },
  );

  test(
    'future habit weekdays replacement can start at habit startsOn',
    () async {
      final startsOn = BusinessDate.parse('2026-08-10');
      await service.createHabit(_createRequest(startsOn: startsOn));

      await service.replaceWeekdaysSchedule(
        ReplaceWeekdaysScheduleRequest(
          habitId: 'habit-1',
          effectiveFrom: startsOn,
          weekdaysMask: 0x15,
          dailyTargetValueMilli: 12000,
        ),
      );

      expect(
        (await scheduleRepository.resolveEffective(
          habitId: 'habit-1',
          onDate: startsOn,
        )).id,
        'schedule-2',
      );
    },
  );

  test(
    'weekdays replacement can revise the same future boundary twice',
    () async {
      service = HabitTransactionService(
        database: database,
        settingsRepository: settingsRepository,
        reminderConfigRepository: reminderConfigRepository,
        habitRepository: habitRepository,
        pauseRepository: pauseRepository,
        scheduleRepository: scheduleRepository,
        recordRepository: DriftRecordRepository(database),
        nowUtc: () => nowUtc,
        currentBusinessDate: () => today,
        nextId: _IdQueue([
          'habit-1',
          'schedule-1',
          'schedule-2',
          'schedule-3',
        ]).next,
      );
      await service.createHabit(_createRequest(startsOn: today));
      final effectiveFrom = BusinessDate.parse('2026-08-06');

      await service.replaceWeekdaysSchedule(
        ReplaceWeekdaysScheduleRequest(
          habitId: 'habit-1',
          effectiveFrom: effectiveFrom,
          weekdaysMask: 0x15,
          dailyTargetValueMilli: 12000,
        ),
      );
      await service.replaceWeekdaysSchedule(
        ReplaceWeekdaysScheduleRequest(
          habitId: 'habit-1',
          effectiveFrom: effectiveFrom,
          weekdaysMask: 0x2a,
          dailyTargetValueMilli: 14000,
        ),
      );

      final historical = await scheduleRepository.resolveEffective(
        habitId: 'habit-1',
        onDate: effectiveFrom.addDays(-1),
      );
      expect(historical.id, 'schedule-1');
      expect(historical.effectiveUntil, effectiveFrom);
      final revised = await scheduleRepository.resolveEffective(
        habitId: 'habit-1',
        onDate: effectiveFrom,
      );
      expect(revised.id, 'schedule-3');
      expect(revised.weekdaysMask, 0x2a);
      expect(revised.weeklyTargetDays, 3);
      expect(revised.dailyTargetValueMilli, 14000);
      expect(
        await _countRows(
          database,
          'habit_schedule_versions',
          where: "habit_id = 'habit-1'",
        ),
        2,
      );
      expect(
        await _countRows(
          database,
          'habit_schedule_versions',
          where: "id = 'schedule-2'",
        ),
        0,
      );
    },
  );

  test('weekdays replacement rejects today and past boundaries', () async {
    await service.createHabit(_createRequest(startsOn: today));
    final original = await scheduleRepository.resolveEffective(
      habitId: 'habit-1',
      onDate: today,
    );
    final scheduleCountBefore = await _countRows(
      database,
      'habit_schedule_versions',
    );

    for (final effectiveFrom in [today, today.addDays(-1)]) {
      await expectLater(
        service.replaceWeekdaysSchedule(
          ReplaceWeekdaysScheduleRequest(
            habitId: 'habit-1',
            effectiveFrom: effectiveFrom,
            weekdaysMask: 0x15,
            dailyTargetValueMilli: 12000,
          ),
        ),
        throwsA(isA<ValidationFailure>()),
        reason: effectiveFrom.toString(),
      );
      expect(
        await scheduleRepository.resolveEffective(
          habitId: 'habit-1',
          onDate: today,
        ),
        original,
      );
      expect(
        await _countRows(database, 'habit_schedule_versions'),
        scheduleCountBefore,
      );
    }
  });

  test(
    'weekdays replacement rejects invalid masks without changing history',
    () async {
      await service.createHabit(_createRequest(startsOn: today));
      final original = await scheduleRepository.resolveEffective(
        habitId: 'habit-1',
        onDate: today,
      );
      final effectiveFrom = BusinessDate.parse('2026-08-06');

      for (final (index, mask) in [-1, 0, 128].indexed) {
        service = HabitTransactionService(
          database: database,
          settingsRepository: settingsRepository,
          reminderConfigRepository: reminderConfigRepository,
          habitRepository: habitRepository,
          pauseRepository: pauseRepository,
          scheduleRepository: scheduleRepository,
          recordRepository: DriftRecordRepository(database),
          nowUtc: () => nowUtc,
          currentBusinessDate: () => today,
          nextId: _IdQueue(['replacement-invalid-mask-$index']).next,
        );

        await expectLater(
          service.replaceWeekdaysSchedule(
            ReplaceWeekdaysScheduleRequest(
              habitId: 'habit-1',
              effectiveFrom: effectiveFrom,
              weekdaysMask: mask,
              dailyTargetValueMilli: 12000,
            ),
          ),
          throwsA(isA<ValidationFailure>()),
          reason: 'mask $mask',
        );
        expect(
          await scheduleRepository.resolveEffective(
            habitId: 'habit-1',
            onDate: today,
          ),
          original,
        );
        expect(await _countRows(database, 'habit_schedule_versions'), 1);
      }
    },
  );

  test('weekdays to quota waits for next Monday without records', () async {
    await service.createHabit(
      _createRequest(startsOn: BusinessDate.parse('2026-07-27')),
    );

    await service.replaceWeeklyQuotaSchedule(
      const ReplaceWeeklyQuotaScheduleRequest(
        habitId: 'habit-1',
        weeklyTargetDays: 4,
        dailyTargetValueMilli: 12000,
      ),
    );

    final nextMonday = today.addDays(7);
    final replacement = await scheduleRepository.resolveEffective(
      habitId: 'habit-1',
      onDate: nextMonday,
    );
    expect(replacement.id, 'schedule-2');
    expect(replacement.kind, ScheduleKind.weeklyQuota);
    expect(replacement.effectiveFrom, nextMonday);
  });

  test(
    'future weekly quota habit replaces its initial quota at the same boundary',
    () async {
      final startsOn = BusinessDate.parse('2026-09-16');
      await service.createHabit(
        _createRequest(startsOn: startsOn, weeklyTargetDays: 3),
      );

      await service.replaceWeeklyQuotaSchedule(
        const ReplaceWeeklyQuotaScheduleRequest(
          habitId: 'habit-1',
          weeklyTargetDays: 4,
          dailyTargetValueMilli: 12000,
        ),
      );

      final boundary = BusinessDate.parse('2026-09-14');
      final replacement = await scheduleRepository.resolveEffective(
        habitId: 'habit-1',
        onDate: boundary,
      );
      expect(replacement.id, 'schedule-2');
      expect(replacement.effectiveFrom, boundary);
      expect(replacement.weeklyTargetDays, 4);
    },
  );

  test('quota to quota keeps record-free Monday optimization', () async {
    await service.createHabit(
      _createRequest(
        startsOn: BusinessDate.parse('2026-07-27'),
        weeklyTargetDays: 3,
      ),
    );

    await service.replaceWeeklyQuotaSchedule(
      const ReplaceWeeklyQuotaScheduleRequest(
        habitId: 'habit-1',
        weeklyTargetDays: 4,
        dailyTargetValueMilli: 12000,
      ),
    );

    final replacement = await scheduleRepository.resolveEffective(
      habitId: 'habit-1',
      onDate: today,
    );
    expect(replacement.id, 'schedule-2');
    expect(replacement.kind, ScheduleKind.weeklyQuota);
    expect(replacement.effectiveFrom, today);
  });

  test('quota to weekdays requires the next Monday boundary', () async {
    await service.createHabit(
      _createRequest(
        startsOn: BusinessDate.parse('2026-07-27'),
        weeklyTargetDays: 3,
      ),
    );
    final nextMonday = today.addDays(7);

    await expectLater(
      service.replaceWeekdaysSchedule(
        ReplaceWeekdaysScheduleRequest(
          habitId: 'habit-1',
          effectiveFrom: today.addDays(1),
          weekdaysMask: 0x1f,
          dailyTargetValueMilli: 12000,
        ),
      ),
      throwsA(isA<ValidationFailure>()),
    );

    await service.replaceWeekdaysSchedule(
      ReplaceWeekdaysScheduleRequest(
        habitId: 'habit-1',
        effectiveFrom: nextMonday,
        weekdaysMask: 0x1f,
        dailyTargetValueMilli: 12000,
      ),
    );
    final replacement = await scheduleRepository.resolveEffective(
      habitId: 'habit-1',
      onDate: nextMonday,
    );
    expect(replacement.id, 'schedule-2');
    expect(replacement.kind, ScheduleKind.weekdays);
    expect(replacement.effectiveFrom, nextMonday);
  });

  test('future quota to weekdays uses the initial quota boundary', () async {
    final startsOn = BusinessDate.parse('2026-09-16');
    final boundary = BusinessDate.parse('2026-09-14');
    await service.createHabit(
      _createRequest(startsOn: startsOn, weeklyTargetDays: 3),
    );

    await expectLater(
      service.replaceWeekdaysSchedule(
        ReplaceWeekdaysScheduleRequest(
          habitId: 'habit-1',
          effectiveFrom: today.addDays(7),
          weekdaysMask: 0x1f,
          dailyTargetValueMilli: 12000,
        ),
      ),
      throwsA(isA<ValidationFailure>()),
    );
    await service.replaceWeekdaysSchedule(
      ReplaceWeekdaysScheduleRequest(
        habitId: 'habit-1',
        effectiveFrom: boundary,
        weekdaysMask: 0x1f,
        dailyTargetValueMilli: 12000,
      ),
    );

    final replacement = await scheduleRepository.resolveEffective(
      habitId: 'habit-1',
      onDate: boundary,
    );
    expect(replacement.id, 'schedule-2');
    expect(replacement.kind, ScheduleKind.weekdays);
    expect(replacement.effectiveFrom, boundary);
  });

  test(
    'future weekdays habit switching to quota starts on first Monday on or after startsOn',
    () async {
      final startsOn = BusinessDate.parse('2026-08-12');
      await service.createHabit(_createRequest(startsOn: startsOn));

      await service.replaceWeeklyQuotaSchedule(
        const ReplaceWeeklyQuotaScheduleRequest(
          habitId: 'habit-1',
          weeklyTargetDays: 4,
          dailyTargetValueMilli: 12000,
        ),
      );

      final boundary = BusinessDate.parse('2026-08-17');
      final replacement = await scheduleRepository.resolveEffective(
        habitId: 'habit-1',
        onDate: boundary,
      );
      expect(replacement.id, 'schedule-2');
      expect(replacement.effectiveFrom, boundary);
    },
  );

  test('weekdays created today switches to quota next Monday', () async {
    await service.createHabit(_createRequest(startsOn: today));

    await service.replaceWeeklyQuotaSchedule(
      const ReplaceWeeklyQuotaScheduleRequest(
        habitId: 'habit-1',
        weeklyTargetDays: 4,
        dailyTargetValueMilli: 12000,
      ),
    );

    final nextMonday = today.addDays(7);
    final replacement = await scheduleRepository.resolveEffective(
      habitId: 'habit-1',
      onDate: nextMonday,
    );
    expect(replacement.id, 'schedule-2');
    expect(replacement.kind, ScheduleKind.weeklyQuota);
    expect(replacement.effectiveFrom, nextMonday);
    expect(
      await _countRows(
        database,
        'habit_schedule_versions',
        where: "habit_id = 'habit-1'",
      ),
      2,
    );
  });

  test(
    'quota replacement moves to next Monday when this Monday has a record',
    () async {
      await service.createHabit(
        _createRequest(
          startsOn: BusinessDate.parse('2026-07-27'),
          weeklyTargetDays: 3,
        ),
      );
      expect(
        (await scheduleRepository.resolveEffective(
          habitId: 'habit-1',
          onDate: today,
        )).kind,
        ScheduleKind.weeklyQuota,
      );
      await DriftRecordRepository(database).setValue(
        SetRecordValueCommand(
          context: RecordWriteContext(
            habitId: 'habit-1',
            businessDate: today,
            targetValueMilli: 10000,
            isRequired: true,
            timezoneId: 'Asia/Shanghai',
            utcOffsetMinutes: 480,
            writtenAtUtc: nowUtc,
            writeSource: WriteSource.app,
          ),
          valueMilli: 1000,
        ),
      );

      await service.replaceWeeklyQuotaSchedule(
        const ReplaceWeeklyQuotaScheduleRequest(
          habitId: 'habit-1',
          weeklyTargetDays: 4,
          dailyTargetValueMilli: 12000,
        ),
      );

      final nextMonday = BusinessDate.parse('2026-08-10');
      final replacement = await scheduleRepository.resolveEffective(
        habitId: 'habit-1',
        onDate: nextMonday,
      );
      expect(replacement.id, 'schedule-2');
      expect(replacement.effectiveFrom, nextMonday);
    },
  );

  test(
    'quota replacement moves to next Monday when requested midweek',
    () async {
      final wednesday = BusinessDate.parse('2026-08-05');
      service = HabitTransactionService(
        database: database,
        settingsRepository: settingsRepository,
        reminderConfigRepository: reminderConfigRepository,
        habitRepository: habitRepository,
        pauseRepository: pauseRepository,
        scheduleRepository: scheduleRepository,
        recordRepository: DriftRecordRepository(database),
        nowUtc: () => nowUtc,
        currentBusinessDate: () => wednesday,
        nextId: _IdQueue(['habit-1', 'schedule-1', 'schedule-2']).next,
      );
      await service.createHabit(
        _createRequest(startsOn: BusinessDate.parse('2026-07-27')),
      );

      await service.replaceWeeklyQuotaSchedule(
        const ReplaceWeeklyQuotaScheduleRequest(
          habitId: 'habit-1',
          weeklyTargetDays: 4,
          dailyTargetValueMilli: 12000,
        ),
      );

      final nextMonday = BusinessDate.parse('2026-08-10');
      final replacement = await scheduleRepository.resolveEffective(
        habitId: 'habit-1',
        onDate: nextMonday,
      );
      expect(replacement.id, 'schedule-2');
      expect(replacement.effectiveFrom, nextMonday);
    },
  );

  test('pause writes an interval and sets an active habit paused', () async {
    final active = _habit(
      id: 'habit-pause',
      startsOn: BusinessDate.parse('2026-08-01'),
    );
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: active),
    );
    service = HabitTransactionService(
      database: database,
      settingsRepository: settingsRepository,
      reminderConfigRepository: reminderConfigRepository,
      habitRepository: habitRepository,
      pauseRepository: pauseRepository,
      scheduleRepository: scheduleRepository,
      recordRepository: DriftRecordRepository(database),
      nowUtc: () => nowUtc,
      currentBusinessDate: () => today,
      nextId: _IdQueue(['pause-injected']).next,
    );

    final commit = await service.pauseHabitWithProjection(
      const PauseHabitRequest(habitId: 'habit-pause'),
    );

    final paused = await habitRepository.getById(active.id);
    expect(
      commit,
      PauseProjectionCommit(
        habitId: active.id,
        startsOn: today,
        previousEndsOn: null,
        currentEndsOn: null,
      ),
    );
    expect(paused?.status, HabitStatus.paused);
    expect(paused?.updatedAtUtc, nowUtc);
    expect(
      await pauseRepository.findOnDate(habitId: active.id, onDate: today),
      HabitPause(
        id: 'pause-injected',
        habitId: active.id,
        startsOn: today,
        createdAtUtc: nowUtc,
      ),
    );
  });

  test('pause awaits an asynchronous current business date resolver', () async {
    final active = _habit(
      id: 'habit-async-date',
      startsOn: BusinessDate.parse('2026-08-01'),
    );
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: active),
    );
    final dateCompleter = Completer<BusinessDate>();
    final asyncDateService = HabitTransactionService(
      database: database,
      settingsRepository: settingsRepository,
      reminderConfigRepository: reminderConfigRepository,
      habitRepository: habitRepository,
      pauseRepository: pauseRepository,
      scheduleRepository: scheduleRepository,
      recordRepository: DriftRecordRepository(database),
      nowUtc: () => nowUtc,
      currentBusinessDate: () => dateCompleter.future,
      nextId: _IdQueue(['pause-async-date']).next,
    );
    var operationCompleted = false;

    final operation = asyncDateService
        .pauseHabit(const PauseHabitRequest(habitId: 'habit-async-date'))
        .whenComplete(() => operationCompleted = true);
    await Future<void>.delayed(Duration.zero);

    expect(operationCompleted, isFalse);

    dateCompleter.complete(today);
    await operation;

    expect(
      (await habitRepository.getById(active.id))?.status,
      HabitStatus.paused,
    );
    expect(
      await pauseRepository.findOnDate(habitId: active.id, onDate: today),
      HabitPause(
        id: 'pause-async-date',
        habitId: active.id,
        startsOn: today,
        createdAtUtc: nowUtc,
      ),
    );
  });

  test('pause overlap rolls the habit status back to active', () async {
    final active = _habit(
      id: 'habit-overlap',
      startsOn: BusinessDate.parse('2026-08-01'),
    );
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: active),
    );
    final existingPause = HabitPause(
      id: 'pause-existing',
      habitId: active.id,
      startsOn: today,
      endsOn: today,
      createdAtUtc: DateTime.utc(2026, 8, 3),
    );
    await pauseRepository.create(CreatePauseCommand(pause: existingPause));
    service = HabitTransactionService(
      database: database,
      settingsRepository: settingsRepository,
      reminderConfigRepository: reminderConfigRepository,
      habitRepository: habitRepository,
      pauseRepository: pauseRepository,
      scheduleRepository: scheduleRepository,
      recordRepository: DriftRecordRepository(database),
      nowUtc: () => nowUtc,
      currentBusinessDate: () => today,
      nextId: _IdQueue(['pause-overlap']).next,
    );

    await expectLater(
      service.pauseHabit(const PauseHabitRequest(habitId: 'habit-overlap')),
      throwsA(isA<ConflictFailure>()),
    );

    expect(await habitRepository.getById(active.id), active);
    expect(
      await pauseRepository.listInRange(
        habitId: active.id,
        fromInclusive: today,
        toInclusive: today,
      ),
      [existingPause],
    );
  });

  test('resume closes an interval and sets a paused habit active', () async {
    final paused = _habit(
      id: 'habit-resume',
      startsOn: BusinessDate.parse('2026-08-01'),
    ).copyWith(status: HabitStatus.paused);
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: paused),
    );
    final openPause = HabitPause(
      id: 'pause-open',
      habitId: paused.id,
      startsOn: BusinessDate.parse('2026-08-01'),
      createdAtUtc: DateTime.utc(2026, 8, 1),
    );
    await pauseRepository.create(CreatePauseCommand(pause: openPause));

    final commit = await service.resumeHabitWithProjection(
      const ResumeHabitRequest(habitId: 'habit-resume'),
    );

    final resumed = await habitRepository.getById(paused.id);
    expect(
      commit,
      PauseProjectionCommit(
        habitId: paused.id,
        startsOn: openPause.startsOn,
        previousEndsOn: null,
        currentEndsOn: today,
      ),
    );
    expect(resumed?.status, HabitStatus.active);
    expect(resumed?.updatedAtUtc, nowUtc);
    expect(
      await pauseRepository.findOnDate(habitId: paused.id, onDate: today),
      openPause.copyWith(endsOn: today),
    );
  });

  test('resume without an open pause leaves the habit paused', () async {
    final paused = _habit(
      id: 'habit-no-open-pause',
      startsOn: BusinessDate.parse('2026-08-01'),
    ).copyWith(status: HabitStatus.paused);
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: paused),
    );

    await expectLater(
      service.resumeHabit(
        const ResumeHabitRequest(habitId: 'habit-no-open-pause'),
      ),
      throwsA(isA<NotFoundFailure>()),
    );

    expect(await habitRepository.getById(paused.id), paused);
    expect(await _countRows(database, 'habit_pauses'), 0);
  });

  test('pause rejects paused and archived habits without writes', () async {
    for (final status in [HabitStatus.paused, HabitStatus.archived]) {
      final habit = _habit(
        id: 'habit-pause-${status.databaseCode}',
        startsOn: BusinessDate.parse('2026-08-01'),
      ).copyWith(status: status);
      await habitRepository.create(
        habit_repository.CreateHabitCommand(habit: habit),
      );

      await expectLater(
        service.pauseHabit(PauseHabitRequest(habitId: habit.id)),
        throwsA(isA<ConflictFailure>()),
        reason: status.databaseCode,
      );

      expect(await habitRepository.getById(habit.id), habit);
      expect(
        await _countRows(
          database,
          'habit_pauses',
          where: "habit_id = '${habit.id}'",
        ),
        0,
      );
    }
  });

  test('resume rejects active and archived habits without writes', () async {
    for (final status in [HabitStatus.active, HabitStatus.archived]) {
      final habit = _habit(
        id: 'habit-resume-${status.databaseCode}',
        startsOn: BusinessDate.parse('2026-08-01'),
      ).copyWith(status: status);
      await habitRepository.create(
        habit_repository.CreateHabitCommand(habit: habit),
      );

      await expectLater(
        service.resumeHabit(ResumeHabitRequest(habitId: habit.id)),
        throwsA(isA<ConflictFailure>()),
        reason: status.databaseCode,
      );

      expect(await habitRepository.getById(habit.id), habit);
      expect(
        await _countRows(
          database,
          'habit_pauses',
          where: "habit_id = '${habit.id}'",
        ),
        0,
      );
    }
  });

  test('duplicate pause id rolls back status before mapping once', () async {
    final target = _habit(
      id: 'habit-duplicate-target',
      startsOn: BusinessDate.parse('2026-08-01'),
    );
    final owner = _habit(
      id: 'habit-duplicate-owner',
      startsOn: BusinessDate.parse('2026-08-01'),
    );
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: target),
    );
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: owner),
    );
    final existingPause = HabitPause(
      id: 'pause-duplicate',
      habitId: owner.id,
      startsOn: today,
      createdAtUtc: nowUtc,
    );
    await pauseRepository.create(CreatePauseCommand(pause: existingPause));
    var mapperCalls = 0;
    service = HabitTransactionService(
      database: database,
      settingsRepository: settingsRepository,
      reminderConfigRepository: reminderConfigRepository,
      habitRepository: habitRepository,
      pauseRepository: pauseRepository,
      scheduleRepository: scheduleRepository,
      recordRepository: DriftRecordRepository(database),
      nowUtc: () => nowUtc,
      currentBusinessDate: () => today,
      nextId: _IdQueue(['pause-duplicate']).next,
      failureMapper: (failure) async {
        mapperCalls++;
        expect(await habitRepository.getById(target.id), target);
        expect(await _countRows(database, 'habit_pauses'), 1);
        return mapTransactionFailure(failure);
      },
    );

    await expectLater(
      service.pauseHabit(PauseHabitRequest(habitId: target.id)),
      throwsA(isA<ConflictFailure>()),
    );

    expect(mapperCalls, 1);
    expect(await habitRepository.getById(target.id), target);
    expect(
      await pauseRepository.findOnDate(habitId: owner.id, onDate: today),
      existingPause,
    );
  });

  test('pause insert storage failure rolls the status update back', () async {
    final active = _habit(
      id: 'habit-pause-storage',
      startsOn: BusinessDate.parse('2026-08-01'),
    );
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: active),
    );
    await database.customStatement('''
      CREATE TRIGGER fail_pause_insert
      BEFORE INSERT ON habit_pauses
      BEGIN
        SELECT RAISE(ABORT, 'forced pause insert failure');
      END
    ''');
    service = HabitTransactionService(
      database: database,
      settingsRepository: settingsRepository,
      reminderConfigRepository: reminderConfigRepository,
      habitRepository: habitRepository,
      pauseRepository: pauseRepository,
      scheduleRepository: scheduleRepository,
      recordRepository: DriftRecordRepository(database),
      nowUtc: () => nowUtc,
      currentBusinessDate: () => today,
      nextId: _IdQueue(['pause-storage']).next,
    );

    await expectLater(
      service.pauseHabit(PauseHabitRequest(habitId: active.id)),
      throwsA(isA<StorageFailure>()),
    );

    expect(await habitRepository.getById(active.id), active);
    expect(await _countRows(database, 'habit_pauses'), 0);
  });

  test('pause status storage failure leaves pause data untouched', () async {
    final active = _habit(
      id: 'habit-status-storage',
      startsOn: BusinessDate.parse('2026-08-01'),
    );
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: active),
    );
    await _installFailHabitUpdateTrigger(database);
    service = HabitTransactionService(
      database: database,
      settingsRepository: settingsRepository,
      reminderConfigRepository: reminderConfigRepository,
      habitRepository: habitRepository,
      pauseRepository: pauseRepository,
      scheduleRepository: scheduleRepository,
      recordRepository: DriftRecordRepository(database),
      nowUtc: () => nowUtc,
      currentBusinessDate: () => today,
      nextId: _IdQueue(['pause-not-written']).next,
    );

    await expectLater(
      service.pauseHabit(PauseHabitRequest(habitId: active.id)),
      throwsA(isA<StorageFailure>()),
    );

    expect(await habitRepository.getById(active.id), active);
    expect(await _countRows(database, 'habit_pauses'), 0);
  });

  test('resume with multiple open pauses preserves every row', () async {
    final paused = _habit(
      id: 'habit-multiple-open',
      startsOn: BusinessDate.parse('2026-08-01'),
    ).copyWith(status: HabitStatus.paused);
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: paused),
    );
    final first = HabitPause(
      id: 'pause-open-a',
      habitId: paused.id,
      startsOn: BusinessDate.parse('2026-08-01'),
      createdAtUtc: DateTime.utc(2026, 8, 1),
    );
    final second = HabitPause(
      id: 'pause-open-b',
      habitId: paused.id,
      startsOn: BusinessDate.parse('2026-08-02'),
      createdAtUtc: DateTime.utc(2026, 8, 2),
    );
    await _insertRawPause(database, first);
    await _insertRawPause(database, second);

    await expectLater(
      service.resumeHabit(ResumeHabitRequest(habitId: paused.id)),
      throwsA(isA<ConflictFailure>()),
    );

    expect(await habitRepository.getById(paused.id), paused);
    expect(
      await _countRows(
        database,
        'habit_pauses',
        where: "habit_id = '${paused.id}' AND ends_on IS NULL",
      ),
      2,
    );
  });

  test('resume rejects an end before the open pause start', () async {
    final paused = _habit(
      id: 'habit-inverted-pause',
      startsOn: BusinessDate.parse('2026-08-01'),
    ).copyWith(status: HabitStatus.paused);
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: paused),
    );
    final futurePause = HabitPause(
      id: 'pause-future-open',
      habitId: paused.id,
      startsOn: BusinessDate.parse('2026-08-10'),
      createdAtUtc: nowUtc,
    );
    await pauseRepository.create(CreatePauseCommand(pause: futurePause));

    await expectLater(
      service.resumeHabit(ResumeHabitRequest(habitId: paused.id)),
      throwsA(isA<ValidationFailure>()),
    );

    expect(await habitRepository.getById(paused.id), paused);
    expect(await _pauseEndsOn(database, futurePause.id), isNull);
  });

  test('resume overlap preserves the open and closed pause rows', () async {
    final paused = _habit(
      id: 'habit-resume-overlap',
      startsOn: BusinessDate.parse('2026-08-01'),
    ).copyWith(status: HabitStatus.paused);
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: paused),
    );
    final openPause = HabitPause(
      id: 'pause-resume-open',
      habitId: paused.id,
      startsOn: BusinessDate.parse('2026-08-01'),
      createdAtUtc: DateTime.utc(2026, 8, 1),
    );
    final damagedFuturePause = HabitPause(
      id: 'pause-resume-future',
      habitId: paused.id,
      startsOn: today,
      endsOn: today.addDays(1),
      createdAtUtc: nowUtc,
    );
    await _insertRawPause(database, openPause);
    await _insertRawPause(database, damagedFuturePause);

    await expectLater(
      service.resumeHabit(ResumeHabitRequest(habitId: paused.id)),
      throwsA(isA<ConflictFailure>()),
    );

    expect(await habitRepository.getById(paused.id), paused);
    expect(await _pauseEndsOn(database, openPause.id), isNull);
    expect(
      await _pauseEndsOn(database, damagedFuturePause.id),
      today.addDays(1).toString(),
    );
  });

  test('resume status storage failure rolls the pause close back', () async {
    final paused = _habit(
      id: 'habit-resume-storage',
      startsOn: BusinessDate.parse('2026-08-01'),
    ).copyWith(status: HabitStatus.paused);
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: paused),
    );
    final openPause = HabitPause(
      id: 'pause-resume-storage',
      habitId: paused.id,
      startsOn: BusinessDate.parse('2026-08-01'),
      createdAtUtc: DateTime.utc(2026, 8, 1),
    );
    await pauseRepository.create(CreatePauseCommand(pause: openPause));
    await _installFailHabitUpdateTrigger(database);

    await expectLater(
      service.resumeHabit(ResumeHabitRequest(habitId: paused.id)),
      throwsA(isA<StorageFailure>()),
    );

    expect(await habitRepository.getById(paused.id), paused);
    expect(await _pauseEndsOn(database, openPause.id), isNull);
  });

  test(
    'archive preserves history, rejects today, and allows historical edits',
    () async {
      await service.createHabit(_createRequest(startsOn: today));
      await service.recordToday(
        const TodayRecordRequest(
          habitId: 'habit-1',
          timezoneId: 'Asia/Shanghai',
          utcOffsetMinutes: 480,
          writeSource: WriteSource.app,
          action: TodayIncrementValue(
            operationId: '00000000-0000-4000-8000-000000000010',
            incrementMilli: 1000,
          ),
        ),
      );
      await service.pauseHabit(const PauseHabitRequest(habitId: 'habit-1'));
      await database.customStatement('''
        INSERT INTO widget_bindings
          (platform_widget_id, kind, habit_id, size_class, updated_at_utc)
        VALUES (1, 'single_habit', 'habit-1', 'small', 1)
      ''');

      await service.archiveHabit(const ArchiveHabitRequest(habitId: 'habit-1'));

      final archived = await habitRepository.getById('habit-1');
      expect(archived?.status, HabitStatus.archived);
      expect(archived?.updatedAtUtc, nowUtc);
      expect(await _countRows(database, 'habit_schedule_versions'), 1);
      expect(await _countRows(database, 'habit_records'), 1);
      expect(await _countRows(database, 'habit_record_operations'), 1);
      expect(await _countRows(database, 'habit_pauses'), 1);
      expect(await _pauseEndsOn(database, 'schedule-2'), isNull);
      expect(await _countRows(database, 'widget_bindings'), 1);
      await expectLater(
        service.recordToday(_todaySetRequest('habit-1')),
        throwsA(isA<ConflictFailure>()),
      );
      final historical = await service.recordHistorical(
        _historicalSetRequest('habit-1', businessDate: today, valueMilli: 2000),
      );
      expect(historical?.record?.valueMilli, 2000);
      expect(await _countRows(database, 'habit_records'), 1);
    },
  );

  test('archive active habit opens a lifecycle pause on today', () async {
    await service.createHabit(_createRequest(startsOn: today));

    final commit = await service.archiveHabitWithProjection(
      const ArchiveHabitRequest(habitId: 'habit-1'),
    );

    expect(commit.didMutate, isTrue);
    expect(commit.from, today);
    expect(
      (await habitRepository.getById('habit-1'))?.status,
      HabitStatus.archived,
    );
    expect(
      await pauseRepository.findOnDate(habitId: 'habit-1', onDate: today),
      HabitPause(
        id: 'schedule-2',
        habitId: 'habit-1',
        startsOn: today,
        createdAtUtc: nowUtc,
      ),
    );
  });

  test('archive is idempotent for an already archived habit', () async {
    final archived = _habit(
      id: 'habit-already-archived',
      startsOn: today,
    ).copyWith(status: HabitStatus.archived);
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: archived),
    );
    final openPause = HabitPause(
      id: 'already-archived-pause',
      habitId: archived.id,
      startsOn: today,
      createdAtUtc: nowUtc,
    );
    await pauseRepository.create(CreatePauseCommand(pause: openPause));

    final commit = await service.archiveHabitWithProjection(
      ArchiveHabitRequest(habitId: archived.id),
    );

    expect(commit.didMutate, isFalse);
    expect(commit.from, isNull);
    expect(await habitRepository.getById(archived.id), archived);
    expect(await pauseRepository.getOpen(habitId: archived.id), openPause);
  });

  test(
    'archive idempotency rejects an archived habit without an open pause',
    () async {
      final archived = _habit(
        id: 'habit-archived-without-pause',
        startsOn: today,
        status: HabitStatus.archived,
      );
      await habitRepository.create(
        habit_repository.CreateHabitCommand(habit: archived),
      );

      await expectLater(
        service.archiveHabit(ArchiveHabitRequest(habitId: archived.id)),
        throwsA(isA<NotFoundFailure>()),
      );

      expect(await habitRepository.getById(archived.id), archived);
    },
  );

  test(
    'restore then archive on the same day reopens the lifecycle pause',
    () async {
      final archived = _habit(
        id: 'habit-same-day-rearchive',
        startsOn: today.addDays(-3),
        status: HabitStatus.archived,
      );
      final openPause = HabitPause(
        id: 'same-day-rearchive-pause',
        habitId: archived.id,
        startsOn: today.addDays(-2),
        createdAtUtc: nowUtc,
      );
      await habitRepository.create(
        habit_repository.CreateHabitCommand(habit: archived),
      );
      await pauseRepository.create(CreatePauseCommand(pause: openPause));

      await service.restoreHabit(RestoreHabitRequest(habitId: archived.id));
      await service.archiveHabit(ArchiveHabitRequest(habitId: archived.id));

      expect(
        (await habitRepository.getById(archived.id))?.status,
        HabitStatus.archived,
      );
      expect(await pauseRepository.getOpen(habitId: archived.id), openPause);
    },
  );

  test('archive insert failure preserves the active habit', () async {
    final active = _habit(
      id: 'habit-archive-insert-rollback',
      startsOn: BusinessDate.parse('2026-08-01'),
    );
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: active),
    );
    await database.customStatement('''
      CREATE TRIGGER fail_archive_pause_insert
      BEFORE INSERT ON habit_pauses
      BEGIN
        SELECT RAISE(ABORT, 'forced archive pause insert failure');
      END
    ''');
    service = HabitTransactionService(
      database: database,
      settingsRepository: settingsRepository,
      reminderConfigRepository: reminderConfigRepository,
      habitRepository: habitRepository,
      pauseRepository: pauseRepository,
      scheduleRepository: scheduleRepository,
      recordRepository: DriftRecordRepository(database),
      nowUtc: () => nowUtc,
      currentBusinessDate: () => today,
      nextId: _IdQueue(['archive-pause-rollback']).next,
    );

    await expectLater(
      service.archiveHabit(ArchiveHabitRequest(habitId: active.id)),
      throwsA(isA<StorageFailure>()),
    );

    expect(await habitRepository.getById(active.id), active);
    expect(await _countRows(database, 'habit_pauses'), 0);
  });

  test('archive status failure rolls back a newly opened pause', () async {
    final active = _habit(
      id: 'habit-archive-new-pause-rollback',
      startsOn: today.addDays(-3),
    );
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: active),
    );
    await _installFailHabitUpdateTrigger(database);

    await expectLater(
      service.archiveHabit(ArchiveHabitRequest(habitId: active.id)),
      throwsA(isA<StorageFailure>()),
    );

    expect(await habitRepository.getById(active.id), active);
    expect(
      await _countRows(
        database,
        'habit_pauses',
        where: "habit_id = '${active.id}'",
      ),
      0,
    );
  });

  test(
    'archive status failure rolls a reopened pause back to closed',
    () async {
      final archived = _habit(
        id: 'habit-reopen-rollback',
        startsOn: today.addDays(-3),
        status: HabitStatus.archived,
      );
      final pause = HabitPause(
        id: 'reopen-rollback-pause',
        habitId: archived.id,
        startsOn: today.addDays(-2),
        createdAtUtc: nowUtc,
      );
      await habitRepository.create(
        habit_repository.CreateHabitCommand(habit: archived),
      );
      await pauseRepository.create(CreatePauseCommand(pause: pause));
      await service.restoreHabit(RestoreHabitRequest(habitId: archived.id));
      final active = archived.copyWith(
        status: HabitStatus.active,
        updatedAtUtc: nowUtc,
      );
      expect(await habitRepository.getById(archived.id), active);
      expect(await _pauseEndsOn(database, pause.id), today.toString());
      await _installFailHabitUpdateTrigger(database);

      await expectLater(
        service.archiveHabit(ArchiveHabitRequest(habitId: archived.id)),
        throwsA(isA<StorageFailure>()),
      );

      expect(await habitRepository.getById(archived.id), active);
      expect(await _pauseEndsOn(database, pause.id), today.toString());
    },
  );

  test(
    'archive status failure preserves the paused lifecycle interval',
    () async {
      final paused = _habit(
        id: 'habit-archive-rollback',
        startsOn: BusinessDate.parse('2026-08-01'),
        status: HabitStatus.paused,
      );
      await habitRepository.create(
        habit_repository.CreateHabitCommand(habit: paused),
      );
      final openPause = HabitPause(
        id: 'pause-archive-rollback',
        habitId: paused.id,
        startsOn: BusinessDate.parse('2026-08-01'),
        createdAtUtc: DateTime.utc(2026, 8, 1),
      );
      await pauseRepository.create(CreatePauseCommand(pause: openPause));
      await _installFailHabitUpdateTrigger(database);

      await expectLater(
        service.archiveHabit(ArchiveHabitRequest(habitId: paused.id)),
        throwsA(isA<StorageFailure>()),
      );

      expect(await habitRepository.getById(paused.id), paused);
      expect(await _pauseEndsOn(database, openPause.id), isNull);
    },
  );

  test('archive duplicate open pauses fails without a status write', () async {
    final paused = _habit(
      id: 'habit-archive-duplicate',
      startsOn: today.addDays(-3),
      status: HabitStatus.paused,
    );
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: paused),
    );
    for (final (index, start) in [
      today.addDays(-2),
      today.addDays(-1),
    ].indexed) {
      await _insertRawPause(
        database,
        HabitPause(
          id: 'archive-duplicate-$index',
          habitId: paused.id,
          startsOn: start,
          createdAtUtc: nowUtc,
        ),
      );
    }

    await expectLater(
      service.archiveHabit(ArchiveHabitRequest(habitId: paused.id)),
      throwsA(isA<ConflictFailure>()),
    );

    expect(await habitRepository.getById(paused.id), paused);
    expect(
      await _countRows(
        database,
        'habit_pauses',
        where: "habit_id = '${paused.id}' AND ends_on IS NULL",
      ),
      2,
    );
  });

  test('archive rejects a future open pause without a status write', () async {
    final paused = _habit(
      id: 'habit-archive-future-pause',
      startsOn: today.addDays(-3),
      status: HabitStatus.paused,
    );
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: paused),
    );
    final futurePause = HabitPause(
      id: 'archive-future-pause',
      habitId: paused.id,
      startsOn: today.addDays(1),
      createdAtUtc: nowUtc,
    );
    await pauseRepository.create(CreatePauseCommand(pause: futurePause));

    await expectLater(
      service.archiveHabit(ArchiveHabitRequest(habitId: paused.id)),
      throwsA(isA<ConflictFailure>()),
    );

    expect(await habitRepository.getById(paused.id), paused);
    expect(await pauseRepository.getOpen(habitId: paused.id), futurePause);
  });

  test('restore changes only an archived habit back to active', () async {
    final archived = _habit(
      id: 'habit-restore',
      startsOn: today,
      status: HabitStatus.archived,
    );
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: archived),
    );
    final archivePause = HabitPause(
      id: 'pause-restore',
      habitId: archived.id,
      startsOn: today.addDays(-2),
      createdAtUtc: nowUtc,
    );
    await pauseRepository.create(CreatePauseCommand(pause: archivePause));

    final commit = await service.restoreHabitWithProjection(
      RestoreHabitRequest(habitId: archived.id),
    );

    expect(commit.didMutate, isTrue);
    expect(commit.from, today);
    expect(
      await habitRepository.getById(archived.id),
      archived.copyWith(status: HabitStatus.active, updatedAtUtc: nowUtc),
    );
    expect(await _pauseEndsOn(database, archivePause.id), today.toString());
  });

  test('restore is idempotent for active and rejects paused habits', () async {
    final active = _habit(
      id: 'habit-restore-active',
      startsOn: today,
      status: HabitStatus.active,
    );
    final paused = _habit(
      id: 'habit-restore-paused',
      startsOn: today,
      status: HabitStatus.paused,
    );
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: active),
    );
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: paused),
    );

    final commit = await service.restoreHabitWithProjection(
      RestoreHabitRequest(habitId: active.id),
    );
    expect(commit.didMutate, isFalse);
    expect(commit.from, isNull);
    expect(await habitRepository.getById(active.id), active);

    await expectLater(
      service.restoreHabit(RestoreHabitRequest(habitId: paused.id)),
      throwsA(isA<ConflictFailure>()),
    );
    expect(await habitRepository.getById(paused.id), paused);
  });

  test(
    'restore idempotency rejects duplicate open pauses for active',
    () async {
      final active = _habit(
        id: 'habit-active-duplicate-pauses',
        startsOn: today.addDays(-3),
        status: HabitStatus.active,
      );
      await habitRepository.create(
        habit_repository.CreateHabitCommand(habit: active),
      );
      for (final (index, start) in [
        today.addDays(-2),
        today.addDays(-1),
      ].indexed) {
        await _insertRawPause(
          database,
          HabitPause(
            id: 'active-duplicate-$index',
            habitId: active.id,
            startsOn: start,
            createdAtUtc: nowUtc,
          ),
        );
      }

      await expectLater(
        service.restoreHabit(RestoreHabitRequest(habitId: active.id)),
        throwsA(isA<ConflictFailure>()),
      );

      expect(await habitRepository.getById(active.id), active);
    },
  );

  test('restore duplicate open pauses fails without a status write', () async {
    final archived = _habit(
      id: 'habit-restore-duplicate',
      startsOn: today.addDays(-3),
      status: HabitStatus.archived,
    );
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: archived),
    );
    for (final (index, start) in [
      today.addDays(-2),
      today.addDays(-1),
    ].indexed) {
      await _insertRawPause(
        database,
        HabitPause(
          id: 'restore-duplicate-$index',
          habitId: archived.id,
          startsOn: start,
          createdAtUtc: nowUtc,
        ),
      );
    }

    await expectLater(
      service.restoreHabit(RestoreHabitRequest(habitId: archived.id)),
      throwsA(isA<ConflictFailure>()),
    );

    expect(await habitRepository.getById(archived.id), archived);
    expect(
      await _countRows(
        database,
        'habit_pauses',
        where: "habit_id = '${archived.id}' AND ends_on IS NULL",
      ),
      2,
    );
  });

  test('restore status failure rolls the pause close back', () async {
    final archived = _habit(
      id: 'habit-restore-rollback',
      startsOn: today.addDays(-3),
      status: HabitStatus.archived,
    );
    final openPause = HabitPause(
      id: 'restore-rollback-pause',
      habitId: archived.id,
      startsOn: today.addDays(-2),
      createdAtUtc: nowUtc,
    );
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: archived),
    );
    await pauseRepository.create(CreatePauseCommand(pause: openPause));
    await _installFailHabitUpdateTrigger(database);

    await expectLater(
      service.restoreHabit(RestoreHabitRequest(habitId: archived.id)),
      throwsA(isA<StorageFailure>()),
    );

    expect(await habitRepository.getById(archived.id), archived);
    expect(await _pauseEndsOn(database, openPause.id), isNull);
  });

  test('reorder request owns an immutable snapshot of habit ids', () {
    final sourceIds = ['active-a', 'active-b'];
    final request = ReorderHabitsRequest(
      status: HabitStatus.active,
      orderedHabitIds: sourceIds,
    );

    sourceIds
      ..clear()
      ..add('changed');

    expect(request.orderedHabitIds, ['active-a', 'active-b']);
    expect(
      () => request.orderedHabitIds.add('active-c'),
      throwsUnsupportedError,
    );
  });

  test('reorder updates only the complete requested status group', () async {
    final activeA = _habit(id: 'active-a', startsOn: today, sortOrder: 0);
    final activeB = _habit(id: 'active-b', startsOn: today, sortOrder: 1);
    final paused = _habit(
      id: 'paused-a',
      startsOn: today,
      sortOrder: 0,
      status: HabitStatus.paused,
    );
    for (final habit in [activeA, activeB, paused]) {
      await habitRepository.create(
        habit_repository.CreateHabitCommand(habit: habit),
      );
    }

    await service.reorderHabits(
      ReorderHabitsRequest(
        status: HabitStatus.active,
        orderedHabitIds: ['active-b', 'active-a'],
      ),
    );

    expect((await habitRepository.getById(activeB.id))?.sortOrder, 0);
    expect((await habitRepository.getById(activeA.id))?.sortOrder, 1);
    expect(await habitRepository.getById(paused.id), paused);
  });

  test('reorder rejects duplicate, omitted, and cross-status ids', () async {
    final activeA = _habit(id: 'active-a', startsOn: today, sortOrder: 0);
    final activeB = _habit(id: 'active-b', startsOn: today, sortOrder: 1);
    final paused = _habit(
      id: 'paused-a',
      startsOn: today,
      status: HabitStatus.paused,
    );
    for (final habit in [activeA, activeB, paused]) {
      await habitRepository.create(
        habit_repository.CreateHabitCommand(habit: habit),
      );
    }

    await expectLater(
      service.reorderHabits(
        ReorderHabitsRequest(
          status: HabitStatus.active,
          orderedHabitIds: ['active-a', 'active-a'],
        ),
      ),
      throwsA(isA<ValidationFailure>()),
    );
    for (final invalidIds in const [
      ['active-a'],
      ['active-a', 'paused-a'],
    ]) {
      await expectLater(
        service.reorderHabits(
          ReorderHabitsRequest(
            status: HabitStatus.active,
            orderedHabitIds: invalidIds,
          ),
        ),
        throwsA(isA<ConflictFailure>()),
      );
    }

    expect(await habitRepository.getById(activeA.id), activeA);
    expect(await habitRepository.getById(activeB.id), activeB);
    expect(await habitRepository.getById(paused.id), paused);
  });

  test(
    'reorder rolls every earlier update back when a later write fails',
    () async {
      final activeA = _habit(id: 'active-a', startsOn: today, sortOrder: 0);
      final activeB = _habit(id: 'active-b', startsOn: today, sortOrder: 1);
      await habitRepository.create(
        habit_repository.CreateHabitCommand(habit: activeA),
      );
      await habitRepository.create(
        habit_repository.CreateHabitCommand(habit: activeB),
      );
      await database.customStatement('''
      CREATE TRIGGER fail_second_reorder_write
      BEFORE UPDATE ON habits
      WHEN NEW.id = 'active-a' AND NEW.sort_order = 1
      BEGIN
        SELECT RAISE(ABORT, 'forced second reorder write failure');
      END
    ''');

      await expectLater(
        service.reorderHabits(
          ReorderHabitsRequest(
            status: HabitStatus.active,
            orderedHabitIds: ['active-b', 'active-a'],
          ),
        ),
        throwsA(isA<StorageFailure>()),
      );

      expect(await habitRepository.getById(activeA.id), activeA);
      expect(await habitRepository.getById(activeB.id), activeB);
    },
  );

  test('delete cascades every habit-owned child row', () async {
    final habit = _habit(
      id: 'habit-delete',
      startsOn: today,
      status: HabitStatus.archived,
    );
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: habit),
    );
    await _seedHabitOwnedRows(database, habit.id);

    await service.deleteHabit(
      const DeleteHabitRequest(habitId: 'habit-delete'),
    );

    expect(await habitRepository.getById(habit.id), isNull);
    for (final table in _habitOwnedTables) {
      expect(
        await _countRows(database, table, where: "habit_id = '${habit.id}'"),
        0,
        reason: table,
      );
    }
  });

  test('delete rejects active and paused habits without writing', () async {
    for (final status in [HabitStatus.active, HabitStatus.paused]) {
      final habit = _habit(
        id: 'habit-delete-${status.databaseCode}',
        startsOn: today,
        status: status,
      );
      await habitRepository.create(
        habit_repository.CreateHabitCommand(habit: habit),
      );

      await expectLater(
        service.deleteHabit(DeleteHabitRequest(habitId: habit.id)),
        throwsA(isA<ConflictFailure>()),
        reason: status.databaseCode,
      );
      expect(await habitRepository.getById(habit.id), habit);
    }
  });

  test('delete failure restores the habit and every child row', () async {
    final habit = _habit(
      id: 'habit-delete-rollback',
      startsOn: today,
      status: HabitStatus.archived,
    );
    await habitRepository.create(
      habit_repository.CreateHabitCommand(habit: habit),
    );
    await _seedHabitOwnedRows(database, habit.id);
    await database.customStatement('''
      CREATE TRIGGER fail_habit_delete
      AFTER DELETE ON habits
      WHEN OLD.id = 'habit-delete-rollback'
      BEGIN
        SELECT RAISE(ABORT, 'forced habit delete failure');
      END
    ''');
    var mapperCalls = 0;
    service = HabitTransactionService(
      database: database,
      settingsRepository: settingsRepository,
      reminderConfigRepository: reminderConfigRepository,
      habitRepository: habitRepository,
      pauseRepository: pauseRepository,
      scheduleRepository: scheduleRepository,
      recordRepository: DriftRecordRepository(database),
      nowUtc: () => nowUtc,
      currentBusinessDate: () => today,
      nextId: _IdQueue(const []).next,
      failureMapper: (failure) async {
        mapperCalls++;
        expect(await habitRepository.getById(habit.id), habit);
        for (final table in _habitOwnedTables) {
          expect(
            await _countRows(
              database,
              table,
              where: "habit_id = '${habit.id}'",
            ),
            1,
            reason: table,
          );
        }
        return mapTransactionFailure(failure);
      },
    );

    await expectLater(
      service.deleteHabit(DeleteHabitRequest(habitId: habit.id)),
      throwsA(isA<StorageFailure>()),
    );

    expect(mapperCalls, 1);
    expect(await habitRepository.getById(habit.id), habit);
  });

  test('archive and delete map a missing habit to not found', () async {
    await expectLater(
      service.archiveHabit(const ArchiveHabitRequest(habitId: 'missing')),
      throwsA(isA<NotFoundFailure>()),
    );
    await expectLater(
      service.deleteHabit(const DeleteHabitRequest(habitId: 'missing')),
      throwsA(isA<NotFoundFailure>()),
    );
  });

  test(
    'validation maps once only after the create transaction rolls back',
    () async {
      var mapperCalls = 0;
      service = HabitTransactionService(
        database: database,
        settingsRepository: settingsRepository,
        reminderConfigRepository: reminderConfigRepository,
        habitRepository: habitRepository,
        pauseRepository: pauseRepository,
        scheduleRepository: scheduleRepository,
        recordRepository: DriftRecordRepository(database),
        nowUtc: () => nowUtc,
        currentBusinessDate: () => today,
        nextId: _IdQueue(['habit-validation', 'schedule-validation']).next,
        failureMapper: (failure) async {
          mapperCalls++;
          expect(await habitRepository.getById('habit-validation'), isNull);
          expect(await _countRows(database, 'habit_schedule_versions'), 0);
          return mapTransactionFailure(failure);
        },
      );

      await expectLater(
        service.createHabit(
          CreateHabitRequest(
            name: 'Read',
            recordType: RecordType.count,
            unit: 'pages',
            targetValueMilli: 10000,
            widgetStepMilli: 1000,
            colorToken: 'blue',
            sortOrder: 0,
            startsOn: today,
            initialSchedule: const WeekdaysScheduleDraft(
              weekdaysMask: 0,
              dailyTargetValueMilli: 10000,
            ),
          ),
        ),
        throwsA(isA<ValidationFailure>()),
      );
      expect(mapperCalls, 1);
    },
  );

  test('not found maps once after the transaction exits', () async {
    var mapperCalls = 0;
    service = HabitTransactionService(
      database: database,
      settingsRepository: settingsRepository,
      reminderConfigRepository: reminderConfigRepository,
      habitRepository: habitRepository,
      pauseRepository: pauseRepository,
      scheduleRepository: scheduleRepository,
      recordRepository: DriftRecordRepository(database),
      nowUtc: () => nowUtc,
      currentBusinessDate: () => today,
      nextId: _IdQueue(const []).next,
      failureMapper: (failure) async {
        mapperCalls++;
        expect(await habitRepository.getById('missing'), isNull);
        expect(await _countRows(database, 'habits'), 0);
        return mapTransactionFailure(failure);
      },
    );

    await expectLater(
      service.editHabitDetails(
        const EditHabitDetailsRequest(
          habitId: 'missing',
          name: 'Missing',
          unit: 'pages',
          widgetStepMilli: 1000,
          colorToken: 'grey',
        ),
      ),
      throwsA(isA<NotFoundFailure>()),
    );
    expect(mapperCalls, 1);
  });

  test(
    'conflict maps once only after the create transaction rolls back',
    () async {
      final existingHabit = _habit(id: 'habit-existing', startsOn: today);
      await habitRepository.create(
        habit_repository.CreateHabitCommand(habit: existingHabit),
      );
      await scheduleRepository.create(
        schedule_repository.CreateScheduleCommand(
          schedule: _schedule(
            id: 'schedule-conflict',
            habitId: existingHabit.id,
            effectiveFrom: today,
          ),
        ),
      );
      var mapperCalls = 0;
      service = HabitTransactionService(
        database: database,
        settingsRepository: settingsRepository,
        reminderConfigRepository: reminderConfigRepository,
        habitRepository: habitRepository,
        pauseRepository: pauseRepository,
        scheduleRepository: scheduleRepository,
        recordRepository: DriftRecordRepository(database),
        nowUtc: () => nowUtc,
        currentBusinessDate: () => today,
        nextId: _IdQueue(['habit-conflict', 'schedule-conflict']).next,
        failureMapper: (failure) async {
          mapperCalls++;
          expect(await habitRepository.getById('habit-conflict'), isNull);
          expect(
            await _countRows(
              database,
              'habit_schedule_versions',
              where: "habit_id = 'habit-conflict'",
            ),
            0,
          );
          return mapTransactionFailure(failure);
        },
      );

      await expectLater(
        service.createHabit(_createRequest(startsOn: today)),
        throwsA(isA<ConflictFailure>()),
      );
      expect(mapperCalls, 1);
    },
  );

  test(
    'storage maps once only after the create transaction rolls back',
    () async {
      await database.customStatement('DROP TABLE habit_schedule_versions');
      var mapperCalls = 0;
      service = HabitTransactionService(
        database: database,
        settingsRepository: settingsRepository,
        reminderConfigRepository: reminderConfigRepository,
        habitRepository: habitRepository,
        pauseRepository: pauseRepository,
        scheduleRepository: scheduleRepository,
        recordRepository: DriftRecordRepository(database),
        nowUtc: () => nowUtc,
        currentBusinessDate: () => today,
        nextId: _IdQueue(['habit-storage', 'schedule-storage']).next,
        failureMapper: (failure) async {
          mapperCalls++;
          expect(await habitRepository.getById('habit-storage'), isNull);
          expect(await _countRows(database, 'habits'), 0);
          return mapTransactionFailure(failure);
        },
      );

      await expectLater(
        service.createHabit(_createRequest(startsOn: today)),
        throwsA(isA<StorageFailure>()),
      );
      expect(mapperCalls, 1);
    },
  );

  test(
    'recordToday maps a real SQLite write lock after its transaction exits',
    () async {
      final temporaryDirectory = await Directory.systemTemp.createTemp(
        'dailygram-record-today-busy-',
      );
      final databaseFile = File('${temporaryDirectory.path}/dailygram.sqlite');
      final previousWarningSetting =
          driftRuntimeOptions.dontWarnAboutMultipleDatabases;
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      late CommonDatabase testedSqlite;
      final fileDatabase = AppDatabase(
        NativeDatabase(
          databaseFile,
          setup: (sqlite) {
            configureNativeDatabase(sqlite);
            testedSqlite = sqlite;
          },
        ),
      );
      final fileHabitRepository = DriftHabitRepository(fileDatabase);
      final fileScheduleRepository = DriftScheduleRepository(fileDatabase);
      var mapperCalls = 0;
      final fileService = HabitTransactionService(
        database: fileDatabase,
        settingsRepository: DriftAppSettingsRepository(fileDatabase),
        reminderConfigRepository: DriftReminderConfigRepository(fileDatabase),
        habitRepository: fileHabitRepository,
        pauseRepository: DriftPauseRepository(fileDatabase),
        scheduleRepository: fileScheduleRepository,
        recordRepository: DriftRecordRepository(fileDatabase),
        nowUtc: () => nowUtc,
        currentBusinessDate: () => today,
        nextId: _IdQueue(['habit-busy', 'schedule-busy']).next,
        failureMapper: (failure) async {
          mapperCalls++;
          expect(testedSqlite.autocommit, isTrue);
          expect(await _countRows(fileDatabase, 'habit_records'), 0);
          expect(await _countRows(fileDatabase, 'habit_record_operations'), 0);
          return mapTransactionFailure(failure);
        },
      );

      try {
        await fileService.createHabit(_createRequest(startsOn: today));
        testedSqlite.execute('PRAGMA busy_timeout = 1');
        final lockSqlite = sqlite3.open(databaseFile.path);
        try {
          configureNativeDatabase(lockSqlite);
          lockSqlite.execute('BEGIN IMMEDIATE');

          await expectLater(
            fileService.recordToday(
              const TodayRecordRequest(
                habitId: 'habit-busy',
                timezoneId: 'Asia/Shanghai',
                utcOffsetMinutes: 480,
                writeSource: WriteSource.app,
                action: TodayIncrementValue(
                  operationId: '00000000-0000-4000-8000-000000000099',
                  incrementMilli: 1000,
                ),
              ),
            ),
            throwsA(isA<StorageFailure>()),
          );

          expect(mapperCalls, 1);
          expect(await _countRows(fileDatabase, 'habit_records'), 0);
          expect(await _countRows(fileDatabase, 'habit_record_operations'), 0);
        } finally {
          if (!lockSqlite.autocommit) {
            lockSqlite.execute('ROLLBACK');
          }
          lockSqlite.close();
        }
      } finally {
        await fileDatabase.close();
        if (temporaryDirectory.existsSync()) {
          await temporaryDirectory.delete(recursive: true);
        }
        driftRuntimeOptions.dontWarnAboutMultipleDatabases =
            previousWarningSetting;
      }
    },
  );

  test('unknown errors roll back without being mapped or swallowed', () async {
    var idCalls = 0;
    var mapperCalls = 0;
    String nextId() {
      idCalls++;
      if (idCalls == 1) {
        return 'habit-error';
      }
      throw StateError('unexpected id failure');
    }

    service = HabitTransactionService(
      database: database,
      settingsRepository: settingsRepository,
      reminderConfigRepository: reminderConfigRepository,
      habitRepository: habitRepository,
      pauseRepository: pauseRepository,
      scheduleRepository: scheduleRepository,
      recordRepository: DriftRecordRepository(database),
      nowUtc: () => nowUtc,
      currentBusinessDate: () => today,
      nextId: nextId,
      failureMapper: (failure) {
        mapperCalls++;
        return mapTransactionFailure(failure);
      },
    );

    await expectLater(
      service.createHabit(_createRequest(startsOn: today)),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          'unexpected id failure',
        ),
      ),
    );
    expect(mapperCalls, 0);
    expect(await habitRepository.getById('habit-error'), isNull);
  });
}

CreateHabitRequest _createRequest({
  required BusinessDate startsOn,
  int weekdaysMask = 0x1f,
  int? weeklyTargetDays,
  ReminderFormDraft? reminder,
}) {
  return CreateHabitRequest(
    name: 'Read',
    recordType: RecordType.count,
    unit: 'pages',
    targetValueMilli: 10000,
    widgetStepMilli: 1000,
    colorToken: 'blue',
    sortOrder: 0,
    startsOn: startsOn,
    initialSchedule: weeklyTargetDays == null
        ? WeekdaysScheduleDraft(
            weekdaysMask: weekdaysMask,
            dailyTargetValueMilli: 10000,
          )
        : WeeklyQuotaScheduleDraft(
            weeklyTargetDays: weeklyTargetDays,
            dailyTargetValueMilli: 10000,
          ),
    reminder: reminder,
  );
}

ReminderFormDraft _enabledReminderDraft() {
  return ReminderFormDraft.defaults(
    followUpDefault: FollowUpDefault.defaults,
  ).confirmFirstTime(20 * 60).addTime(8 * 60);
}

Habit _habit({
  required String id,
  required BusinessDate startsOn,
  int sortOrder = 0,
  HabitStatus status = HabitStatus.active,
}) {
  return Habit(
    id: id,
    name: 'Existing',
    recordType: RecordType.count,
    unit: 'pages',
    targetValueMilli: 10000,
    widgetStepMilli: 1000,
    colorToken: 'grey',
    sortOrder: sortOrder,
    status: status,
    startsOn: startsOn,
    createdAtUtc: DateTime.utc(2026, 8, 2),
    updatedAtUtc: DateTime.utc(2026, 8, 2),
  );
}

Habit _booleanHabit({required String id, required BusinessDate startsOn}) {
  return Habit(
    id: id,
    name: 'Boolean',
    recordType: RecordType.boolean,
    unit: 'done',
    targetValueMilli: booleanCompletionValueMilli,
    widgetStepMilli: booleanCompletionValueMilli,
    colorToken: 'green',
    sortOrder: 0,
    status: HabitStatus.active,
    startsOn: startsOn,
    createdAtUtc: DateTime.utc(2026, 8, 1),
    updatedAtUtc: DateTime.utc(2026, 8, 1),
  );
}

HabitScheduleVersion _schedule({
  required String id,
  required String habitId,
  required BusinessDate effectiveFrom,
}) {
  return HabitScheduleVersion(
    id: id,
    habitId: habitId,
    kind: ScheduleKind.weekdays,
    weekdaysMask: 0x1f,
    weeklyTargetDays: 5,
    dailyTargetValueMilli: 10000,
    effectiveFrom: effectiveFrom,
    createdAtUtc: DateTime.utc(2026, 8, 2),
  );
}

TodayRecordRequest _todaySetRequest(String habitId, {int valueMilli = 1000}) {
  return TodayRecordRequest(
    habitId: habitId,
    timezoneId: 'Asia/Shanghai',
    utcOffsetMinutes: 480,
    writeSource: WriteSource.app,
    action: TodaySetValue(valueMilli: valueMilli),
  );
}

HistoricalRecordRequest _historicalSetRequest(
  String habitId, {
  required BusinessDate businessDate,
  required int valueMilli,
  WriteSource writeSource = WriteSource.app,
}) {
  return HistoricalRecordRequest(
    habitId: habitId,
    businessDate: businessDate,
    timezoneId: 'Asia/Shanghai',
    utcOffsetMinutes: 480,
    writeSource: writeSource,
    action: HistoricalSetValue(valueMilli: valueMilli),
  );
}

Future<int> _countRows(AppDatabase database, String table, {String? where}) {
  final predicate = where == null ? '' : ' WHERE $where';
  return database
      .customSelect('SELECT count(*) AS count FROM $table$predicate')
      .map((row) => row.read<int>('count'))
      .getSingle();
}

Future<int> _requestedGeneration(AppDatabase database) {
  return database
      .customSelect(
        'SELECT requested_generation FROM reminder_runtime_state '
        'WHERE singleton_id = 1',
      )
      .map((row) => row.read<int>('requested_generation'))
      .getSingle();
}

Future<void> _insertRawPause(AppDatabase database, HabitPause pause) {
  return database.customStatement(
    '''
      INSERT INTO habit_pauses
        (id, habit_id, starts_on, ends_on, created_at_utc)
      VALUES (?, ?, ?, ?, ?)
    ''',
    [
      pause.id,
      pause.habitId,
      pause.startsOn.toString(),
      pause.endsOn?.toString(),
      pause.createdAtUtc.millisecondsSinceEpoch,
    ],
  );
}

Future<void> _insertRawSchedule(
  AppDatabase database,
  HabitScheduleVersion schedule,
) {
  return database.customStatement(
    '''
      INSERT INTO habit_schedule_versions
        (id, habit_id, kind, weekdays_mask, weekly_target_days,
         daily_target_value_milli, effective_from, effective_until,
         created_at_utc)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
    ''',
    [
      schedule.id,
      schedule.habitId,
      schedule.kind.databaseCode,
      schedule.weekdaysMask,
      schedule.weeklyTargetDays,
      schedule.dailyTargetValueMilli,
      schedule.effectiveFrom.toString(),
      schedule.effectiveUntil?.toString(),
      schedule.createdAtUtc.millisecondsSinceEpoch,
    ],
  );
}

const _habitOwnedTables = {
  'habit_schedule_versions',
  'habit_records',
  'habit_record_operations',
  'habit_pauses',
  'widget_bindings',
};

Future<void> _seedHabitOwnedRows(AppDatabase database, String habitId) async {
  await database.customStatement(
    '''
      INSERT INTO habit_schedule_versions
        (id, habit_id, kind, weekdays_mask, weekly_target_days,
         daily_target_value_milli, effective_from, effective_until,
         created_at_utc)
      VALUES (?, ?, 'weekdays', 1, 1, 1000, '2026-08-03', NULL, 1)
    ''',
    ['schedule-$habitId', habitId],
  );
  await database.customStatement(
    '''
      INSERT INTO habit_records
        (habit_id, business_date, value_milli, is_complete, timezone_id,
         utc_offset_minutes, created_at_utc, updated_at_utc, write_source)
      VALUES (?, '2026-08-03', 1000, 1, 'Asia/Shanghai', 480, 1, 1, 'app')
    ''',
    [habitId],
  );
  await database.customStatement(
    '''
      INSERT INTO habit_record_operations
        (operation_id, habit_id, business_date, operation_type, operand_milli,
         applied_at_utc, write_source)
      VALUES (?, ?, '2026-08-03', 'increment', 1000, 1, 'app')
    ''',
    ['operation-$habitId', habitId],
  );
  await database.customStatement(
    '''
      INSERT INTO habit_pauses
        (id, habit_id, starts_on, ends_on, created_at_utc)
      VALUES (?, ?, '2026-08-03', NULL, 1)
    ''',
    ['pause-$habitId', habitId],
  );
  await database.customStatement(
    '''
      INSERT INTO widget_bindings
        (platform_widget_id, kind, habit_id, size_class, updated_at_utc)
      VALUES (?, 'single_habit', ?, 'small', 1)
    ''',
    [1, habitId],
  );
}

Future<String?> _pauseEndsOn(AppDatabase database, String pauseId) {
  return database
      .customSelect(
        'SELECT ends_on FROM habit_pauses WHERE id = ?',
        variables: [Variable<String>(pauseId)],
      )
      .map((row) => row.readNullable<String>('ends_on'))
      .getSingle();
}

Future<void> _installFailHabitUpdateTrigger(AppDatabase database) {
  return database.customStatement('''
    CREATE TRIGGER fail_habit_update
    BEFORE UPDATE ON habits
    BEGIN
      SELECT RAISE(ABORT, 'forced habit update failure');
    END
  ''');
}

Future<void> _installFailRecordUpdateTrigger(AppDatabase database) {
  return database.customStatement('''
    CREATE TRIGGER fail_record_update
    BEFORE UPDATE ON habit_records
    BEGIN
      SELECT RAISE(ABORT, 'forced record update failure');
    END
  ''');
}

final class _IdQueue {
  _IdQueue(this._ids);

  final List<String> _ids;
  var _index = 0;

  String next() => _ids[_index++];
}
