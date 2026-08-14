#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
EVIDENCE_ROOT="${1:-${M7_EVIDENCE_DIR:-}}"
INVENTORY_FILE="${PROJECT_ROOT}/tool/m7_evidence_inventory_v1.txt"

fail() {
  printf 'M7 evidence: %s\n' "$1" >&2
  exit 1
}

[[ -n "${EVIDENCE_ROOT}" ]] || fail 'evidence directory is required'
[[ -d "${EVIDENCE_ROOT}" ]] || fail "evidence directory is missing: ${EVIDENCE_ROOT}"
[[ -f "${INVENTORY_FILE}" ]] || fail 'frozen evidence inventory is missing'
command -v python3 >/dev/null || fail 'python3 is required'
EVIDENCE_ROOT="$(cd -- "${EVIDENCE_ROOT}" && pwd)"

python3 - "${PROJECT_ROOT}" "${EVIDENCE_ROOT}" "${INVENTORY_FILE}" <<'PY'
import hashlib
import json
import re
import subprocess
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

project, root = map(Path, sys.argv[1:3])
inventory_file = Path(sys.argv[3])

def fail(message: str) -> None:
    raise SystemExit(f"M7 evidence: {message}")

def read(name: str, *, allow_empty: bool = False) -> bytes:
    path = root / name
    if not path.is_file():
        fail(f"required evidence is missing: {name}")
    data = path.read_bytes()
    if not data and not allow_empty:
        fail(f"required evidence is empty: {name}")
    return data

metadata = json.loads(read("metadata.json"))
if metadata.get("schema_version") != "m7-task11-evidence-v1":
    fail("metadata schema mismatch")
if metadata.get("build_id") != root.name:
    fail("metadata build id mismatch")
source_commit = metadata.get("source_commit", "")
if not re.fullmatch(r"[0-9a-f]{40}", source_commit):
    fail("source_commit is invalid")
subprocess.run(
    [
        sys.executable,
        str(project / "tool/m7_source_drift.py"),
        "check",
        str(project),
        source_commit,
    ],
    check=True,
)
if not re.fullmatch(r"[0-9a-f]{64}", metadata.get("android_test_apk_sha256", "")):
    fail("android_test_apk_sha256 is invalid")
expected_android_test_path = "build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk"
if metadata.get("android_test_apk_path") != expected_android_test_path:
    fail("android test APK path mismatch")
android_test_apk = project / expected_android_test_path
if not android_test_apk.is_file():
    fail("android test APK is missing")
android_test_data = android_test_apk.read_bytes()
if len(android_test_data) != metadata.get("android_test_apk_size"):
    fail("android test APK size mismatch")
if hashlib.sha256(android_test_data).hexdigest() != metadata["android_test_apk_sha256"]:
    fail("android test APK hash mismatch")

manifest_entries: dict[str, str] = {}
for line in read("sha256.txt").decode().splitlines():
    match = re.fullmatch(r"([0-9a-f]{64})  ([^\n]+)", line)
    if not match:
        fail(f"invalid sha256.txt line: {line!r}")
    digest, name = match.groups()
    relative = Path(name)
    if relative.is_absolute() or ".." in relative.parts or name == "sha256.txt":
        fail(f"unsafe manifest path: {name}")
    if name in manifest_entries:
        fail(f"duplicate manifest path: {name}")
    manifest_entries[name] = digest
expected_files = set(metadata.get("evidence_files", [])) | {"metadata.json"}
frozen_files = inventory_file.read_text().splitlines()
if metadata.get("evidence_files") != frozen_files:
    fail("metadata does not match the frozen evidence inventory")
actual_files = {
    path.relative_to(root).as_posix()
    for path in root.rglob("*")
    if path.is_file() and path.name != "sha256.txt"
}
if set(manifest_entries) != expected_files or actual_files != expected_files:
    fail("evidence inventory is not closed")
