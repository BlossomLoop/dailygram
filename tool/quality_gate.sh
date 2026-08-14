#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
cd "${PROJECT_ROOT}"

fail() {
  printf 'quality gate: %s\n' "$1" >&2
  exit 1
}

[[ -z "${M7_STATISTICS_PERFORMANCE_CELL:-}" ]] ||
  fail 'M7 statistics performance worker environment must be unset'

check_offline_manifest() {
  local manifest="$1"
  if grep -Fq 'android.permission.INTERNET' "${manifest}"; then
    fail "Android manifest must not declare android.permission.INTERNET: ${manifest}"
  fi
  grep -Fq 'android:allowBackup="false"' "${manifest}" ||
    fail "Android manifest must disable system backup: ${manifest}"
  grep -Fq 'android:dataExtractionRules="@xml/data_extraction_rules"' "${manifest}" ||
    fail "Android manifest must reference data extraction rules: ${manifest}"
  grep -Fq 'android:fullBackupContent="@xml/backup_rules"' "${manifest}" ||
    fail "Android manifest must reference legacy backup rules: ${manifest}"
}

check_reminder_release_manifest() {
  local manifest="$1"
  local permission
  for permission in \
    'android.permission.POST_NOTIFICATIONS' \
    'android.permission.SCHEDULE_EXACT_ALARM' \
    'android.permission.RECEIVE_BOOT_COMPLETED' \
    'android.permission.WAKE_LOCK'; do
    grep -Fq "${permission}" "${manifest}" ||
      fail "Required reminder permission is missing: ${permission}"
  done
  for permission in \
    'android.permission.FOREGROUND_SERVICE' \
    'android.permission.FOREGROUND_SERVICE_DATA_SYNC' \
    'android.permission.FOREGROUND_SERVICE_SHORT_SERVICE'; do
    if grep -Fq "${permission}" "${manifest}"; then
      fail "Unused foreground permission must be removed: ${permission}"
    fi
  done
  if grep -Fq 'androidx.work.impl.foreground.SystemForegroundService' "${manifest}"; then
    fail 'Unused WorkManager foreground service must be removed'
  fi
}

check_manifest_component() {
  local manifest="$1"
  local tag="$2"
  local component="$3"
  local exported="$4"
  local actions="$5"
  local permission="${6:-}"
  perl -0777 -e '
    use strict;
    use warnings;
    my ($tag, $name, $exported, $expected_actions, $permission, $path) = @ARGV;
    open my $handle, "<", $path or die "Unable to read $path: $!";
    local $/;
    my $xml = <$handle>;
    my @blocks = $xml =~ m{<$tag\b(?:(?:[^>]*?/>)|(?:[^>]*>.*?</$tag>))}sg;
    my @matching = grep { /android:name="\Q$name\E"/ } @blocks;
    exit 1 unless @matching == 1;
    for my $block (@matching) {
      next unless $block =~ /android:exported="\Q$exported\E"/;
      if (length $permission) {
        next unless $block =~ /android:permission="\Q$permission\E"/;
      } elsif ($block =~ /android:permission="[^"]+"/) {
        next;
      }
      my @actual = sort($block =~ /<action\s+android:name="([^"]+)"/g);
      my @expected = length($expected_actions) ? sort(split /,/, $expected_actions) : ();
      exit 0 if join(",", @actual) eq join(",", @expected);
    }
    exit 1;
  ' "${tag}" "${component}" "${exported}" "${actions}" "${permission}" "${manifest}" ||
    fail "Widget manifest component mismatch: ${component} in ${manifest}"
}

