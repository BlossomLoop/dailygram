// ignore_for_file: prefer_initializing_formals
// Public named callback parameters intentionally map to private fields.

import 'package:dailygram/features/reminders/application/reminder_settings_controller.dart';

typedef ReminderCapabilitiesReader =
    Future<ReminderPlatformCapabilities> Function();
typedef ReminderGenerationAdvance = Future<int> Function();
typedef ReminderLifecycleGenerationEnqueue =
    Future<void> Function(int generation);
typedef ReminderLifecycleResume = Future<void> Function();

/// Reconciles external notification capability changes when the app resumes.
final class ReminderLifecycleCoordinator {
  ReminderLifecycleCoordinator({
    required ReminderCapabilitiesReader readCapabilities,
    required ReminderGenerationAdvance advanceGeneration,
    required ReminderLifecycleGenerationEnqueue enqueueGeneration,
  }) : _readCapabilities = readCapabilities,
       _advanceGeneration = advanceGeneration,
       _enqueueGeneration = enqueueGeneration;

  final ReminderCapabilitiesReader _readCapabilities;
  final ReminderGenerationAdvance _advanceGeneration;
  final ReminderLifecycleGenerationEnqueue _enqueueGeneration;

  ReminderPlatformCapabilities? _settledCapabilities;
  ReminderPlatformCapabilities? _pendingCapabilities;
  int? _pendingGeneration;
  Future<void>? _inFlight;

  Future<void> onResumed() {
    final inFlight = _inFlight;
    if (inFlight != null) return inFlight;
    late final Future<void> run;
    run = _run().whenComplete(() {
      if (identical(_inFlight, run)) _inFlight = null;
    });
    _inFlight = run;
    return run;
  }

  Future<void> _run() async {
    if (!await _flushPendingGeneration()) return;

    ReminderPlatformCapabilities current;
    try {
      current = await _readCapabilities();
    } on Object {
      return;
    }

    final settled = _settledCapabilities;
    if (settled == null) {
      _settledCapabilities = current;
      return;
    }
    if (_sameCapabilities(settled, current)) return;

    int generation;
    try {
      generation = await _advanceGeneration();
    } on Object {
      return;
    }
    _pendingCapabilities = current;
    _pendingGeneration = generation;
    await _flushPendingGeneration();
  }

  Future<bool> _flushPendingGeneration() async {
    final generation = _pendingGeneration;
    if (generation == null) return true;
    try {
      await _enqueueGeneration(generation);
    } on Object {
      return false;
    }
    _settledCapabilities = _pendingCapabilities;
    _pendingCapabilities = null;
    _pendingGeneration = null;
    return true;
  }
}

bool _sameCapabilities(
  ReminderPlatformCapabilities left,
  ReminderPlatformCapabilities right,
) =>
    left.permissionStatus == right.permissionStatus &&
    left.appNotificationsEnabled == right.appNotificationsEnabled &&
    left.channelEnabled == right.channelEnabled &&
    left.exactSchedulingAvailable == right.exactSchedulingAvailable;
