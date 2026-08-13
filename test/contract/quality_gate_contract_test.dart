import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('quality gate closes widget production artifact isolation', () {
    final script = File('tool/quality_gate.sh').readAsStringSync();

    for (final required in <String>[
      'assembleDebug',
      'assembleRelease',
      'check_widget_manifest',
      'check_widget_component_set',
      'check_no_widget_test_content',
      'unzip -tqq',
      'android/app/src/androidTest',
      "-name '*.java'",
      '@matching == 1',
      'dailygram_reminder_android-debug.aar',
      'dailygram_reminder_android-release.aar',
      'app-debug.apk',
      'app-release.apk',
      'WidgetPerformanceAcceptanceTest',
      'PermissionIsolatingInstrumentationTestRunner',
      'widget_rules_v1',
      'check_app_android_test_inventory',
      'DEFAULT_TEST_CLASSES',
      'WidgetVisualAcceptanceFixture',
      'check_m5_task7_evidence.sh',
      'M5_EVIDENCE_DIR',
      'M5_API28_EVIDENCE_DIR',
      'android:permission="[^"]+"',
      'test_class//./',
    ]) {
      expect(script, contains(required), reason: 'missing gate: $required');
    }

    final evidenceChecker = File(
      'tool/check_m5_task7_evidence.sh',
    ).readAsStringSync();
    for (final required in <String>[
      'm5-task7-api28-evidence-v1',
      'plugin-full-result.xml',
      'app-default-result.xml',
      'app-widget-fixture-result.xml',
    ]) {
      expect(
        evidenceChecker,
        contains(required),
        reason: 'missing evidence gate: $required',
      );
    }
  });

  test(
    'notification permission mutation stays in the opted-in test runner',
    () {
      final runner = File(
        'packages/dailygram_reminder_android/android/src/androidTest/kotlin/'
        'com/dailygram/reminder/receiver/'
        'PermissionIsolatingInstrumentationTestRunner.kt',
      ).readAsStringSync();
      final receiverTest = File(
        'packages/dailygram_reminder_android/android/src/androidTest/kotlin/'
        'com/dailygram/reminder/receiver/ReminderAlarmReceiverTest.kt',
      ).readAsStringSync();

      expect(runner, contains('dailygram_notification_permission_mutation'));
      expect(runner, isNot(contains('pm revoke')));
      expect(runner, isNot(contains('/proc/')));
      expect(receiverTest, isNot(contains('pm grant')));
    },
  );
}