for name, expected in manifest_entries.items():
    if hashlib.sha256(read(name, allow_empty=True)).hexdigest() != expected:
        fail(f"checksum mismatch: {name}")

def check_xml(name: str, expected_tests: int, expected_avd: str, expected_release: int) -> None:
    suite = ET.fromstring(read(name))
    actual = {
        key: int(suite.attrib.get(key, -1))
        for key in ("tests", "failures", "errors", "skipped")
    }
    expected = {"tests": expected_tests, "failures": 0, "errors": 0, "skipped": 0}
    if actual != expected:
        fail(f"instrumentation result mismatch: {name}: {actual}")
    device_values = [
        node.attrib.get("value", "")
        for node in suite.findall("./properties/property")
        if node.attrib.get("name") == "device"
    ]
    expected_device = f"{expected_avd}(AVD) - {expected_release}"
    if device_values != [expected_device]:
        fail(f"instrumentation device mismatch: {name}: {device_values}")

check_xml("api28/plugin-full-result.xml", 180, "DailyGram_API_28", 9)
check_xml("api28/app-default-result.xml", 16, "DailyGram_API_28", 9)
check_xml("api36/plugin-full-result.xml", 180, "DailyGram_API_36", 16)
check_xml("api36/app-default-result.xml", 16, "DailyGram_API_36", 16)

def check_device_identity(name: str, expected_api: int) -> None:
    values = dict(line.split("=", 1) for line in read(name).decode().splitlines())
    serial = values.pop("serial", "")
    if not re.fullmatch(r"emulator-[0-9]+", serial):
        fail(f"device serial is invalid: {name}: {serial}")
    expected = {
        "qemu": "1",
        "sdk": str(expected_api),
        "avd": f"DailyGram_API_{expected_api}",
    }
    if values != expected:
        fail(f"device identity mismatch: {name}: {values}")

check_device_identity("api28/device-identity.txt", 28)
check_device_identity("api36/device-identity.txt", 36)
for fixture_name in (
    "api28/fixture-instrumentation.txt",
    "api36/fixture-instrumentation.txt",
):
    if "OK (1 test)" not in read(fixture_name).decode(errors="replace"):
        fail(f"fixture instrumentation is not GREEN: {fixture_name}")

configuration = read("api36/visual/configuration.txt").decode().splitlines()
expected_configuration = [
    "scenario=calendar-day font_scale=1.0 night_mode=no display_size=1080x2400 display_density=420 logical_width_dp=411",
    "scenario=calendar-night font_scale=1.0 night_mode=yes display_size=1080x2400 display_density=420 logical_width_dp=411",
    "scenario=statistics-font2 font_scale=2.0 night_mode=no display_size=1080x2400 display_density=420 logical_width_dp=411",
    "scenario=statistics-detail-240dp font_scale=1.0 night_mode=no display_size=630x1400 display_density=420 logical_width_dp=240",
]
if configuration != expected_configuration:
    fail("visual configuration readback mismatch")

cleanup = read("api36/cleanup.txt").decode().splitlines()
if cleanup[:5] != ["cleanup_status:GREEN", "test_package_path:", "", "app_package_path:", ""]:
    fail("cleanup package paths are not empty")
cleanup_values = dict(line.split(":", 1) for line in cleanup[5:] if ":" in line)
for name in ("font_scale", "night_mode", "display_size", "display_density"):
    original = cleanup_values.get(f"original_{name}")
    restored = cleanup_values.get(f"restored_{name}")
    if original is None or restored is None or original != restored:
        fail(f"cleanup configuration was not restored: {name}")
acceptance_stdout = read("api36/m7-visual-process-stdout.txt").decode(errors="replace")
green_line = "M7 calendar/statistics API36 visual and process acceptance: GREEN"
if acceptance_stdout.count(green_line) != 1:
    fail("acceptance GREEN result is missing or duplicated")
