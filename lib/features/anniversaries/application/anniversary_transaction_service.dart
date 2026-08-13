// ignore_for_file: prefer_initializing_formals
// Public named dependency parameters intentionally map to private fields.

import 'dart:async';

import 'package:dailygram/core/database/app_database.dart' show AppDatabase;
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/errors/transaction_failure.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary_occurrence.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary_repository.dart';
import 'package:sqlite3/sqlite3.dart';

typedef AnniversaryFailureMapper =
    FutureOr<AppFailure> Function(TransactionFailure failure);

final class AnniversarySaveRequest {
  const AnniversarySaveRequest({
    required this.name,
    required this.dateSpec,
    required this.colorToken,
    required this.reminders,
  });

  final String name;
  final AnniversaryDateSpec dateSpec;
  final String colorToken;
  final List<AnniversaryReminderSpec> reminders;
}

enum AnniversaryWriteResult { applied, notFound, invalidState }

final class AnniversaryCreateResult {
  const AnniversaryCreateResult({
    required this.anniversaryId,
    required this.generation,
    required this.workEnqueued,
  });

  final String anniversaryId;
  final int generation;
  final bool workEnqueued;
}

final class AnniversaryMutationResult {
  const AnniversaryMutationResult({
    required this.result,
    this.generation,
    this.workEnqueued = false,
  });

  final AnniversaryWriteResult result;
  final int? generation;
  final bool workEnqueued;
}

abstract interface class AnniversaryManagementCommands {
  Future<AnniversaryCreateResult> create(AnniversarySaveRequest request);

  Future<AnniversaryMutationResult> edit(
    String anniversaryId,
    AnniversarySaveRequest request,
  );

  Future<AnniversaryMutationResult> archive(String anniversaryId);

  Future<AnniversaryMutationResult> restore(String anniversaryId);

  Future<AnniversaryMutationResult> reorder({
    required AnniversaryStatus status,
    required List<String> orderedIds,
  });

  Future<AnniversaryMutationResult> delete(String anniversaryId);
}

