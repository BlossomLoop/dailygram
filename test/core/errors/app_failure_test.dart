import 'package:dailygram/core/errors/app_failure.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppFailure', () {
    test('creates a user-safe storage failure without a cause', () {
      const failure = AppFailure.storage(
        code: 'storage_unavailable',
        userMessage: '暂时无法读取本地数据',
      );

      expect(failure.code, 'storage_unavailable');
      expect(failure.userMessage, '暂时无法读取本地数据');
      expect(failure.cause, isNull);
      expect(failure, isA<StorageFailure>());
    });

    test('keeps the original cause in a validation failure', () {
      final cause = ArgumentError('invalid input');
      final failure = AppFailure.validation(
        code: 'invalid_input',
        userMessage: '输入内容无效',
        cause: cause,
      );

      expect(failure, isA<ValidationFailure>());
      expect(failure.cause, same(cause));
    });

    test('keeps the original cause in a permission failure', () {
      final cause = StateError('permission denied');
      final failure = AppFailure.permission(
        code: 'permission_denied',
        userMessage: '没有完成此操作所需的权限',
        cause: cause,
      );

      expect(failure, isA<PermissionFailure>());
      expect(failure.cause, same(cause));
    });

    test('keeps the original cause in a platform failure', () {
      final cause = UnsupportedError('plugin unavailable');
      final failure = AppFailure.platform(
        code: 'platform_unavailable',
        userMessage: '当前设备暂不支持此功能',
        cause: cause,
      );

      expect(failure, isA<PlatformFailure>());
      expect(failure.cause, same(cause));
    });

    test('keeps the original cause in an unexpected failure', () {
      final cause = Exception('unexpected infrastructure error');
      final failure = AppFailure.unexpected(
        code: 'unexpected_error',
        userMessage: '发生未知错误，请稍后重试',
        cause: cause,
      );

      expect(failure, isA<UnexpectedFailure>());
      expect(failure.cause, same(cause));
    });

    test('uses a stable code and safe message for missing data', () {
      final cause = StateError('SELECT * FROM habits WHERE id = secret-id');
      final failure = AppFailure.notFound(cause: cause);

      expect(failure, isA<NotFoundFailure>());
      expect(failure.code, 'not_found');
      expect(failure.userMessage, '未找到要操作的数据');
      expect(failure.userMessage, isNot(contains('secret-id')));
      expect(failure.cause, same(cause));
    });

    test('uses a stable code and safe message for conflicting data', () {
      final cause = StateError('UNIQUE constraint failed: secret_table.id');
      final failure = AppFailure.conflict(cause: cause);

      expect(failure, isA<ConflictFailure>());
      expect(failure.code, 'conflict');
      expect(failure.userMessage, '当前数据状态已发生变化，请重试');
      expect(failure.userMessage, isNot(contains('secret_table')));
      expect(failure.cause, same(cause));
    });
  });
}