if "cleanup verification failed" in acceptance_stdout or "unexpected command failure" in acceptance_stdout:
    fail("acceptance stdout contains a failure")

identity = dict(
    line.split("=", 1)
    for line in read("api36/process-recovery/identity.txt").decode().splitlines()
)
if not identity.get("task_id", "").isdigit():
    fail("process task id is invalid")
if not identity.get("before_pid", "").isdigit() or not identity.get("restored_pid", "").isdigit():
    fail("process PID evidence is invalid")
if identity["before_pid"] == identity["restored_pid"]:
    fail("process was not recreated")
if identity.get("period") != "month" or identity.get("achieved_points") != "3":
    fail("restored statistics identity mismatch")
if read("api36/process-recovery/pid-empty-samples.txt").decode().splitlines() != [
    "sample_1=empty", "sample_2=empty", "sample_3=empty"
]:
    fail("PID empty samples are incomplete")

for name in (
    "api36/visual/calendar-day.png",
    "api36/visual/calendar-night.png",
    "api36/visual/statistics-font2.png",
    "api36/visual/statistics-detail-240dp.png",
    "api36/process-recovery/before-kill.xml",
    "api36/process-recovery/restored.xml",
    "api36/process-recovery/after-back.xml",
):
    read(name)
if hashlib.sha256(read("api36/visual/calendar-day.png")).digest() == hashlib.sha256(
    read("api36/visual/calendar-night.png")
).digest():
    fail("day and night screenshots are identical")
if "趋势图，31 个数据点，3 个已达标" not in read(
    "api36/process-recovery/restored.xml"
).decode():
    fail("restored month projection is missing")
if "完成率" not in read("api36/process-recovery/after-back.xml").decode():
    fail("single Back did not reach statistics overview")
logcat = read("api36/process-recovery/logcat.txt").decode(errors="replace")
if not re.search(
    rf"Killing {re.escape(identity['before_pid'])}:com\.dailygram\.app.*kill background",
    logcat,
):
    fail("ActivityManager kill evidence is missing")
activities = read("api36/process-recovery/restored-activities.txt").decode(errors="replace")
if f"#{identity['task_id']}" not in activities or "com.dailygram.app/.MainActivity" not in activities:
    fail("restored task identity is missing")

artifact_paths = {
    "app_debug": "build/app/outputs/flutter-apk/app-debug.apk",
    "app_release": "build/app/outputs/flutter-apk/app-release.apk",
    "plugin_debug": "build/dailygram_reminder_android/outputs/aar/dailygram_reminder_android-debug.aar",
    "plugin_release": "build/dailygram_reminder_android/outputs/aar/dailygram_reminder_android-release.aar",
}
for name, expected_path in artifact_paths.items():
    artifact = metadata.get("artifacts", {}).get(name, {})
    if artifact.get("path") != expected_path:
        fail(f"artifact path mismatch: {name}")
    path = project / expected_path
    if not path.is_file():
        fail(f"artifact is missing: {name}")
    data = path.read_bytes()
    if len(data) != artifact.get("size"):
        fail(f"artifact size mismatch: {name}")
    if hashlib.sha256(data).hexdigest() != artifact.get("sha256"):
        fail(f"artifact hash mismatch: {name}")
if set(metadata.get("artifacts", {})) != set(artifact_paths):
    fail("artifact inventory mismatch")

full = read("flutter-full-stdout.txt").decode(errors="replace")
analyze = read("flutter-analyze-stdout.txt").decode(errors="replace")
quality = read("quality-gate-final-stdout.txt").decode(errors="replace")
if "All tests passed!" not in full or "No issues found!" not in analyze:
    fail("fresh Flutter verification is missing")
if "All tests passed!" not in quality or "BUILD SUCCESSFUL" not in quality:
    fail("fresh quality gate evidence is missing")
PY

printf 'M7 evidence schema and hashes: GREEN\n'
