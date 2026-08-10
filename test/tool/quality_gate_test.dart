import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('quality gate covers package and Android unit-test surfaces', () {
    final script = File('tool/quality_gate.sh').readAsStringSync();

    expect(script, contains('packages/dailygram_reminder_android/lib'));
    expect(script, contains(':app:testDebugUnitTest'));
    expect(script, contains(':dailygram_reminder_android:testDebugUnitTest'));
    expect(
      script,
      contains(
        'build/app/intermediates/merged_manifest/release/'
        'processReleaseMainManifest/AndroidManifest.xml',
      ),
    );
  });

  test('release manifest gate removes unused foreground execution', () {
    final script = File('tool/quality_gate.sh').readAsStringSync();
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();

    for (final permission in <String>[
      'android.permission.FOREGROUND_SERVICE',
      'android.permission.FOREGROUND_SERVICE_DATA_SYNC',
      'android.permission.FOREGROUND_SERVICE_SHORT_SERVICE',
    ]) {
      expect(script, contains(permission));
      expect(manifest, contains('android:name="$permission"'));
    }
    expect(
      manifest,
      contains('androidx.work.impl.foreground.SystemForegroundService'),
    );
  });
}
