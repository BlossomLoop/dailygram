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
      'check_m6_task9_evidence.sh',
      'M6_API36_EVIDENCE_DIR',
      'M6_API28_EVIDENCE_DIR',
      'check_m7_evidence.sh',
      'check_m7_evidence_negative_cases.sh',
      'M7_EVIDENCE_DIR',
      'android:permission="[^"]+"',
      'test_class//./',
      'check_m6_v4_contract',
      'check_m7_v5_contract',
      'check_m6_test_inventory',
      'check_m7_test_inventory',
      'database-contract-v4.json',
      'schema_v4.sqlite',
      'database-contract-v5.json',
      'schema_v5.sqlite',
      'schema_v[345]',
      'anniversary_cases_v1.json',
      'anniversary_performance_baseline_v1.json',
      'statistics_cases_v1.json',
      'statistics_performance_baseline_v1.json',
      'm6_anniversary_user_flow_test.dart',
      'm6_anniversary_reminder_flow_test.dart',
      'anniversary_performance_test.dart',
      'm7_calendar_statistics_flow_test.dart',
      'statistics_performance_test.dart',
      'M7_STATISTICS_PERFORMANCE_CELL',
      'M7 statistics performance worker environment must be unset',
      'cbf716335a5e3aa9793919f91fd219f05f44a04df672303fc9d404e49e2ce0df',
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

    final m6EvidenceChecker = File(
      'tool/check_m6_task9_evidence.sh',
    ).readAsStringSync();
    for (final required in <String>[
      'm6-task9-api28-evidence-v1',
      'm6-task9-api36-evidence-v1',
      'plugin-full-result.xml',
      'app-default-result.xml',
      'anniversary-fixture-result.xml',
      'anniversary-system-recovery-cases.txt',
      'cold-process-logcat.txt',
      'cleanup.txt',
    ]) {
      expect(
        m6EvidenceChecker,
        contains(required),
        reason: 'missing M6 evidence gate: $required',
      );
    }

    final m7EvidenceChecker = File(
      'tool/check_m7_evidence.sh',
    ).readAsStringSync();
    for (final required in <String>[
      'm7-task11-evidence-v1',
      'api28/plugin-full-result.xml',
      'api36/plugin-full-result.xml',
      'api36/visual/configuration.txt',
      'api36/process-recovery/after-back.xml',
      'sha256.txt',
      'cleanup configuration was not restored',
      'android test APK hash mismatch',
      'frozen evidence inventory',
      'build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk',
      'm7_source_drift.py',
    ]) {
      expect(
        m7EvidenceChecker,
        contains(required),
        reason: 'missing M7 evidence gate: $required',
      );
    }

    final m7SourceDrift = File('tool/m7_source_drift.py').readAsStringSync();
    for (final required in <String>[
      'docs/DATA_MODEL.md',
      'uncommitted build input drifted after source_commit',
      'status", "--porcelain=v1", "-z"',
      'rename/copy source path is missing',
      'count = 2 if status.startswith(("R", "C")) else 1',
    ]) {
      expect(
        m7SourceDrift,
        contains(required),
        reason: 'missing M7 source-drift gate: $required',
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
