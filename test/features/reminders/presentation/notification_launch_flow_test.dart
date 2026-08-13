import 'dart:async';

import 'package:dailygram/app/app.dart';
import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/app/providers/reminder_providers.dart';
import 'package:dailygram/app/routing/app_router.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/core/settings/app_settings_repository.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary_repository.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_repository.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/onboarding/presentation/onboarding_page.dart';
import 'package:dailygram/features/reminders/application/pending_notification_target.dart';
import 'package:dailygram/features/reminders/data/method_channel_notification_launch_source.dart';
import 'package:dailygram/features/reminders/domain/reminder_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('cold launch keeps startup gate before opening an active habit', (
    tester,
  ) async {
    final settings = _SettingsRepositoryFake(deferInitial: true);
    final source = _NotificationLaunchSourceFake([
      const NotificationLaunchTarget(
        ownerType: NotificationLaunchOwnerType.habit,
        ownerId: 'active',
        payloadVersion: 1,
      ),
    ]);
    final habits = _HabitRepositoryFake({'active': _habit('active')});
    final router = createAppRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(
      _app(router: router, settings: settings, source: source, habits: habits),
    );
    await tester.pump();

    expect(router.state.uri.path, '/startup');
    expect(habits.getByIdCalls, isEmpty);

    settings.emit(_preferences(onboardingComplete: true));
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/habits/active');
  });

  testWidgets('hot launch opens a paused habit from today', (tester) async {
    final settings = _SettingsRepositoryFake(
      preferences: _preferences(onboardingComplete: true),
    );
    final source = _NotificationLaunchSourceFake();
    final habits = _HabitRepositoryFake({
      'paused': _habit('paused', status: HabitStatus.paused),
    });
    final router = createAppRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(
      _app(router: router, settings: settings, source: source, habits: habits),
    );
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/today');

    source.emit(
      const NotificationLaunchTarget(
        ownerType: NotificationLaunchOwnerType.habit,
        ownerId: 'paused',
        payloadVersion: 1,
      ),
    );
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/habits/paused');
  });

  testWidgets('hot launch opens an active anniversary detail', (tester) async {
    final settings = _SettingsRepositoryFake(
      preferences: _preferences(onboardingComplete: true),
    );
    final source = _NotificationLaunchSourceFake();
    final anniversaries = _AnniversaryRepositoryFake({
      'anniversary-1': _anniversary('anniversary-1', '结婚纪念日'),
    });
    final router = createAppRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(
      _app(
        router: router,
        settings: settings,
        source: source,
        habits: _HabitRepositoryFake(const {}),
        anniversaries: anniversaries,
      ),
    );
    await tester.pumpAndSettle();
    source.emit(
      const NotificationLaunchTarget(
        ownerType: NotificationLaunchOwnerType.anniversary,
        ownerId: 'anniversary-1',
        payloadVersion: 2,
      ),
    );
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/anniversaries/anniversary-1');
    expect(find.text('结婚纪念日'), findsWidgets);
  });

  testWidgets('repeated availability consumes one native target once', (
    tester,
  ) async {
    final settings = _SettingsRepositoryFake(
      preferences: _preferences(onboardingComplete: true),
    );
    final source = _NotificationLaunchSourceFake();
    final habits = _HabitRepositoryFake({'active': _habit('active')});
    final router = createAppRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(
      _app(router: router, settings: settings, source: source, habits: habits),
    );
    await tester.pumpAndSettle();
    source.queue(
      const NotificationLaunchTarget(
        ownerType: NotificationLaunchOwnerType.habit,
        ownerId: 'active',
        payloadVersion: 1,
      ),
    );
    source.notifyAvailable();
    source.notifyAvailable();
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/habits/active');
    expect(source.deliveredTargets, 1);
  });

  testWidgets('first onboarding defers target validation until completion', (
    tester,
  ) async {
    final settings = _SettingsRepositoryFake();
    final source = _NotificationLaunchSourceFake([
      const NotificationLaunchTarget(
        ownerType: NotificationLaunchOwnerType.habit,
        ownerId: 'active',
        payloadVersion: 1,
      ),
    ]);
    final habits = _HabitRepositoryFake({'active': _habit('active')});
    final router = createAppRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(
      _app(router: router, settings: settings, source: source, habits: habits),
    );
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/onboarding');
    expect(habits.getByIdCalls, isEmpty);

    await tester.tap(find.byKey(OnboardingPage.startButtonKey));
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/habits/active');
  });

  for (final invalidCase in [
    (name: 'missing', habitId: 'missing', payloadVersion: 1),
    (name: 'archived', habitId: 'archived', payloadVersion: 1),
  ]) {
    testWidgets('${invalidCase.name} target returns today with safe text', (
      tester,
    ) async {
      final privateName = 'private-${invalidCase.name}-habit';
      final settings = _SettingsRepositoryFake(
        preferences: _preferences(onboardingComplete: true),
      );
      final source = _NotificationLaunchSourceFake([
        NotificationLaunchTarget(
          ownerType: NotificationLaunchOwnerType.habit,
          ownerId: invalidCase.habitId,
          payloadVersion: invalidCase.payloadVersion,
        ),
      ]);
      final habits = _HabitRepositoryFake({
        'active': _habit('active', name: privateName),
        'archived': _habit(
          'archived',
          name: privateName,
          status: HabitStatus.archived,
        ),
      });
      final router = createAppRouter();
      addTearDown(router.dispose);

      await tester.pumpWidget(
        _app(
          router: router,
          settings: settings,
          source: source,
          habits: habits,
        ),
      );
      await tester.pumpAndSettle();

      expect(router.state.uri.path, '/today');
      expect(find.text('无法打开这条提醒，已返回今天。'), findsOneWidget);
      expect(find.textContaining(privateName), findsNothing);
      expect(find.textContaining(invalidCase.habitId), findsNothing);
    });
  }

  testWidgets('old native MethodChannel payload returns today safely', (
    tester,
  ) async {
    const channel = MethodChannel(
      'com.dailygram.reminder/notification-launch-flow-test',
    );
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => <String, Object?>{
        'ownerType': 'habit',
        'ownerId': 'active',
        'payloadVersion': 0,
      },
    );
    final source = MethodChannelNotificationLaunchSource(channel: channel);
    addTearDown(() async {
      messenger.setMockMethodCallHandler(channel, null);
      await source.dispose();
    });
    final settings = _SettingsRepositoryFake(
      preferences: _preferences(onboardingComplete: true),
    );
    final privateName = 'private-old-payload-habit';
    final habits = _HabitRepositoryFake({
      'active': _habit('active', name: privateName),
    });
    final router = createAppRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(
      _app(router: router, settings: settings, source: source, habits: habits),
    );
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/today');
    expect(find.text('无法打开这条提醒，已返回今天。'), findsOneWidget);
    expect(find.textContaining(privateName), findsNothing);
    expect(habits.getByIdCalls, isEmpty);
  });
}

