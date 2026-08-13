import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_transaction_service.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary.dart';
import 'package:flutter/foundation.dart';

sealed class AnniversaryManagementState {
  const AnniversaryManagementState();
}

final class AnniversaryManagementIdle extends AnniversaryManagementState {
  const AnniversaryManagementIdle();
}

final class AnniversaryManagementLoading extends AnniversaryManagementState {
  const AnniversaryManagementLoading();
}

final class AnniversaryManagementSuccess extends AnniversaryManagementState {
  const AnniversaryManagementSuccess();
}

final class AnniversaryManagementFailure extends AnniversaryManagementState {
  const AnniversaryManagementFailure(this.failure);

  final AppFailure failure;
}

enum AnniversaryManagementWriteResult { success, failure, busy }

typedef AnniversaryManagementRefreshCallback = void Function(String? id);

final class AnniversaryManagementController extends ChangeNotifier {
  AnniversaryManagementController(this._commands, this._refresh);

  final AnniversaryManagementCommands _commands;
  final AnniversaryManagementRefreshCallback _refresh;
  AnniversaryManagementState _state = const AnniversaryManagementIdle();
  bool _writing = false;

  AnniversaryManagementState get state => _state;

  Future<AnniversaryManagementWriteResult> create(
    AnniversarySaveRequest request,
  ) => _write(
    action: () async => (await _commands.create(request)).anniversaryId,
  );

  Future<AnniversaryManagementWriteResult> edit(
    String anniversaryId,
    AnniversarySaveRequest request,
  ) => _write(
    action: () async {
      final result = await _commands.edit(anniversaryId, request);
      return _appliedId(result, anniversaryId);
    },
  );

  Future<AnniversaryManagementWriteResult> archive(String anniversaryId) =>
      _write(
        action: () async =>
            _appliedId(await _commands.archive(anniversaryId), anniversaryId),
      );

  Future<AnniversaryManagementWriteResult> restore(String anniversaryId) =>
      _write(
        action: () async =>
            _appliedId(await _commands.restore(anniversaryId), anniversaryId),
      );

  Future<AnniversaryManagementWriteResult> delete(String anniversaryId) =>
      _write(
        action: () async =>
            _appliedId(await _commands.delete(anniversaryId), anniversaryId),
      );

  Future<AnniversaryManagementWriteResult> reorder({
    required AnniversaryStatus status,
    required List<String> orderedIds,
  }) => _write(
    action: () async => _appliedId(
      await _commands.reorder(status: status, orderedIds: orderedIds),
      null,
    ),
  );

  String? _appliedId(AnniversaryMutationResult result, String? id) {
    if (result.result != AnniversaryWriteResult.applied) {
      throw const ConflictFailure();
    }
    return id;
  }

  Future<AnniversaryManagementWriteResult> _write({
    required Future<String?> Function() action,
  }) async {
    if (_writing) return AnniversaryManagementWriteResult.busy;
    _writing = true;
    _setState(const AnniversaryManagementLoading());
    try {
      final id = await action();
      _setState(const AnniversaryManagementSuccess());
      _refresh(id);
      return AnniversaryManagementWriteResult.success;
    } on AppFailure catch (failure) {
      _setState(AnniversaryManagementFailure(failure));
      return AnniversaryManagementWriteResult.failure;
    } catch (error) {
      _setState(
        AnniversaryManagementFailure(
          UnexpectedFailure(
            code: 'anniversary_management_unexpected',
            userMessage: '纪念日操作失败，请重试',
            cause: error,
          ),
        ),
      );
      return AnniversaryManagementWriteResult.failure;
    } finally {
      _writing = false;
    }
  }

  void _setState(AnniversaryManagementState state) {
    _state = state;
    notifyListeners();
  }
}
