import 'package:dailygram/core/database/app_database.dart' show AppDatabase;
import 'package:dailygram/features/reminders/application/reminder_diagnostics_controller.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_diagnostics_reader.dart';
import 'package:dailygram/features/reminders/domain/reminder_diagnostics.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('initial runtime row is exposed as an idle no-data snapshot', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final controller = ReminderDiagnosticsController(
      DriftReminderDiagnosticsReader(database),
    );

    await controller.load();

    final state = controller.state as ReminderDiagnosticsReady;
    final diagnostics = state.diagnostics;
    expect(diagnostics.hasRuntimeData, isFalse);
    expect(diagnostics.requestedGeneration, 0);
    expect(diagnostics.completedGeneration, 0);
    expect(diagnostics.scheduledCount, 0);
    expect(diagnostics.retryCount, 0);
    expect(diagnostics.capacityWaitingCount, 0);
    expect(diagnostics.lastResult, ReminderDiagnosticsResult.idle);
    expect(diagnostics.lastErrorCode, isNull);
    expect(diagnostics.lastRecoveryEvent, isNull);
    expect(diagnostics.lastReconciledAtUtc, isNull);
    expect(diagnostics.lastRecoveryAtUtc, isNull);
  });

  test(
    'reads generations counts closed codes recovery and UTC times',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      await database.customUpdate('''
      UPDATE reminder_runtime_state
      SET requested_generation = 9,
          completed_generation = 7,
          scheduled_count = 12,
          retry_count = 3,
          capacity_waiting_count = 5,
          last_result = 'partial',
          last_error_code = 'capacity_waiting',
          last_reconciled_at_utc = 1786320000000,
          last_recovery_event = 'exact_alarm_permission_changed',
          last_recovery_at_utc = 1786320060000
      WHERE singleton_id = 1
    ''');
      final controller = ReminderDiagnosticsController(
        DriftReminderDiagnosticsReader(database),
      );

      await controller.load();

      final diagnostics =
          (controller.state as ReminderDiagnosticsReady).diagnostics;
      expect(diagnostics.hasRuntimeData, isTrue);
      expect(diagnostics.requestedGeneration, 9);
      expect(diagnostics.completedGeneration, 7);
      expect(diagnostics.scheduledCount, 12);
      expect(diagnostics.retryCount, 3);
      expect(diagnostics.capacityWaitingCount, 5);
      expect(diagnostics.lastResult, ReminderDiagnosticsResult.partial);
      expect(
        diagnostics.lastErrorCode,
        ReminderDiagnosticsErrorCode.capacityWaiting,
      );
      expect(
        diagnostics.lastRecoveryEvent,
        ReminderDiagnosticsRecoveryEvent.exactAlarmPermissionChanged,
      );
      expect(
        diagnostics.lastReconciledAtUtc,
        DateTime.fromMillisecondsSinceEpoch(1786320000000, isUtc: true),
      );
      expect(
        diagnostics.lastRecoveryAtUtc,
        DateTime.fromMillisecondsSinceEpoch(1786320060000, isUtc: true),
      );
      expect(diagnostics.toString(), isNot(contains('habitId')));
      expect(diagnostics.toString(), isNot(contains('habitName')));
      expect(diagnostics.toString(), isNot(contains('payload')));
    },
  );

  test('read failure exposes no raw error and retry can recover', () async {
    final reader = _DiagnosticsReaderFake()..failure = true;
    final controller = ReminderDiagnosticsController(reader);

    await controller.load();

    final failure = controller.state as ReminderDiagnosticsLoadFailure;
    expect(failure.toString(), isNot(contains('private database detail')));
    reader.failure = false;

    await controller.retry();

    expect(controller.state, isA<ReminderDiagnosticsReady>());
  });
}

final class _DiagnosticsReaderFake implements ReminderDiagnosticsReader {
  bool failure = false;

  @override
  Future<ReminderDiagnostics> read() async {
    if (failure) {
      throw StateError(
        'private database detail habitId habitName payload raw exception',
      );
    }
    return const ReminderDiagnostics(
      requestedGeneration: 0,
      completedGeneration: 0,
      scheduledCount: 0,
      retryCount: 0,
      capacityWaitingCount: 0,
      lastResult: ReminderDiagnosticsResult.idle,
      lastErrorCode: null,
      lastRecoveryEvent: null,
      lastReconciledAtUtc: null,
      lastRecoveryAtUtc: null,
    );
  }
}
