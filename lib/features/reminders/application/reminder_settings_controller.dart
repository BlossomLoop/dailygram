import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/core/settings/app_settings_repository.dart';
import 'package:flutter/foundation.dart';

enum ReminderPermissionStatus { allowed, denied, permanentlyDenied }

enum ReminderTestNotificationResultCode {
  scheduled,
  permissionBlocked,
  appBlocked,
  channelBlocked,
  platformFailure,
}

enum ReminderSettingsActionResult {
  completed,
  busy,
  saveFailed,
  coordinationDeferred,
  platformFailure,
}

enum ReminderSystemSettingsDestination {
  appNotifications,
  channel,
  exactAlarm,
  battery,
}

final class ReminderPlatformCapabilities {
  const ReminderPlatformCapabilities({
    required this.permissionStatus,
    required this.appNotificationsEnabled,
    required this.channelEnabled,
    required this.exactSchedulingAvailable,
  });

  final ReminderPermissionStatus permissionStatus;
  final bool appNotificationsEnabled;
  final bool channelEnabled;
  final bool exactSchedulingAvailable;
}

final class ReminderSettingsSnapshot {
  const ReminderSettingsSnapshot({
    required this.permissionStatus,
    required this.appNotificationsEnabled,
    required this.channelEnabled,
    required this.exactSchedulingAvailable,
    required this.capacity,
    required this.enabledHabitCount,
    required this.precisionMode,
  });

  final ReminderPermissionStatus permissionStatus;
  final bool appNotificationsEnabled;
  final bool channelEnabled;
  final bool exactSchedulingAvailable;
  final int capacity;
  final int enabledHabitCount;
  final ReminderPrecisionMode precisionMode;

  ReminderSettingsSnapshot copyWith({
    ReminderPermissionStatus? permissionStatus,
    bool? appNotificationsEnabled,
    bool? channelEnabled,
    bool? exactSchedulingAvailable,
    ReminderPrecisionMode? precisionMode,
  }) {
    return ReminderSettingsSnapshot(
      permissionStatus: permissionStatus ?? this.permissionStatus,
      appNotificationsEnabled:
          appNotificationsEnabled ?? this.appNotificationsEnabled,
      channelEnabled: channelEnabled ?? this.channelEnabled,
      exactSchedulingAvailable:
          exactSchedulingAvailable ?? this.exactSchedulingAvailable,
      capacity: capacity,
      enabledHabitCount: enabledHabitCount,
      precisionMode: precisionMode ?? this.precisionMode,
    );
  }
}

abstract interface class ReminderSettingsGateway {
  Future<ReminderPlatformCapabilities> readCapabilities();

  Future<int> readCapacity();

  Future<ReminderTestNotificationResultCode> scheduleTestReminder();

  Future<ReminderPermissionStatus> requestNotificationPermission();

  Future<void> openSystemSettings(
    ReminderSystemSettingsDestination destination,
  );
}

sealed class ReminderSettingsState {
  const ReminderSettingsState();
}

final class ReminderSettingsLoading extends ReminderSettingsState {
  const ReminderSettingsLoading();
}

final class ReminderSettingsLoadFailure extends ReminderSettingsState {
  const ReminderSettingsLoadFailure();
}

final class ReminderSettingsReady extends ReminderSettingsState {
  const ReminderSettingsReady({
    required this.snapshot,
    this.testReminderResult,
    this.lastActionResult,
    this.busy = false,
  });

  final ReminderSettingsSnapshot snapshot;
  final ReminderTestNotificationResultCode? testReminderResult;
  final ReminderSettingsActionResult? lastActionResult;
  final bool busy;

  ReminderSettingsReady copyWith({
    ReminderSettingsSnapshot? snapshot,
    ReminderTestNotificationResultCode? testReminderResult,
    ReminderSettingsActionResult? lastActionResult,
    bool clearLastActionResult = false,
    bool? busy,
  }) {
    return ReminderSettingsReady(
      snapshot: snapshot ?? this.snapshot,
      testReminderResult: testReminderResult ?? this.testReminderResult,
      lastActionResult: clearLastActionResult
          ? null
          : lastActionResult ?? this.lastActionResult,
      busy: busy ?? this.busy,
    );
  }
}

typedef ReminderSettingsIntReader = Future<int> Function();
typedef ReminderGenerationEnqueue = Future<void> Function(int generation);

final class ReminderSettingsController extends ChangeNotifier {
  factory ReminderSettingsController({
    required ReminderSettingsGateway gateway,
    required AppSettingsRepository settingsRepository,
    required ReminderSettingsIntReader readEnabledHabitCount,
    required ReminderSettingsIntReader readRequestedGeneration,
    required ReminderGenerationEnqueue enqueueGeneration,
  }) => ReminderSettingsController._(
    gateway,
    settingsRepository,
    readEnabledHabitCount,
    readRequestedGeneration,
    enqueueGeneration,
  );

  ReminderSettingsController._(
    this._gateway,
    this._settingsRepository,
    this._readEnabledHabitCount,
    this._readRequestedGeneration,
    this._enqueueGeneration,
  );

  final ReminderSettingsGateway _gateway;
  final AppSettingsRepository _settingsRepository;
  final ReminderSettingsIntReader _readEnabledHabitCount;
  final ReminderSettingsIntReader _readRequestedGeneration;
  final ReminderGenerationEnqueue _enqueueGeneration;

  ReminderSettingsState _state = const ReminderSettingsLoading();
  bool _writing = false;

  ReminderSettingsState get state => _state;

