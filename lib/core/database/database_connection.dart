import 'package:dailygram/core/errors/app_failure.dart';
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:sqlite3/common.dart';

const appDatabaseName = 'dailygram';
const databaseBusyTimeout = Duration(milliseconds: 3000);

final class UnsupportedDatabaseVersionException extends UnsupportedError {
  UnsupportedDatabaseVersionException(super.message);
}

void ensureSupportedJournalMode({
  required String journalMode,
  required bool isInMemory,
}) {
  final normalized = journalMode.toLowerCase();
  if (normalized == 'wal' || (normalized == 'memory' && isInMemory)) {
    return;
  }
  throw UnsupportedError(
    'SQLite WAL mode is required for file databases, but the active '
    'journal mode is $normalized.',
  );
}

/// Applies connection-local SQLite settings safe before version validation.
///
/// [AppDatabase] enables persistent WAL mode only after the schema and metadata
/// gates accept the database.
void configureNativeDatabase(CommonDatabase sqlite) {
  sqlite.execute('PRAGMA foreign_keys = ON');
  sqlite.execute('PRAGMA busy_timeout = ${databaseBusyTimeout.inMilliseconds}');
}

QueryExecutor openProductionDatabaseConnection() {
  return driftDatabase(
    name: appDatabaseName,
    native: const DriftNativeOptions(
      shareAcrossIsolates: false,
      setup: configureNativeDatabase,
    ),
  );
}

/// Converts a database-open exception at a service boundary.
///
/// Drift and SQLite exceptions are deliberately not caught below that boundary
/// so callers retain their original stack traces and diagnostic causes.
AppFailure mapDatabaseOpenFailure(
  Object cause, {
  required String unsupportedVersionUserMessage,
  required String openFailedUserMessage,
}) {
  final isUnsupportedVersion = cause is UnsupportedDatabaseVersionException;
  return AppFailure.storage(
    code: isUnsupportedVersion
        ? 'database_version_unsupported'
        : 'database_open_failed',
    userMessage: isUnsupportedVersion
        ? unsupportedVersionUserMessage
        : openFailedUserMessage,
    cause: cause,
  );
}
