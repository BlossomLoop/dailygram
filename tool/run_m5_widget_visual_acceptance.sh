#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
ADB_BIN="/Users/DG39XCTVJV/Library/Android/sdk/platform-tools/adb"
SERIAL="${ANDROID_SERIAL:-emulator-5554}"
EVIDENCE_DIR="${M5_EVIDENCE_DIR:-${PROJECT_ROOT}/docs/evidence/m5-task7/20260811T151800-api36-cache-v1}"
TEST_APK="${PROJECT_ROOT}/build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk"
VISUAL_COMPONENT="com.dailygram.app.test/com.dailygram.app.WidgetVisualTodayDayActivity"
TEST_PACKAGE="com.dailygram.app.test"
TARGET_PACKAGE="com.dailygram.app"
PHASE="capture"

adb() {
  "${ADB_BIN}" -s "${SERIAL}" "$@"
}

cleanup() {
  adb shell am start -W -n "${VISUAL_COMPONENT}" \
    --es dailygram_widget_visual_phase "${PHASE}" \
    --es scenario cleanup >/dev/null 2>&1 || true
  adb shell appwidget revokebind --package "${TEST_PACKAGE}" --user 0 \
    >/dev/null 2>&1 || true
  local name
  for name in today-day-large today-night-large today-font2-medium single-narrow; do
    adb shell rm -f "/sdcard/Download/dailygram-${name}.xml" >/dev/null 2>&1 || true
  done
  adb uninstall "${TEST_PACKAGE}" >/dev/null 2>&1 || true
  mkdir -p "${EVIDENCE_DIR}/visual"
  adb shell dumpsys appwidget >"${EVIDENCE_DIR}/visual/cleanup-dumpsys-appwidget.txt" \
    2>&1 || true
  adb shell pm path "${TEST_PACKAGE}" >"${EVIDENCE_DIR}/visual/cleanup-pm-path.txt" \
    2>&1 || true
}
trap cleanup EXIT

mkdir -p "${EVIDENCE_DIR}/visual"
adb install -r "${TEST_APK}"
adb shell appwidget grantbind --package "${TEST_PACKAGE}" --user 0
adb logcat -c

adb shell am start -W -n "${VISUAL_COMPONENT}" \
  --es dailygram_widget_visual_phase "${PHASE}" \
  --es scenario today-day-large \
  --ei width_dp 360 --ei height_dp 260 >/dev/null
state="$(adb shell run-as "${TEST_PACKAGE}" cat files/widget-visual-state.txt)"
single_id="$(printf '%s\n' "${state}" | sed -n 's/^single=//p' | tr -d '\r')"
[[ "${single_id}" =~ ^[1-9][0-9]*$ ]]

adb shell am instrument -w \
  -e class com.dailygram.app.WidgetVisualAcceptanceFixture#testPrepareVisualDatabaseAndSingleBinding \
  -e dailygram_widget_visual_phase "${PHASE}" \
  -e dailygram_widget_single_id "${single_id}" \
  "${TEST_PACKAGE}/com.dailygram.app.DailyGramHostTestRunner" \
  | tee "${EVIDENCE_DIR}/visual/fixture-instrumentation.txt"

capture() {
  local name="$1"
  local width="$2"
  local height="$3"
  local night="$4"
  local font_scale="$5"
  local activity
  case "${name}" in
    today-day-large) activity="com.dailygram.app.WidgetVisualTodayDayActivity" ;;
    today-night-large) activity="com.dailygram.app.WidgetVisualTodayNightActivity" ;;
    today-font2-medium) activity="com.dailygram.app.WidgetVisualTodayFont2Activity" ;;
    single-narrow) activity="com.dailygram.app.WidgetVisualSingleNarrowActivity" ;;
    *) return 2 ;;
  esac
  adb shell am start -W -n "${TEST_PACKAGE}/${activity}" \
    --es dailygram_widget_visual_phase "${PHASE}" \
    --es scenario "${name}" \
    --ei width_dp "${width}" --ei height_dp "${height}" \
    --ez night "${night}" --ef font_scale "${font_scale}" >/dev/null
  sleep 2
  adb shell dumpsys activity activities \
    | grep -q 'topResumedActivity=.*WidgetVisual.*Activity'
  adb exec-out screencap -p >"${EVIDENCE_DIR}/visual/${name}.png"
  adb shell uiautomator dump "/sdcard/Download/dailygram-${name}.xml" >/dev/null
  adb pull "/sdcard/Download/dailygram-${name}.xml" \
    "${EVIDENCE_DIR}/visual/${name}.xml" >/dev/null
  test -s "${EVIDENCE_DIR}/visual/${name}.png"
  test -s "${EVIDENCE_DIR}/visual/${name}.xml"
}

capture today-day-large 360 260 false 1.0
capture today-night-large 360 260 true 1.0
capture today-font2-medium 300 180 false 2.0
capture single-narrow 240 160 false 1.0

adb shell dumpsys appwidget >"${EVIDENCE_DIR}/visual/dumpsys-appwidget.txt"
adb shell dumpsys activity activities >"${EVIDENCE_DIR}/visual/dumpsys-activity.txt"
adb logcat -d -v threadtime >"${EVIDENCE_DIR}/visual/logcat.txt"
adb shell run-as "${TEST_PACKAGE}" cat files/widget-visual-state.txt \
  >"${EVIDENCE_DIR}/visual/widget-visual-state.txt"
shasum -a 256 "${EVIDENCE_DIR}/visual/"*
