import 'dart:io';

import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/database/database_connection.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/core/settings/drift_app_settings_repository.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/reminders/application/local_notification_scheduler.dart';
import 'package:dailygram/features/reminders/application/reminder_headless_composition_root.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_config_repository.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_planning_repository.dart';
import 'package:dailygram/features/reminders/domain/reminder_config.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final testCase in const [
    (true, NotificationScheduleMode.exact, 'uses exact when available'),
    (false, NotificationScheduleMode.ordinary, 'degrades when unavailable'),
  ]) {
    test('headless exact-preferred ${testCase.$3}', () async {
      final database = AppDatabase(NativeDatabase.memory());
      final scheduler = _FakeNotificationScheduler(
        exactSchedulingAvailable: testCase.$1,
      );
      final platform = _FakeHeadlessPlatform(scheduler: scheduler);
      final nowUtc = DateTime.utc(2035, 8, 5, 1);
      addTearDown(database.close);
      await database.customSelect('SELECT 1').getSingle();
      await _seedReminderHabit(database, nowUtc);
      await DriftAppSettingsRepository(
        database,
      ).setReminderPrecisionMode(ReminderPrecisionMode.exactPreferred);
      final generation = (await DriftReminderPlanningRepository(
        database,
      ).readRuntimeState()).requestedGeneration;
      final root = ReminderHeadlessCompositionRoot(
        databaseFactory: () => database,
        closeDatabase: false,
        platform: platform,
        scheduler: scheduler,
        nowUtc: () => nowUtc,
      );

      expect(
        await root.run(generation: generation),
        ReminderHeadlessRunResult.success,
      );
      expect(scheduler.scheduleCalls, isNotEmpty);
      expect(
        scheduler.scheduleCalls.every(
          (request) => request.preferredMode == testCase.$2,
        ),
        isTrue,
      );
    });
  }

  test('headless root reconciles a real schema v3 file exactly once', () async {
    final directory = await Directory.systemTemp.createTemp(
      'dailygram-headless-',
    );
    final file = File('${directory.path}/dailygram.sqlite');
    final platform = _FakeHeadlessPlatform();
    final nowUtc = DateTime.utc(2035, 8, 5, 1);

    AppDatabase openDatabase() =>
        AppDatabase(NativeDatabase(file, setup: configureNativeDatabase));

    addTearDown(() async {
      if (await directory.exists()) {
        await directory.delete(recursive: true);
      }
    });

    var database = openDatabase();
    await database.customSelect('SELECT 1').getSingle();
    await database.customUpdate('''
      UPDATE reminder_runtime_state
      SET requested_generation = 1
      WHERE singleton_id = 1
    ''');
    await database.close();

    final root = ReminderHeadlessCompositionRoot(
      databaseFactory: openDatabase,
      platform: platform,
      scheduler: platform.scheduler,
      nowUtc: () => nowUtc,
    );

    expect(await root.run(generation: 1), ReminderHeadlessRunResult.success);
    expect(platform.probeCalls, 1);
    expect(platform.capacityCalls, 1);
    expect(platform.canaryCalls, [1]);

    database = openDatabase();
    final metadata = await database.customSelect('''
      SELECT schema_version, minimum_reader_version
      FROM schema_metadata
      WHERE singleton_id = 1
    ''').getSingle();
    final runtime = await database.customSelect('''
      SELECT requested_generation, completed_generation
      FROM reminder_runtime_state
      WHERE singleton_id = 1
    ''').getSingle();
    expect(metadata.read<int>('schema_version'), 5);
    expect(metadata.read<int>('minimum_reader_version'), 5);
    expect(runtime.read<int>('requested_generation'), 1);
    expect(runtime.read<int>('completed_generation'), 1);
    await database.close();

    expect(await root.run(generation: 1), ReminderHeadlessRunResult.success);
    expect(platform.probeCalls, 1);
    expect(platform.capacityCalls, 1);
    expect(platform.canaryCalls, [1]);
  });

  test(
    'headless root completes superseded payloads and rejects future payloads',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      final platform = _FakeHeadlessPlatform();
      addTearDown(database.close);
      await database.customSelect('SELECT 1').getSingle();
      await database.customUpdate('''
      UPDATE reminder_runtime_state
      SET requested_generation = 4, completed_generation = 2
      WHERE singleton_id = 1
    ''');
      final root = ReminderHeadlessCompositionRoot(
        databaseFactory: () => database,
        closeDatabase: false,
        platform: platform,
        scheduler: platform.scheduler,
        nowUtc: () => DateTime.utc(2035, 8, 5, 1),
      );

      expect(await root.run(generation: 1), ReminderHeadlessRunResult.success);
      expect(await root.run(generation: 3), ReminderHeadlessRunResult.success);
      expect(await root.run(generation: 5), ReminderHeadlessRunResult.failure);
      expect(platform.probeCalls, 0);
    },
  );

  test(
    'settled retry debt advances one generation per WorkManager attempt',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'dailygram-headless-retry-',
      );
      final file = File('${directory.path}/dailygram.sqlite');
      final platform = _FakeHeadlessPlatform();
      final nowUtc = DateTime.utc(2035, 8, 5, 1);

      AppDatabase openDatabase() =>
          AppDatabase(NativeDatabase(file, setup: configureNativeDatabase));

      addTearDown(() async {
        if (await directory.exists()) {
          await directory.delete(recursive: true);
        }
      });

      var database = openDatabase();
      await database.customSelect('SELECT 1').getSingle();
      await database.customUpdate('''
        UPDATE reminder_runtime_state
        SET requested_generation = 1
        WHERE singleton_id = 1
      ''');
      await database.customStatement('''
        INSERT INTO scheduled_notifications
          (id, owner_type, owner_id, source_time_id, business_date,
           fire_at_utc, expires_at_utc, kind, sequence, status,
           schedule_revision, terminal_reason, scheduled_mode,
           payload_version, payload, updated_at_utc)
        VALUES
          ('already-pending', 'habit', 'habit-a', NULL, '2035-08-05',
           2070007200000, 2070010800000, 'primary', 0, 'cancel_pending',
           1, NULL, NULL, 1, '{}', 2070003600000),
          ('still-scheduled', 'habit', 'habit-b', NULL, '2035-08-05',
           2070007200000, 2070010800000, 'primary', 0, 'scheduled',
           1, NULL, 'ordinary', 1, '{}', 2070003600000)
      ''');
      await database.customStatement('''
        INSERT INTO notification_cancellation_debts
          (stable_id, schedule_revision, created_at_utc, updated_at_utc)
        VALUES ('debt-only', 1, 2070003600000, 2070003600000)
      ''');
      await database.close();

      final root = ReminderHeadlessCompositionRoot(
        databaseFactory: openDatabase,
        platform: platform,
        scheduler: platform.scheduler,
        nowUtc: () => nowUtc,
      );

      expect(await root.run(generation: 1), ReminderHeadlessRunResult.retry);
      database = openDatabase();
      var runtime = await database
          .select(database.reminderRuntimeState)
          .getSingle();
      expect(runtime.requestedGeneration, 1);
      expect(runtime.completedGeneration, 1);
      expect(runtime.retryCount, 3);
      await database.close();

      expect(await root.run(generation: 1), ReminderHeadlessRunResult.retry);
      database = openDatabase();
      runtime = await database
          .select(database.reminderRuntimeState)
          .getSingle();
      expect(runtime.requestedGeneration, 2);
      expect(runtime.completedGeneration, 2);
      expect(runtime.retryCount, 3);
      expect(
        await database.select(database.notificationCancellationDebts).get(),
        hasLength(1),
      );
      expect(
        (await database.select(database.scheduledNotifications).get()).map(
          (row) => row.status,
        ),
        everyElement('cancel_pending'),
      );
      await database.close();
      expect(platform.canaryCalls, [1, 2]);
    },
  );

  for (final transientPoint in ['probe', 'canary']) {
    test(
      '$transientPoint transient after retry CAS resumes the requested generation',
      () async {
        final directory = await Directory.systemTemp.createTemp(
          'dailygram-headless-transient-',
        );
        final file = File('${directory.path}/dailygram.sqlite');
        final platform = _FakeHeadlessPlatform(
          probeFailuresRemaining: transientPoint == 'probe' ? 1 : 0,
          canaryFailuresRemaining: transientPoint == 'canary' ? 1 : 0,
        );

        AppDatabase openDatabase() =>
            AppDatabase(NativeDatabase(file, setup: configureNativeDatabase));

        addTearDown(() async {
          if (await directory.exists()) {
            await directory.delete(recursive: true);
          }
        });

        var database = openDatabase();
        await database.customSelect('SELECT 1').getSingle();
        await database.customUpdate('''
          UPDATE reminder_runtime_state
          SET requested_generation = 1, completed_generation = 1,
              retry_count = 1
          WHERE singleton_id = 1
        ''');
        await database.customStatement('''
          INSERT INTO notification_cancellation_debts
            (stable_id, schedule_revision, created_at_utc, updated_at_utc)
          VALUES ('transient-debt', 1, 2070003600000, 2070003600000)
        ''');
        await database.close();

        final root = ReminderHeadlessCompositionRoot(
          databaseFactory: openDatabase,
          platform: platform,
          scheduler: platform.scheduler,
          nowUtc: () => DateTime.utc(2035, 8, 5, 1),
        );

        expect(await root.run(generation: 1), ReminderHeadlessRunResult.retry);
        database = openDatabase();
        var runtime = await database
            .select(database.reminderRuntimeState)
            .getSingle();
        expect(runtime.requestedGeneration, 2);
        expect(runtime.completedGeneration, 1);
        expect(runtime.retryCount, 1);
        await database.close();

        expect(await root.run(generation: 1), ReminderHeadlessRunResult.retry);
        database = openDatabase();
        runtime = await database
            .select(database.reminderRuntimeState)
            .getSingle();
        expect(runtime.requestedGeneration, 2);
        expect(runtime.completedGeneration, 2);
        expect(runtime.retryCount, 1);
        expect(
          await database.select(database.notificationCancellationDebts).get(),
          hasLength(1),
        );
        await database.close();
        expect(platform.probeCalls, 2);
        expect(platform.canaryCalls, transientPoint == 'probe' ? [2] : [2, 2]);
      },
    );
  }

  for (final transientPoint in ['probe', 'canary']) {
    test('very old payload resumes a second internally advanced generation '
        'after $transientPoint transient', () async {
      final directory = await Directory.systemTemp.createTemp(
        'dailygram-headless-multi-generation-',
      );
      final file = File('${directory.path}/dailygram.sqlite');
      final platform = _FakeHeadlessPlatform(
        probeFailureCalls: transientPoint == 'probe' ? {2} : const {},
        canaryFailureCalls: transientPoint == 'canary' ? {2} : const {},
      );

      AppDatabase openDatabase() =>
          AppDatabase(NativeDatabase(file, setup: configureNativeDatabase));

      addTearDown(() async {
        if (await directory.exists()) {
          await directory.delete(recursive: true);
        }
      });

      var database = openDatabase();
      await database.customSelect('SELECT 1').getSingle();
      await database.customUpdate('''
          UPDATE reminder_runtime_state
          SET requested_generation = 1, completed_generation = 1,
              retry_count = 1
          WHERE singleton_id = 1
        ''');
      await database.customStatement('''
          INSERT INTO notification_cancellation_debts
            (stable_id, schedule_revision, created_at_utc, updated_at_utc)
          VALUES ('multi-generation-debt', 1, 2070003600000, 2070003600000)
        ''');
      await database.close();

      final root = ReminderHeadlessCompositionRoot(
        databaseFactory: openDatabase,
        platform: platform,
        scheduler: platform.scheduler,
        nowUtc: () => DateTime.utc(2035, 8, 5, 1),
      );

      // Call 1: the settled retry advances and completes generation 2.
      expect(await root.run(generation: 1), ReminderHeadlessRunResult.retry);
      database = openDatabase();
      var runtime = await database
          .select(database.reminderRuntimeState)
          .getSingle();
      expect(runtime.requestedGeneration, 2);
      expect(runtime.completedGeneration, 2);
      expect(runtime.retryCount, 1);
      await database.close();

      // Call 2: the next CAS advances to 3, then the platform is transient.
      expect(await root.run(generation: 1), ReminderHeadlessRunResult.retry);
      database = openDatabase();
      runtime = await database
          .select(database.reminderRuntimeState)
          .getSingle();
      expect(runtime.requestedGeneration, 3);
      expect(runtime.completedGeneration, 2);
      expect(runtime.retryCount, 1);
      await database.close();

      // Call 3: WorkManager still supplies payload 1 and must resume 3.
      expect(await root.run(generation: 1), ReminderHeadlessRunResult.retry);
      database = openDatabase();
      runtime = await database
          .select(database.reminderRuntimeState)
          .getSingle();
      expect(runtime.requestedGeneration, 3);
      expect(runtime.completedGeneration, 3);
      expect(runtime.retryCount, 1);
      await database.close();

      // Call 4 proves the same payload can continue internal advancement.
      expect(await root.run(generation: 1), ReminderHeadlessRunResult.retry);
      database = openDatabase();
      runtime = await database
          .select(database.reminderRuntimeState)
          .getSingle();
      expect(runtime.requestedGeneration, 4);
      expect(runtime.completedGeneration, 4);
      expect(runtime.retryCount, 1);
      expect(
        await database.select(database.notificationCancellationDebts).get(),
        hasLength(1),
      );
      await database.close();

      expect(platform.probeCalls, 4);
      expect(
        platform.canaryCalls,
        transientPoint == 'probe' ? [2, 3, 4] : [2, 3, 3, 4],
      );
    });
  }

  test(
    'older payload cannot resume across a requested generation gap',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      final platform = _FakeHeadlessPlatform();
      addTearDown(database.close);
      await database.customSelect('SELECT 1').getSingle();
      await database.customUpdate('''
      UPDATE reminder_runtime_state
      SET requested_generation = 4, completed_generation = 2, retry_count = 1
      WHERE singleton_id = 1
    ''');
      final root = ReminderHeadlessCompositionRoot(
        databaseFactory: () => database,
        closeDatabase: false,
        platform: platform,
        scheduler: platform.scheduler,
        nowUtc: () => DateTime.utc(2035, 8, 5, 1),
      );

      expect(await root.run(generation: 2), ReminderHeadlessRunResult.success);
      expect(platform.probeCalls, 0);
      final runtime = await database
          .select(database.reminderRuntimeState)
          .getSingle();
      expect(runtime.requestedGeneration, 4);
      expect(runtime.completedGeneration, 2);
    },
  );

  test('very old payload does not take over without retry debt', () async {
    final database = AppDatabase(NativeDatabase.memory());
    final platform = _FakeHeadlessPlatform();
    addTearDown(database.close);
    await database.customSelect('SELECT 1').getSingle();
    await database.customUpdate('''
      UPDATE reminder_runtime_state
      SET requested_generation = 3, completed_generation = 2, retry_count = 0
      WHERE singleton_id = 1
    ''');
    final root = ReminderHeadlessCompositionRoot(
      databaseFactory: () => database,
      closeDatabase: false,
      platform: platform,
      scheduler: platform.scheduler,
      nowUtc: () => DateTime.utc(2035, 8, 5, 1),
    );

    expect(await root.run(generation: 1), ReminderHeadlessRunResult.success);
    expect(platform.probeCalls, 0);
    final runtime = await database
        .select(database.reminderRuntimeState)
        .getSingle();
    expect(runtime.requestedGeneration, 3);
    expect(runtime.completedGeneration, 2);
  });

  test(
    'very old payload can complete a single pending signed 64-bit max',
    () async {
      const maxGeneration = 0x7FFFFFFFFFFFFFFF;
      final database = AppDatabase(NativeDatabase.memory());
      final platform = _FakeHeadlessPlatform();
      addTearDown(database.close);
      await database.customSelect('SELECT 1').getSingle();
      await database.customUpdate(
        '''
        UPDATE reminder_runtime_state
        SET requested_generation = ?, completed_generation = ?, retry_count = 1
        WHERE singleton_id = 1
      ''',
        variables: [
          Variable<int>(maxGeneration),
          Variable<int>(maxGeneration - 1),
        ],
      );
      await database.customStatement('''
        INSERT INTO notification_cancellation_debts
          (stable_id, schedule_revision, created_at_utc, updated_at_utc)
        VALUES ('max-generation-debt', 1, 2070003600000, 2070003600000)
      ''');
      final root = ReminderHeadlessCompositionRoot(
        databaseFactory: () => database,
        closeDatabase: false,
        platform: platform,
        scheduler: platform.scheduler,
        nowUtc: () => DateTime.utc(2035, 8, 5, 1),
      );

      expect(await root.run(generation: 1), ReminderHeadlessRunResult.retry);
      final runtime = await database
          .select(database.reminderRuntimeState)
          .getSingle();
      expect(runtime.requestedGeneration, maxGeneration);
      expect(runtime.completedGeneration, maxGeneration);
      expect(runtime.retryCount, 1);
      expect(platform.canaryCalls, [maxGeneration]);
    },
  );

  test('unknown platform timezone is a permanent headless failure', () async {
    final database = AppDatabase(NativeDatabase.memory());
    final platform = _FakeHeadlessPlatform(timezoneId: 'Mars/Olympus_Mons');
    addTearDown(database.close);
    await database.customSelect('SELECT 1').getSingle();
    await database.customUpdate('''
      UPDATE reminder_runtime_state
      SET requested_generation = 1
      WHERE singleton_id = 1
    ''');
    final root = ReminderHeadlessCompositionRoot(
      databaseFactory: () => database,
      closeDatabase: false,
      platform: platform,
      scheduler: platform.scheduler,
      nowUtc: () => DateTime.utc(2035, 8, 5, 1),
    );

    expect(await root.run(generation: 1), ReminderHeadlessRunResult.failure);
    expect(platform.probeCalls, 1);
    expect(platform.capacityCalls, 0);
    expect(platform.canaryCalls, isEmpty);
    final runtime = await database
        .select(database.reminderRuntimeState)
        .getSingle();
    expect(runtime.completedGeneration, 0);
  });

  test('settled retry at signed 64-bit max is a permanent failure', () async {
    const maxGeneration = 0x7FFFFFFFFFFFFFFF;
    final database = AppDatabase(NativeDatabase.memory());
    final platform = _FakeHeadlessPlatform();
    addTearDown(database.close);
    await database.customSelect('SELECT 1').getSingle();
    await database.customUpdate(
      '''
      UPDATE reminder_runtime_state
      SET requested_generation = ?, completed_generation = ?, retry_count = 1
      WHERE singleton_id = 1
    ''',
      variables: [Variable<int>(maxGeneration), Variable<int>(maxGeneration)],
    );
    final root = ReminderHeadlessCompositionRoot(
      databaseFactory: () => database,
      closeDatabase: false,
      platform: platform,
      scheduler: platform.scheduler,
      nowUtc: () => DateTime.utc(2035, 8, 5, 1),
    );

    expect(
      await root.run(generation: maxGeneration),
      ReminderHeadlessRunResult.failure,
    );
    final runtime = await database
        .select(database.reminderRuntimeState)
        .getSingle();
    expect(runtime.requestedGeneration, maxGeneration);
    expect(runtime.completedGeneration, maxGeneration);
    expect(platform.probeCalls, 0);
  });

  for (final timezoneId in ['Etc/UTC', 'UTC', 'Asia/Shanghai']) {
    test('known platform timezone $timezoneId still reconciles', () async {
      final database = AppDatabase(NativeDatabase.memory());
      final platform = _FakeHeadlessPlatform(timezoneId: timezoneId);
      addTearDown(database.close);
      await database.customSelect('SELECT 1').getSingle();
      await database.customUpdate('''
        UPDATE reminder_runtime_state
        SET requested_generation = 1
        WHERE singleton_id = 1
      ''');
      final root = ReminderHeadlessCompositionRoot(
        databaseFactory: () => database,
        closeDatabase: false,
        platform: platform,
        scheduler: platform.scheduler,
        nowUtc: () => DateTime.utc(2035, 8, 5, 1),
      );

      expect(await root.run(generation: 1), ReminderHeadlessRunResult.success);
      expect(platform.capacityCalls, 1);
      expect(platform.canaryCalls, [1]);
    });
  }
}

