import 'dart:async';

import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_repository.dart';
import 'package:dailygram/features/reminders/application/pending_notification_target.dart';
import 'package:dailygram/features/reminders/data/method_channel_notification_launch_source.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PendingNotificationTarget', () {
    test('cold target waits until startup navigation is ready', () async {
      final source = _NotificationLaunchSourceFake([
        const NotificationLaunchTarget(
          ownerType: NotificationLaunchOwnerType.habit,
          ownerId: 'active',
          payloadVersion: 1,
        ),
      ]);
      final coordinator = PendingNotificationTarget(
        source: source,
        habitLookup: _HabitRepositoryFake({'active': _habit('active')}).getById,
        anniversaryLookup: _AnniversaryRepositoryFake(const {}).getById,
      );
      addTearDown(coordinator.dispose);
      final outcomes = <NotificationLaunchOutcome>[];
      final subscription = coordinator.outcomes.listen(outcomes.add);
      addTearDown(subscription.cancel);

      await coordinator.start();
      await _flushAsyncWork();

      expect(source.takeCalls, 1);
      expect(coordinator.hasPendingTarget, isTrue);
      expect(outcomes, isEmpty);

      coordinator.setNavigationReady(true);
      await _flushAsyncWork();

      expect(outcomes, [const NotificationLaunchOutcome.openHabit('active')]);
      expect(coordinator.hasPendingTarget, isFalse);
    });

    test('hot target resolves while navigation is ready', () async {
      final source = _NotificationLaunchSourceFake();
      final coordinator = PendingNotificationTarget(
        source: source,
        habitLookup: _HabitRepositoryFake({
          'paused': _habit('paused', status: HabitStatus.paused),
        }).getById,
        anniversaryLookup: _AnniversaryRepositoryFake(const {}).getById,
      );
      addTearDown(coordinator.dispose);
      final outcome = coordinator.outcomes.first;

      await coordinator.start();
      coordinator.setNavigationReady(true);
      source.emit(
        const NotificationLaunchTarget(
          ownerType: NotificationLaunchOwnerType.habit,
          ownerId: 'paused',
          payloadVersion: 1,
        ),
      );

      expect(
        await outcome,
        const NotificationLaunchOutcome.openHabit('paused'),
      );
    });

    test('missing and archived habits resolve to a safe fallback', () async {
      final repository = _HabitRepositoryFake({
        'archived': _habit('archived', status: HabitStatus.archived),
      });

      for (final habitId in ['missing', 'archived']) {
        final source = _NotificationLaunchSourceFake([
          NotificationLaunchTarget(
            ownerType: NotificationLaunchOwnerType.habit,
            ownerId: habitId,
            payloadVersion: 1,
          ),
        ]);
        final coordinator = PendingNotificationTarget(
          source: source,
          habitLookup: repository.getById,
          anniversaryLookup: _AnniversaryRepositoryFake(const {}).getById,
        );
        final outcome = coordinator.outcomes.first;

        await coordinator.start();
        coordinator.setNavigationReady(true);

        expect(
          await outcome,
          const NotificationLaunchOutcome.todayWithWarning(),
        );
        await coordinator.dispose();
      }
    });

    test(
      'unsupported payload version never reaches the habit repository',
      () async {
        final repository = _HabitRepositoryFake({'active': _habit('active')});
        final source = _NotificationLaunchSourceFake([
          const NotificationLaunchTarget(
            ownerType: NotificationLaunchOwnerType.habit,
            ownerId: 'active',
            payloadVersion: 0,
          ),
        ]);
        final coordinator = PendingNotificationTarget(
          source: source,
          habitLookup: repository.getById,
          anniversaryLookup: _AnniversaryRepositoryFake(const {}).getById,
        );
        addTearDown(coordinator.dispose);
        final outcome = coordinator.outcomes.first;

        await coordinator.start();
        coordinator.setNavigationReady(true);

        expect(
          await outcome,
          const NotificationLaunchOutcome.todayWithWarning(),
        );
        expect(repository.getByIdCalls, isEmpty);
      },
    );

    test('a newer target supersedes an in-flight habit lookup', () async {
      final firstLookup = Completer<Habit?>();
      final repository = _HabitRepositoryFake(
        {'new': _habit('new')},
        pendingReads: {'old': firstLookup},
      );
      final source = _NotificationLaunchSourceFake([
        const NotificationLaunchTarget(
          ownerType: NotificationLaunchOwnerType.habit,
          ownerId: 'old',
          payloadVersion: 1,
        ),
      ]);
      final coordinator = PendingNotificationTarget(
        source: source,
        habitLookup: repository.getById,
        anniversaryLookup: _AnniversaryRepositoryFake(const {}).getById,
      );
      addTearDown(coordinator.dispose);
      final outcomes = <NotificationLaunchOutcome>[];
      final subscription = coordinator.outcomes.listen(outcomes.add);
      addTearDown(subscription.cancel);

      await coordinator.start();
      coordinator.setNavigationReady(true);
      await _flushAsyncWork();
      source.emit(
        const NotificationLaunchTarget(
          ownerType: NotificationLaunchOwnerType.habit,
          ownerId: 'new',
          payloadVersion: 1,
        ),
      );
      await _flushAsyncWork();
      firstLookup.complete(_habit('old'));
      await _flushAsyncWork();

      expect(outcomes, [const NotificationLaunchOutcome.openHabit('new')]);
    });

    test(
      'duplicate availability without a native pending value is ignored',
      () async {
        final source = _NotificationLaunchSourceFake();
        final coordinator = PendingNotificationTarget(
          source: source,
          habitLookup: _HabitRepositoryFake(const {}).getById,
          anniversaryLookup: _AnniversaryRepositoryFake(const {}).getById,
        );
        addTearDown(coordinator.dispose);
        final outcomes = <NotificationLaunchOutcome>[];
        final subscription = coordinator.outcomes.listen(outcomes.add);
        addTearDown(subscription.cancel);

        await coordinator.start();
        coordinator.setNavigationReady(true);
        source.notifyAvailable();
        source.notifyAvailable();
        await _flushAsyncWork();

        expect(outcomes, isEmpty);
        expect(source.takeCalls, greaterThanOrEqualTo(2));
      },
    );

    test(
      'active anniversary opens while archived or missing falls back',
      () async {
        final repository = _AnniversaryRepositoryFake({
          'active': _anniversary('active'),
          'archived': _anniversary(
            'archived',
            status: AnniversaryStatus.archived,
          ),
        });

        for (final (id, expected) in [
          ('active', const NotificationLaunchOutcome.openAnniversary('active')),
          ('archived', const NotificationLaunchOutcome.todayWithWarning()),
          ('missing', const NotificationLaunchOutcome.todayWithWarning()),
        ]) {
          final source = _NotificationLaunchSourceFake([
            NotificationLaunchTarget(
              ownerType: NotificationLaunchOwnerType.anniversary,
              ownerId: id,
              payloadVersion: 2,
            ),
          ]);
          final coordinator = PendingNotificationTarget(
            source: source,
            habitLookup: _HabitRepositoryFake(const {}).getById,
            anniversaryLookup: repository.getById,
          );
          final outcome = coordinator.outcomes.first;

          await coordinator.start();
          coordinator.setNavigationReady(true);

          expect(await outcome, expected);
          await coordinator.dispose();
        }
      },
    );
  });

  group('MethodChannelNotificationLaunchSource', () {
    const channel = MethodChannel('com.dailygram.reminder/launch-test');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    late MethodChannelNotificationLaunchSource source;

    setUp(() {
      source = MethodChannelNotificationLaunchSource(channel: channel);
    });

    tearDown(() async {
      messenger.setMockMethodCallHandler(channel, null);
      await source.dispose();
    });

    test('takes only the minimal closed native target', () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return <String, Object?>{
          'ownerType': 'habit',
          'ownerId': 'habit/a b',
          'payloadVersion': 1,
        };
      });

      final target = await source.takePendingTarget();

      expect(calls.single.method, 'takeNotificationLaunchTarget');
      expect(calls.single.arguments, isNull);
      expect(target?.ownerType, NotificationLaunchOwnerType.habit);
      expect(target?.ownerId, 'habit/a b');
      expect(target?.payloadVersion, 1);
    });

    test('accepts null when native has no pending target', () async {
      messenger.setMockMethodCallHandler(channel, (_) async => null);

      expect(await source.takePendingTarget(), isNull);
    });

    test(
      'forwards unsupported native payload version to Dart policy',
      () async {
        messenger.setMockMethodCallHandler(
          channel,
          (_) async => <String, Object?>{
            'ownerType': 'habit',
            'ownerId': 'habit/a b',
            'payloadVersion': 0,
          },
        );

        final target = await source.takePendingTarget();

        expect(target?.ownerId, 'habit/a b');
        expect(target?.payloadVersion, 0);
      },
    );

    test('rejects malformed or expanded native targets', () async {
      final malformedTargets = <Object?>[
        'route:/habits/private',
        <String, Object?>{'ownerType': 'habit', 'ownerId': 'habit'},
        <String, Object?>{
          'ownerType': 'habit',
          'ownerId': 7,
          'payloadVersion': 1,
        },
        <String, Object?>{
          'ownerType': 'habit',
          'ownerId': '  ',
          'payloadVersion': 1,
        },
        <String, Object?>{
          'ownerType': 'future',
          'ownerId': 'habit',
          'payloadVersion': 1,
        },
        <String, Object?>{
          'ownerType': 'habit',
          'ownerId': 'habit',
          'payloadVersion': 1.0,
        },
        <String, Object?>{
          'ownerType': 'habit',
          'ownerId': 'habit',
          'payloadVersion': 1,
          'route': '/habits/habit',
        },
      ];

      for (final malformed in malformedTargets) {
        messenger.setMockMethodCallHandler(channel, (_) async => malformed);

        await expectLater(
          source.takePendingTarget(),
          throwsFormatException,
          reason: '$malformed',
        );
      }
    });

    test('native availability callback emits a pull signal', () async {
      final available = source.pendingTargetAvailable.first;

      await _sendPlatformMethodCall(
        channel,
        const MethodCall('notificationLaunchTargetAvailable'),
      );

      await expectLater(available, completes);
    });

    test('native availability callback rejects arguments', () async {
      await expectLater(
        _sendPlatformMethodCall(
          channel,
          const MethodCall('notificationLaunchTargetAvailable', {
            'route': '/habits/private',
          }),
        ),
        throwsA(isA<PlatformException>()),
      );
    });
  });
}