check_widget_component_set() {
  local manifest="$1"
  perl -0777 -e '
    use strict;
    use warnings;
    my ($path, @expected) = @ARGV;
    open my $handle, "<", $path or die "Unable to read $path: $!";
    local $/;
    my $xml = <$handle>;
    my @actual;
    for my $tag (qw(activity activity-alias provider receiver service)) {
      my @blocks = $xml =~ m{<$tag\b(?:(?:[^>]*?/>)|(?:[^>]*>.*?</$tag>))}sg;
      for my $block (@blocks) {
        push @actual, "$tag:$1"
          if $block =~ /android:name="(com\.dailygram\.reminder\.widget\.[^"]+)"/;
      }
    }
    @actual = sort @actual;
    @expected = sort @expected;
    exit(join("\n", @actual) eq join("\n", @expected) ? 0 : 1);
  ' "${manifest}" \
    'activity:com.dailygram.reminder.widget.SingleHabitWidgetConfigureActivity' \
    'receiver:com.dailygram.reminder.widget.SingleHabitWidgetProvider' \
    'receiver:com.dailygram.reminder.widget.TodayWidgetProvider' \
    'receiver:com.dailygram.reminder.widget.WidgetActionReceiver' \
    'receiver:com.dailygram.reminder.widget.WidgetBindingCleanupRetryReceiver' \
    'receiver:com.dailygram.reminder.widget.WidgetBindingReconcileRetryReceiver' \
    'receiver:com.dailygram.reminder.widget.WidgetConfigurationRollbackRetryReceiver' \
    'receiver:com.dailygram.reminder.widget.WidgetDayRolloverReceiver' \
    'receiver:com.dailygram.reminder.widget.WidgetRefreshRetryReceiver' \
    'receiver:com.dailygram.reminder.widget.WidgetSystemEventReceiver' \
    'service:com.dailygram.reminder.widget.TodayWidgetRemoteViewsService' ||
    fail "Widget manifest component set mismatch: ${manifest}"
}

check_widget_manifest() {
  local manifest="$1"
  check_widget_component_set "${manifest}"
  check_manifest_component "${manifest}" activity \
    'com.dailygram.reminder.widget.SingleHabitWidgetConfigureActivity' true \
    'android.appwidget.action.APPWIDGET_CONFIGURE'
  check_manifest_component "${manifest}" receiver \
    'com.dailygram.reminder.widget.TodayWidgetProvider' true \
    'android.appwidget.action.APPWIDGET_UPDATE'
  check_manifest_component "${manifest}" receiver \
    'com.dailygram.reminder.widget.SingleHabitWidgetProvider' true \
    'android.appwidget.action.APPWIDGET_UPDATE'
  check_manifest_component "${manifest}" receiver \
    'com.dailygram.reminder.widget.WidgetSystemEventReceiver' true \
    'android.intent.action.BOOT_COMPLETED,android.intent.action.MY_PACKAGE_REPLACED,android.intent.action.TIME_SET,android.intent.action.TIMEZONE_CHANGED'
  check_manifest_component "${manifest}" service \
    'com.dailygram.reminder.widget.TodayWidgetRemoteViewsService' false '' \
    'android.permission.BIND_REMOTEVIEWS'
  local receiver
  for receiver in \
    'com.dailygram.reminder.widget.WidgetActionReceiver' \
    'com.dailygram.reminder.widget.WidgetBindingCleanupRetryReceiver' \
    'com.dailygram.reminder.widget.WidgetConfigurationRollbackRetryReceiver' \
    'com.dailygram.reminder.widget.WidgetRefreshRetryReceiver' \
    'com.dailygram.reminder.widget.WidgetDayRolloverReceiver' \
    'com.dailygram.reminder.widget.WidgetBindingReconcileRetryReceiver'; do
    check_manifest_component "${manifest}" receiver "${receiver}" false ''
  done
  if grep -Eq \
    'android\.test\.runner|<instrumentation|DailyGramHostTestRunner|PermissionIsolatingInstrumentationTestRunner|WidgetPerformanceAcceptanceTest' \
    "${manifest}"; then
    fail "Test-only manifest content leaked into production manifest: ${manifest}"
  fi
}

