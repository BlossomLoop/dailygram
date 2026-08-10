import 'package:dailygram/features/reminders/domain/reminder_diagnostics.dart';
import 'package:flutter/foundation.dart';

sealed class ReminderDiagnosticsState {
  const ReminderDiagnosticsState();
}

final class ReminderDiagnosticsLoading extends ReminderDiagnosticsState {
  const ReminderDiagnosticsLoading();
}

final class ReminderDiagnosticsLoadFailure extends ReminderDiagnosticsState {
  const ReminderDiagnosticsLoadFailure();
}

final class ReminderDiagnosticsReady extends ReminderDiagnosticsState {
  const ReminderDiagnosticsReady(this.diagnostics);

  final ReminderDiagnostics diagnostics;
}

final class ReminderDiagnosticsController extends ChangeNotifier {
  ReminderDiagnosticsController(this._reader);

  final ReminderDiagnosticsReader _reader;
  ReminderDiagnosticsState _state = const ReminderDiagnosticsLoading();

  ReminderDiagnosticsState get state => _state;

  Future<void> load() async {
    _setState(const ReminderDiagnosticsLoading());
    try {
      _setState(ReminderDiagnosticsReady(await _reader.read()));
    } on Object {
      _setState(const ReminderDiagnosticsLoadFailure());
    }
  }

  Future<void> retry() => load();

  void _setState(ReminderDiagnosticsState value) {
    _state = value;
    notifyListeners();
  }
}
