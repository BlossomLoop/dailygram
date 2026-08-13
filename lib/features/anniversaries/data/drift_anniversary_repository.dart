import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/errors/transaction_failure.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary.dart'
    as domain;
import 'package:dailygram/features/anniversaries/domain/anniversary_repository.dart';
import 'package:drift/drift.dart';
import 'package:sqlite3/sqlite3.dart';

final class DriftAnniversaryRepository implements AnniversaryRepository {
  DriftAnniversaryRepository(this._database);

  final AppDatabase _database;

  @override
  Future<List<domain.Anniversary>> list() => _guard(() async {
    final anniversaryRows = await _database
        .select(_database.anniversaries)
        .get();
    final reminderRows = await _database
        .select(_database.anniversaryReminders)
        .get();
    final reminders = <String, List<domain.AnniversaryReminderSpec>>{};
    for (final row in reminderRows) {
      reminders.putIfAbsent(row.anniversaryId, () => []).add(_mapReminder(row));
    }
    for (final values in reminders.values) {
      values.sort(_compareReminderSpecs);
    }
    final result =
        anniversaryRows
            .map((row) => _mapAnniversary(row, reminders[row.id] ?? const []))
            .toList(growable: false)
          ..sort(_compareAnniversaries);
    return List.unmodifiable(result);
  });

  @override
  Future<domain.Anniversary?> getById(String anniversaryId) => _guard(() async {
    return (await getRecord(anniversaryId))?.anniversary;
  });

  @override
  Future<AnniversaryRecord?> getRecord(String anniversaryId) =>
      _guard(() async {
        final query = _database.select(_database.anniversaries)
          ..where((row) => row.id.equals(anniversaryId));
        final row = await query.getSingleOrNull();
        if (row == null) return null;
        final reminders = await listReminderRecords(anniversaryId);
        return AnniversaryRecord(
          anniversary: _mapAnniversary(
            row,
            reminders.map((value) => value.spec).toList(),
          ),
          createdAtUtc: DateTime.fromMillisecondsSinceEpoch(
            row.createdAtUtc,
            isUtc: true,
          ),
          updatedAtUtc: DateTime.fromMillisecondsSinceEpoch(
            row.updatedAtUtc,
            isUtc: true,
          ),
        );
      });

  @override
  Future<List<AnniversaryReminderRecord>> listReminderRecords(
    String anniversaryId,
  ) => _guard(() async {
    final query = _database.select(_database.anniversaryReminders)
      ..where((row) => row.anniversaryId.equals(anniversaryId))
      ..orderBy([(row) => OrderingTerm.asc(row.id)]);
    return List.unmodifiable((await query.get()).map(_mapReminderRecord));
  });

  @override
  Future<void> createAnniversary(AnniversaryRecord record) => _guard(() async {
    try {
      await _database
          .into(_database.anniversaries)
          .insert(_anniversaryCompanion(record));
    } on SqliteException catch (error) {
      if (_isConflict(error)) {
        throw TransactionFailure.conflict(cause: error);
      }
      rethrow;
    }
  });

  @override
  Future<void> updateAnniversary(AnniversaryRecord record) => _guard(() async {
    final statement = _database.update(_database.anniversaries)
      ..where((row) => row.id.equals(record.anniversary.id));
    if (await statement.write(_anniversaryCompanion(record)) == 0) {
      throw TransactionFailure.notFound(cause: record.anniversary.id);
    }
  });

  @override
  Future<void> deleteAnniversary(String anniversaryId) => _guard(() async {
    final statement = _database.delete(_database.anniversaries)
      ..where((row) => row.id.equals(anniversaryId));
    if (await statement.go() == 0) {
      throw TransactionFailure.notFound(cause: anniversaryId);
    }
  });

  @override
  Future<void> createReminder(AnniversaryReminderRecord record) =>
      _guard(() async {
        try {
          await _database
              .into(_database.anniversaryReminders)
              .insert(_reminderCompanion(record));
        } on SqliteException catch (error) {
          if (_isConflict(error)) {
            throw TransactionFailure.conflict(cause: error);
          }
          rethrow;
        }
      });

  @override
  Future<void> updateReminder(AnniversaryReminderRecord record) =>
      _guard(() async {
        final statement = _database.update(_database.anniversaryReminders)
          ..where((row) => row.id.equals(record.id));
        if (await statement.write(_reminderCompanion(record)) == 0) {
          throw TransactionFailure.notFound(cause: record.id);
        }
      });

  @override
  Future<void> deleteReminder(String reminderId) => _guard(() async {
    final statement = _database.delete(_database.anniversaryReminders)
      ..where((row) => row.id.equals(reminderId));
    if (await statement.go() == 0) {
      throw TransactionFailure.notFound(cause: reminderId);
    }
  });

