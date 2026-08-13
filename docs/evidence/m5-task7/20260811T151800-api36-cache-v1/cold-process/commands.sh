#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
ADB_BIN="/Users/DG39XCTVJV/Library/Android/sdk/platform-tools/adb"
SERIAL="${ANDROID_SERIAL:-emulator-5554}"
EVIDENCE_ROOT="${M5_EVIDENCE_DIR:-${PROJECT_ROOT}/docs/evidence/m5-task7/20260811T151800-api36-cache-v1}"
EVIDENCE_DIR="${EVIDENCE_ROOT}/cold-process"
APP_APK="${PROJECT_ROOT}/build/app/outputs/flutter-apk/app-debug.apk"
TEST_APK="${PROJECT_ROOT}/build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk"
TARGET_PACKAGE="com.dailygram.app"
TEST_PACKAGE="com.dailygram.app.test"
MAIN_COMPONENT="com.dailygram.app/.MainActivity"
PROVIDER="com.dailygram.reminder.widget.SingleHabitWidgetProvider"
TODAY_PROVIDER="com.dailygram.reminder.widget.TodayWidgetProvider"
HABIT_ID="fixture-habit"
LAUNCH_ID="m5-task7-cold-hot-v1"
TODAY_LAUNCH_ID="m5-task7-today-v1"
PHASE="setup"
RECENTS_XML="/sdcard/Download/dailygram-cold-recents.xml"
RESTORED_XML="/sdcard/Download/dailygram-cold-restored.xml"

adb() {
  "${ADB_BIN}" -s "${SERIAL}" "$@"
}

pid_of_target() {
  adb shell pidof "${TARGET_PACKAGE}" 2>/dev/null | tr -d '\r' || true
}

cleanup() {
  local status="$?"
  trap - EXIT
  adb uninstall "${TEST_PACKAGE}" >"${EVIDENCE_DIR}/cleanup-uninstall-test.txt" \
    2>&1 || true
  adb shell rm -f "${RECENTS_XML}" "${RESTORED_XML}" >/dev/null 2>&1 || true
  adb shell pm path "${TEST_PACKAGE}" >"${EVIDENCE_DIR}/cleanup-test-pm-path.txt" \
    2>&1 || true
  adb shell pm path "${TARGET_PACKAGE}" >"${EVIDENCE_DIR}/cleanup-target-pm-path.txt" \
    2>&1 || true
  shasum -a 256 "${EVIDENCE_DIR}/cleanup-"*.txt \
    >"${EVIDENCE_DIR}/cleanup-sha256.txt" || true
  exit "${status}"
}

[[ "${SERIAL}" == emulator-* ]]
model="$(adb shell getprop ro.product.model | tr -d '\r')"
hardware="$(adb shell getprop ro.hardware | tr -d '\r')"
product="$(adb shell getprop ro.product.name | tr -d '\r')"
[[ "${model}" == sdk_gphone* ]]
[[ "${hardware}" == ranchu || "${hardware}" == goldfish || "${hardware}" == cuttlefish ]]
[[ "${product}" == sdk_* || "${product}" == *emulator* || "${product}" == *generic* ]]

mkdir -p "${EVIDENCE_DIR}"
trap cleanup EXIT
exec > >(tee "${EVIDENCE_DIR}/stdout.txt") 2>&1
cp "$0" "${EVIDENCE_DIR}/commands.sh"

adb uninstall "${TEST_PACKAGE}" || true
adb uninstall "${TARGET_PACKAGE}" || true
adb install "${APP_APK}"
adb install "${TEST_APK}"
adb logcat -c

adb shell am instrument -w \
  -e class com.dailygram.app.WidgetAppChainTest#testInstallCompletedOnboardingAndBoundSingleWidget \
  -e dailygram_widget_host_phase "${PHASE}" \
  "${TEST_PACKAGE}/com.dailygram.app.DailyGramHostTestRunner" \
  | tee "${EVIDENCE_DIR}/setup-instrumentation.txt"

widget_id="$(sed -n 's/^.*INSTRUMENTATION_STATUS: dailygram_widget_id=//p' \
  "${EVIDENCE_DIR}/setup-instrumentation.txt" | tail -1 | tr -d '\r')"
if [[ ! "${widget_id}" =~ ^[1-9][0-9]*$ ]]; then
  echo "Missing positive widget id from setup instrumentation" >&2
  exit 1
fi
today_widget_id="$(sed -n 's/^.*INSTRUMENTATION_STATUS: dailygram_today_widget_id=//p' \
  "${EVIDENCE_DIR}/setup-instrumentation.txt" | tail -1 | tr -d '\r')"
if [[ ! "${today_widget_id}" =~ ^[1-9][0-9]*$ ]]; then
  echo "Missing positive Today widget id from setup instrumentation" >&2
  exit 1
fi
adb shell run-as "${TARGET_PACKAGE}" cat shared_prefs/dailygram_widget_host.xml \
  >"${EVIDENCE_DIR}/host-preferences.xml"
adb shell dumpsys appwidget >"${EVIDENCE_DIR}/bindings-appwidget.txt"

