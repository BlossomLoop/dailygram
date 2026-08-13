import 'dart:async';

import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_management_controller.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_transaction_service.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('serializes writes and refreshes only after success', () async {
    final commands = _FakeCommands();
    final refreshes = <String?>[];
    final controller = AnniversaryManagementController(commands, refreshes.add);
    final pending = Completer<AnniversaryCreateResult>();
    commands.createResult = pending.future;

    final first = controller.create(_request('First'));
    final second = await controller.create(_request('Second'));

    expect(second, AnniversaryManagementWriteResult.busy);
    pending.complete(
      const AnniversaryCreateResult(
        anniversaryId: 'anniversary-1',
        generation: 1,
        workEnqueued: true,
      ),
    );
    expect(await first, AnniversaryManagementWriteResult.success);
    expect(refreshes, ['anniversary-1']);
    expect(controller.state, isA<AnniversaryManagementSuccess>());
  });

  test('maps application failures without refreshing', () async {
    final commands = _FakeCommands()
      ..createError = const StorageFailure(
        code: 'storage_unavailable',
        userMessage: '暂时无法访问本地数据，请稍后重试',
      );
    final refreshes = <String?>[];
    final controller = AnniversaryManagementController(commands, refreshes.add);

    final result = await controller.create(_request('Failed'));

    expect(result, AnniversaryManagementWriteResult.failure);
    expect(refreshes, isEmpty);
    expect(
      (controller.state as AnniversaryManagementFailure).failure,
      isA<StorageFailure>(),
    );
  });
}

AnniversarySaveRequest _request(String name) => AnniversarySaveRequest(
  name: name,
  dateSpec: AnniversaryDateSpec.gregorian(
    month: 8,
    day: 8,
    recurrence: AnniversaryRecurrence.yearly,
  ),
  colorToken: 'rose',
  reminders: const [],
);

final class _FakeCommands implements AnniversaryManagementCommands {
  Future<AnniversaryCreateResult>? createResult;
  AppFailure? createError;

  @override
  Future<AnniversaryCreateResult> create(AnniversarySaveRequest request) {
    final error = createError;
    if (error != null) return Future.error(error);
    return createResult ??
        Future.value(
          const AnniversaryCreateResult(
            anniversaryId: 'anniversary-1',
            generation: 1,
            workEnqueued: true,
          ),
        );
  }

  @override
  Future<AnniversaryMutationResult> archive(String anniversaryId) =>
      throw UnimplementedError();

  @override
  Future<AnniversaryMutationResult> delete(String anniversaryId) =>
      throw UnimplementedError();

  @override
  Future<AnniversaryMutationResult> edit(
    String anniversaryId,
    AnniversarySaveRequest request,
  ) => throw UnimplementedError();

  @override
  Future<AnniversaryMutationResult> reorder({
    required AnniversaryStatus status,
    required List<String> orderedIds,
  }) => throw UnimplementedError();

  @override
  Future<AnniversaryMutationResult> restore(String anniversaryId) =>
      throw UnimplementedError();
}
