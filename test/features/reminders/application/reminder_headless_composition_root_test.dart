import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/features/reminders/application/reminder_headless_composition_root.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_local_notification_scheduler.dart';

void main() {
  test(
    'worker converges a generation that advances while it is running',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      await database.customSelect('SELECT 1').getSingle();
      await database.customStatement(
        'UPDATE reminder_runtime_state SET requested_generation = 1 '
        'WHERE singleton_id = 1',
      );
      final platform = _AdvancingPlatform(database, advanceThrough: 3);
      final root = ReminderHeadlessCompositionRoot(
        databaseFactory: () => database,
        platform: platform,
        scheduler: FakeLocalNotificationScheduler(),
        nowUtc: () => DateTime.utc(2026, 8, 9, 1),
        closeDatabase: false,
      );

      expect(await root.run(generation: 1), ReminderHeadlessRunResult.success);

      final runtime = await database
          .select(database.reminderRuntimeState)
          .getSingle();
      expect(runtime.requestedGeneration, 3);
      expect(runtime.completedGeneration, 3);
      expect(platform.canaryGenerations, [1, 2, 3]);
    },
  );

  test(
    'worker returns retry when generation keeps advancing past its bound',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      await database.customSelect('SELECT 1').getSingle();
      await database.customStatement(
        'UPDATE reminder_runtime_state SET requested_generation = 1 '
        'WHERE singleton_id = 1',
      );
      final platform = _AdvancingPlatform(database, advanceThrough: 100);
      final root = ReminderHeadlessCompositionRoot(
        databaseFactory: () => database,
        platform: platform,
        scheduler: FakeLocalNotificationScheduler(),
        nowUtc: () => DateTime.utc(2026, 8, 9, 1),
        closeDatabase: false,
      );

      expect(await root.run(generation: 1), ReminderHeadlessRunResult.retry);
      expect(platform.canaryGenerations, [1, 2, 3, 4, 5, 6, 7, 8]);
      final runtime = await database
          .select(database.reminderRuntimeState)
          .getSingle();
      expect(runtime.requestedGeneration, 9);
      expect(runtime.completedGeneration, 0);
    },
  );
}

final class _AdvancingPlatform implements ReminderHeadlessPlatform {
  _AdvancingPlatform(this._database, {required this.advanceThrough});

  final AppDatabase _database;
  final int advanceThrough;
  final List<int> canaryGenerations = [];

  @override
  Future<int> capacity() async => 128;

  @override
  Future<ReminderHeadlessPlatformProbe> probe() async =>
      const ReminderHeadlessPlatformProbe(timezoneId: 'UTC');

  @override
  Future<void> runCanary({required int generation}) async {
    canaryGenerations.add(generation);
    if (generation < advanceThrough) {
      await _database.customStatement(
        'UPDATE reminder_runtime_state SET requested_generation = ? '
        'WHERE singleton_id = 1',
        [generation + 1],
      );
    }
  }
}
