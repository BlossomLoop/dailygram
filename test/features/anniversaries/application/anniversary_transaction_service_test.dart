import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_transaction_service.dart';
import 'package:dailygram/features/anniversaries/data/drift_anniversary_repository.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary_occurrence.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late DriftAnniversaryRepository repository;
  late _IdQueue ids;
  late List<int> enqueuedGenerations;
  late AnniversaryTransactionService service;

  final now = DateTime.utc(2026, 8, 13, 8);

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    repository = DriftAnniversaryRepository(database);
    ids = _IdQueue([
      'anniversary-1',
      'reminder-1',
      'reminder-2',
      'reminder-3',
      'anniversary-2',
      'reminder-4',
    ]);
    enqueuedGenerations = [];
    service = AnniversaryTransactionService(
      database: database,
      repository: repository,
      lunarCalendar: const _LunarCalendarFake(),
      nowUtc: () => now,
      nextId: ids.next,
      enqueueGeneration: (generation) async {
        enqueuedGenerations.add(generation);
      },
    );
  });

  tearDown(() => database.close());

  test(
    'create and edit preserve matching reminder ids and advance generation',
    () async {
      final created = await service.create(
        _request(
          name: ' Wedding ',
          reminders: [
            AnniversaryReminderSpec(daysBefore: 7, minuteOfDay: 480),
            AnniversaryReminderSpec(daysBefore: 0, minuteOfDay: 1200),
          ],
        ),
      );

      expect(created.anniversaryId, 'anniversary-1');
      expect(created.generation, 1);
      expect(
        (await repository.getById(created.anniversaryId))!.name,
        'Wedding',
      );
      expect(
        (await repository.listReminderRecords(
          created.anniversaryId,
        )).map((value) => value.id),
        ['reminder-1', 'reminder-2'],
      );

      final edited = await service.edit(
        created.anniversaryId,
        _request(
          name: 'Wedding updated',
          reminders: [
            AnniversaryReminderSpec(daysBefore: 7, minuteOfDay: 480),
            AnniversaryReminderSpec(daysBefore: 1, minuteOfDay: 600),
          ],
        ),
      );

      expect(edited.result, AnniversaryWriteResult.applied);
      expect(edited.generation, 2);
      expect(
        (await repository.listReminderRecords(
          created.anniversaryId,
        )).map((value) => value.id),
        ['reminder-1', 'reminder-3'],
      );
      expect(enqueuedGenerations, [1, 2]);
    },
  );

  test(
    'reminder failure rolls back entity, reminders, and generation',
    () async {
      await database.customStatement('''
      CREATE TRIGGER fail_anniversary_reminder
      BEFORE INSERT ON anniversary_reminders
      BEGIN
        SELECT RAISE(ABORT, 'forced reminder failure');
      END
    ''');

      await expectLater(
        service.create(
          _request(
            name: 'Rollback',
            reminders: [
              AnniversaryReminderSpec(daysBefore: 1, minuteOfDay: 480),
            ],
          ),
        ),
        throwsA(isA<StorageFailure>()),
      );

      expect(await _count(database, 'anniversaries'), 0);
      expect(await _count(database, 'anniversary_reminders'), 0);
      expect(await _generation(database), 0);
      expect(enqueuedGenerations, isEmpty);
    },
  );

  test('invalid one-time lunar dates are rejected before any write', () async {
    final invalidDates = [
      AnniversaryDateSpec.lunar(
        year: 2021,
        month: 4,
        day: 1,
        leapMonth: true,
        recurrence: AnniversaryRecurrence.once,
      ),
      AnniversaryDateSpec.lunar(
        year: 2021,
        month: 5,
        day: 30,
        leapMonth: false,
        recurrence: AnniversaryRecurrence.once,
      ),
    ];

    for (final dateSpec in invalidDates) {
      await expectLater(
        service.create(
          AnniversarySaveRequest(
            name: 'Invalid lunar date',
            dateSpec: dateSpec,
            colorToken: 'rose',
            reminders: const [],
          ),
        ),
        throwsA(isA<ValidationFailure>()),
      );
    }

    expect(await _count(database, 'anniversaries'), 0);
    expect(await _generation(database), 0);
    expect(enqueuedGenerations, isEmpty);
  });

  test(
    'archive restore reorder and delete enforce closed state transitions',
    () async {
      final first = await service.create(_request(name: 'First'));
      final second = await service.create(_request(name: 'Second'));

      expect(
        (await service.delete(first.anniversaryId)).result,
        AnniversaryWriteResult.invalidState,
      );
      expect(
        (await service.archive(first.anniversaryId)).result,
        AnniversaryWriteResult.applied,
      );
      expect(
        (await service.reorder(
          status: AnniversaryStatus.active,
          orderedIds: [second.anniversaryId],
        )).result,
        AnniversaryWriteResult.applied,
      );
      expect(
        (await service.restore(first.anniversaryId)).result,
        AnniversaryWriteResult.applied,
      );
      expect(
        (await service.archive(first.anniversaryId)).result,
        AnniversaryWriteResult.applied,
      );
      expect(
        (await service.delete(first.anniversaryId)).result,
        AnniversaryWriteResult.applied,
      );
      expect(await repository.getById(first.anniversaryId), isNull);
    },
  );

  test('post-commit enqueue failure never rolls committed data back', () async {
    service = AnniversaryTransactionService(
      database: database,
      repository: repository,
      lunarCalendar: const _LunarCalendarFake(),
      nowUtc: () => now,
      nextId: ids.next,
      enqueueGeneration: (_) => throw StateError('platform unavailable'),
    );

    final result = await service.create(_request(name: 'Committed'));

    expect(result.workEnqueued, isFalse);
    expect(await repository.getById(result.anniversaryId), isNotNull);
    expect(await _generation(database), result.generation);
  });
}

AnniversarySaveRequest _request({
  required String name,
  List<AnniversaryReminderSpec> reminders = const [],
}) {
  return AnniversarySaveRequest(
    name: name,
    dateSpec: AnniversaryDateSpec.gregorian(
      month: 8,
      day: 8,
      recurrence: AnniversaryRecurrence.yearly,
    ),
    colorToken: 'rose',
    reminders: reminders,
  );
}

Future<int> _count(AppDatabase database, String table) => database
    .customSelect('SELECT COUNT(*) AS count FROM $table')
    .map((row) => row.read<int>('count'))
    .getSingle();

Future<int> _generation(AppDatabase database) => database
    .customSelect(
      'SELECT requested_generation FROM reminder_runtime_state '
      'WHERE singleton_id = 1',
    )
    .map((row) => row.read<int>('requested_generation'))
    .getSingle();

final class _IdQueue {
  _IdQueue(this._values);

  final List<String> _values;
  var _index = 0;

  String next() => _values[_index++];
}

final class _LunarCalendarFake implements LunarCalendarPort {
  const _LunarCalendarFake();

  @override
  int monthLength(int lunarYear, int month, {required bool leapMonth}) {
    if (lunarYear == 2021 && month == 4 && leapMonth) {
      throw const UnsupportedLunarDateException();
    }
    return month == 5 ? 29 : 30;
  }

  @override
  LocalDate resolveLunarDate({
    required int lunarYear,
    required int month,
    required int day,
    required bool leapMonth,
  }) => LocalDate(lunarYear, month, day);
}
