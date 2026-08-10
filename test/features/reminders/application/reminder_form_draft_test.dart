import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/features/reminders/application/reminder_form_draft.dart';
import 'package:dailygram/features/reminders/domain/reminder_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ReminderFormDraft', () {
    test('defaults to disabled and applies new-habit follow-up defaults', () {
      final draft = ReminderFormDraft.defaults(
        followUpDefault: const FollowUpDefault(
          enabled: true,
          intervalMinutes: 60,
          count: 3,
        ),
      );

      expect(draft.enabled, isFalse);
      expect(draft.minuteOfDays, isEmpty);
      expect(draft.followUpCount, 3);
      expect(draft.followUpIntervalMinutes, 60);
    });

    test('confirmed first time enables while sorting ordinary times', () {
      final draft = ReminderFormDraft.defaults(
        followUpDefault: FollowUpDefault.defaults,
      ).confirmFirstTime(20 * 60).addTime(8 * 60);

      expect(draft.enabled, isTrue);
      expect(draft.minuteOfDays, [8 * 60, 20 * 60]);
    });

    test('rejects duplicate and a fourth ordinary time', () {
      final three = ReminderFormDraft.defaults(
        followUpDefault: FollowUpDefault.defaults,
      ).confirmFirstTime(8 * 60).addTime(12 * 60).addTime(20 * 60);

      expect(
        () => three.addTime(12 * 60),
        throwsA(
          isA<ReminderFormValidationException>().having(
            (error) => error.code,
            'code',
            'reminder_time_duplicate',
          ),
        ),
      );
      expect(
        () => three.addTime(21 * 60),
        throwsA(
          isA<ReminderFormValidationException>().having(
            (error) => error.code,
            'code',
            'reminder_time_limit_exceeded',
          ),
        ),
      );
    });

    test('removing last ordinary time disables reminder and follow-up', () {
      final draft = ReminderFormDraft.defaults(
        followUpDefault: FollowUpDefault.defaults,
      ).confirmFirstTime(20 * 60).removeTime(20 * 60);

      expect(draft.enabled, isFalse);
      expect(draft.minuteOfDays, isEmpty);
      expect(draft.followUpCount, 0);
    });

    test('loads edit state without applying a changed global default', () {
      final result = ReminderConfig.create(
        habitId: 'habit-1',
        enabled: true,
        minuteOfDays: const [18 * 60, 8 * 60],
        followUpCount: 1,
        followUpIntervalMinutes: 120,
      );
      final config = (result as ReminderConfigSuccess).value;

      final draft = ReminderFormDraft.fromConfig(config);

      expect(draft.enabled, isTrue);
      expect(draft.minuteOfDays, [8 * 60, 18 * 60]);
      expect(draft.followUpCount, 1);
      expect(draft.followUpIntervalMinutes, 120);
    });

    test('converts a valid draft to the domain config for its habit', () {
      final draft = ReminderFormDraft.defaults(
        followUpDefault: FollowUpDefault.defaults,
      ).confirmFirstTime(20 * 60).setFollowUp(count: 2, intervalMinutes: 30);

      final config = draft.toConfig(habitId: ' habit-1 ');

      expect(config.habitId, 'habit-1');
      expect(config.enabled, isTrue);
      expect(config.minuteOfDays, [20 * 60]);
      expect(config.followUpCount, 2);
      expect(config.followUpIntervalMinutes, 30);
    });
  });
}