Widget _app({
  required dynamic router,
  required _SettingsRepositoryFake settings,
  required NotificationLaunchSource source,
  required _HabitRepositoryFake habits,
  AnniversaryRepository? anniversaries,
}) {
  return ProviderScope(
    overrides: [
      appSettingsRepositoryProvider.overrideWithValue(settings),
      notificationLaunchSourceProvider.overrideWithValue(source),
      habitRepositoryProvider.overrideWithValue(habits),
      if (anniversaries != null)
        anniversaryRepositoryProvider.overrideWithValue(anniversaries),
      allAnniversariesProvider.overrideWith((ref) async => const []),
      todayItemsProvider.overrideWith((ref) async => const []),
      todayAnniversaryProjectionProvider.overrideWith((ref) async => const []),
      currentBusinessDateProvider.overrideWith(
        (ref) async => BusinessDate.parse('2026-08-02'),
      ),
      for (final habitId in habits.habits.keys) ...[
        habitByIdProvider(
          habitId,
        ).overrideWith((ref) async => habits.habits[habitId]),
        habitScheduleForEditProvider(
          habitId,
        ).overrideWith((ref) async => _schedule(habitId)),
        habitReminderConfigProvider(
          habitId,
        ).overrideWith((ref) async => _reminderConfig(habitId)),
      ],
    ],
    child: DailyGramApp(router: router),
  );
}

AppPreferences _preferences({required bool onboardingComplete}) =>
    AppPreferences(
      themeMode: AppThemePreference.system,
      rolloverMinute: 0,
      onboardingComplete: onboardingComplete,
    );

Habit _habit(
  String id, {
  String name = 'Private habit',
  HabitStatus status = HabitStatus.active,
}) => Habit(
  id: id,
  name: name,
  recordType: RecordType.boolean,
  unit: '次',
  targetValueMilli: booleanCompletionValueMilli,
  widgetStepMilli: booleanCompletionValueMilli,
  colorToken: 'blue',
  sortOrder: 0,
  status: status,
  startsOn: BusinessDate.parse('2026-08-01'),
  createdAtUtc: DateTime.utc(2026, 8, 1),
  updatedAtUtc: DateTime.utc(2026, 8, 1),
);

Anniversary _anniversary(String id, String name) => Anniversary(
  id: id,
  name: name,
  dateSpec: AnniversaryDateSpec.gregorian(
    month: 8,
    day: 15,
    recurrence: AnniversaryRecurrence.yearly,
  ),
  colorToken: 'rose',
  sortOrder: 0,
  status: AnniversaryStatus.active,
  reminders: const [],
);

