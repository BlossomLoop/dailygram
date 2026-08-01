import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/application/habit_commands.dart';
import 'package:dailygram/features/habits/application/habit_form_draft.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final startsOn = BusinessDate.parse('2026-08-03');

  group('HabitFormDraft defaults', () {
    test('uses injected units with type-appropriate targets and steps', () {
      final drafts = {
        for (final type in RecordType.values)
          type: HabitFormDraft.defaults(
            recordType: type,
            unit: 'unit-${type.name}',
            startsOn: startsOn,
          ),
      };

      expect(
        drafts[RecordType.boolean],
        isA<HabitFormDraft>()
            .having((draft) => draft.unit, 'unit', 'unit-boolean')
            .having((draft) => draft.targetValueMilli, 'target', 1000)
            .having((draft) => draft.widgetStepMilli, 'step', 1000),
      );
      expect(
        drafts[RecordType.count],
        isA<HabitFormDraft>()
            .having((draft) => draft.unit, 'unit', 'unit-count')
            .having((draft) => draft.targetValueMilli, 'target', 1000)
            .having((draft) => draft.widgetStepMilli, 'step', 1000),
      );
      expect(
        drafts[RecordType.number],
        isA<HabitFormDraft>()
            .having((draft) => draft.unit, 'unit', 'unit-number')
            .having((draft) => draft.targetValueMilli, 'target', 1000)
            .having((draft) => draft.widgetStepMilli, 'step', 1000),
      );
      expect(
        drafts[RecordType.duration],
        isA<HabitFormDraft>()
            .having((draft) => draft.unit, 'unit', 'unit-duration')
            .having((draft) => draft.targetValueMilli, 'target', 1800000)
            .having((draft) => draft.widgetStepMilli, 'step', 300000),
      );
    });
  });

  group('HabitFormDraft validation', () {
    test('accepts valid drafts for all record types', () {
      for (final recordType in RecordType.values) {
        final draft = HabitFormDraft.defaults(
          recordType: recordType,
          unit: 'unit-${recordType.name}',
          startsOn: startsOn,
        ).copyWith(name: '每日目标');
        expect(draft.validate(), isEmpty, reason: recordType.name);
      }
    });

    test('validates trimmed name length between 1 and 60 runes', () {
      final base = _validDraft(startsOn);

      expect(base.copyWith(name: '   ').validate(), {
        'name': 'habit.validation.name_required',
      });
      expect(base.copyWith(name: '习' * 61).validate(), {
        'name': 'habit.validation.name_too_long',
      });
      expect(base.copyWith(name: '习' * 60).validate(), isEmpty);
    });

    test('requires a positive target and widget step', () {
      final base = _validDraft(startsOn);

      expect(
        base.copyWith(targetValueMilli: 0, widgetStepMilli: 0).validate(),
        {
          'targetValueMilli': 'habit.validation.target_positive',
          'widgetStepMilli': 'habit.validation.widget_step_positive',
        },
      );
    });

    test('requires weekdays selection or a weekly quota from 1 through 7', () {
      final base = _validDraft(startsOn);

      expect(base.copyWith(weekdaysMask: 0).validate(), {
        'weekdaysMask': 'habit.validation.weekdays_required',
      });
      expect(
        base
            .copyWith(
              scheduleKind: HabitScheduleDraftKind.weeklyQuota,
              weeklyTargetDays: 8,
            )
            .validate(),
        {'weeklyTargetDays': 'habit.validation.weekly_target_range'},
      );
    });

    test('locks boolean target and step to 1000', () {
      final draft = HabitFormDraft.defaults(
        recordType: RecordType.boolean,
        unit: 'done',
        startsOn: startsOn,
      ).copyWith(name: '早睡', targetValueMilli: 2000, widgetStepMilli: 500);

      expect(draft.validate(), {
        'targetValueMilli': 'habit.validation.boolean_target_fixed',
        'widgetStepMilli': 'habit.validation.boolean_step_fixed',
      });
    });

    test('requires count target and step to be whole counts', () {
      final draft = HabitFormDraft.defaults(
        recordType: RecordType.count,
        unit: 'repetitions',
        startsOn: startsOn,
      ).copyWith(name: '俯卧撑', targetValueMilli: 1500, widgetStepMilli: 500);

      expect(draft.validate(), {
        'targetValueMilli': 'habit.validation.count_target_whole',
        'widgetStepMilli': 'habit.validation.count_step_whole',
      });
    });

    test('accepts arbitrary positive milli values for number', () {
      final draft = HabitFormDraft.defaults(
        recordType: RecordType.number,
        unit: 'litres',
        startsOn: startsOn,
      ).copyWith(name: '喝水', targetValueMilli: 1250, widgetStepMilli: 125);

      expect(draft.validate(), isEmpty);
    });

    test('represents duration values as seconds times 1000', () {
      final draft =
          HabitFormDraft.defaults(
            recordType: RecordType.duration,
            unit: 'minutes',
            startsOn: startsOn,
          ).copyWith(
            name: '跑步',
            targetValueMilli: 90 * 1000,
            widgetStepMilli: 15 * 1000,
          );

      expect(draft.validate(), isEmpty);
      expect(draft.targetValueMilli, 90000);
      expect(draft.widgetStepMilli, 15000);
    });

    test('requires duration target to be a whole second', () {
      final draft = HabitFormDraft.defaults(
        recordType: RecordType.duration,
        unit: 'minutes',
        startsOn: startsOn,
      ).copyWith(name: '跑步', targetValueMilli: 90500);

      expect(draft.validate(), {
        'targetValueMilli': 'habit.validation.duration_target_whole_second',
      });
    });

    test('requires duration widget step to be a whole second', () {
      final draft = HabitFormDraft.defaults(
        recordType: RecordType.duration,
        unit: 'minutes',
        startsOn: startsOn,
      ).copyWith(name: '跑步', widgetStepMilli: 15500);

      expect(draft.validate(), {
        'widgetStepMilli': 'habit.validation.duration_step_whole_second',
      });
    });
  });

  group('HabitFormDraft conversion', () {
    test('creates weekdays request and trims display fields', () {
      final request = _validDraft(
        startsOn,
      ).copyWith(name: '  喝水  ', unit: '  毫升  ').toCreateRequest(sortOrder: 4);

      expect(request.name, '喝水');
      expect(request.unit, '毫升');
      expect(request.sortOrder, 4);
      expect(
        request.initialSchedule,
        isA<WeekdaysScheduleDraft>()
            .having((draft) => draft.weekdaysMask, 'weekdaysMask', 0x7f)
            .having(
              (draft) => draft.dailyTargetValueMilli,
              'dailyTargetValueMilli',
              1000,
            ),
      );
    });

    test('creates weekly quota request', () {
      final request = _validDraft(startsOn)
          .copyWith(
            scheduleKind: HabitScheduleDraftKind.weeklyQuota,
            weeklyTargetDays: 5,
          )
          .toCreateRequest(sortOrder: 0);

      expect(
        request.initialSchedule,
        isA<WeeklyQuotaScheduleDraft>().having(
          (draft) => draft.weeklyTargetDays,
          'weeklyTargetDays',
          5,
        ),
      );
    });

    test('rejects conversion of an invalid draft with safe field errors', () {
      final invalid = _validDraft(startsOn).copyWith(name: '');

      expect(
        () => invalid.toCreateRequest(sortOrder: 0),
        throwsA(
          isA<HabitFormValidationException>().having(
            (error) => error.errors,
            'errors',
            {'name': 'habit.validation.name_required'},
          ),
        ),
      );
    });
  });
}

HabitFormDraft _validDraft(BusinessDate startsOn) {
  return HabitFormDraft.defaults(
    recordType: RecordType.count,
    unit: 'repetitions',
    startsOn: startsOn,
  ).copyWith(name: '喝水');
}