check_no_widget_test_content() {
  local artifact="$1"
  command -v unzip >/dev/null || fail 'Required artifact scanner is missing: unzip'
  command -v strings >/dev/null || fail 'Required artifact scanner is missing: strings'
  command -v tar >/dev/null || fail 'Required artifact scanner is missing: tar'
  unzip -tqq "${artifact}" >/dev/null || fail "Invalid Android artifact ZIP: ${artifact}"
  local suspicious_entries
  local artifact_entries
  artifact_entries="$(unzip -Z1 "${artifact}")" ||
    fail "Unable to list Android artifact entries: ${artifact}"
  suspicious_entries="$(printf '%s\n' "${artifact_entries}" | grep -Ei \
    '(^|/)(androidTest|fixtures?)(/|$)|schema_v[345]\.sqlite|future_schema\.sqlite|widget_rules_v1\.json|anniversary_cases_v1\.json|anniversary_performance_baseline_v1\.json|statistics_cases_v1\.json|statistics_performance_baseline_v1\.json' || true)"
  [[ -z "${suspicious_entries}" ]] ||
    fail "Test fixture entries leaked into production artifact ${artifact}: ${suspicious_entries}"

  local suspicious_payload
  case "${artifact}" in
    *.apk)
      suspicious_payload="$(unzip -p "${artifact}" 'classes*.dex' | strings)" ||
        fail "Unable to inspect APK classes: ${artifact}"
      ;;
    *.aar)
      suspicious_payload="$(unzip -p "${artifact}" classes.jar | tar -tf -)" ||
        fail "Unable to inspect AAR classes.jar: ${artifact}"
      ;;
    *) fail "Unsupported artifact type: ${artifact}" ;;
  esac

  local source_file test_class test_path
  while IFS= read -r source_file; do
    while IFS= read -r test_class; do
      [[ -n "${test_class}" ]] || continue
      test_path="${test_class//./\/}"
      if grep -Fq "${test_class}" <<<"${suspicious_payload}" ||
        grep -Fq "${test_path}" <<<"${suspicious_payload}"; then
        fail "Test class leaked into production artifact ${artifact}: ${test_class}"
      fi
    done < <(
      perl -0777 -ne '
        my ($package) = /^package\s+([A-Za-z0-9_.]+)/m;
        next unless defined $package;
        while (/^(?:(?:public|internal|private|protected|open|abstract|final|sealed|data|enum)\s+)*(?:class|object|interface)\s+([A-Za-z0-9_]+)/mg) {
          print "$package.$1\n";
        }
      ' "${source_file}"
    )
  done < <(find \
    "android/app/src/androidTest" \
    "packages/dailygram_reminder_android/android/src/androidTest" \
    -type f \( -name '*.kt' -o -name '*.java' \) -print)

  while IFS= read -r source_file; do
    test_name="$(basename "${source_file}")"
    if [[ -n "${test_name}" ]] && grep -Fq "${test_name}" <<<"${artifact_entries}"; then
      fail "Test resource leaked into production artifact ${artifact}: ${test_name}"
    fi
  done < <(find \
    "android/app/src/androidTest" \
    "packages/dailygram_reminder_android/android/src/androidTest" \
    -type f \( -path '*/assets/*' -o -path '*/res/*' \) -print)
}

