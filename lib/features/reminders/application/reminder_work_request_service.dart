import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/database/database_connection.dart';
import 'package:dailygram/core/database/production_database_opener.dart';
import 'package:dailygram/features/reminders/application/reminder_generation.dart';
import 'package:dailygram/features/reminders/application/reminder_headless_composition_root.dart';
import 'package:dailygram/features/reminders/application/reminder_reconciler.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_planning_repository.dart';
import 'package:workmanager/workmanager.dart';

const reminderBackgroundTaskName = 'dailygram.reminder.reconcile.v1';
const reminderBackgroundUniqueWorkName = 'dailygram-reminder-reconcile';
const reminderBackgroundPeriodicTaskName =
    'dailygram.reminder.reconcile.periodic.v1';
const reminderBackgroundPeriodicUniqueWorkName =
    'dailygram-reminder-reconcile-periodic';
const reminderBackgroundGenerationInputKey = 'generation';
const reminderBackgroundInitialDelay = Duration(seconds: 1);
const reminderBackgroundPeriodicFrequency = Duration(hours: 12);

final class ReminderBackgroundWorkRequest {
  ReminderBackgroundWorkRequest({
    required this.uniqueName,
    required this.taskName,
    required this.initialDelay,
    required Map<String, dynamic> inputData,
    required this.updateExisting,
  }) : inputData = Map.unmodifiable(inputData);

  final String uniqueName;
  final String taskName;
  final Duration initialDelay;
  final Map<String, dynamic> inputData;
  final bool updateExisting;
}

final class ReminderPeriodicWorkRequest {
  ReminderPeriodicWorkRequest({
    required this.uniqueName,
    required this.taskName,
    required this.frequency,
    required this.initialDelay,
    required this.networkType,
    required Map<String, dynamic> inputData,
    required this.updateExisting,
  }) : inputData = Map.unmodifiable(inputData);

  final String uniqueName;
  final String taskName;
  final Duration frequency;
  final Duration initialDelay;
  final NetworkType networkType;
  final Map<String, dynamic> inputData;
  final bool updateExisting;
}

typedef ReminderOneOffWorkRegistrar =
    Future<void> Function(ReminderBackgroundWorkRequest request);
typedef ReminderPeriodicWorkRegistrar =
    Future<void> Function(ReminderPeriodicWorkRequest request);
typedef ReminderRuntimeReader = Future<ReminderRuntimeSnapshot> Function();
typedef ReminderGenerationAdvancer = Future<int> Function();
typedef ReminderOneOffReconcile =
    Future<ReminderHeadlessRunResult> Function(int generation);
Future<void> enqueueReminderBackgroundWork({
  required int generation,
  ReminderOneOffWorkRegistrar? register,
}) {
  if (generation < 0 || generation > reminderBackgroundMaxGeneration) {
    throw ArgumentError.value(generation, 'generation');
  }
  final request = ReminderBackgroundWorkRequest(
    uniqueName: reminderBackgroundUniqueWorkName,
    taskName: reminderBackgroundTaskName,
    initialDelay: reminderBackgroundInitialDelay,
    inputData: {reminderBackgroundGenerationInputKey: generation},
    updateExisting: true,
  );
  return (register ?? _registerReminderOneOffWork)(request);
}

Future<void> _registerReminderOneOffWork(
  ReminderBackgroundWorkRequest request,
) => Workmanager().registerOneOffTask(
  request.uniqueName,
  request.taskName,
  inputData: request.inputData,
  initialDelay: request.initialDelay,
  existingWorkPolicy: ExistingWorkPolicy.update,
);

final class ReminderWorkRequestService {
  factory ReminderWorkRequestService({
    required ReminderRuntimeReader readRuntime,
    required ReminderGenerationAdvancer advanceGeneration,
    required ReminderOneOffWorkRegistrar registerOneOff,
    required ReminderPeriodicWorkRegistrar registerPeriodic,
  }) => ReminderWorkRequestService._(
    readRuntime,
    advanceGeneration,
    registerOneOff,
    registerPeriodic,
  );

  factory ReminderWorkRequestService.production({
    AppDatabase? database,
    ProductionDatabaseOpener? productionDatabaseOpener,
    ReminderOneOffWorkRegistrar? registerOneOff,
    ReminderPeriodicWorkRegistrar? registerPeriodic,
  }) {
    if (database != null && productionDatabaseOpener != null) {
      throw ArgumentError(
        'A fixed database and a production opener are mutually exclusive.',
      );
    }
    final opener = productionDatabaseOpener ?? openProductionDatabaseForDevice;
    return ReminderWorkRequestService(
      readRuntime: database == null
          ? () => _readProductionRuntime(opener)
          : () => _withOpenDatabase(
              database,
              (repository) => repository.readRuntimeState(),
            ),
      advanceGeneration: database == null
          ? () => _advanceProductionGeneration(opener)
          : () => _withOpenDatabase(
              database,
              (repository) => repository.advanceSystemGeneration(),
            ),
      registerOneOff: registerOneOff ?? _registerReminderOneOffWork,
      registerPeriodic: registerPeriodic ?? _registerReminderPeriodicWork,
    );
  }

