import 'package:dailygram/core/errors/app_failure.dart';

/// A closed set of failures that must escape a database transaction.
sealed class TransactionFailure implements Exception {
  const TransactionFailure({this.cause});

  const factory TransactionFailure.validation({Object? cause}) =
      TransactionValidationFailure;

  const factory TransactionFailure.notFound({Object? cause}) =
      TransactionNotFoundFailure;

  const factory TransactionFailure.conflict({Object? cause}) =
      TransactionConflictFailure;

  const factory TransactionFailure.storage({Object? cause}) =
      TransactionStorageFailure;

  /// Diagnostic context that must not be displayed directly.
  final Object? cause;
}

final class TransactionValidationFailure extends TransactionFailure {
  const TransactionValidationFailure({super.cause});
}

final class TransactionNotFoundFailure extends TransactionFailure {
  const TransactionNotFoundFailure({super.cause});
}

final class TransactionConflictFailure extends TransactionFailure {
  const TransactionConflictFailure({super.cause});
}

final class TransactionStorageFailure extends TransactionFailure {
  const TransactionStorageFailure({super.cause});
}

/// Maps an internal failure after the surrounding transaction has exited.
AppFailure mapTransactionFailure(TransactionFailure failure) {
  return switch (failure) {
    TransactionValidationFailure() => AppFailure.validation(
      code: 'validation_failed',
      userMessage: '输入内容无效',
      cause: failure.cause,
    ),
    TransactionNotFoundFailure() => AppFailure.notFound(cause: failure.cause),
    TransactionConflictFailure() => AppFailure.conflict(cause: failure.cause),
    TransactionStorageFailure() => AppFailure.storage(
      code: 'storage_unavailable',
      userMessage: '暂时无法访问本地数据，请稍后重试',
      cause: failure.cause,
    ),
  };
}
