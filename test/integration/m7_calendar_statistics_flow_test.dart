import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/settings/drift_app_settings_repository.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/core/time/device_time_context.dart';
import 'package:dailygram/features/calendar/application/calendar_projection_service.dart';
import 'package:dailygram/features/habits/application/habit_commands.dart';
import 'package:dailygram/features/habits/application/habit_transaction_service.dart';
import 'package:dailygram/features/habits/application/habit_management_controller.dart';
import 'package:dailygram/features/habits/data/drift_habit_repository.dart';
import 'package:dailygram/features/habits/data/drift_pause_repository.dart';
import 'package:dailygram/features/habits/data/drift_record_repository.dart';
import 'package:dailygram/features/habits/data/drift_schedule_repository.dart';
import 'package:dailygram/features/habits/domain/daily_requirement_projector.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_config_repository.dart';
import 'package:dailygram/features/records/application/historical_record_controller.dart';
import 'package:dailygram/features/statistics/application/habit_projection_invalidator.dart';
import 'package:dailygram/features/statistics/application/statistics_projection_service.dart';
import 'package:dailygram/features/statistics/data/drift_statistics_read_repository.dart';
import 'package:dailygram/features/statistics/domain/statistics_projection.dart';
import 'package:dailygram/features/widgets/application/widget_refresh_gateway.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'record, calendar and statistics stay coherent across lifecycle edits',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      await database.customSelect('SELECT 1').getSingle();

      var businessDate = BusinessDate.parse('2026-08-13');
      var nextIdentity = 0;
      final transactions = HabitTransactionService(
        database: database,
        settingsRepository: DriftAppSettingsRepository(database),
        reminderConfigRepository: DriftReminderConfigRepository(database),
        habitRepository: DriftHabitRepository(database),
        scheduleRepository: DriftScheduleRepository(database),
        pauseRepository: DriftPauseRepository(database),
        recordRepository: DriftRecordRepository(database),
        nowUtc: () => DateTime.utc(2026, 8, businessDate.day, 1),
        currentBusinessDate: () async => businessDate,
        nextId: () => 'm7-flow-${++nextIdentity}',
      );
      final weekdays = await transactions.createHabit(
        CreateHabitRequest(
          name: '工作日阅读',
          recordType: RecordType.count,
          unit: '次',
          targetValueMilli: 1000,
          widgetStepMilli: 1000,
          colorToken: 'blue',
          sortOrder: 0,
          startsOn: BusinessDate.parse('2026-08-03'),
          initialSchedule: const WeekdaysScheduleDraft(
            weekdaysMask: 0x1f,
            dailyTargetValueMilli: 1000,
          ),
        ),
      );
      final quota = await transactions.createHabit(
        CreateHabitRequest(
          name: '每周运动',
          recordType: RecordType.count,
          unit: '次',
          targetValueMilli: 1000,
          widgetStepMilli: 1000,
          colorToken: 'green',
          sortOrder: 1,
          startsOn: BusinessDate.parse('2026-08-03'),
          initialSchedule: const WeeklyQuotaScheduleDraft(
            weeklyTargetDays: 2,
            dailyTargetValueMilli: 1000,
          ),
        ),
      );
      final weekdayId = weekdays.habitId!;
      final quotaId = quota.habitId!;
      final reader = DriftStatisticsReadRepository(database);
      const statistics = StatisticsProjectionService();
      const calendar = CalendarProjectionService();
      final month = CalendarMonthKey(2026, 8);
      final monthKey = StatisticsPeriodKey(
        period: StatisticsPeriod.month,
        anchorBusinessDate: month.fromInclusive,
      );

      Future<CalendarMonthProjection> loadCalendar() async {
        final snapshot = await reader.loadPeriod(
          habitIds: {weekdayId, quotaId},
          fromInclusive: monthKey.projectionFromInclusive,
          toInclusive: monthKey.projectionToInclusive,
        );
        return calendar.project(
          snapshot: snapshot,
          month: month,
          asOf: businessDate,
        );
      }

      final editedDate = BusinessDate.parse('2026-08-05');
      var projection = await loadCalendar();
      expect(
        projection
            .day(editedDate)!
            .habits
            .singleWhere((value) => value.habitId == weekdayId)
            .record,
        isNull,
      );

      await _setHistorical(transactions, habitId: weekdayId, date: editedDate);
      projection = await loadCalendar();
      expect(
        projection
            .day(editedDate)!
            .habits
            .singleWhere((value) => value.habitId == weekdayId)
            .record
            ?.isComplete,
        isTrue,
        reason: '补录提交后必须立即改变同月月历，而不是等待重启或手工刷新。',
      );

      final quotaMonday = BusinessDate.parse('2026-08-10');
      await _setHistorical(transactions, habitId: quotaId, date: quotaMonday);
      projection = await loadCalendar();
      expect(
        projection
            .day(quotaMonday)!
            .habits
            .singleWhere((value) => value.habitId == quotaId)
            .quotaProgress
            ?.completedDays,
        1,
      );
      await _setHistorical(
        transactions,
        habitId: quotaId,
        date: quotaMonday.addDays(1),
      );
      await transactions.recordToday(
        TodayRecordRequest(
          habitId: weekdayId,
          timezoneId: 'Asia/Shanghai',
          utcOffsetMinutes: 480,
          writeSource: WriteSource.app,
          action: const TodaySetValue(valueMilli: 1000),
        ),
      );
      projection = await loadCalendar();
      final quotaProgress = projection
          .day(quotaMonday)!
          .habits
          .singleWhere((value) => value.habitId == quotaId)
          .quotaProgress!;
      expect(quotaProgress.completedDays, 2);
      expect(quotaProgress.effectiveTargetDays, 2);

      final weekKey = StatisticsPeriodKey(
        period: StatisticsPeriod.week,
        anchorBusinessDate: businessDate,
      );
      final weekSnapshot = await reader.loadPeriod(
        habitIds: {weekdayId, quotaId},
        fromInclusive: weekKey.projectionFromInclusive,
        toInclusive: weekKey.projectionToInclusive,
      );
      final overview = statistics.projectOverview(
        snapshot: weekSnapshot,
        key: weekKey,
        asOf: businessDate,
      );
      expect(overview.byHabit[quotaId]?.completedUnits, 2);
      expect(overview.aggregate.completedUnits, 3);
      final trend = statistics.projectTrend(
        snapshot: weekSnapshot,
        habitId: quotaId,
        key: weekKey,
        asOf: businessDate,
      );
      expect(
        trend
            .where((point) => point.complete)
            .map((point) => point.businessDate),
        [quotaMonday, quotaMonday.addDays(1)],
      );

      businessDate = BusinessDate.parse('2026-08-14');
      final archived = await transactions.archiveHabitWithProjection(
        ArchiveHabitRequest(habitId: weekdayId),
      );
      expect(archived.didMutate, isTrue);
      businessDate = BusinessDate.parse('2026-08-16');
      final restored = await transactions.restoreHabitWithProjection(
        RestoreHabitRequest(habitId: weekdayId),
      );
      expect(restored.didMutate, isTrue);

      projection = await loadCalendar();
      for (final date in [
        BusinessDate.parse('2026-08-14'),
        BusinessDate.parse('2026-08-15'),
      ]) {
        final row = projection
            .day(date)!
            .habits
            .singleWhere((value) => value.habitId == weekdayId);
        expect(row.source, DailyRequirementSource.paused);
        expect(row.eligible, isFalse);
        expect(row.required, isFalse);
      }
      expect(
        (await DriftHabitRepository(database).getById(weekdayId))?.status,
        HabitStatus.active,
      );
    },
  );

  test(
    'real controllers refresh observed calendar overview trend and lifetime',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      await database.customSelect('SELECT 1').getSingle();
      var businessDate = BusinessDate.parse('2026-08-13');
      var nextIdentity = 0;
      final transactions = HabitTransactionService(
        database: database,
        settingsRepository: DriftAppSettingsRepository(database),
        reminderConfigRepository: DriftReminderConfigRepository(database),
        habitRepository: DriftHabitRepository(database),
        scheduleRepository: DriftScheduleRepository(database),
        pauseRepository: DriftPauseRepository(database),
        recordRepository: DriftRecordRepository(database),
        nowUtc: () => DateTime.utc(2026, 8, businessDate.day, 1),
        currentBusinessDate: () async => businessDate,
        nextId: () => 'm7-provider-${++nextIdentity}',
      );
      final weekdays = await transactions.createHabit(
        CreateHabitRequest(
          name: '工作日阅读',
          recordType: RecordType.count,
          unit: '次',
          targetValueMilli: 1000,
          widgetStepMilli: 1000,
          colorToken: 'blue',
          sortOrder: 0,
          startsOn: BusinessDate.parse('2026-08-03'),
          initialSchedule: const WeekdaysScheduleDraft(
            weekdaysMask: 0x1f,
            dailyTargetValueMilli: 1000,
          ),
        ),
      );
      final quota = await transactions.createHabit(
        CreateHabitRequest(
          name: '每周运动',
          recordType: RecordType.count,
          unit: '次',
          targetValueMilli: 1000,
          widgetStepMilli: 1000,
          colorToken: 'green',
          sortOrder: 1,
          startsOn: BusinessDate.parse('2026-08-03'),
          initialSchedule: const WeeklyQuotaScheduleDraft(
            weeklyTargetDays: 2,
            dailyTargetValueMilli: 1000,
          ),
        ),
      );
      final weekdayId = weekdays.habitId!;
      final quotaId = quota.habitId!;
      final month = CalendarMonthKey(2026, 8);
      final week = StatisticsPeriodKey(
        period: StatisticsPeriod.week,
        anchorBusinessDate: businessDate,
      );
      final weekdayTrend = HabitTrendKey(
        habitId: weekdayId,
        period: StatisticsPeriod.week,
        anchorBusinessDate: businessDate,
      );
      final lifetimeKey = HabitLifetimeKey(weekdayId);
      final container = ProviderContainer.test(
        retry: (_, _) => null,
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          habitTransactionServiceProvider.overrideWithValue(transactions),
          currentBusinessDateProvider.overrideWith((ref) async => businessDate),
          deviceTimeContextSourceProvider.overrideWithValue(
            const _ShanghaiTimeSource(),
          ),
          widgetRefreshGatewayProvider.overrideWithValue(
            const _NoopWidgetRefreshGateway(),
          ),
        ],
      );
      addTearDown(container.dispose);
      final subscriptions = [
        container.listen(calendarMonthProvider(month), (_, _) {}),
        container.listen(statisticsOverviewProvider(week), (_, _) {}),
        container.listen(habitTrendProvider(weekdayTrend), (_, _) {}),
        container.listen(habitLifetimeProvider(lifetimeKey), (_, _) {}),
      ];
      addTearDown(() {
        for (final subscription in subscriptions) {
          subscription.close();
        }
      });
      await Future.wait([
        container.read(calendarMonthProvider(month).future),
        container.read(statisticsOverviewProvider(week).future),
        container.read(habitTrendProvider(weekdayTrend).future),
        container.read(habitLifetimeProvider(lifetimeKey).future),
      ]);

      final historical = container.read(historicalRecordControllerProvider);
      Future<void> write(String habitId, String date) async {
        final result = await historical.setValue(
          HistoricalRecordKey(
            habitId: habitId,
            businessDate: BusinessDate.parse(date),
          ),
          1000,
        );
        expect(result, HistoricalRecordWriteResult.success);
        await _pumpContainer(container);
      }

      await write(weekdayId, '2026-08-05');
      var calendar = await container.read(calendarMonthProvider(month).future);
      expect(
        calendar
            .day(BusinessDate.parse('2026-08-05'))!
            .habits
            .singleWhere((value) => value.habitId == weekdayId)
            .record
            ?.isComplete,
        isTrue,
        reason:
            'Observed calendar provider must refresh after the controller commit.',
      );

      await write(quotaId, '2026-08-10');
      await write(quotaId, '2026-08-11');
      await write(weekdayId, '2026-08-13');
      var overview = await container.read(
        statisticsOverviewProvider(week).future,
      );
      expect(overview.aggregate.completedUnits, 3);
      final lifetimeBefore = await container.read(
        habitLifetimeProvider(lifetimeKey).future,
      );
      expect(lifetimeBefore?.cumulativeAchievedHabitDays, 2);

      businessDate = BusinessDate.parse('2026-08-14');
      container.invalidate(currentBusinessDateProvider);
      await _pumpContainer(container);
      final management = container.read(habitManagementControllerProvider);
      expect(
        await management.archive(weekdayId),
        HabitManagementWriteResult.success,
      );
      await _pumpContainer(container);
      businessDate = BusinessDate.parse('2026-08-16');
      container.invalidate(currentBusinessDateProvider);
      await _pumpContainer(container);
      expect(
        await management.restore(weekdayId),
        HabitManagementWriteResult.success,
      );
      await _pumpContainer(container);

      calendar = await container.read(calendarMonthProvider(month).future);
      for (final date in ['2026-08-14', '2026-08-15']) {
        final row = calendar
            .day(BusinessDate.parse(date))!
            .habits
            .singleWhere((value) => value.habitId == weekdayId);
        expect(row.source, DailyRequirementSource.paused);
        expect(row.required, isFalse);
        expect(row.eligible, isFalse);
      }
      final trend = await container.read(
        habitTrendProvider(weekdayTrend).future,
      );
      for (final date in ['2026-08-14', '2026-08-15']) {
        final point = trend!.singleWhere(
          (value) => value.businessDate == BusinessDate.parse(date),
        );
        expect(point.eligible, isFalse);
        expect(point.complete, isFalse);
      }
      overview = await container.read(statisticsOverviewProvider(week).future);
      expect(overview.aggregate.completedUnits, 3);
      final lifetimeAfter = await container.read(
        habitLifetimeProvider(lifetimeKey).future,
      );
      expect(
        lifetimeAfter?.currentContinuity,
        lifetimeBefore?.currentContinuity,
        reason: 'The archived interval is neutral and must not create a miss.',
      );
      expect(lifetimeAfter?.cumulativeAchievedHabitDays, 2);
    },
  );
}

Future<void> _pumpContainer(ProviderContainer container) async {
  await Future<void>.delayed(Duration.zero);
  await container.pump();
  await Future<void>.delayed(Duration.zero);
  await container.pump();
}

final class _ShanghaiTimeSource implements DeviceTimeContextSource {
  const _ShanghaiTimeSource();

  @override
  Future<DeviceTimeContext> current() async => const DeviceTimeContext(
    timezoneId: 'Asia/Shanghai',
    utcOffsetMinutes: 480,
  );
}

final class _NoopWidgetRefreshGateway implements WidgetRefreshGateway {
  const _NoopWidgetRefreshGateway();

  @override
  Future<void> refresh() async {}
}

Future<void> _setHistorical(
  HabitTransactionService transactions, {
  required String habitId,
  required BusinessDate date,
}) async {
  final result = await transactions.recordHistorical(
    HistoricalRecordRequest(
      habitId: habitId,
      businessDate: date,
      timezoneId: 'Asia/Shanghai',
      utcOffsetMinutes: 480,
      writeSource: WriteSource.app,
      action: const HistoricalSetValue(valueMilli: 1000),
    ),
  );
  expect(result?.record?.isComplete, isTrue);
}
