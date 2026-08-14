#!/usr/bin/env bash
set -euo pipefail

SERIAL="${1:-}"
EXPECTED_API="${2:-}"
DESTINATION="${3:-}"
ADB="${ADB:-/Users/DG39XCTVJV/Library/Android/sdk/platform-tools/adb}"

fail() {
  printf 'M7 device identity: %s\n' "$1" >&2
  exit 1
}

[[ "${SERIAL}" =~ ^emulator-[0-9]+$ ]] || fail 'an emulator serial is required'
[[ "${EXPECTED_API}" == '28' || "${EXPECTED_API}" == '36' ]] ||
  fail 'expected API must be 28 or 36'
[[ -n "${DESTINATION}" ]] || fail 'destination is required'
[[ -x "${ADB}" ]] || fail "adb is missing: ${ADB}"

QEMU="$("${ADB}" -s "${SERIAL}" shell getprop ro.kernel.qemu | tr -d '\r')"
SDK="$("${ADB}" -s "${SERIAL}" shell getprop ro.build.version.sdk | tr -d '\r')"
AVD="$("${ADB}" -s "${SERIAL}" emu avd name | head -n 1 | tr -d '\r')"
EXPECTED_AVD="DailyGram_API_${EXPECTED_API}"
[[ "${QEMU}" == '1' ]] || fail 'target is not a qemu emulator'
[[ "${SDK}" == "${EXPECTED_API}" ]] || fail "API mismatch: ${SDK}"
[[ "${AVD}" == "${EXPECTED_AVD}" ]] || fail "AVD mismatch: ${AVD}"

mkdir -p "$(dirname -- "${DESTINATION}")"
cat >"${DESTINATION}" <<EOF
serial=${SERIAL}
qemu=${QEMU}
sdk=${SDK}
avd=${AVD}
EOF

printf 'M7 API %s emulator identity: GREEN\n' "${EXPECTED_API}"