final class _FakeHeadlessPlatform implements ReminderHeadlessPlatform {
  _FakeHeadlessPlatform({
    this.timezoneId = 'Etc/UTC',
    this.probeFailuresRemaining = 0,
    this.canaryFailuresRemaining = 0,
    this.probeFailureCalls = const {},
    this.canaryFailureCalls = const {},
    LocalNotificationScheduler? scheduler,
  }) : scheduler = scheduler ?? _FakeNotificationScheduler();

  final String timezoneId;
  int probeFailuresRemaining;
  int canaryFailuresRemaining;
  final Set<int> probeFailureCalls;
  final Set<int> canaryFailureCalls;
  final LocalNotificationScheduler scheduler;
  int probeCalls = 0;
  int capacityCalls = 0;
  final List<int> canaryCalls = [];

  @override
  Future<ReminderHeadlessPlatformProbe> probe() async {
    probeCalls++;
    if (probeFailuresRemaining > 0) {
      probeFailuresRemaining--;
      throw StateError('Injected probe failure.');
    }
    if (probeFailureCalls.contains(probeCalls)) {
      throw StateError('Injected probe failure.');
    }
    return ReminderHeadlessPlatformProbe(timezoneId: timezoneId);
  }

  @override
  Future<int> capacity() async {
    capacityCalls++;
    return 128;
  }