HabitScheduleVersion _schedule(String habitId) => HabitScheduleVersion(
  id: 'schedule-$habitId',
  habitId: habitId,
  kind: ScheduleKind.weekdays,
  weekdaysMask: 0x7f,
  weeklyTargetDays: 7,
  dailyTargetValueMilli: booleanCompletionValueMilli,
  effectiveFrom: BusinessDate.parse('2026-08-01'),
  createdAtUtc: DateTime.utc(2026, 8, 1),
);

ReminderConfig _reminderConfig(String habitId) {
  final result = ReminderConfig.create(habitId: habitId);
  return (result as ReminderConfigSuccess).value;
}

final class _AnniversaryRepositoryFake implements AnniversaryRepository {
  _AnniversaryRepositoryFake(this.anniversaries);

  final Map<String, Anniversary> anniversaries;

  @override
  Future<Anniversary?> getById(String anniversaryId) async =>
      anniversaries[anniversaryId];

  @override
  Future<List<Anniversary>> list() async => anniversaries.values.toList();

  @override
  Future<AnniversaryRecord?> getRecord(String anniversaryId) async => null;

  @override
  Future<List<AnniversaryReminderRecord>> listReminderRecords(
    String anniversaryId,
  ) async => const [];

  @override
  Future<void> createAnniversary(AnniversaryRecord record) =>
      throw UnsupportedError('not used');

  @override
  Future<void> updateAnniversary(AnniversaryRecord record) =>
      throw UnsupportedError('not used');

  @override
  Future<void> deleteAnniversary(String anniversaryId) =>
      throw UnsupportedError('not used');

  @override
  Future<void> createReminder(AnniversaryReminderRecord record) =>
      throw UnsupportedError('not used');

  @override
  Future<void> updateReminder(AnniversaryReminderRecord record) =>
      throw UnsupportedError('not used');

  @override
  Future<void> deleteReminder(String reminderId) =>
      throw UnsupportedError('not used');
}

final class _NotificationLaunchSourceFake implements NotificationLaunchSource {
  _NotificationLaunchSourceFake([
    List<NotificationLaunchTarget> pending = const [],
  ]) : _pending = List.of(pending);

  final List<NotificationLaunchTarget> _pending;
  final StreamController<void> _available = StreamController.broadcast();
  int deliveredTargets = 0;

  @override
  Stream<void> get pendingTargetAvailable => _available.stream;

  @override
  Future<NotificationLaunchTarget?> takePendingTarget() async {
    if (_pending.isEmpty) return null;
    deliveredTargets += 1;
    return _pending.removeAt(0);
  }

  void queue(NotificationLaunchTarget target) => _pending.add(target);

  void notifyAvailable() => _available.add(null);

  void emit(NotificationLaunchTarget target) {
    queue(target);
    notifyAvailable();
  }
}

final class _SettingsRepositoryFake implements AppSettingsRepository {
  _SettingsRepositoryFake({
    this.preferences = const AppPreferences.defaults(),
    this.deferInitial = false,
  });

  AppPreferences preferences;
  final bool deferInitial;
  final StreamController<AppPreferences> _changes =
      StreamController.broadcast();

  @override
  Future<AppPreferences> load() async => preferences;

  @override
  Stream<AppPreferences> watch() async* {
    if (!deferInitial) yield preferences;
    yield* _changes.stream;
  }

  void emit(AppPreferences value) {
    preferences = value;
    _changes.add(value);
  }

  @override
  Future<void> setOnboardingComplete(bool value) async {
    emit(
      AppPreferences(
        themeMode: preferences.themeMode,
        rolloverMinute: preferences.rolloverMinute,
        onboardingComplete: value,
      ),
    );
  }

  @override
  Future<void> setFollowUpDefault(FollowUpDefault value) =>
      throw UnimplementedError();

  @override
  Future<void> setNotificationPrivacy(bool value) => throw UnimplementedError();

  @override
  Future<void> setRolloverMinute(int value) => throw UnimplementedError();

  @override
  Future<void> setReminderPrecisionMode(ReminderPrecisionMode value) =>
      throw UnimplementedError();

  @override
  Future<void> setThemeMode(AppThemePreference value) =>
      throw UnimplementedError();
}

final class _HabitRepositoryFake implements HabitRepository {
  _HabitRepositoryFake(this.habits);

  final Map<String, Habit> habits;
  final List<String> getByIdCalls = [];

  @override
  Future<Habit?> getById(String habitId) async {
    getByIdCalls.add(habitId);
    return habits[habitId];
  }

  @override
  Future<void> archive(ArchiveHabitCommand command) =>
      throw UnimplementedError();

  @override
  Future<void> create(CreateHabitCommand command) => throw UnimplementedError();

  @override
  Future<void> delete(DeleteHabitCommand command) => throw UnimplementedError();

  @override
  Future<List<Habit>> list() => throw UnimplementedError();

  @override
  Future<void> update(UpdateHabitCommand command) => throw UnimplementedError();
}