check_app_android_test_inventory() {
  local source_root="android/app/src/androidTest"
  local runner_source="${source_root}/kotlin/com/dailygram/app/ReminderWorkAppChainTest.kt"
  local discovered_inventory
  local runner_inventory
  discovered_inventory="$(
    find "${source_root}" -type f \( -name '*.kt' -o -name '*.java' \) -print0 |
      xargs -0 perl -0777 -ne '
        my ($package) = /^package\s+([A-Za-z0-9_.]+)/m;
        next unless defined $package;
        while (/^(?:(?:public|internal|private|protected|open|abstract|final|sealed|data)\s+)*class\s+([A-Za-z0-9_]+Test)\b/mg) {
          print "$package.$1\n";
        }
      ' | sort
  )" || fail 'Unable to discover app androidTest inventory'
  runner_inventory="$(
    perl -0777 -ne '
      if (/private val DEFAULT_TEST_CLASSES\s*=\s*listOf\((.*?)\)\.joinToString/s) {
        my $block = $1;
        while ($block =~ /"([^"]+Test)"/g) {
          print "$1\n";
        }
      }
    ' "${runner_source}" | sort
  )" || fail 'Unable to read runner default test inventory'
  [[ -n "${discovered_inventory}" ]] || fail 'App androidTest inventory is empty'
  [[ "${discovered_inventory}" == "${runner_inventory}" ]] ||
    fail "Runner default class inventory drifted. discovered=[${discovered_inventory}] runner=[${runner_inventory}]"
  grep -Fq 'class WidgetVisualAcceptanceFixture' \
    "${source_root}/kotlin/com/dailygram/app/WidgetVisualAcceptanceTest.kt" ||
    fail 'Visual fixture must remain explicit-only'
}

check_sha256() {
  local path="$1"
  local expected="$2"
  [[ -f "${path}" ]] || fail "Required M6 artifact is missing: ${path}"
  local actual
  actual="$(shasum -a 256 "${path}" | awk '{print $1}')" ||
    fail "Unable to hash M6 artifact: ${path}"
  [[ "${actual}" == "${expected}" ]] ||
    fail "M6 artifact hash drifted: ${path} expected=${expected} actual=${actual}"
}

check_m6_v4_contract() {
  check_sha256 \
    "docs/contracts/database-contract-v4.json" \
    "cbf716335a5e3aa9793919f91fd219f05f44a04df672303fc9d404e49e2ce0df"
  check_sha256 \
    "test/fixtures/database/schema_v4.sqlite" \
    "8542b6b25947c5bef7378ee34742129871bde5e24685defb14a881597f39e4c5"
  check_sha256 \
    "test/fixtures/anniversaries/anniversary_cases_v1.json" \
    "1d549f2c6a059d884b69198bd2793794dddb948675ed6d79f1f49f4548adcd2f"
  check_sha256 \
    "test/fixtures/anniversaries/anniversary_performance_baseline_v1.json" \
    "1dce120bce1a118a1d7d6e5a09d889738356a613ef3f8357a1652917e3412fbd"
}

check_m7_v5_contract() {
  check_sha256 \
    "docs/contracts/database-contract-v5.json" \
    "1b932648d3ce25e3db0aee55ceb8e2fd31e5496f543da685e86be62e6be13944"
  check_sha256 \
    "test/fixtures/database/schema_v5.sqlite" \
    "d27581c070294cc604aa14e95f86e3347797ada5fe102d8d681bd9e30d28d8e5"
  check_sha256 \
    "test/fixtures/statistics/statistics_cases_v1.json" \
    "1fd697032d03634c498c31a9e34c70477eceec81ac321124eb45fda8b03f3c28"
  check_sha256 \
    "test/fixtures/statistics/statistics_performance_baseline_v1.json" \
    "dad96e909d07b60c43317e8eb3ccf2041ab506e1ba76b6c609975ee1506ab34e"
}

check_m6_test_inventory() {
  local actual
  local expected
  actual="$(
    find "test/integration" -maxdepth 1 -type f -name 'm6_*.dart' \
      -print | sort
  )" || fail 'Unable to discover M6 integration test inventory'
  expected="$(printf '%s\n' \
    'test/integration/m6_anniversary_reminder_flow_test.dart' \
    'test/integration/m6_anniversary_user_flow_test.dart')"
  [[ "${actual}" == "${expected}" ]] ||
    fail "M6 integration test inventory drifted. actual=[${actual}]"
  [[ -f "test/features/anniversaries/application/anniversary_performance_test.dart" ]] ||
    fail 'M6 anniversary performance test is missing'
  [[ -f "test/fixtures/anniversaries/anniversary_performance_baseline_v1.json" ]] ||
    fail 'M6 anniversary performance baseline is missing'
}

