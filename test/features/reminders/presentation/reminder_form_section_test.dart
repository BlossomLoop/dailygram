import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/features/reminders/application/reminder_form_draft.dart';
import 'package:dailygram/features/reminders/presentation/widgets/reminder_form_section.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('enabling opens the first picker at 20:00 and cancel keeps off', (
    tester,
  ) async {
    var draft = _defaults();
    await tester.pumpWidget(
      _host(draft: draft, onChanged: (value) => draft = value),
    );

    await tester.tap(find.byKey(ReminderFormSection.enabledSwitchKey));
    await tester.pumpAndSettle();

    final picker = tester.widget<TimePickerDialog>(
      find.byType(TimePickerDialog),
    );
    expect(picker.initialTime, const TimeOfDay(hour: 20, minute: 0));
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    expect(draft.enabled, isFalse);
    expect(draft.minuteOfDays, isEmpty);
  });

  testWidgets('confirming first picker is the only path that enables', (
    tester,
  ) async {
    late StateSetter hostSetState;
    var draft = _defaults();
    await tester.pumpWidget(
      _statefulHost(
        builder: (setState) {
          hostSetState = setState;
          return ReminderFormSection(
            draft: draft,
            onChanged: (value) => hostSetState(() => draft = value),
          );
        },
      ),
    );

    await tester.tap(find.byKey(ReminderFormSection.enabledSwitchKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(draft.enabled, isTrue);
    expect(draft.minuteOfDays, [20 * 60]);
    expect(find.text('20:00'), findsOneWidget);
  });

  testWidgets('third time disables add action and explains the limit', (
    tester,
  ) async {
    final draft = _defaults()
        .confirmFirstTime(8 * 60)
        .addTime(12 * 60)
        .addTime(20 * 60);
    await tester.pumpWidget(_host(draft: draft, onChanged: (_) {}));

    final add = tester.widget<OutlinedButton>(
      find.byKey(ReminderFormSection.addTimeButtonKey),
    );
    expect(add.onPressed, isNull);
    expect(find.text('最多添加 3 个普通提醒时间'), findsOneWidget);
  });

  testWidgets(
    'deleting the last time immediately announces reminder is disabled',
    (tester) async {
      late StateSetter hostSetState;
      var draft = _defaults().confirmFirstTime(20 * 60);
      await tester.pumpWidget(
        _statefulHost(
          builder: (setState) {
            hostSetState = setState;
            return ReminderFormSection(
              draft: draft,
              onChanged: (value) => hostSetState(() => draft = value),
            );
          },
        ),
      );

      await tester.tap(find.byKey(ReminderFormSection.deleteTimeKey(20 * 60)));
      await tester.pump();

      expect(draft.enabled, isFalse);
      expect(draft.followUpCount, 0);
      expect(find.text('已关闭提醒'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      final semantics = tester.getSemantics(find.text('已关闭提醒'));
      expect(semantics.flagsCollection.isLiveRegion, isTrue);
    },
  );

  testWidgets('remains usable at 2x text on a narrow dark surface', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(640, 1200);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(
        draft: _defaults().confirmFirstTime(20 * 60),
        onChanged: (_) {},
        textScaler: const TextScaler.linear(2),
        dark: true,
      ),
    );

    expect(find.text('从最后一次普通提醒后开始'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

ReminderFormDraft _defaults() =>
    ReminderFormDraft.defaults(followUpDefault: FollowUpDefault.defaults);

Widget _host({
  required ReminderFormDraft draft,
  required ValueChanged<ReminderFormDraft> onChanged,
  TextScaler textScaler = TextScaler.noScaling,
  bool dark = false,
}) => MaterialApp(
  locale: const Locale('zh'),
  localizationsDelegates: [
    ...AppLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  theme: dark ? ThemeData.dark() : ThemeData.light(),
  home: Scaffold(
    body: MediaQuery(
      data: MediaQueryData(textScaler: textScaler),
      child: SingleChildScrollView(
        child: ReminderFormSection(draft: draft, onChanged: onChanged),
      ),
    ),
  ),
);

Widget _statefulHost({
  required Widget Function(StateSetter setState) builder,
}) => MaterialApp(
  locale: const Locale('zh'),
  localizationsDelegates: [
    ...AppLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: StatefulBuilder(builder: (context, setState) => builder(setState)),
  ),
);
