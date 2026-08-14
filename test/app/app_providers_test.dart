import 'dart:async';

import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/core/settings/app_settings_repository.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/core/time/device_time_context.dart';
import 'package:dailygram/features/habits/application/habit_commands.dart';
import 'package:dailygram/features/habits/application/habit_management_controller.dart';
import 'package:dailygram/features/habits/application/habit_transaction_service.dart';
import 'package:dailygram/features/habits/application/history_projection_service.dart';
import 'package:dailygram/features/habits/data/drift_habit_repository.dart';
import 'package:dailygram/features/habits/data/drift_pause_repository.dart';
import 'package:dailygram/features/habits/data/drift_record_repository.dart';
import 'package:dailygram/features/habits/data/drift_schedule_repository.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/reminders/application/reminder_config_initializer.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_config_repository.dart';
import 'package:dailygram/features/records/application/historical_record_controller.dart';
import 'package:dailygram/features/statistics/data/drift_statistics_read_repository.dart';
import 'package:dailygram/features/statistics/application/habit_projection_invalidator.dart';
import 'package:dailygram/features/today/application/today_record_controller.dart';
import 'package:dailygram/features/widgets/application/widget_refresh_gateway.dart';
import 'package:flutter/foundation.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'settings provider exposes reminder writes on one repository instance',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      final container = ProviderContainer.test(
        overrides: [
          appDatabaseFactoryProvider.overrideWithValue(() => database),
        ],
      );
      addTearDown(container.dispose);

      final first = container.read(appSettingsRepositoryProvider);
      final second = container.read(appSettingsRepositoryProvider);
      expect(second, same(first));

      await first.setNotificationPrivacy(true);
      await first.setFollowUpDefault(
        const FollowUpDefault(enabled: true, intervalMinutes: 60, count: 1),
      );
      await first.setReminderPrecisionMode(
        ReminderPrecisionMode.exactPreferred,
      );

      final preferences = await first.load();
      expect(preferences.notificationPrivacy, isTrue);
      expect(preferences.followUpDefault.intervalMinutes, 60);
      expect(
        preferences.reminderPrecisionMode,
        ReminderPrecisionMode.exactPreferred,
      );
    },
  );

  test('reminder providers are reachable through the composition root', () {
    final database = AppDatabase(NativeDatabase.memory());
    final container = ProviderContainer.test(
      overrides: [appDatabaseFactoryProvider.overrideWithValue(() => database)],
    );
    addTearDown(container.dispose);

    final repository = container.read(reminderConfigRepositoryProvider);
    final initializer = container.read(reminderConfigInitializerProvider);

    expect(repository, isA<DriftReminderConfigRepository>());
    expect(initializer, isA<ReminderConfigInitializer>());
    expect(initializer.configRepository, same(repository));
    expect(
      initializer.settingsRepository,
      same(container.read(appSettingsRepositoryProvider)),
    );
  });

  test('production habit service creates the current reminder seed', () async {
    final database = AppDatabase(NativeDatabase.memory());
    final ids = _IdQueue([
      '11111111-1111-4111-8111-111111111111',
      '22222222-2222-4222-8222-222222222222',
    ]);
    final container = ProviderContainer.test(
      overrides: [
        appDatabaseFactoryProvider.overrideWithValue(() => database),
        utcNowProvider.overrideWithValue(() => DateTime.utc(2026, 8, 3)),
        uuidV4Provider.overrideWithValue(ids.next),
      ],
    );
    addTearDown(container.dispose);
    await container
        .read(appSettingsRepositoryProvider)
        .setFollowUpDefault(
          const FollowUpDefault(enabled: true, intervalMinutes: 120, count: 3),
        );

    await container
        .read(habitTransactionServiceProvider)
        .createHabit(
          CreateHabitRequest(
            name: 'Read',
            recordType: RecordType.count,
            unit: 'pages',
            targetValueMilli: 10000,
            widgetStepMilli: 1000,
            colorToken: 'blue',
            sortOrder: 0,
            startsOn: BusinessDate.parse('2026-08-03'),
            initialSchedule: const WeekdaysScheduleDraft(
              weekdaysMask: 0x1f,
              dailyTargetValueMilli: 10000,
            ),
          ),
        );

    final config = await container
        .read(reminderConfigRepositoryProvider)
        .load('11111111-1111-4111-8111-111111111111');
    expect(config.enabled, isFalse);
    expect(config.minuteOfDays, isEmpty);
    expect(config.followUpCount, 3);
    expect(config.followUpIntervalMinutes, 120);
  });

  test(
    'recomputes the Shanghai business date when rollover settings change',
    () async {
      final settings = _SettingsFake(
        const AppPreferences(
          themeMode: AppThemePreference.system,
          rolloverMinute: 0,
          onboardingComplete: false,
        ),
      );
      addTearDown(settings.close);
      final container = ProviderContainer.test(
        retry: (_, _) => null,
        overrides: [
          appSettingsRepositoryProvider.overrideWithValue(settings),
          deviceTimeContextSourceProvider.overrideWithValue(
            const _DeviceTimeSourceFake(
              DeviceTimeContext(
                timezoneId: 'Asia/Shanghai',
                utcOffsetMinutes: 480,
              ),
            ),
          ),
          utcNowProvider.overrideWithValue(
            () => DateTime.parse('2026-08-01T19:00:00Z'),
          ),
        ],
      );
      container.listen(currentBusinessDateProvider, (_, _) {});

      expect(
        await container.read(currentBusinessDateProvider.future),
        BusinessDate.parse('2026-08-02'),
      );

      await settings.setRolloverMinute(240);
      await container.pump();

      expect(
        await container.read(currentBusinessDateProvider.future),
        BusinessDate.parse('2026-08-01'),
      );
    },
  );

  test(
    'propagates the device-time failure identity, cause, and stack',
    () async {
      final cause = Object();
      final PlatformFailure failure = PlatformFailure(
        code: 'device_time_unavailable',
        userMessage: '暂时无法读取设备时间信息，请稍后重试',
        cause: cause,
      );
      final sourceStack = StackTrace.fromString('device-time-source-sentinel');
      final settings = _SettingsFake(const AppPreferences.defaults());
      addTearDown(settings.close);
      final container = ProviderContainer.test(
        retry: (_, _) => null,
        overrides: [
          appSettingsRepositoryProvider.overrideWithValue(settings),
          deviceTimeContextSourceProvider.overrideWithValue(
            _FailingDeviceTimeSource(failure, sourceStack),
          ),
          utcNowProvider.overrideWithValue(
            () => DateTime.parse('2026-08-01T19:00:00Z'),
          ),
        ],
      );
      container.listen(currentBusinessDateProvider, (_, _) {});

      final captured = await _captureFailure(
        () => container.read(currentBusinessDateProvider.future),
      );

      expect(captured.error, same(failure));
      expect(
        (captured.error as PlatformFailure).code,
        'device_time_unavailable',
      );
      expect((captured.error as PlatformFailure).cause, same(cause));
      expect(
        captured.stack.toString(),
        contains('device-time-source-sentinel'),
      );
    },
  );

  test(
    'business date resolver reads a fresh UTC instant on every call',
    () async {
      final settings = _SettingsFake(
        const AppPreferences(
          themeMode: AppThemePreference.system,
          rolloverMinute: 240,
          onboardingComplete: false,
        ),
      );
      addTearDown(settings.close);
      var utcNow = DateTime.parse('2026-08-01T19:59:00Z');
      final container = ProviderContainer.test(
        retry: (_, _) => null,
        overrides: [
          appSettingsRepositoryProvider.overrideWithValue(settings),
          deviceTimeContextSourceProvider.overrideWithValue(
            const _DeviceTimeSourceFake(
              DeviceTimeContext(
                timezoneId: 'Asia/Shanghai',
                utcOffsetMinutes: 480,
              ),
            ),
          ),
          utcNowProvider.overrideWithValue(() => utcNow),
        ],
      );

      final resolver = container.read(businessDateResolverProvider);

      expect(await resolver(), BusinessDate.parse('2026-08-01'));
      utcNow = DateTime.parse('2026-08-01T20:00:00Z');
      expect(await resolver(), BusinessDate.parse('2026-08-02'));
    },
  );

  test('responsive business date advances on the next refresh tick', () async {
    final settings = _SettingsFake(
      const AppPreferences(
        themeMode: AppThemePreference.system,
        rolloverMinute: 240,
        onboardingComplete: false,
      ),
    );
    final ticks = StreamController<int>.broadcast();
    addTearDown(settings.close);
    addTearDown(ticks.close);
    var utcNow = DateTime.parse('2026-08-01T19:59:00Z');
    final firstDate = Completer<BusinessDate>();
    final secondDate = Completer<BusinessDate>();
    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        appSettingsRepositoryProvider.overrideWithValue(settings),
        deviceTimeContextSourceProvider.overrideWithValue(
          const _DeviceTimeSourceFake(
            DeviceTimeContext(
              timezoneId: 'Asia/Shanghai',
              utcOffsetMinutes: 480,
            ),
          ),
        ),
        utcNowProvider.overrideWithValue(() => utcNow),
        businessDateRefreshProvider.overrideWith((ref) => ticks.stream),
      ],
    );
    container.listen(currentBusinessDateProvider, (_, next) {
      if (next case AsyncData(:final value)) {
        if (value == BusinessDate.parse('2026-08-01') &&
            !firstDate.isCompleted) {
          firstDate.complete(value);
        }
        if (value == BusinessDate.parse('2026-08-02') &&
            !secondDate.isCompleted) {
          secondDate.complete(value);
        }
      }
    });

    ticks.add(0);
    expect(
      await firstDate.future.timeout(const Duration(seconds: 2)),
      BusinessDate.parse('2026-08-01'),
    );

    utcNow = DateTime.parse('2026-08-01T20:00:00Z');
    ticks.add(1);
    expect(
      await secondDate.future.timeout(const Duration(seconds: 2)),
      BusinessDate.parse('2026-08-02'),
    );
  });

  test(
    'habit service awaits an overridden resolver without provider preheating',
    () async {
      final database = _CountingAppDatabase();
      final dateCompleter = Completer<BusinessDate>();
      final ids = _IdQueue([
        '11111111-1111-4111-8111-111111111111',
        '22222222-2222-4222-8222-222222222222',
        '33333333-3333-4333-8333-333333333333',
      ]);
      var resolverCalls = 0;
      final container = ProviderContainer.test(
        overrides: [
          appDatabaseFactoryProvider.overrideWithValue(() => database),
          businessDateResolverProvider.overrideWithValue(() {
            resolverCalls += 1;
            return dateCompleter.future;
          }),
          utcNowProvider.overrideWithValue(() => DateTime.utc(2026, 8, 1, 1)),
          uuidV4Provider.overrideWithValue(ids.next),
        ],
      );
      final service = container.read(habitTransactionServiceProvider);
      final startsOn = BusinessDate.parse('2026-08-01');
      await service.createHabit(
        CreateHabitRequest(
          name: 'Read',
          recordType: RecordType.count,
          unit: 'pages',
          targetValueMilli: 10000,
          widgetStepMilli: 1000,
          colorToken: 'blue',
          sortOrder: 0,
          startsOn: startsOn,
          initialSchedule: const WeekdaysScheduleDraft(
            weekdaysMask: 0x7f,
            dailyTargetValueMilli: 10000,
          ),
        ),
      );
      var pauseCompleted = false;

      final pause = service
          .pauseHabit(
            const PauseHabitRequest(
              habitId: '11111111-1111-4111-8111-111111111111',
            ),
          )
          .whenComplete(() => pauseCompleted = true);
      await Future<void>.delayed(Duration.zero);

      expect(resolverCalls, 1);
      expect(pauseCompleted, isFalse);

      dateCompleter.complete(startsOn);
      await pause;

      expect(
        (await container
                .read(habitRepositoryProvider)
                .getById('11111111-1111-4111-8111-111111111111'))
            ?.status,
        HabitStatus.paused,
      );
    },
  );

  test('owns one database and closes it exactly once on dispose', () async {
    final database = _CountingAppDatabase();
    var factoryCalls = 0;
    final container = ProviderContainer(
      overrides: [
        appDatabaseFactoryProvider.overrideWithValue(() {
          factoryCalls += 1;
          return database;
        }),
      ],
    );

    expect(container.read(appDatabaseProvider), same(database));
    expect(container.read(appDatabaseProvider), same(database));
    expect(factoryCalls, 1);

    container.dispose();
    await database.closed;
    container.dispose();

    expect(database.closeCalls, 1);
  });

  test(
    'all Drift repositories and services reuse the composition-root database',
    () async {
      final database = _CountingAppDatabase();
      var factoryCalls = 0;
      final container = ProviderContainer.test(
        overrides: [
          appDatabaseFactoryProvider.overrideWithValue(() {
            factoryCalls += 1;
            return database;
          }),
        ],
      );

      expect(
        container.read(habitRepositoryProvider),
        isA<DriftHabitRepository>(),
      );
      expect(
        container.read(scheduleRepositoryProvider),
        isA<DriftScheduleRepository>(),
      );
      expect(
        container.read(pauseRepositoryProvider),
        isA<DriftPauseRepository>(),
      );
      expect(
        container.read(recordRepositoryProvider),
        isA<DriftRecordRepository>(),
      );
      expect(
        container.read(reminderConfigRepositoryProvider),
        isA<DriftReminderConfigRepository>(),
      );
      expect(
        container.read(statisticsReadRepositoryProvider),
        isA<DriftStatisticsReadRepository>(),
      );
      expect(
        container.read(reminderConfigInitializerProvider),
        isA<ReminderConfigInitializer>(),
      );
      expect(
        container.read(habitTransactionServiceProvider),
        isA<HabitTransactionService>(),
      );
      expect(
        container.read(historyProjectionServiceProvider),
        isA<HistoryProjectionService>(),
      );
      expect(container.read(appDatabaseProvider), same(database));
      expect(factoryCalls, 1);
    },
  );

  test('all durable write refresh callbacks use one widget gateway', () async {
    final gateway = _WidgetRefreshGatewayFake();
    final invalidator = _HabitProjectionInvalidatorFake();
    final container = ProviderContainer.test(
      overrides: [
        widgetRefreshGatewayProvider.overrideWithValue(gateway),
        habitProjectionInvalidatorProvider.overrideWithValue(invalidator),
      ],
    );
    addTearDown(container.dispose);

    container.read(todayRecordRefreshProvider)(
      TodayRecordRefresh(
        habitId: 'today-habit',
        businessDate: BusinessDate.parse('2026-08-12'),
        scheduleKind: ScheduleKind.weekdays,
      ),
    );
    container.read(historicalRecordRefreshProvider)(
      HistoricalRecordRefresh(
        key: HistoricalRecordKey(
          habitId: 'history-habit',
          businessDate: BusinessDate.parse('2026-08-11'),
        ),
        scheduleKind: ScheduleKind.weekdays,
      ),
    );
    container.read(habitManagementRefreshProvider)(
      HabitManagementRefresh(
        habitIds: const {'habit'},
        affectsToday: true,
        projectionChange: HabitManagementProjectionChange.delete,
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(gateway.calls, 3);
    expect(invalidator.records, [
      (
        habitId: 'today-habit',
        date: BusinessDate.parse('2026-08-12'),
        scheduleKind: ScheduleKind.weekdays,
      ),
      (
        habitId: 'history-habit',
        date: BusinessDate.parse('2026-08-11'),
        scheduleKind: ScheduleKind.weekdays,
      ),
    ]);
    expect(invalidator.deleted, ['habit']);
  });

  test('habit refresh emits exact schedule and lifecycle boundaries', () async {
    final invalidator = _HabitProjectionInvalidatorFake();
    final gateway = _WidgetRefreshGatewayFake();
    final today = BusinessDate.parse('2026-08-14');
    final effectiveFrom = BusinessDate.parse('2026-08-17');
    final pause = PauseProjectionCommit(
      habitId: 'habit',
      startsOn: today,
      previousEndsOn: null,
      currentEndsOn: BusinessDate.parse('2026-08-15'),
    );
    var resolverCalls = 0;
    final container = ProviderContainer.test(
      overrides: [
        habitProjectionInvalidatorProvider.overrideWithValue(invalidator),
        widgetRefreshGatewayProvider.overrideWithValue(gateway),
        businessDateResolverProvider.overrideWithValue(() async {
          resolverCalls += 1;
          throw StateError('post-commit date must not be resolved');
        }),
      ],
    );
    addTearDown(container.dispose);
    final refresh = container.read(habitManagementRefreshProvider);

    refresh(
      HabitManagementRefresh(
        habitIds: const {'habit'},
        projectionChange: HabitManagementProjectionChange.pause,
        pauseProjectionCommit: pause,
      ),
    );
    refresh(
      HabitManagementRefresh(
        habitIds: const {'habit'},
        projectionChange: HabitManagementProjectionChange.schedule,
        projectionBoundary: effectiveFrom,
      ),
    );
    refresh(
      HabitManagementRefresh(
        habitIds: const {'habit'},
        projectionChange: HabitManagementProjectionChange.lifecycle,
        projectionBoundary: today,
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(invalidator.schedules, [(habitId: 'habit', from: effectiveFrom)]);
    expect(invalidator.pauses, [pause]);
    expect(invalidator.lifecycles, [(habitId: 'habit', from: today)]);
    expect(resolverCalls, 0);
    expect(gateway.calls, 3);
  });

  test(
    'statistics resume reports a fixed error without escaping lifecycle',
    () async {
      final invalidator = _HabitProjectionInvalidatorFake();
      final container = ProviderContainer.test(
        overrides: [
          habitProjectionInvalidatorProvider.overrideWithValue(invalidator),
          businessDateResolverProvider.overrideWithValue(
            () async => throw StateError('private timezone'),
          ),
        ],
      );
      addTearDown(container.dispose);
      final previous = FlutterError.onError;
      FlutterErrorDetails? reported;
      FlutterError.onError = (details) => reported = details;
      addTearDown(() => FlutterError.onError = previous);

      await expectLater(
        container.read(statisticsExternalResumeProvider)(),
        completes,
      );

      expect(invalidator.external, isEmpty);
      expect(reported?.exception, isA<StateError>());
      expect(reported?.library, 'DailyGram statistics');
      expect(reported.toString(), isNot(contains('private timezone')));
    },
  );

  test(
    'widget refresh failure is reported without escaping durable callback',
    () async {
      final gateway = _WidgetRefreshGatewayFake()
        ..failure = StateError('private');
      final container = ProviderContainer.test(
        overrides: [widgetRefreshGatewayProvider.overrideWithValue(gateway)],
      );
      addTearDown(container.dispose);
      final previous = FlutterError.onError;
      FlutterErrorDetails? reported;
      FlutterError.onError = (details) => reported = details;
      addTearDown(() => FlutterError.onError = previous);

      expect(
        () => container.read(todayRecordRefreshProvider)(
          const TodayRecordRefresh(habitId: 'habit'),
        ),
        returnsNormally,
      );
      await Future<void>.delayed(Duration.zero);

      expect(reported?.exception, isA<StateError>());
      expect(reported?.library, 'DailyGram widgets');
      expect(reported.toString(), isNot(contains('private')));
    },
  );
}

final class _WidgetRefreshGatewayFake implements WidgetRefreshGateway {
  int calls = 0;
  Object? failure;

  @override
  Future<void> refresh() async {
    calls += 1;
    final error = failure;
    if (error != null) throw error;
  }
}

final class _HabitProjectionInvalidatorFake
    implements HabitProjectionInvalidator {
  final records =
      <({String habitId, BusinessDate date, ScheduleKind? scheduleKind})>[];
  final deleted = <String>[];
  final external = <BusinessDate>[];
  final schedules = <({String habitId, BusinessDate from})>[];
  final lifecycles = <({String habitId, BusinessDate from})>[];
  final pauses = <PauseProjectionCommit>[];

  @override
  void recordCommitted({
    required String habitId,
    required BusinessDate date,
    required ScheduleKind? scheduleKind,
  }) {
    records.add((habitId: habitId, date: date, scheduleKind: scheduleKind));
  }

  @override
  void habitDeleted(String habitId) => deleted.add(habitId);

  @override
  void externalCurrentPeriodChanged(BusinessDate today) => external.add(today);

  @override
  void lifecycleCommitted({
    required String habitId,
    required BusinessDate from,
  }) => lifecycles.add((habitId: habitId, from: from));

  @override
  void observe(Object key) {}

  @override
  void pauseCommitted(PauseProjectionCommit commit) => pauses.add(commit);

  @override
  void scheduleCommitted({
    required String habitId,
    required BusinessDate effectiveFrom,
  }) => schedules.add((habitId: habitId, from: effectiveFrom));

  @override
  void unobserve(Object key) {}
}

final class _CountingAppDatabase extends AppDatabase {
  _CountingAppDatabase() : super(NativeDatabase.memory());

  final Completer<void> _closed = Completer<void>();
  int closeCalls = 0;

  Future<void> get closed => _closed.future;

  @override
  Future<void> close() async {
    closeCalls += 1;
    try {
      await super.close();
    } finally {
      if (!_closed.isCompleted) {
        _closed.complete();
      }
    }
  }
}

final class _DeviceTimeSourceFake implements DeviceTimeContextSource {
  const _DeviceTimeSourceFake(this.value);

  final DeviceTimeContext value;

  @override
  Future<DeviceTimeContext> current() async => value;
}

final class _FailingDeviceTimeSource implements DeviceTimeContextSource {
  const _FailingDeviceTimeSource(this.failure, this.stack);

  final PlatformFailure failure;
  final StackTrace stack;

  @override
  Future<DeviceTimeContext> current() async {
    Error.throwWithStackTrace(failure, stack);
  }
}

final class _SettingsFake implements AppSettingsRepository {
  _SettingsFake(this.value);

  AppPreferences value;
  final StreamController<AppPreferences> _changes =
      StreamController<AppPreferences>.broadcast();

  Future<void> close() => _changes.close();

  @override
  Future<AppPreferences> load() async => value;

  @override
  Stream<AppPreferences> watch() async* {
    yield value;
    yield* _changes.stream;
  }

  @override
  Future<void> setOnboardingComplete(bool value) async {}

  @override
  Future<void> setNotificationPrivacy(bool notificationPrivacy) async {
    value = AppPreferences(
      themeMode: value.themeMode,
      rolloverMinute: value.rolloverMinute,
      onboardingComplete: value.onboardingComplete,
      notificationPrivacy: notificationPrivacy,
      followUpDefault: value.followUpDefault,
      reminderPrecisionMode: value.reminderPrecisionMode,
    );
    _changes.add(value);
  }

  @override
  Future<void> setFollowUpDefault(FollowUpDefault followUpDefault) async {
    value = AppPreferences(
      themeMode: value.themeMode,
      rolloverMinute: value.rolloverMinute,
      onboardingComplete: value.onboardingComplete,
      notificationPrivacy: value.notificationPrivacy,
      followUpDefault: followUpDefault,
      reminderPrecisionMode: value.reminderPrecisionMode,
    );
    _changes.add(value);
  }

  @override
  Future<void> setReminderPrecisionMode(
    ReminderPrecisionMode reminderPrecisionMode,
  ) async {
    value = AppPreferences(
      themeMode: value.themeMode,
      rolloverMinute: value.rolloverMinute,
      onboardingComplete: value.onboardingComplete,
      notificationPrivacy: value.notificationPrivacy,
      followUpDefault: value.followUpDefault,
      reminderPrecisionMode: reminderPrecisionMode,
    );
    _changes.add(value);
  }

  @override
  Future<void> setRolloverMinute(int minuteOfDay) async {
    value = AppPreferences(
      themeMode: value.themeMode,
      rolloverMinute: minuteOfDay,
      onboardingComplete: value.onboardingComplete,
      notificationPrivacy: value.notificationPrivacy,
      followUpDefault: value.followUpDefault,
      reminderPrecisionMode: value.reminderPrecisionMode,
    );
    _changes.add(value);
  }

  @override
  Future<void> setThemeMode(AppThemePreference value) async {}
}

Future<({Object error, StackTrace stack})> _captureFailure(
  Future<Object?> Function() action,
) async {
  try {
    await action();
  } catch (error, stack) {
    return (error: error, stack: stack);
  }
  throw StateError('Expected action to fail.');
}

final class _IdQueue {
  _IdQueue(this._ids);

  final List<String> _ids;
  var _index = 0;

  String next() => _ids[_index++];
}
