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
  });
}
