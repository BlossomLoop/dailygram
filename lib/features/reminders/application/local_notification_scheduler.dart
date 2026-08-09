enum NotificationScheduleMode { ordinary, exact }

final class NotificationSchedulerCapabilities {
  const NotificationSchedulerCapabilities({
    required this.runtimePermissionGranted,
    required this.appNotificationsEnabled,
    required this.channelEnabled,
    required this.exactSchedulingAvailable,
  });

  final bool runtimePermissionGranted;
  final bool appNotificationsEnabled;
  final bool channelEnabled;
  final bool exactSchedulingAvailable;

  bool get notificationsAllowed =>
      runtimePermissionGranted && appNotificationsEnabled;

  bool get canDisplay => notificationsAllowed && channelEnabled;
}

final class NotificationScheduleRequest {
  const NotificationScheduleRequest({
    required this.id,
    required this.revision,
    required this.fireAtUtc,
    required this.expiresAtUtc,
    required this.payloadVersion,
    required this.payloadJson,
    required this.preferredMode,
  });

  final String id;
  final int revision;
  final DateTime fireAtUtc;
  final DateTime expiresAtUtc;
  final int payloadVersion;
  final String payloadJson;
  final NotificationScheduleMode preferredMode;
}

final class NotificationCancelRequest {
  const NotificationCancelRequest({required this.id, required this.revision});

  final String id;
  final int revision;
}

enum ScheduleResultCode {
  scheduled,
  alreadyExists,
  permissionBlocked,
  channelBlocked,
  capacityExceeded,
  payloadRejected,
  platformFailure,
}

final class NotificationScheduleResult {
  NotificationScheduleResult({required this.code, this.actualMode}) {
    final requiresMode =
        code == ScheduleResultCode.scheduled ||
        code == ScheduleResultCode.alreadyExists;
    if (requiresMode != (actualMode != null)) {
      throw ArgumentError(
        'Only a successful schedule result has an actual mode.',
      );
    }
  }

  final ScheduleResultCode code;
  final NotificationScheduleMode? actualMode;
  bool get succeeded =>
      code == ScheduleResultCode.scheduled ||
      code == ScheduleResultCode.alreadyExists;
}

enum CancelResultCode { cancelled, notFound, platformFailure }

final class NotificationCancelResult {
  const NotificationCancelResult({required this.code});

  final CancelResultCode code;
  bool get succeeded =>
      code == CancelResultCode.cancelled || code == CancelResultCode.notFound;
}

abstract interface class LocalNotificationScheduler {
  Future<int> capacity();

  Future<NotificationSchedulerCapabilities> capabilities();

  Future<NotificationScheduleResult> schedule(
    NotificationScheduleRequest request,
  );

  Future<NotificationCancelResult> cancel(NotificationCancelRequest request);
}