  domain.Anniversary _mapAnniversary(
    Anniversary row,
    List<domain.AnniversaryReminderSpec> reminders,
  ) {
    final recurrence = row.repeatYearly == 1
        ? domain.AnniversaryRecurrence.yearly
        : domain.AnniversaryRecurrence.once;
    final dateSpec = switch (row.calendarType) {
      'gregorian' => domain.AnniversaryDateSpec.gregorian(
        year: row.year,
        month: row.month,
        day: row.day,
        recurrence: recurrence,
      ),
      'lunar' => domain.AnniversaryDateSpec.lunar(
        year: row.year,
        month: row.month,
        day: row.day,
        leapMonth: row.isLeapMonth == 1,
        recurrence: recurrence,
      ),
      _ => throw TransactionFailure.storage(cause: row.calendarType),
    };
    final status = switch (row.status) {
      'active' => domain.AnniversaryStatus.active,
      'archived' => domain.AnniversaryStatus.archived,
      _ => throw TransactionFailure.storage(cause: row.status),
    };
    return domain.Anniversary(
      id: row.id,
      name: row.name,
      dateSpec: dateSpec,
      // Earlier v4 builds accepted any non-blank token. Keep those rows
      // readable while all new domain writes remain closed to stable tokens.
      colorToken: domain.AnniversaryColorTokens.normalize(row.colorToken),
      sortOrder: row.sortOrder,
      status: status,
      reminders: reminders,
    );
  }

  domain.AnniversaryReminderSpec _mapReminder(AnniversaryReminder row) =>
      domain.AnniversaryReminderSpec(
        daysBefore: row.daysBefore,
        minuteOfDay: row.minuteOfDay,
        enabled: row.enabled == 1,
      );

  AnniversaryReminderRecord _mapReminderRecord(AnniversaryReminder row) =>
      AnniversaryReminderRecord(
        id: row.id,
        anniversaryId: row.anniversaryId,
        spec: _mapReminder(row),
        createdAtUtc: DateTime.fromMillisecondsSinceEpoch(
          row.createdAtUtc,
          isUtc: true,
        ),
        updatedAtUtc: DateTime.fromMillisecondsSinceEpoch(
          row.updatedAtUtc,
          isUtc: true,
        ),
      );

  AnniversariesCompanion _anniversaryCompanion(AnniversaryRecord record) {
    final value = record.anniversary;
    return AnniversariesCompanion(
      id: Value(value.id),
      name: Value(value.name),
      calendarType: Value(value.dateSpec.calendarType.name),
      year: Value(value.dateSpec.year),
      month: Value(value.dateSpec.month),
      day: Value(value.dateSpec.day),
      isLeapMonth: Value(value.dateSpec.leapMonth ? 1 : 0),
      repeatYearly: Value(
        value.dateSpec.recurrence == domain.AnniversaryRecurrence.yearly
            ? 1
            : 0,
      ),
      colorToken: Value(value.colorToken),
      sortOrder: Value(value.sortOrder),
      status: Value(value.status.name),
      createdAtUtc: Value(record.createdAtUtc.toUtc().millisecondsSinceEpoch),
      updatedAtUtc: Value(record.updatedAtUtc.toUtc().millisecondsSinceEpoch),
    );
  }

  AnniversaryRemindersCompanion _reminderCompanion(
    AnniversaryReminderRecord record,
  ) => AnniversaryRemindersCompanion(
    id: Value(record.id),
    anniversaryId: Value(record.anniversaryId),
    daysBefore: Value(record.spec.daysBefore),
    minuteOfDay: Value(record.spec.minuteOfDay),
    enabled: Value(record.spec.enabled ? 1 : 0),
    createdAtUtc: Value(record.createdAtUtc.toUtc().millisecondsSinceEpoch),
    updatedAtUtc: Value(record.updatedAtUtc.toUtc().millisecondsSinceEpoch),
  );

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on TransactionFailure {
      rethrow;
    } on SqliteException catch (error) {
      throw TransactionFailure.storage(cause: error);
    } on ArgumentError catch (error) {
      throw TransactionFailure.storage(cause: error);
    }
  }

  static bool _isConflict(SqliteException error) =>
      error.extendedResultCode ==
          SqlExtendedError.SQLITE_CONSTRAINT_PRIMARYKEY ||
      error.extendedResultCode == SqlExtendedError.SQLITE_CONSTRAINT_UNIQUE;

  static int _compareReminderSpecs(
    domain.AnniversaryReminderSpec left,
    domain.AnniversaryReminderSpec right,
  ) {
    final days = left.daysBefore.compareTo(right.daysBefore);
    return days != 0 ? days : left.minuteOfDay.compareTo(right.minuteOfDay);
  }

  static int _compareAnniversaries(
    domain.Anniversary left,
    domain.Anniversary right,
  ) {
    final status = left.status.index.compareTo(right.status.index);
    if (status != 0) return status;
    final order = left.sortOrder.compareTo(right.sortOrder);
    return order != 0 ? order : left.id.compareTo(right.id);
  }
}
