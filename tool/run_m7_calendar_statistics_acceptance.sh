#!/usr/bin/env bash
set -Eeuo pipefail

trap 'printf "M7 acceptance: unexpected command failure at line %s (status=%s)\n" "$LINENO" "$?" >&2' ERR

SERIAL="${1:-}"
EVIDENCE_DIR="${2:-}"
PROJECT_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
ADB="${ADB:-/Users/DG39XCTVJV/Library/Android/sdk/platform-tools/adb}"
APP_PACKAGE="com.dailygram.app"
TEST_PACKAGE="com.dailygram.app.test"
RUNNER="${TEST_PACKAGE}/com.dailygram.app.DailyGramHostTestRunner"
APP_APK="${PROJECT_ROOT}/build/app/outputs/flutter-apk/app-debug.apk"
TEST_APK="${PROJECT_ROOT}/build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk"
REMOTE_XML="/sdcard/dailygram-m7-acceptance.xml"

fail() {
  printf 'M7 acceptance: %s\n' "$1" >&2
  exit 1
}

[[ -n "${SERIAL}" ]] || fail 'emulator serial is required'
[[ -n "${EVIDENCE_DIR}" ]] || fail 'evidence directory is required'
[[ -x "${ADB}" ]] || fail "adb is missing: ${ADB}"
[[ -f "${APP_APK}" ]] || fail "Debug APK is missing: ${APP_APK}"
[[ -f "${TEST_APK}" ]] || fail "androidTest APK is missing: ${TEST_APK}"
command -v xmllint >/dev/null || fail 'xmllint is required'

QEMU="$("${ADB}" -s "${SERIAL}" shell getprop ro.kernel.qemu | tr -d '\r')"
SDK="$("${ADB}" -s "${SERIAL}" shell getprop ro.build.version.sdk | tr -d '\r')"
AVD="$("${ADB}" -s "${SERIAL}" emu avd name | head -n 1 | tr -d '\r')"
[[ "${QEMU}" == '1' ]] || fail 'target is not an emulator'
[[ "${SDK}" == '36' ]] || fail "API 36 is required, actual=${SDK}"
[[ "${AVD}" == 'DailyGram_API_36' ]] || fail "unexpected AVD: ${AVD}"
bash "${PROJECT_ROOT}/tool/capture_m7_device_identity.sh" \
  "${SERIAL}" 36 "${EVIDENCE_DIR}/device-identity.txt"

mkdir -p "${EVIDENCE_DIR}/visual" "${EVIDENCE_DIR}/process-recovery"
find "${EVIDENCE_DIR}/visual" "${EVIDENCE_DIR}/process-recovery" -type f -delete
TMP_DIR="$(mktemp -d)"
ORIGINAL_FONT="$("${ADB}" -s "${SERIAL}" shell settings get system font_scale | tr -d '\r')"
ORIGINAL_NIGHT_LINE="$("${ADB}" -s "${SERIAL}" shell cmd uimode night | tr -d '\r')"
ORIGINAL_SIZE_LINE="$("${ADB}" -s "${SERIAL}" shell wm size | tr -d '\r')"
ORIGINAL_DENSITY_LINE="$("${ADB}" -s "${SERIAL}" shell wm density | tr -d '\r')"
SETTINGS_TOUCHED=0
CLEANUP_DONE=0

