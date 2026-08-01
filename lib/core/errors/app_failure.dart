/// A closed application failure contract with UI-safe error information.
sealed class AppFailure {
  const AppFailure({required this.code, required this.userMessage, this.cause});

  const factory AppFailure.validation({
    required String code,
    required String userMessage,
    Object? cause,
  }) = ValidationFailure;

  const factory AppFailure.storage({
    required String code,
    required String userMessage,
    Object? cause,
  }) = StorageFailure;

  const factory AppFailure.notFound({Object? cause}) = NotFoundFailure;

  const factory AppFailure.conflict({Object? cause}) = ConflictFailure;

  const factory AppFailure.permission({
    required String code,
    required String userMessage,
    Object? cause,
  }) = PermissionFailure;

  const factory AppFailure.platform({
    required String code,
    required String userMessage,
    Object? cause,
  }) = PlatformFailure;

  const factory AppFailure.unexpected({
    required String code,
    required String userMessage,
    Object? cause,
  }) = UnexpectedFailure;

  /// A stable, machine-readable code for programmatic failure handling.
  final String code;

  /// A user-safe message that can be displayed directly.
  ///
  /// This message must not be constructed directly from [cause], an exception's
  /// `toString()` output, file paths, or low-level response details.
  final String userMessage;

  /// Optional diagnostic context for troubleshooting only.
  ///
  /// This value must not be displayed in the UI, persisted, or included in
  /// backups.
  final Object? cause;
}

final class ValidationFailure extends AppFailure {
  const ValidationFailure({
    required super.code,
    required super.userMessage,
    super.cause,
  });
}

final class StorageFailure extends AppFailure {
  const StorageFailure({
    required super.code,
    required super.userMessage,
    super.cause,
  });
}

final class NotFoundFailure extends AppFailure {
  const NotFoundFailure({super.cause})
    : super(code: 'not_found', userMessage: '未找到要操作的数据');
}

final class ConflictFailure extends AppFailure {
  const ConflictFailure({super.cause})
    : super(code: 'conflict', userMessage: '当前数据状态已发生变化，请重试');
}

final class PermissionFailure extends AppFailure {
  const PermissionFailure({
    required super.code,
    required super.userMessage,
    super.cause,
  });
}

final class PlatformFailure extends AppFailure {
  const PlatformFailure({
    required super.code,
    required super.userMessage,
    super.cause,
  });
}

final class UnexpectedFailure extends AppFailure {
  const UnexpectedFailure({
    required super.code,
    required super.userMessage,
    super.cause,
  });
}