check_m7_test_inventory() {
  local actual
  local expected
  actual="$(
    find "test/integration" -maxdepth 1 -type f -name 'm7_*.dart' \
      -print | sort
  )" || fail 'Unable to discover M7 integration test inventory'
  expected='test/integration/m7_calendar_statistics_flow_test.dart'
  [[ "${actual}" == "${expected}" ]] ||
    fail "M7 integration test inventory drifted. actual=[${actual}]"
  [[ -f "test/features/statistics/application/statistics_performance_test.dart" ]] ||
    fail 'M7 statistics performance test is missing'
  [[ -f "test/fixtures/statistics/statistics_cases_v1.json" ]] ||
    fail 'M7 statistics cases fixture is missing'
  [[ -f "test/fixtures/statistics/statistics_performance_baseline_v1.json" ]] ||
    fail 'M7 statistics performance baseline is missing'
  [[ -f "docs/evidence/m7/.gitkeep" ]] ||
    fail 'M7 evidence directory is missing'
}

if [[ -z "${FLUTTER_BIN:-}" ]]; then
  FLUTTER_BIN="$(command -v "flutter" || true)"
  FLUTTER_BIN="${FLUTTER_BIN:-/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/flutter}"
elif [[ "${FLUTTER_BIN}" != */* ]]; then
  FLUTTER_COMMAND="${FLUTTER_BIN}"
  FLUTTER_BIN="$(command -v "${FLUTTER_COMMAND}" || true)"
  [[ -n "${FLUTTER_BIN}" ]] || fail "Flutter executable not found: ${FLUTTER_COMMAND}"
fi

[[ -x "${FLUTTER_BIN}" ]] || fail "Flutter executable not found: ${FLUTTER_BIN:-<empty>}"

if [[ -z "${DART_BIN:-}" ]]; then
  DART_BIN="$(dirname -- "${FLUTTER_BIN}")/dart"
elif [[ "${DART_BIN}" != */* ]]; then
  DART_COMMAND="${DART_BIN}"
  DART_BIN="$(command -v "${DART_COMMAND}" || true)"
  [[ -n "${DART_BIN}" ]] || fail "Dart executable not found: ${DART_COMMAND}"
fi

[[ -x "${DART_BIN}" ]] || fail "Dart executable not found: ${DART_BIN:-<empty>}"

MAIN_MANIFEST="android/app/src/main/AndroidManifest.xml"
[[ -f "${MAIN_MANIFEST}" ]] || fail "Main Android manifest not found: ${MAIN_MANIFEST}"
[[ -f "android/app/src/main/res/xml/backup_rules.xml" ]] ||
  fail "Legacy Android backup rules are missing"
[[ -f "android/app/src/main/res/xml/data_extraction_rules.xml" ]] ||
  fail "Android data extraction rules are missing"
check_offline_manifest "${MAIN_MANIFEST}"
check_app_android_test_inventory
check_m6_test_inventory
check_m7_test_inventory

"${FLUTTER_BIN}" gen-l10n
"${DART_BIN}" run "tool/generate_database_fixtures.dart" --check
check_m6_v4_contract
check_m7_v5_contract
"${DART_BIN}" format --output=none --set-exit-if-changed \
  "lib" "test" "tool" "packages/dailygram_reminder_android/lib"
"${FLUTTER_BIN}" analyze --no-pub
"${DART_BIN}" analyze "packages/dailygram_reminder_android/lib"
"${FLUTTER_BIN}" test --no-pub "test/contract/"
"${FLUTTER_BIN}" test --no-pub "test/core/database/migration_test.dart"
"${FLUTTER_BIN}" test --no-pub "test/integration/"
"${FLUTTER_BIN}" test --no-pub
"${FLUTTER_BIN}" build apk --debug --no-pub
"${FLUTTER_BIN}" build apk --release --no-pub
(
  cd "android"
  ./gradlew --offline \
    :app:testDebugUnitTest \
    :dailygram_reminder_android:testDebugUnitTest \
    :dailygram_reminder_android:assembleDebug \
    :dailygram_reminder_android:assembleRelease \
    :app:processDebugMainManifest \
    :app:processReleaseMainManifest
)

