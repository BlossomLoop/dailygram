import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_occurrence_service.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_projection_service.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_transaction_service.dart';
import 'package:dailygram/features/anniversaries/data/drift_anniversary_repository.dart';
import 'package:dailygram/features/anniversaries/data/lunar_calendar_adapter.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary_occurrence.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Gregorian and lunar anniversaries close the full durable lifecycle',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      await database.customSelect('SELECT 1').getSingle();

      var id = 0;
      final enqueuedGenerations = <int>[];
      final repository = DriftAnniversaryRepository(database);
      final service = AnniversaryTransactionService(
        database: database,
        repository: repository,
        lunarCalendar: const LunarCalendarAdapter(),
        nowUtc: () => DateTime.utc(2024, 2, 9, 1),
        nextId: () => 'm6-entity-${++id}',
        enqueueGeneration: (generation) async {
          enqueuedGenerations.add(generation);
        },
      );

      final gregorian = await service.create(
        AnniversarySaveRequest(
          name: '发布纪念日',
          dateSpec: AnniversaryDateSpec.gregorian(
            year: 2024,
            month: 2,
            day: 11,
            recurrence: AnniversaryRecurrence.once,
          ),
          colorToken: 'blue',
          reminders: [
            AnniversaryReminderSpec(daysBefore: 0, minuteOfDay: 9 * 60),
          ],
        ),
      );
      final lunar = await service.create(
        AnniversarySaveRequest(
          name: '农历新年',
          dateSpec: AnniversaryDateSpec.lunar(
            year: 2024,
            month: 1,
            day: 1,
            leapMonth: false,
            recurrence: AnniversaryRecurrence.once,
          ),
          colorToken: 'rose',
          reminders: const [],
        ),
      );

      final projections = const AnniversaryProjectionService(
        AnniversaryOccurrenceService(lunarCalendar: LunarCalendarAdapter()),
      ).today(await repository.list(), today: LocalDate(2024, 2, 9));
      expect(projections.map((value) => value.anniversary.id), [
        lunar.anniversaryId,
        gregorian.anniversaryId,
      ]);
      expect(
        (await repository.getById(lunar.anniversaryId))?.name,
        '农历新年',
        reason: '详情入口必须按当前持久实体读取，而不是复用列表快照。',
      );

      final edited = await service.edit(
        gregorian.anniversaryId,
        AnniversarySaveRequest(
          name: '发布纪念日（更新）',
          dateSpec: AnniversaryDateSpec.gregorian(
            year: 2024,
            month: 2,
            day: 11,
            recurrence: AnniversaryRecurrence.once,
          ),
          colorToken: 'blue',
          reminders: [
            AnniversaryReminderSpec(daysBefore: 1, minuteOfDay: 8 * 60),
            AnniversaryReminderSpec(daysBefore: 0, minuteOfDay: 9 * 60),
          ],
        ),
      );
      expect(edited.result, AnniversaryWriteResult.applied);
      expect(
        (await repository.getById(gregorian.anniversaryId))?.reminders,
        hasLength(2),
      );

      expect(
        (await service.archive(lunar.anniversaryId)).result,
        AnniversaryWriteResult.applied,
      );
      expect(
        (await repository.getById(lunar.anniversaryId))?.status,
        AnniversaryStatus.archived,
      );
      expect(
        (await service.restore(lunar.anniversaryId)).result,
        AnniversaryWriteResult.applied,
      );
      expect(
        (await service.reorder(
          status: AnniversaryStatus.active,
          orderedIds: [gregorian.anniversaryId, lunar.anniversaryId],
        )).result,
        AnniversaryWriteResult.applied,
      );
      expect((await repository.list()).map((value) => value.id), [
        gregorian.anniversaryId,
        lunar.anniversaryId,
      ]);

      expect(
        (await service.archive(lunar.anniversaryId)).result,
        AnniversaryWriteResult.applied,
      );
      expect(
        (await service.delete(lunar.anniversaryId)).result,
        AnniversaryWriteResult.applied,
      );
      expect(await repository.getById(lunar.anniversaryId), isNull);

      expect(enqueuedGenerations, hasLength(8));
      expect(
        enqueuedGenerations,
        orderedEquals(List<int>.generate(8, (index) => index + 1)),
        reason: '每次成功持久写必须推进并排队唯一单调 generation。',
      );
    },
  );
}