final class AnniversaryTransactionService
    implements AnniversaryManagementCommands {
  AnniversaryTransactionService({
    required AppDatabase database,
    required AnniversaryRepository repository,
    required LunarCalendarPort lunarCalendar,
    required DateTime Function() nowUtc,
    required String Function() nextId,
    required Future<void> Function(int generation) enqueueGeneration,
    AnniversaryFailureMapper failureMapper = mapTransactionFailure,
  }) : _database = database,
       _repository = repository,
       _lunarCalendar = lunarCalendar,
       _nowUtc = nowUtc,
       _nextId = nextId,
       _enqueueGeneration = enqueueGeneration,
       _failureMapper = failureMapper;

  final AppDatabase _database;
  final AnniversaryRepository _repository;
  final LunarCalendarPort _lunarCalendar;
  final DateTime Function() _nowUtc;
  final String Function() _nextId;
  final Future<void> Function(int generation) _enqueueGeneration;
  final AnniversaryFailureMapper _failureMapper;

  @override
  Future<AnniversaryCreateResult> create(AnniversarySaveRequest request) async {
    final committed = await _runTransaction(() async {
      final now = _utcNow();
      _validateDateSpec(request.dateSpec);
      final activeCount = (await _repository.list())
          .where((value) => value.status == AnniversaryStatus.active)
          .length;
      final anniversary = _validated(
        () => Anniversary(
          id: _nextId(),
          name: request.name,
          dateSpec: request.dateSpec,
          colorToken: request.colorToken,
          sortOrder: activeCount,
          status: AnniversaryStatus.active,
          reminders: request.reminders,
        ),
      );
      await _repository.createAnniversary(
        AnniversaryRecord(
          anniversary: anniversary,
          createdAtUtc: now,
          updatedAtUtc: now,
        ),
      );
      for (final reminder in anniversary.reminders) {
        await _repository.createReminder(
          AnniversaryReminderRecord(
            id: _nextId(),
            anniversaryId: anniversary.id,
            spec: reminder,
            createdAtUtc: now,
            updatedAtUtc: now,
          ),
        );
      }
      return (anniversary.id, await _advanceGeneration());
    });
    return AnniversaryCreateResult(
      anniversaryId: committed.$1,
      generation: committed.$2,
      workEnqueued: await _enqueueBestEffort(committed.$2),
    );
  }

  @override
  Future<AnniversaryMutationResult> edit(
    String anniversaryId,
    AnniversarySaveRequest request,
  ) => _mutate(() async {
    final current = await _repository.getRecord(anniversaryId);
    if (current == null) return null;
    final now = _utcNow();
    _validateDateSpec(request.dateSpec);
    final anniversary = _validated(
      () => Anniversary(
        id: anniversaryId,
        name: request.name,
        dateSpec: request.dateSpec,
        colorToken: request.colorToken,
        sortOrder: current.anniversary.sortOrder,
        status: current.anniversary.status,
        reminders: request.reminders,
      ),
    );
    await _repository.updateAnniversary(
      AnniversaryRecord(
        anniversary: anniversary,
        createdAtUtc: current.createdAtUtc,
        updatedAtUtc: now,
      ),
    );
    await _syncReminders(anniversary, now);
    return await _advanceGeneration();
  });

  @override
  Future<AnniversaryMutationResult> archive(String anniversaryId) => _move(
    anniversaryId,
    AnniversaryStatus.active,
    AnniversaryStatus.archived,
  );

  @override
  Future<AnniversaryMutationResult> restore(String anniversaryId) => _move(
    anniversaryId,
    AnniversaryStatus.archived,
    AnniversaryStatus.active,
  );

  @override
  Future<AnniversaryMutationResult> reorder({
    required AnniversaryStatus status,
    required List<String> orderedIds,
  }) => _mutate(() async {
    final all = await _repository.list();
    final group = all.where((value) => value.status == status).toList();
    if (orderedIds.length != group.length ||
        orderedIds.toSet().length != orderedIds.length ||
        !orderedIds.toSet().containsAll(group.map((value) => value.id))) {
      return -1;
    }
    final byId = {for (final value in group) value.id: value};
    final now = _utcNow();
    for (var index = 0; index < orderedIds.length; index++) {
      await _update(byId[orderedIds[index]]!, sortOrder: index, now: now);
    }
    return await _advanceGeneration();
  });

  @override
  Future<AnniversaryMutationResult> delete(String anniversaryId) =>
      _mutate(() async {
        final current = await _repository.getById(anniversaryId);
        if (current == null) return null;
        if (current.status != AnniversaryStatus.archived) return -1;
        await _repository.deleteAnniversary(anniversaryId);
        await _normalize(AnniversaryStatus.archived, _utcNow());
        return await _advanceGeneration();
      });

  Future<AnniversaryMutationResult> _move(
    String anniversaryId,
    AnniversaryStatus expected,
    AnniversaryStatus target,
  ) => _mutate(() async {
    final current = await _repository.getById(anniversaryId);
    if (current == null) return null;
    if (current.status != expected) return -1;
    final now = _utcNow();
    final targetCount = (await _repository.list())
        .where((value) => value.status == target)
        .length;
    await _update(current, status: target, sortOrder: targetCount, now: now);
    await _normalize(expected, now);
    return await _advanceGeneration();
  });

  Future<void> _syncReminders(Anniversary anniversary, DateTime now) async {
    final existing = await _repository.listReminderRecords(anniversary.id);
    final unmatched = <AnniversaryReminderSpec, AnniversaryReminderRecord>{
      for (final value in existing) value.spec: value,
    };
    for (final spec in anniversary.reminders) {
      final retained = unmatched.remove(spec);
      if (retained == null) {
        await _repository.createReminder(
          AnniversaryReminderRecord(
            id: _nextId(),
            anniversaryId: anniversary.id,
            spec: spec,
            createdAtUtc: now,
            updatedAtUtc: now,
          ),
        );
      } else {
        await _repository.updateReminder(
          AnniversaryReminderRecord(
            id: retained.id,
            anniversaryId: retained.anniversaryId,
            spec: spec,
            createdAtUtc: retained.createdAtUtc,
            updatedAtUtc: now,
          ),
        );
      }
    }
    for (final removed in unmatched.values) {
      await _repository.deleteReminder(removed.id);
    }
  }

  Future<void> _normalize(AnniversaryStatus status, DateTime now) async {
    final group = (await _repository.list())
        .where((value) => value.status == status)
        .toList();
    for (var index = 0; index < group.length; index++) {
      if (group[index].sortOrder != index) {
        await _update(group[index], sortOrder: index, now: now);
      }
    }
  }

  Future<void> _update(
    Anniversary value, {
    AnniversaryStatus? status,
    int? sortOrder,
    required DateTime now,
  }) async {
    final record = await _repository.getRecord(value.id);
    if (record == null) throw TransactionFailure.notFound(cause: value.id);
    await _repository.updateAnniversary(
      AnniversaryRecord(
        anniversary: Anniversary(
          id: value.id,
          name: value.name,
          dateSpec: value.dateSpec,
          colorToken: value.colorToken,
          sortOrder: sortOrder ?? value.sortOrder,
          status: status ?? value.status,
          reminders: value.reminders,
        ),
        createdAtUtc: record.createdAtUtc,
        updatedAtUtc: now,
      ),
    );
  }

  Future<AnniversaryMutationResult> _mutate(
    Future<int?> Function() action,
  ) async {
    final generation = await _runTransaction(action);
    if (generation == null) {
      return const AnniversaryMutationResult(
        result: AnniversaryWriteResult.notFound,
      );
    }
    if (generation == -1) {
      return const AnniversaryMutationResult(
        result: AnniversaryWriteResult.invalidState,
      );
    }
    return AnniversaryMutationResult(
      result: AnniversaryWriteResult.applied,
      generation: generation,
      workEnqueued: await _enqueueBestEffort(generation),
    );
  }

  Future<int> _advanceGeneration() async {
    final affected = await _database.customUpdate('''
      UPDATE reminder_runtime_state
      SET requested_generation = requested_generation + 1
      WHERE singleton_id = 1
        AND requested_generation < 9223372036854775807
    ''');
    if (affected != 1) {
      throw const TransactionFailure.storage(cause: 'generation overflow');
    }
    return _database
        .customSelect(
          'SELECT requested_generation FROM reminder_runtime_state '
          'WHERE singleton_id = 1',
        )
        .map((row) => row.read<int>('requested_generation'))
        .getSingle();
  }

  Future<bool> _enqueueBestEffort(int generation) async {
    try {
      await _enqueueGeneration(generation);
      return true;
    } catch (_) {
      return false;
    }
  }

  DateTime _utcNow() {
    final value = _nowUtc();
    if (!value.isUtc) {
      throw TransactionFailure.validation(cause: value);
    }
    return value;
  }

  T _validated<T>(T Function() build) {
    try {
      return build();
    } on ArgumentError catch (error) {
      throw TransactionFailure.validation(cause: error);
    }
  }

  void _validateDateSpec(AnniversaryDateSpec spec) {
    if (spec.calendarType != AnniversaryCalendarType.lunar ||
        spec.year == null) {
      return;
    }
    try {
      final monthLength = _lunarCalendar.monthLength(
        spec.year!,
        spec.month,
        leapMonth: spec.leapMonth,
      );
      if (spec.day > monthLength) {
        throw TransactionFailure.validation(cause: spec);
      }
    } on UnsupportedLunarDateException catch (error) {
      throw TransactionFailure.validation(cause: error);
    }
  }

  Future<T> _runTransaction<T>(Future<T> Function() action) async {
    try {
      return await _database.transaction(action);
    } on TransactionFailure catch (failure) {
      throw await _failureMapper(failure);
    } on SqliteException catch (error) {
      throw await _failureMapper(TransactionFailure.storage(cause: error));
    }
  }
}