cleanup_environment() {
  local failed=0
  trap - ERR
  set +e
  if [[ "${SETTINGS_TOUCHED}" == '1' ]]; then
    "${ADB}" -s "${SERIAL}" shell settings put system font_scale "${ORIGINAL_FONT}" >/dev/null || failed=1
    case "${ORIGINAL_NIGHT_LINE}" in
      *yes*) "${ADB}" -s "${SERIAL}" shell cmd uimode night yes >/dev/null || failed=1 ;;
      *no*) "${ADB}" -s "${SERIAL}" shell cmd uimode night no >/dev/null || failed=1 ;;
      *) "${ADB}" -s "${SERIAL}" shell cmd uimode night auto >/dev/null || failed=1 ;;
    esac
    if [[ "${ORIGINAL_SIZE_LINE}" == *'Override size:'* ]]; then
      original_override="$(printf '%s\n' "${ORIGINAL_SIZE_LINE}" | sed -n 's/^Override size: //p')"
      "${ADB}" -s "${SERIAL}" shell wm size "${original_override}" >/dev/null || failed=1
    else
      "${ADB}" -s "${SERIAL}" shell wm size reset >/dev/null || failed=1
    fi
    if [[ "${ORIGINAL_DENSITY_LINE}" == *'Override density:'* ]]; then
      original_density="$(printf '%s\n' "${ORIGINAL_DENSITY_LINE}" | sed -n 's/^Override density: //p')"
      "${ADB}" -s "${SERIAL}" shell wm density "${original_density}" >/dev/null || failed=1
    else
      "${ADB}" -s "${SERIAL}" shell wm density reset >/dev/null || failed=1
    fi
  fi
  "${ADB}" -s "${SERIAL}" shell rm -f "${REMOTE_XML}" >/dev/null || failed=1
  "${ADB}" -s "${SERIAL}" uninstall "${TEST_PACKAGE}" >/dev/null 2>&1 || true
  "${ADB}" -s "${SERIAL}" uninstall "${APP_PACKAGE}" >/dev/null 2>&1 || true

  test_path="$("${ADB}" -s "${SERIAL}" shell pm list packages --user 0 "${TEST_PACKAGE}" 2>/dev/null | tr -d '\r')" || failed=1
  app_path="$("${ADB}" -s "${SERIAL}" shell pm list packages --user 0 "${APP_PACKAGE}" 2>/dev/null | tr -d '\r')" || failed=1
  restored_font="$("${ADB}" -s "${SERIAL}" shell settings get system font_scale 2>/dev/null | tr -d '\r')" || failed=1
  restored_night="$("${ADB}" -s "${SERIAL}" shell cmd uimode night 2>/dev/null | tr -d '\r')" || failed=1
  restored_size="$("${ADB}" -s "${SERIAL}" shell wm size 2>/dev/null | tr -d '\r')" || failed=1
  restored_density="$("${ADB}" -s "${SERIAL}" shell wm density 2>/dev/null | tr -d '\r')" || failed=1
  [[ -z "${test_path}" && -z "${app_path}" ]] || failed=1
  [[ "${restored_font}" == "${ORIGINAL_FONT}" ]] || failed=1
  [[ "${restored_night}" == "${ORIGINAL_NIGHT_LINE}" ]] || failed=1
  [[ "${restored_size}" == "${ORIGINAL_SIZE_LINE}" ]] || failed=1
  [[ "${restored_density}" == "${ORIGINAL_DENSITY_LINE}" ]] || failed=1
  {
    if [[ "${failed}" == '0' ]]; then
      printf 'cleanup_status:GREEN\n'
    else
      printf 'cleanup_status:ERROR\n'
    fi
    printf 'test_package_path:\n'
    printf '%s\n' "${test_path}"
    printf 'app_package_path:\n'
    printf '%s\n' "${app_path}"
    printf 'original_font_scale:%s\n' "${ORIGINAL_FONT}"
    printf 'restored_font_scale:%s\n' "${restored_font}"
    printf 'original_night_mode:%s\n' "$(printf '%s\n' "${ORIGINAL_NIGHT_LINE}" | paste -sd ';' -)"
    printf 'restored_night_mode:%s\n' "$(printf '%s\n' "${restored_night}" | paste -sd ';' -)"
    printf 'original_display_size:%s\n' "$(printf '%s\n' "${ORIGINAL_SIZE_LINE}" | paste -sd ';' -)"
    printf 'restored_display_size:%s\n' "$(printf '%s\n' "${restored_size}" | paste -sd ';' -)"
    printf 'original_display_density:%s\n' "$(printf '%s\n' "${ORIGINAL_DENSITY_LINE}" | paste -sd ';' -)"
    printf 'restored_display_density:%s\n' "$(printf '%s\n' "${restored_density}" | paste -sd ';' -)"
  } >"${EVIDENCE_DIR}/cleanup.txt"
  find "${TMP_DIR}" -type f -delete || failed=1
  rmdir "${TMP_DIR}" || failed=1
  set -e
  if [[ "${failed}" != '0' ]]; then
    printf 'M7 acceptance: cleanup verification failed\n' >&2
    return 1
  fi
}

cleanup_on_exit() {
  local main_status="$?"
  local cleanup_status=0
  if [[ "${CLEANUP_DONE}" != '1' ]]; then
    cleanup_environment || cleanup_status="$?"
  fi
  if [[ "${main_status}" != '0' ]]; then
    exit "${main_status}"
  fi
  exit "${cleanup_status}"
}
trap cleanup_on_exit EXIT

