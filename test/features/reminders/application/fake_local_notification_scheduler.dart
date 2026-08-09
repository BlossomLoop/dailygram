import 'dart:async';

import 'package:dailygram/features/reminders/application/local_notification_scheduler.dart';

final class FakeLocalNotificationScheduler
    implements LocalNotificationScheduler {
  FakeLocalNotificationScheduler({
    this.reportedCapacity = 128,
    this.reportedCapabilities = const NotificationSchedulerCapabilities(
      runtimePermissionGranted: true,
      appNotificationsEnabled: true,
      channelEnabled: true,
      exactSchedulingAvailable: true,
    ),
  });

  int reportedCapacity;
  NotificationSchedulerCapabilities reportedCapabilities;
  final List<NotificationScheduleRequest> scheduleCalls = [];
  final List<NotificationCancelRequest> cancelCalls = [];
  final Map<String, ScheduleResultCode> scheduleFailures = {};
  final Map<String, NotificationScheduleMode> scheduleActualModes = {};
  final Map<String, CancelResultCode> cancelFailures = {};
  final Set<String> scheduleThrows = {};
  final Set<String> cancelThrows = {};
  final Set<(String, int)> activeRegistrations = {};
  final Map<(String, int), NotificationScheduleMode> activeRegistrationModes =
      {};
  FutureOr<void> Function(NotificationScheduleRequest request)? onSchedule;
  FutureOr<void> Function(NotificationCancelRequest request)? onCancel;

  @override
  Future<int> capacity() async => reportedCapacity;

  @override
  Future<NotificationSchedulerCapabilities> capabilities() async =>
      reportedCapabilities;

  @override
  Future<NotificationScheduleResult> schedule(
    NotificationScheduleRequest request,
  ) async {
    scheduleCalls.add(request);
    await onSchedule?.call(request);
    if (scheduleThrows.contains(request.id)) {
      throw StateError('Injected schedule failure.');
    }
    final failure = scheduleFailures[request.id];
    if (failure != null) {
      final result = NotificationScheduleResult(
        code: failure,
        actualMode: failure == ScheduleResultCode.alreadyExists
            ? scheduleActualModes[request.id] ?? request.preferredMode
            : null,
      );
      if (result.succeeded) {
        activeRegistrations.add((request.id, request.revision));
        activeRegistrationModes[(request.id, request.revision)] =
            result.actualMode!;
      }
      return result;
    }
    activeRegistrations.add((request.id, request.revision));
    final result = NotificationScheduleResult(
      code: ScheduleResultCode.scheduled,
      actualMode: scheduleActualModes[request.id] ?? request.preferredMode,
    );
    activeRegistrationModes[(request.id, request.revision)] =
        result.actualMode!;
    return result;
  }

  @override
  Future<NotificationCancelResult> cancel(
    NotificationCancelRequest request,
  ) async {
    cancelCalls.add(request);
    await onCancel?.call(request);
    if (cancelThrows.contains(request.id)) {
      throw StateError('Injected cancel failure.');
    }
    final result = NotificationCancelResult(
      code: cancelFailures[request.id] ?? CancelResultCode.cancelled,
    );
    if (result.succeeded) {
      activeRegistrations.remove((request.id, request.revision));
      activeRegistrationModes.remove((request.id, request.revision));
    }
    return result;
  }
}
