import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('M7 host fixture deletes sidecars and verifies the closed seed', () {
    final fixture = File(
      'android/app/src/androidTest/kotlin/com/dailygram/app/'
      'CalendarStatisticsHostFixtureTest.kt',
    ).readAsStringSync();

    for (final required in <String>[
      'check(!file.exists() || file.delete())',
      'PRAGMA user_version',
      'schema_version',
      'fixture-habit',
      'fixture-quota-habit',
      'habit_schedule_versions',
      'habit_records',
    ]) {
      expect(
        fixture,
        contains(required),
        reason: 'missing fixture gate: $required',
      );
    }
  });

  test('M7 device acceptance is configuration and cleanup fail closed', () {
    final script = File(
      'tool/run_m7_calendar_statistics_acceptance.sh',
    ).readAsStringSync();

    for (final required in <String>[
      'ORIGINAL_DENSITY_LINE',
      'assert_visual_configuration',
      'display_density',
      'logical_width_dp=%s',
      'statistics-detail-240dp 1.0 no 630x1400 240',
      'cleanup verification failed',
    ]) {
      expect(
        script,
        contains(required),
        reason: 'missing acceptance gate: $required',
      );
    }

    expect(
      script,
      contains('[[ -s "\${destination}" ]] || return 1'),
      reason: 'a transient empty UI dump must remain retryable',
    );
    expect(
      script,
      contains(
        'shell pm list packages --user 0 "\${TEST_PACKAGE}" 2>/dev/null',
      ),
      reason: 'test-package absence must use a strict inventory query',
    );
    expect(
      script,
      contains('shell pm list packages --user 0 "\${APP_PACKAGE}" 2>/dev/null'),
      reason: 'app-package absence must use a strict inventory query',
    );
    expect(script, isNot(contains('shell pm path')));

    expect(
      script.indexOf("wait_for_semantics '趋势图，7 个数据点，4 个已达标'"),
      greaterThanOrEqualTo(0),
      reason: 'the stale four-point projection must be preheated',
    );
    expect(
      script.indexOf("tap_semantics '返回'"),
      greaterThanOrEqualTo(0),
      reason: 'restored detail must pop exactly once to overview',
    );

    final packager = File('tool/package_m7_evidence.sh').readAsStringSync();
    final checker = File('tool/check_m7_evidence.sh').readAsStringSync();
    for (final required in <String>[
      'metadata.json',
      'sha256.txt',
      'source_commit',
      'android_test_apk_sha256',
    ]) {
      expect(
        packager,
        contains(required),
        reason: 'missing package gate: $required',
      );
      expect(
        checker,
        contains(required),
        reason: 'missing checker gate: $required',
      );
    }
  });
}