adb shell am kill "${TARGET_PACKAGE}"
for _ in $(seq 1 20); do
  [[ -z "$(pid_of_target)" ]] && break
  sleep 0.25
done
if [[ -n "$(pid_of_target)" ]]; then
  echo "DailyGram process was not cold before strict launch" >&2
  exit 1
fi

launch_strict_habit() {
  adb shell am start -W \
    -a com.dailygram.widget.OPEN_HABIT \
    -n "${MAIN_COMPONENT}" \
    -p "${TARGET_PACKAGE}" \
    -d "dailygram://widget-open/${PROVIDER}/${widget_id}/habit/${HABIT_ID}" \
    --es dailygram.widget.launch.provider "${PROVIDER}" \
    --ei dailygram.widget.launch.id "${widget_id}" \
    --es dailygram.widget.launch.target habit \
    --es dailygram.widget.launch.launch_id "${LAUNCH_ID}" \
    --es dailygram.widget.launch.habit_id "${HABIT_ID}"
}

launch_strict_today() {
  adb shell am start -W \
    -a com.dailygram.widget.OPEN_TODAY \
    -n "${MAIN_COMPONENT}" \
    -p "${TARGET_PACKAGE}" \
    -d "dailygram://widget-open/${TODAY_PROVIDER}/${today_widget_id}/today" \
    --es dailygram.widget.launch.provider "${TODAY_PROVIDER}" \
    --ei dailygram.widget.launch.id "${today_widget_id}" \
    --es dailygram.widget.launch.target today \
    --es dailygram.widget.launch.launch_id "${TODAY_LAUNCH_ID}"
}

launch_strict_habit | tee "${EVIDENCE_DIR}/cold-start.txt"
sleep 4
adb shell uiautomator dump "${RESTORED_XML}" >/dev/null
adb pull "${RESTORED_XML}" "${EVIDENCE_DIR}/cold-ui.xml" >/dev/null
rg -q '习惯详情' "${EVIDENCE_DIR}/cold-ui.xml"
cold_pid="$(pid_of_target)"
if [[ ! "${cold_pid}" =~ ^[1-9][0-9]*$ ]]; then
  echo "Missing DailyGram PID after cold launch" >&2
  exit 1
fi

launch_strict_habit | tee "${EVIDENCE_DIR}/hot-duplicate-start.txt"
sleep 2
adb shell uiautomator dump "${RESTORED_XML}" >/dev/null
adb pull "${RESTORED_XML}" "${EVIDENCE_DIR}/hot-duplicate-ui.xml" >/dev/null
rg -q '习惯详情' "${EVIDENCE_DIR}/hot-duplicate-ui.xml"

launch_strict_today | tee "${EVIDENCE_DIR}/today-before-home-start.txt"
sleep 2
adb shell uiautomator dump "${RESTORED_XML}" >/dev/null
adb pull "${RESTORED_XML}" "${EVIDENCE_DIR}/pre-home-today-ui.xml" >/dev/null
rg -q '今天' "${EVIDENCE_DIR}/pre-home-today-ui.xml"
if rg -q '习惯详情' "${EVIDENCE_DIR}/pre-home-today-ui.xml"; then
  exit 1
fi

adb shell input keyevent KEYCODE_HOME
sleep 1
adb shell dumpsys activity processes >"${EVIDENCE_DIR}/home-processes-before-demotion.txt"
adb shell am start -W -a android.settings.SETTINGS \
  >"${EVIDENCE_DIR}/demotion-settings-start.txt"
adb shell input keyevent KEYCODE_HOME
sleep 1
adb shell dumpsys activity activities >"${EVIDENCE_DIR}/before-kill-activities.txt"
adb shell dumpsys activity recents >"${EVIDENCE_DIR}/before-kill-recents.txt"
adb shell dumpsys activity processes >"${EVIDENCE_DIR}/before-kill-processes.txt"
task_id="$(perl -ne 'if (/Task\{.*?#(\d+).*?(?:A=\d+:com\.dailygram\.app\b|I=com\.dailygram\.app\/\.MainActivity)/) { print "$1\n"; exit }' \
  "${EVIDENCE_DIR}/before-kill-activities.txt")"
if [[ ! "${task_id}" =~ ^[1-9][0-9]*$ ]]; then
  echo "Missing DailyGram task id before kill" >&2
  exit 1
fi
printf 'task_id=%s\ncold_pid=%s\nwidget_id=%s\n' \
  "${task_id}" "${cold_pid}" "${widget_id}" >"${EVIDENCE_DIR}/identity-before-kill.txt"
printf 'today_widget_id=%s\nhabit_launch_id=%s\ntoday_launch_id=%s\n' \
  "${today_widget_id}" "${LAUNCH_ID}" "${TODAY_LAUNCH_ID}" \
  >>"${EVIDENCE_DIR}/identity-before-kill.txt"