  @override
  Future<void> runCanary({required int generation}) async {
    canaryCalls.add(generation);
    if (canaryFailuresRemaining > 0) {
      canaryFailuresRemaining--;
      throw StateError('Injected canary failure.');
    }
    if (canaryFailureCalls.contains(canaryCalls.length)) {
      throw StateError('Injected canary failure.');
    }
  }
}

final class _FakeNotificationScheduler implements LocalNotificationScheduler {
  _FakeNotificationScheduler({this.exactSchedulingAvailable = true});

  final bool exactSchedulingAvailable;
  final List<NotificationScheduleRequest> scheduleCalls = [];

  @override
  Future<int> capacity() async => 128;

  @override
  Future<NotificationSchedulerCapabilities> capabilities() async =>
      NotificationSchedulerCapabilities(
        runtimePermissionGranted: true,
        appNotificationsEnabled: true,
        channelEnabled: true,
        exactSchedulingAvailable: exactSchedulingAvailable,
      );

  @override
  Future<NotificationScheduleResult> schedule(
    NotificationScheduleRequest request,
  ) async {
    scheduleCalls.add(request);
    return NotificationScheduleResult(
      code: ScheduleResultCode.scheduled,
      actualMode: request.preferredMode,
    );
  }

  @override
  Future<NotificationCancelResult> cancel(
    NotificationCancelRequest request,
  ) async =>
      const NotificationCancelResult(code: CancelResultCode.platformFailure);
}