  Future<void> load() async {
    _setState(const ReminderSettingsLoading());
    try {
      final capabilities = await _gateway.readCapabilities();
      final capacity = await _gateway.readCapacity();
      final preferences = await _settingsRepository.load();
      final enabledHabitCount = await _readEnabledHabitCount();
      if (capacity < 0 || enabledHabitCount < 0) {
        throw const FormatException('Invalid reminder settings count.');
      }
      _setState(
        ReminderSettingsReady(
          snapshot: ReminderSettingsSnapshot(
            permissionStatus: capabilities.permissionStatus,
            appNotificationsEnabled: capabilities.appNotificationsEnabled,
            channelEnabled: capabilities.channelEnabled,
            exactSchedulingAvailable: capabilities.exactSchedulingAvailable,
            capacity: capacity,
            enabledHabitCount: enabledHabitCount,
            precisionMode: preferences.reminderPrecisionMode,
          ),
        ),
      );
    } on Object {
      _setState(const ReminderSettingsLoadFailure());
    }
  }

  Future<void> retry() => load();

  Future<ReminderSettingsActionResult> setPrecisionMode(
    ReminderPrecisionMode mode,
  ) async {
    final ready = _state;
    if (_writing || ready is! ReminderSettingsReady) {
      return ReminderSettingsActionResult.busy;
    }
    if (ready.snapshot.precisionMode == mode) {
      return ReminderSettingsActionResult.completed;
    }
    _writing = true;
    _setState(ready.copyWith(busy: true, clearLastActionResult: true));
    try {
      try {
        await _settingsRepository.setReminderPrecisionMode(mode);
      } on Object {
        _setState(
          ready.copyWith(
            lastActionResult: ReminderSettingsActionResult.saveFailed,
            busy: false,
          ),
        );
        return ReminderSettingsActionResult.saveFailed;
      }
      final saved = ready.copyWith(
        snapshot: ready.snapshot.copyWith(precisionMode: mode),
        busy: false,
        clearLastActionResult: true,
      );
      try {
        final generation = await _readRequestedGeneration();
        await _enqueueGeneration(generation);
        _setState(
          saved.copyWith(
            lastActionResult: ReminderSettingsActionResult.completed,
          ),
        );
        return ReminderSettingsActionResult.completed;
      } on Object {
        _setState(
          saved.copyWith(
            lastActionResult: ReminderSettingsActionResult.coordinationDeferred,
          ),
        );
        return ReminderSettingsActionResult.coordinationDeferred;
      }
    } finally {
      _writing = false;
    }
  }

  Future<ReminderSettingsActionResult> sendTestReminder() async {
    final ready = _state;
    if (_writing || ready is! ReminderSettingsReady) {
      return ReminderSettingsActionResult.busy;
    }
    _writing = true;
    _setState(ready.copyWith(busy: true, clearLastActionResult: true));
    try {
      final result = await _gateway.scheduleTestReminder();
      _setState(
        ready.copyWith(
          testReminderResult: result,
          lastActionResult: ReminderSettingsActionResult.completed,
          busy: false,
        ),
      );
      return ReminderSettingsActionResult.completed;
    } on Object {
      _setState(
        ready.copyWith(
          testReminderResult:
              ReminderTestNotificationResultCode.platformFailure,
          lastActionResult: ReminderSettingsActionResult.platformFailure,
          busy: false,
        ),
      );
      return ReminderSettingsActionResult.platformFailure;
    } finally {
      _writing = false;
    }
  }

  Future<ReminderSettingsActionResult> requestNotificationPermission() async {
    final ready = _state;
    if (_writing || ready is! ReminderSettingsReady) {
      return ReminderSettingsActionResult.busy;
    }
    _writing = true;
    _setState(ready.copyWith(busy: true, clearLastActionResult: true));
    try {
      await _gateway.requestNotificationPermission();
      final capabilities = await _gateway.readCapabilities();
      _setState(
        ready.copyWith(
          snapshot: ready.snapshot.copyWith(
            permissionStatus: capabilities.permissionStatus,
            appNotificationsEnabled: capabilities.appNotificationsEnabled,
            channelEnabled: capabilities.channelEnabled,
            exactSchedulingAvailable: capabilities.exactSchedulingAvailable,
          ),
          lastActionResult: ReminderSettingsActionResult.completed,
          busy: false,
        ),
      );
      return ReminderSettingsActionResult.completed;
    } on Object {
      _setState(
        ready.copyWith(
          lastActionResult: ReminderSettingsActionResult.platformFailure,
          busy: false,
        ),
      );
      return ReminderSettingsActionResult.platformFailure;
    } finally {
      _writing = false;
    }
  }

  Future<ReminderSettingsActionResult> openSystemSettings(
    ReminderSystemSettingsDestination destination,
  ) async {
    final ready = _state;
    if (_writing || ready is! ReminderSettingsReady) {
      return ReminderSettingsActionResult.busy;
    }
    _writing = true;
    _setState(ready.copyWith(busy: true, clearLastActionResult: true));
    try {
      await _gateway.openSystemSettings(destination);
      _setState(
        ready.copyWith(
          lastActionResult: ReminderSettingsActionResult.completed,
          busy: false,
        ),
      );
      return ReminderSettingsActionResult.completed;
    } on Object {
      _setState(
        ready.copyWith(
          lastActionResult: ReminderSettingsActionResult.platformFailure,
          busy: false,
        ),
      );
      return ReminderSettingsActionResult.platformFailure;
    } finally {
      _writing = false;
    }
  }

  void _setState(ReminderSettingsState value) {
    _state = value;
    notifyListeners();
  }
}
