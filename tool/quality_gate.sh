#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
cd "${PROJECT_ROOT}"

fail() {
  printf 'quality gate: %s\n' "$1" >&2
  exit 1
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
if grep -Fq 'android.permission.INTERNET' "${MAIN_MANIFEST}"; then
  fail "Main Android manifest must not declare android.permission.INTERNET"
fi

"${FLUTTER_BIN}" gen-l10n
"${DART_BIN}" format --output=none --set-exit-if-changed "lib" "test"
"${FLUTTER_BIN}" analyze --no-pub
"${FLUTTER_BIN}" test --no-pub
"${FLUTTER_BIN}" build apk --debug --no-pub