dump_ui() {
  local destination="$1"
  rm -f "${destination}"
  "${ADB}" -s "${SERIAL}" shell uiautomator dump "${REMOTE_XML}" >/dev/null || return 1
  "${ADB}" -s "${SERIAL}" pull "${REMOTE_XML}" "${destination}" >/dev/null || return 1
  [[ -s "${destination}" ]] || return 1
}

wait_for_semantics() {
  local token="$1"
  local current="${TMP_DIR}/current.xml"
  for _ in {1..30}; do
    if dump_ui "${current}" && rg -Fq "${token}" "${current}"; then
      return 0
    fi
    sleep 1
  done
  fail "semantic token did not appear: ${token}"
}

tap_semantics() {
  local token="$1"
  local current="${TMP_DIR}/current.xml"
  dump_ui "${current}"
  local bounds
  bounds="$(xmllint --xpath "string(//node[contains(@content-desc,'${token}')]/@bounds)" "${current}")"
  [[ "${bounds}" =~ ^\[[0-9]+,[0-9]+\]\[[0-9]+,[0-9]+\]$ ]] ||
    fail "semantic target is missing or unbounded: ${token}"
  local coordinates
  coordinates="$(printf '%s' "${bounds}" | sed -E 's/\[([0-9]+),([0-9]+)\]\[([0-9]+),([0-9]+)\]/\1 \2 \3 \4/')"
  read -r left top right bottom <<<"${coordinates}"
  "${ADB}" -s "${SERIAL}" shell input tap \
    "$(( (left + right) / 2 ))" "$(( (top + bottom) / 2 ))"
  sleep 2
}

capture() {
  local stem="$1"
  dump_ui "${stem}.xml"
  "${ADB}" -s "${SERIAL}" exec-out screencap -p >"${stem}.png"
  [[ -s "${stem}.png" ]] || fail "screenshot is empty: ${stem}.png"
}

reset_visual_configuration() {
  SETTINGS_TOUCHED=1
  "${ADB}" -s "${SERIAL}" shell settings put system font_scale 1.0 >/dev/null
  "${ADB}" -s "${SERIAL}" shell cmd uimode night no >/dev/null
  "${ADB}" -s "${SERIAL}" shell wm size reset >/dev/null
  "${ADB}" -s "${SERIAL}" shell wm density reset >/dev/null
  sleep 1
}

assert_visual_configuration() {
  local scenario="$1"
  local expected_font="$2"
  local expected_night="$3"
  local expected_size="$4"
  local expected_logical_width="$5"
  local font night size density effective_size effective_density logical_width
  font="$("${ADB}" -s "${SERIAL}" shell settings get system font_scale | tr -d '\r')"
  night="$("${ADB}" -s "${SERIAL}" shell cmd uimode night | tr -d '\r')"
  size="$("${ADB}" -s "${SERIAL}" shell wm size | tr -d '\r')"
  density="$("${ADB}" -s "${SERIAL}" shell wm density | tr -d '\r')"
  [[ "${font}" == "${expected_font}" ]] ||
    fail "${scenario} font scale did not apply: ${font}"
  [[ "${night}" == *"Night mode: ${expected_night}"* ]] ||
    fail "${scenario} night mode did not apply: ${night}"
  if [[ "${expected_size}" == '1080x2400' ]]; then
    [[ "${size}" == 'Physical size: 1080x2400' ]] ||
      fail "${scenario} display size did not reset: ${size}"
  else
    [[ "${size}" == *"Override size: ${expected_size}"* ]] ||
      fail "${scenario} display size did not apply: ${size}"
  fi
  [[ "${density}" == 'Physical density: 420' ]] ||
    fail "${scenario} display density did not reset to 420: ${density}"
  effective_size="${expected_size%x*}"
  effective_density=420
  logical_width="$(( effective_size * 160 / effective_density ))"
  [[ "${logical_width}" == "${expected_logical_width}" ]] ||
    fail "${scenario} logical width mismatch: ${logical_width}"
  printf 'scenario=%s font_scale=%s night_mode=%s display_size=%s display_density=%s logical_width_dp=%s\n' \
    "${scenario}" "${font}" "${expected_night}" "${expected_size}" \
    "${effective_density}" "${logical_width}" \
    >>"${EVIDENCE_DIR}/visual/configuration.txt"
}

launch_app() {
  "${ADB}" -s "${SERIAL}" shell am force-stop "${APP_PACKAGE}"
  "${ADB}" -s "${SERIAL}" shell am start -W \
    -n "${APP_PACKAGE}/.MainActivity" \
    -a android.intent.action.MAIN \
    -c android.intent.category.LAUNCHER >/dev/null
  wait_for_semantics '今天全部完成'
}

"${ADB}" -s "${SERIAL}" install -r "${APP_APK}"
"${ADB}" -s "${SERIAL}" install -r -t "${TEST_APK}"
"${ADB}" -s "${SERIAL}" shell am instrument -w \
  -e class \
  com.dailygram.app.CalendarStatisticsHostFixtureTest#testInstallCompletedOnboardingWithCalendarStatisticsData \
  -e dailygram_m7_host_phase setup \
  "${RUNNER}" >"${EVIDENCE_DIR}/fixture-instrumentation.txt"
rg -Fq 'OK (1 test)' "${EVIDENCE_DIR}/fixture-instrumentation.txt" ||
  fail 'fixture instrumentation did not pass'

reset_visual_configuration
launch_app
tap_semantics '日历'
wait_for_semantics '2026 年 8 月'
assert_visual_configuration calendar-day 1.0 no 1080x2400 411
capture "${EVIDENCE_DIR}/visual/calendar-day"

"${ADB}" -s "${SERIAL}" shell cmd uimode night yes >/dev/null
sleep 1
launch_app
tap_semantics '日历'
wait_for_semantics '2026 年 8 月'
assert_visual_configuration calendar-night 1.0 yes 1080x2400 411
capture "${EVIDENCE_DIR}/visual/calendar-night"

"${ADB}" -s "${SERIAL}" shell cmd uimode night no >/dev/null
"${ADB}" -s "${SERIAL}" shell settings put system font_scale 2.0 >/dev/null
sleep 1
launch_app
tap_semantics '统计'
wait_for_semantics '完成率'
assert_visual_configuration statistics-font2 2.0 no 1080x2400 411
capture "${EVIDENCE_DIR}/visual/statistics-font2"

"${ADB}" -s "${SERIAL}" shell settings put system font_scale 1.0 >/dev/null
"${ADB}" -s "${SERIAL}" shell wm size 630x1400 >/dev/null
sleep 1
launch_app
tap_semantics '统计'
wait_for_semantics '每日回顾'
tap_semantics '每日回顾'
wait_for_semantics '趋势图'
assert_visual_configuration statistics-detail-240dp 1.0 no 630x1400 240
capture "${EVIDENCE_DIR}/visual/statistics-detail-240dp"

reset_visual_configuration
launch_app
tap_semantics '统计'
wait_for_semantics '每日回顾'
tap_semantics '每日回顾'
wait_for_semantics '趋势图，7 个数据点，4 个已达标'
tap_semantics '返回'
wait_for_semantics '完成率'
tap_semantics '今天'
wait_for_semantics '撤销'
tap_semantics '撤销'
wait_for_semantics '待完成'
tap_semantics '统计'
wait_for_semantics '每日回顾'
tap_semantics '每日回顾'
wait_for_semantics '趋势图，7 个数据点，3 个已达标'
tap_semantics '月'
wait_for_semantics '趋势图，31 个数据点，3 个已达标'
capture "${EVIDENCE_DIR}/process-recovery/before-kill"

BEFORE_PID="$("${ADB}" -s "${SERIAL}" shell pidof "${APP_PACKAGE}" | tr -d '\r')"
"${ADB}" -s "${SERIAL}" shell dumpsys activity activities \
  >"${TMP_DIR}/before-activities.txt"
BEFORE_TASK="$(perl -ne '
  if (/Task\{[^#]*#([0-9]+).*com\.dailygram\.app\/\.MainActivity/) {
    print $1;
    exit;
  }
' "${TMP_DIR}/before-activities.txt")"
[[ "${BEFORE_PID}" =~ ^[0-9]+$ ]] || fail 'pre-kill PID is invalid'
[[ "${BEFORE_TASK}" =~ ^[0-9]+$ ]] || fail 'pre-kill task is invalid'

"${ADB}" -s "${SERIAL}" logcat -c
"${ADB}" -s "${SERIAL}" shell input keyevent HOME
sleep 1
"${ADB}" -s "${SERIAL}" shell am start -W -a android.settings.SETTINGS >/dev/null
sleep 1
"${ADB}" -s "${SERIAL}" shell input keyevent HOME
sleep 1
"${ADB}" -s "${SERIAL}" shell am kill --user 0 "${APP_PACKAGE}"
for sample in 1 2 3; do
  sleep 1
  pid="$("${ADB}" -s "${SERIAL}" shell pidof "${APP_PACKAGE}" 2>/dev/null || true)"
  pid="${pid//$'\r'/}"
  [[ -z "${pid}" ]] || fail "app process survived kill sample ${sample}: ${pid}"
  printf 'sample_%s=empty\n' "${sample}" >>"${EVIDENCE_DIR}/process-recovery/pid-empty-samples.txt"
done
"${ADB}" -s "${SERIAL}" shell input keyevent APP_SWITCH
sleep 2
capture "${EVIDENCE_DIR}/process-recovery/recents"
tap_semantics 'DailyGram'
wait_for_semantics '趋势图，31 个数据点，3 个已达标'
capture "${EVIDENCE_DIR}/process-recovery/restored"

RESTORED_PID="$("${ADB}" -s "${SERIAL}" shell pidof "${APP_PACKAGE}" | tr -d '\r')"
"${ADB}" -s "${SERIAL}" shell dumpsys activity activities \
  >"${TMP_DIR}/restored-activities.txt"
RESTORED_TASK="$(perl -ne '
  if (/Task\{[^#]*#([0-9]+).*com\.dailygram\.app\/\.MainActivity/) {
    print $1;
    exit;
  }
' "${TMP_DIR}/restored-activities.txt")"
[[ "${RESTORED_PID}" =~ ^[0-9]+$ ]] || fail 'restored PID is invalid'
[[ "${RESTORED_PID}" != "${BEFORE_PID}" ]] || fail 'process was not recreated'
[[ "${RESTORED_TASK}" == "${BEFORE_TASK}" ]] || fail 'task identity changed'
"${ADB}" -s "${SERIAL}" logcat -d -v threadtime >"${EVIDENCE_DIR}/process-recovery/logcat.txt"
"${ADB}" -s "${SERIAL}" shell dumpsys activity activities \
  >"${EVIDENCE_DIR}/process-recovery/restored-activities.txt"
cat >"${EVIDENCE_DIR}/process-recovery/identity.txt" <<EOF
task_id=${BEFORE_TASK}
before_pid=${BEFORE_PID}
restored_pid=${RESTORED_PID}
period=month
achieved_points=3
EOF
tap_semantics '返回'
wait_for_semantics '完成率'
capture "${EVIDENCE_DIR}/process-recovery/after-back"
rg -Fq '每日回顾' "${EVIDENCE_DIR}/process-recovery/after-back.xml" ||
  fail 'overview was not restored after one Back action'
if rg -Fq '趋势图，31 个数据点' "${EVIDENCE_DIR}/process-recovery/after-back.xml"; then
  fail 'detail route remained after one Back action'
fi

DAY_HASH="$(shasum -a 256 "${EVIDENCE_DIR}/visual/calendar-day.png" | awk '{print $1}')"
NIGHT_HASH="$(shasum -a 256 "${EVIDENCE_DIR}/visual/calendar-night.png" | awk '{print $1}')"
[[ "${DAY_HASH}" != "${NIGHT_HASH}" ]] || fail 'day and night screenshots are identical'
for token in \
  '2026 年 8 月' \
  '每日回顾' \
  '每周运动'; do
  rg -Fq "${token}" "${EVIDENCE_DIR}/visual/calendar-day.xml" ||
    fail "calendar semantic token is missing: ${token}"
done
rg -Fq '完成率' "${EVIDENCE_DIR}/visual/statistics-font2.xml" ||
  fail 'font2 statistics semantics are missing'
rg -Fq '趋势图' "${EVIDENCE_DIR}/visual/statistics-detail-240dp.xml" ||
  fail '240dp detail semantics are missing'

cleanup_status=0
cleanup_environment || cleanup_status="$?"
CLEANUP_DONE=1
trap - EXIT
[[ "${cleanup_status}" == '0' ]] || fail 'cleanup verification failed'
printf 'M7 calendar/statistics API36 visual and process acceptance: GREEN\n'