Future<Object?> _sendPlatformMethodCall(
  MethodChannel channel,
  MethodCall call,
) async {
  final reply = Completer<ByteData?>();
  await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(call),
        reply.complete,
      );
  final envelope = await reply.future;
  if (envelope == null) return null;
  return channel.codec.decodeEnvelope(envelope);
}

Future<void> _flushAsyncWork() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}

Habit _habit(String id, {HabitStatus status = HabitStatus.active}) => Habit(
  id: id,
  name: 'Private habit name',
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

Anniversary _anniversary(
  String id, {
  AnniversaryStatus status = AnniversaryStatus.active,
}) => Anniversary(
  id: id,
  name: 'Private anniversary name',
  dateSpec: AnniversaryDateSpec.gregorian(
    month: 8,
    day: 15,
    recurrence: AnniversaryRecurrence.yearly,
  ),
  colorToken: 'rose',
  sortOrder: 0,
  status: status,
  reminders: const [],
);

final class _NotificationLaunchSourceFake implements NotificationLaunchSource {
  _NotificationLaunchSourceFake([
    List<NotificationLaunchTarget> pending = const [],
  ]) : _pending = List<NotificationLaunchTarget>.of(pending);

  final List<NotificationLaunchTarget> _pending;
  final StreamController<void> _availability = StreamController.broadcast();
  int takeCalls = 0;

  @override
  Stream<void> get pendingTargetAvailable => _availability.stream;

  @override
  Future<NotificationLaunchTarget?> takePendingTarget() async {
    takeCalls += 1;
    if (_pending.isEmpty) return null;
    return _pending.removeAt(0);
  }

  void emit(NotificationLaunchTarget target) {
    _pending.add(target);
    _availability.add(null);
  }

  void notifyAvailable() => _availability.add(null);
}

final class _HabitRepositoryFake implements HabitRepository {
  _HabitRepositoryFake(this.habits, {this.pendingReads = const {}});

  final Map<String, Habit> habits;
  final Map<String, Completer<Habit?>> pendingReads;
  final List<String> getByIdCalls = [];

  @override
  Future<Habit?> getById(String habitId) async {
    getByIdCalls.add(habitId);
    final pending = pendingReads[habitId];
    if (pending != null) return pending.future;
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

final class _AnniversaryRepositoryFake {
  const _AnniversaryRepositoryFake(this.anniversaries);

  final Map<String, Anniversary> anniversaries;

  Future<Anniversary?> getById(String anniversaryId) async =>
      anniversaries[anniversaryId];
}