  const ReminderWorkRequestService._(
    this._readRuntime,
    this._advanceGeneration,
    this._registerOneOff,
    this._registerPeriodic,
  );

  final ReminderRuntimeReader _readRuntime;
  final ReminderGenerationAdvancer _advanceGeneration;
  final ReminderOneOffWorkRegistrar _registerOneOff;
  final ReminderPeriodicWorkRegistrar _registerPeriodic;

  Future<void> registerPeriodicSafetyNet() => _registerPeriodic(
    ReminderPeriodicWorkRequest(
      uniqueName: reminderBackgroundPeriodicUniqueWorkName,
      taskName: reminderBackgroundPeriodicTaskName,
      frequency: reminderBackgroundPeriodicFrequency,
      initialDelay: reminderBackgroundPeriodicFrequency,
      networkType: NetworkType.notRequired,
      inputData: const {},
      updateExisting: true,
    ),
  );

  Future<void> enqueueRecoveryGeneration() => _advanceAndEnqueue();

  Future<void> _advanceAndEnqueue() async {
    final generation = await _advanceGeneration();
    await enqueueReminderBackgroundWork(
      generation: generation,
      register: _registerOneOff,
    );
  }

  Future<ReminderHeadlessRunResult> runOneOff({
    required int generation,
    required ReminderOneOffReconcile reconcile,
  }) async {
    final result = await reconcile(generation);
    if (result != ReminderHeadlessRunResult.success) return result;
    try {
      final runtime = await _readRuntime();
      if (runtime.requestedGeneration > runtime.completedGeneration) {
        await enqueueReminderBackgroundWork(
          generation: runtime.requestedGeneration,
          register: _registerOneOff,
        );
      }
      return ReminderHeadlessRunResult.success;
    } on UnsupportedDatabaseVersionException {
      return ReminderHeadlessRunResult.failure;
    } on FormatException {
      return ReminderHeadlessRunResult.failure;
    } on ArgumentError {
      return ReminderHeadlessRunResult.failure;
    } on Object {
      return ReminderHeadlessRunResult.retry;
    }
  }

  Future<ReminderHeadlessRunResult> runPeriodic() async {
    try {
      await _advanceAndEnqueue();
      return ReminderHeadlessRunResult.success;
    } on ReminderGenerationOverflow {
      return ReminderHeadlessRunResult.failure;
    } on UnsupportedDatabaseVersionException {
      return ReminderHeadlessRunResult.failure;
    } on FormatException {
      return ReminderHeadlessRunResult.failure;
    } on ArgumentError {
      return ReminderHeadlessRunResult.failure;
    } on Object {
      return ReminderHeadlessRunResult.retry;
    }
  }
}

Future<void> _registerReminderPeriodicWork(
  ReminderPeriodicWorkRequest request,
) => Workmanager().registerPeriodicTask(
  request.uniqueName,
  request.taskName,
  frequency: request.frequency,
  initialDelay: request.initialDelay,
  inputData: request.inputData,
  constraints: Constraints(networkType: request.networkType),
  existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
);

Future<ReminderRuntimeSnapshot> _readProductionRuntime(
  ProductionDatabaseOpener databaseOpener,
) => _withProductionRepository(
  databaseOpener,
  (repository) => repository.readRuntimeState(),
);

Future<int> _advanceProductionGeneration(
  ProductionDatabaseOpener databaseOpener,
) => _withProductionRepository(
  databaseOpener,
  (repository) => repository.advanceSystemGeneration(),
);

Future<T> _withProductionRepository<T>(
  ProductionDatabaseOpener databaseOpener,
  Future<T> Function(DriftReminderPlanningRepository repository) operation,
) async {
  final database = await databaseOpener();
  try {
    return await _withOpenDatabase(database, operation);
  } finally {
    await database.close();
  }
}

Future<T> _withOpenDatabase<T>(
  AppDatabase database,
  Future<T> Function(DriftReminderPlanningRepository repository) operation,
) async {
  await database.customSelect('SELECT 1').getSingle();
  return operation(DriftReminderPlanningRepository(database));
}