Future<void> _seedReminderHabit(AppDatabase database, DateTime nowUtc) async {
  const habitId = 'headless-exact-habit';
  final timestamp = nowUtc.millisecondsSinceEpoch;
  await database
      .into(database.habits)
      .insert(
        HabitsCompanion.insert(
          id: habitId,
          name: 'Headless exact habit',
          recordType: 'boolean',
          unit: 'done',
          targetValueMilli: 1000,
          widgetStepMilli: 1000,
          colorToken: 'blue',
          sortOrder: 0,
          status: 'active',
          startsOn: '2035-08-05',
          createdAtUtc: timestamp,
          updatedAtUtc: timestamp,
        ),
      );
  await database
      .into(database.habitScheduleVersions)
      .insert(
        HabitScheduleVersionsCompanion.insert(
          id: '$habitId-schedule',
          habitId: habitId,
          kind: 'weekdays',
          weekdaysMask: 0x7f,
          weeklyTargetDays: 7,
          dailyTargetValueMilli: 1000,
          effectiveFrom: BusinessDate(2035, 8, 5).toString(),
          createdAtUtc: timestamp,
        ),
      );
  final config = ReminderConfig.create(
    habitId: habitId,
    enabled: true,
    minuteOfDays: const [120],
    followUpCount: 0,
    followUpIntervalMinutes: 30,
  );
  await DriftReminderConfigRepository(
    database,
    nowUtc: () => nowUtc,
  ).save((config as ReminderConfigSuccess).value);
}
