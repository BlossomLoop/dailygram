#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
cd "${PROJECT_ROOT}"

fail() {
  printf 'quality gate: %s\n' "$1" >&2
  exit 1
}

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

"${FLUTTER_BIN}" gen-l10n
"${DART_BIN}" run "tool/generate_database_fixtures.dart" --check
"${DART_BIN}" format --output=none --set-exit-if-changed \
  "lib" "test" "tool" "packages/dailygram_reminder_android/lib"
"${FLUTTER_BIN}" analyze --no-pub
"${DART_BIN}" analyze "packages/dailygram_reminder_android/lib"
"${FLUTTER_BIN}" test --no-pub "test/contract/"
"${FLUTTER_BIN}" test --no-pub "test/core/database/migration_test.dart"
"${FLUTTER_BIN}" test --no-pub "test/integration/"
"${FLUTTER_BIN}" test --no-pub
"${FLUTTER_BIN}" build apk --debug --no-pub
(
  cd "android"
  ./gradlew --offline \
    :app:testDebugUnitTest \
    :dailygram_reminder_android:testDebugUnitTest \
    :app:processReleaseMainManifest
)

MERGED_RELEASE_MANIFEST="build/app/intermediates/merged_manifest/release/processReleaseMainManifest/AndroidManifest.xml"
[[ -f "${MERGED_RELEASE_MANIFEST}" ]] ||
  fail "Merged Release Android manifest was not produced"
check_offline_manifest "${MERGED_RELEASE_MANIFEST}"
check_reminder_release_manifest "${MERGED_RELEASE_MANIFEST}"