adb shell am kill --user 0 "${TARGET_PACKAGE}" | tee "${EVIDENCE_DIR}/am-kill.txt"
: >"${EVIDENCE_DIR}/pid-empty-samples.txt"
for sample in 1 2 3; do
  observed_pid="$(pid_of_target)"
  printf 'sample=%s pid=%s\n' "${sample}" "${observed_pid}" \
    >>"${EVIDENCE_DIR}/pid-empty-samples.txt"
  if [[ -n "${observed_pid}" ]]; then
    echo "DailyGram PID survived am kill: ${observed_pid}" >&2
    exit 1
  fi
  sleep 0.25
done
adb shell dumpsys activity activities >"${EVIDENCE_DIR}/after-kill-activities.txt"
adb shell dumpsys activity recents >"${EVIDENCE_DIR}/after-kill-recents.txt"
adb shell dumpsys activity processes >"${EVIDENCE_DIR}/after-kill-processes.txt"
adb logcat -d -v threadtime >"${EVIDENCE_DIR}/after-kill-logcat.txt"
if ! rg -q "Killing ${cold_pid}:com.dailygram.app.*kill background" \
  "${EVIDENCE_DIR}/after-kill-logcat.txt"; then
  echo "Missing ActivityManager kill evidence for ${cold_pid}" >&2
  exit 1
fi
rg -n 'mHaveState=true mIcicle=Bundle' "${EVIDENCE_DIR}/after-kill-activities.txt" \
  >"${EVIDENCE_DIR}/saved-state-evidence.txt"

adb shell input keyevent KEYCODE_APP_SWITCH
sleep 2
adb shell uiautomator dump "${RECENTS_XML}" >/dev/null
adb pull "${RECENTS_XML}" "${EVIDENCE_DIR}/recents-ui-initial.xml" >/dev/null
recents_bounds=""
for attempt in 0 1 2 3; do
  current_recents="${EVIDENCE_DIR}/recents-ui-${attempt}.xml"
  adb pull "${RECENTS_XML}" "${current_recents}" >/dev/null
  recents_bounds="$(perl -ne 'if (/(?:text|content-desc)="[^"]*DailyGram[^"]*".*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"/) { print "$1 $2 $3 $4\n"; exit }' \
    "${current_recents}")"
  [[ -n "${recents_bounds}" ]] && break
  adb shell input swipe 850 1200 230 1200 300
  sleep 1
  adb shell uiautomator dump "${RECENTS_XML}" >/dev/null
done
if [[ -z "${recents_bounds}" ]]; then
  echo "DailyGram card was not found in Recents" >&2
  exit 1
fi
cp "${current_recents}" "${EVIDENCE_DIR}/recents-ui.xml"
adb exec-out screencap -p >"${EVIDENCE_DIR}/recents.png"
read -r left top right bottom <<<"${recents_bounds}"
adb shell input tap "$(((left + right) / 2))" "$(((top + bottom) / 2))"

for _ in $(seq 1 40); do
  restored_pid="$(pid_of_target)"
  [[ "${restored_pid}" =~ ^[1-9][0-9]*$ ]] && break
  sleep 0.25
done
if [[ ! "${restored_pid}" =~ ^[1-9][0-9]*$ ]]; then
  echo "DailyGram did not restart from Recents" >&2
  exit 1
fi
if [[ "${restored_pid}" == "${cold_pid}" ]]; then
  echo "DailyGram PID did not change across process death" >&2
  exit 1
fi
sleep 4
adb shell dumpsys activity activities >"${EVIDENCE_DIR}/restored-activities.txt"
adb shell dumpsys activity recents >"${EVIDENCE_DIR}/restored-recents.txt"
restored_task_id="$(perl -ne 'if (/Task\{.*?#(\d+).*?(?:A=\d+:com\.dailygram\.app\b|I=com\.dailygram\.app\/\.MainActivity)/) { print "$1\n"; exit }' \
  "${EVIDENCE_DIR}/restored-activities.txt")"
if [[ "${restored_task_id}" != "${task_id}" ]]; then
  echo "DailyGram task changed across Recents restore" >&2
  exit 1
fi
adb shell uiautomator dump "${RESTORED_XML}" >/dev/null
adb pull "${RESTORED_XML}" "${EVIDENCE_DIR}/restored-ui.xml" >/dev/null
adb exec-out screencap -p >"${EVIDENCE_DIR}/restored.png"
rg -q '今天' "${EVIDENCE_DIR}/restored-ui.xml"
if rg -q '习惯详情' "${EVIDENCE_DIR}/restored-ui.xml"; then
  exit 1
fi
printf 'task_id=%s\nrestored_task_id=%s\ncold_pid=%s\nrestored_pid=%s\n' \
  "${task_id}" "${restored_task_id}" "${cold_pid}" "${restored_pid}" \
  >"${EVIDENCE_DIR}/identity-after-restore.txt"

adb logcat -d -v threadtime >"${EVIDENCE_DIR}/logcat.txt"
shasum -a 256 "${EVIDENCE_DIR}/"*.txt "${EVIDENCE_DIR}/"*.xml \
  "${EVIDENCE_DIR}/"*.png >"${EVIDENCE_DIR}/sha256.txt"
