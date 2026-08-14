#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
EVIDENCE_ROOT="${1:-${M7_EVIDENCE_DIR:-}}"
SOURCE_COMMIT="${2:-$(git -C "${PROJECT_ROOT}" rev-parse HEAD)}"
INVENTORY_FILE="${PROJECT_ROOT}/tool/m7_evidence_inventory_v1.txt"

fail() {
  printf 'M7 evidence package: %s\n' "$1" >&2
  exit 1
}

[[ -n "${EVIDENCE_ROOT}" ]] || fail 'evidence directory is required'
[[ -d "${EVIDENCE_ROOT}" ]] || fail "evidence directory is missing: ${EVIDENCE_ROOT}"
[[ "${SOURCE_COMMIT}" =~ ^[0-9a-f]{40}$ ]] || fail 'source_commit must be a full Git SHA'
[[ -f "${INVENTORY_FILE}" ]] || fail 'frozen evidence inventory is missing'
command -v python3 >/dev/null || fail 'python3 is required'

EVIDENCE_ROOT="$(cd -- "${EVIDENCE_ROOT}" && pwd)"
HEAD_COMMIT="$(git -C "${PROJECT_ROOT}" rev-parse HEAD)"
[[ "${SOURCE_COMMIT}" == "${HEAD_COMMIT}" ]] ||
  fail 'source_commit must equal the current HEAD'
python3 "${PROJECT_ROOT}/tool/m7_source_drift.py" \
  package "${PROJECT_ROOT}" "${EVIDENCE_ROOT}"

python3 - "${PROJECT_ROOT}" "${EVIDENCE_ROOT}" "${SOURCE_COMMIT}" "${INVENTORY_FILE}" <<'PY'
import hashlib
import json
import sys
from datetime import datetime, timezone
from pathlib import Path

project, root = map(Path, sys.argv[1:3])
source_commit = sys.argv[3]
inventory_file = Path(sys.argv[4])
metadata_path = root / "metadata.json"
manifest_path = root / "sha256.txt"

artifacts = {
    "app_debug": project / "build/app/outputs/flutter-apk/app-debug.apk",
    "app_release": project / "build/app/outputs/flutter-apk/app-release.apk",
    "plugin_debug": project / "build/dailygram_reminder_android/outputs/aar/dailygram_reminder_android-debug.aar",
    "plugin_release": project / "build/dailygram_reminder_android/outputs/aar/dailygram_reminder_android-release.aar",
}
android_test_apk = project / "build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk"
for path in (*artifacts.values(), android_test_apk):
    if not path.is_file():
        raise SystemExit(f"M7 evidence package: required artifact is missing: {path}")

def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()

evidence_files = sorted(
    path.relative_to(root).as_posix()
    for path in root.rglob("*")
    if path.is_file() and path not in {metadata_path, manifest_path}
)
expected_files = inventory_file.read_text().splitlines()
if evidence_files != expected_files:
    missing = sorted(set(expected_files) - set(evidence_files))
    extra = sorted(set(evidence_files) - set(expected_files))
    raise SystemExit(
        f"M7 evidence package: frozen inventory mismatch missing={missing} extra={extra}"
    )

document = {
    "schema_version": "m7-task11-evidence-v1",
    "build_id": root.name,
    "source_commit": source_commit,
    "packaged_at_utc": datetime.now(timezone.utc).isoformat(),
    "android_test_apk_path": android_test_apk.relative_to(project).as_posix(),
    "android_test_apk_size": android_test_apk.stat().st_size,
    "android_test_apk_sha256": digest(android_test_apk),
    "artifacts": {
        name: {
            "path": path.relative_to(project).as_posix(),
            "size": path.stat().st_size,
            "sha256": digest(path),
        }
        for name, path in artifacts.items()
    },
    "evidence_files": evidence_files,
}
metadata_path.write_text(
    json.dumps(document, ensure_ascii=False, indent=2, sort_keys=True) + "\n"
)

manifest_names = [*evidence_files, "metadata.json"]
manifest_path.write_text(
    "".join(f"{digest(root / name)}  {name}\n" for name in manifest_names)
)
PY

printf 'M7 evidence metadata.json and sha256.txt packaged: GREEN\n'