MERGED_DEBUG_MANIFEST="build/app/intermediates/merged_manifest/debug/processDebugMainManifest/AndroidManifest.xml"
MERGED_RELEASE_MANIFEST="build/app/intermediates/merged_manifest/release/processReleaseMainManifest/AndroidManifest.xml"
PLUGIN_DEBUG_MANIFEST="build/dailygram_reminder_android/intermediates/merged_manifest/debug/processDebugManifest/AndroidManifest.xml"
PLUGIN_RELEASE_MANIFEST="build/dailygram_reminder_android/intermediates/merged_manifest/release/processReleaseManifest/AndroidManifest.xml"
for manifest in \
  "${MERGED_DEBUG_MANIFEST}" \
  "${MERGED_RELEASE_MANIFEST}" \
  "${PLUGIN_DEBUG_MANIFEST}" \
  "${PLUGIN_RELEASE_MANIFEST}"; do
  [[ -f "${manifest}" ]] || fail "Merged Android manifest was not produced: ${manifest}"
  check_widget_manifest "${manifest}"
done
[[ -f "${MERGED_RELEASE_MANIFEST}" ]] ||
  fail "Merged Release Android manifest was not produced"
check_offline_manifest "${MERGED_RELEASE_MANIFEST}"
check_reminder_release_manifest "${MERGED_RELEASE_MANIFEST}"

DEBUG_APK="build/app/outputs/flutter-apk/app-debug.apk"
RELEASE_APK="build/app/outputs/flutter-apk/app-release.apk"
DEBUG_AAR="build/dailygram_reminder_android/outputs/aar/dailygram_reminder_android-debug.aar"
RELEASE_AAR="build/dailygram_reminder_android/outputs/aar/dailygram_reminder_android-release.aar"
for artifact in "${DEBUG_APK}" "${RELEASE_APK}" "${DEBUG_AAR}" "${RELEASE_AAR}"; do
  [[ -f "${artifact}" ]] || fail "Android artifact was not produced: ${artifact}"
  check_no_widget_test_content "${artifact}"
done

if [[ -n "${M5_EVIDENCE_DIR:-}" || -n "${M5_API28_EVIDENCE_DIR:-}" ]]; then
  [[ -n "${M5_EVIDENCE_DIR:-}" ]] ||
    fail "M5 API 36 evidence directory is required"
  [[ -n "${M5_API28_EVIDENCE_DIR:-}" ]] ||
    fail "M5 API 28 evidence directory is required"
  bash "tool/check_m5_task7_evidence.sh" \
    "${M5_EVIDENCE_DIR}" \
    "${M5_API28_EVIDENCE_DIR}"
fi

if [[ -n "${M6_API36_EVIDENCE_DIR:-}" || -n "${M6_API28_EVIDENCE_DIR:-}" ]]; then
  [[ -n "${M6_API36_EVIDENCE_DIR:-}" ]] ||
    fail "M6 API 36 evidence directory is required"
  [[ -n "${M6_API28_EVIDENCE_DIR:-}" ]] ||
    fail "M6 API 28 evidence directory is required"
  bash "tool/check_m6_task9_evidence.sh" \
    "${M6_API36_EVIDENCE_DIR}" \
    "${M6_API28_EVIDENCE_DIR}"
fi

if [[ -n "${M7_EVIDENCE_DIR:-}" ]]; then
  bash "tool/check_m7_evidence.sh" "${M7_EVIDENCE_DIR}"
  bash "tool/check_m7_evidence_negative_cases.sh" "${M7_EVIDENCE_DIR}"
fi
