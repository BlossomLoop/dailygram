#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
API36_ROOT="${1:-${M6_API36_EVIDENCE_DIR:-}}"
API28_ROOT="${2:-${M6_API28_EVIDENCE_DIR:-}}"

fail() {
  printf 'M6 Task9 evidence: %s\n' "$1" >&2
  exit 1
}

[[ -n "${API36_ROOT}" ]] || fail 'API 36 evidence directory is required'
[[ -n "${API28_ROOT}" ]] || fail 'API 28 evidence directory is required'
[[ -d "${API36_ROOT}" ]] || fail "API 36 evidence directory is missing: ${API36_ROOT}"
[[ -d "${API28_ROOT}" ]] || fail "API 28 evidence directory is missing: ${API28_ROOT}"
command -v python3 >/dev/null || fail 'required evidence parser is missing: python3'

API36_ROOT="$(cd -- "${API36_ROOT}" && pwd)"
API28_ROOT="$(cd -- "${API28_ROOT}" && pwd)"

python3 - "${PROJECT_ROOT}" "${API36_ROOT}" "${API28_ROOT}" <<'PY'
import hashlib
import json
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

project, api36_root, api28_root = map(Path, sys.argv[1:])


def fail(message: str) -> None:
    raise SystemExit(f"M6 Task9 evidence: {message}")


def read(root: Path, name: str, *, allow_empty: bool = False) -> bytes:
    path = root / name
    if not path.is_file():
        fail(f"required evidence is missing: {path}")
    data = path.read_bytes()
    if not data and not allow_empty:
        fail(f"required evidence is empty: {path}")
    return data


def check_xml(root: Path, name: str, expected: int) -> None:
    suite = ET.fromstring(read(root, name))
    actual = {key: int(suite.attrib.get(key, -1)) for key in (
        "tests", "failures", "errors", "skipped"
    )}
    if actual != {"tests": expected, "failures": 0, "errors": 0, "skipped": 0}:
        fail(f"instrumentation result mismatch: {name}: {actual}")


def load_metadata(root: Path, schema: str, build_id: str, api: int) -> dict:
    document = json.loads(read(root, "evidence-metadata.json"))
    if document.get("schema_version") != schema:
        fail(f"metadata schema mismatch: {root}")
    if document.get("build_id") != build_id:
        fail(f"metadata build id mismatch: {root}")
    device = document.get("device", {})
    if device.get("serial") != "emulator-5554" or device.get("api") != api:
        fail(f"metadata device mismatch: {root}")
    if document.get(f"api{api}_status") != "GREEN":
        fail(f"API {api} status is not GREEN")
    return document


def check_checksum_closure(root: Path, metadata: dict) -> None:
    manifest = read(root, "evidence-sha256.txt").decode()
    entries: dict[str, str] = {}
    for line in manifest.splitlines():
        match = re.fullmatch(r"([0-9a-f]{64})  ([^\n]+)", line)
        if not match:
            fail(f"invalid checksum line in {root}: {line!r}")
        digest, name = match.groups()
        relative = Path(name)
        if relative.is_absolute() or ".." in relative.parts or name == "evidence-sha256.txt":
            fail(f"unsafe checksum path in {root}: {name}")
        if name in entries:
            fail(f"duplicate checksum path in {root}: {name}")
        entries[name] = digest
    expected = set(metadata.get("evidence_files", [])) | {"evidence-metadata.json"}
    if set(entries) != expected:
        fail(f"checksum closure mismatch in {root}")
    for name, expected_digest in entries.items():
        actual = hashlib.sha256(read(root, name, allow_empty=True)).hexdigest()
        if actual != expected_digest:
            fail(f"checksum mismatch in {root}: {name}")


def check_artifact_manifest(document: dict) -> None:
    if document.get("schema_version") != "m6-task10-final-artifacts-v1":
        fail("final artifact metadata schema mismatch")
    if document.get("source_commit") != "2db985608c9ea812c3601f7e4a65c8c41a50642f":
        fail("final artifact source commit mismatch")
    if document.get("quality_gate") != {
        "status": "GREEN",
        "flutter_tests": 1052,
        "flutter_analyze_issues": 0,
        "plugin_analyze_issues": 0,
    }:
        fail("final quality gate metadata mismatch")
    artifacts = document.get("artifacts", {})
    if set(artifacts) != {"app_debug", "app_release", "plugin_debug", "plugin_release"}:
        fail("final artifact inventory mismatch")
    for name, artifact in artifacts.items():
        path = project / artifact.get("path", "")
        if not path.is_file():
            fail(f"final artifact is missing: {name}")
        data = path.read_bytes()
        if len(data) != artifact.get("size"):
            fail(f"final artifact size mismatch: {name}")
        if hashlib.sha256(data).hexdigest() != artifact.get("sha256"):
            fail(f"final artifact hash mismatch: {name}")


api28 = load_metadata(
    api28_root,
    "m6-task9-api28-evidence-v1",
    "20260813T172019-m6-api28-v1",
    28,
)
if api28.get("device", {}).get("avd") != "DailyGram_API_28":
    fail("API 28 AVD mismatch")
if api28.get("test_counts") != {"plugin": 180, "app_default": 13, "fixture": 1}:
    fail("API 28 test counts mismatch")
check_xml(api28_root, "plugin-full-result.xml", 180)
check_xml(api28_root, "app-default-final-result.xml", 13)
check_xml(api28_root, "anniversary-fixture-result.xml", 1)
fixture28 = read(api28_root, "anniversary-fixture-result.textproto").decode()
if 'key: "dailygram_anniversary_id"' not in fixture28 or 'value: "fixture-anniversary"' not in fixture28:
    fail("API 28 fixture identity is missing")
cold28 = read(api28_root, "anniversary-cold-ui.xml")
hot28 = read(api28_root, "anniversary-hot-ui.xml")
if hashlib.sha256(cold28).digest() != hashlib.sha256(hot28).digest():
    fail("API 28 cold/hot anniversary UI drifted")
for token in ('content-desc="Fixture anniversary"', 'content-desc="农历 · 每年"'):
    if token not in cold28.decode():
        fail(f"API 28 anniversary UI token is missing: {token}")
check_checksum_closure(api28_root, api28)

api36 = load_metadata(
    api36_root,
    "m6-task9-api36-evidence-v1",
    "20260813T203000-m6-api36-v1",
    36,
)
if api36.get("device", {}).get("avd") != "DailyGram_API_36":
    fail("API 36 AVD mismatch")
if api36.get("test_counts") != {
    "plugin": 180,
    "app_default": 13,
    "fixture": 1,
    "visual_semantics": 5,
    "flutter_full": 1035,
}:
    fail("API 36 test counts mismatch")
check_xml(api36_root, "plugin-full-result.xml", 180)
check_xml(api36_root, "app-default-result.xml", 13)
visual = read(api36_root, "anniversary-visual-semantics-stdout.txt").decode()
if "+5: All tests passed!" not in visual:
    fail("anniversary 2x/narrow/night semantics evidence is not GREEN")
system_cases = read(api36_root, "anniversary-system-recovery-cases.txt").decode().splitlines()
if len(system_cases) != 3 or any("status=passed" not in line for line in system_cases):
    fail("anniversary BOOT/timezone/notification cases are incomplete")

cold36 = read(api36_root, "anniversary-cold-ui.xml")
hot36 = read(api36_root, "anniversary-hot-ui.xml")
if hashlib.sha256(cold36).digest() != hashlib.sha256(hot36).digest():
    fail("API 36 cold/hot anniversary UI drifted")
if 'content-desc="Fixture anniversary"' not in cold36.decode():
    fail("API 36 anniversary detail is missing")
before_kill = read(api36_root, "habit-control-before-kill-ui.xml").decode()
restored = read(api36_root, "restored-ui.xml").decode()
if 'content-desc="习惯详情"' not in before_kill or 'content-desc="Fixture habit"' not in before_kill:
    fail("pre-kill habit control UI is missing")
if 'content-desc="今天"' not in restored or 'content-desc="编辑"' in restored:
    fail("Recents restore replayed the anniversary detail")
process = api36.get("process_restore", {})
if process != {"task_id": 132, "cold_pid": 4374, "restored_pid": 4638}:
    fail("process restore identity mismatch")
logcat = read(api36_root, "cold-process-logcat.txt").decode(errors="replace")
if not re.search(r"Killing 4374:com\.dailygram\.app.*kill background", logcat):
    fail("ActivityManager kill evidence is missing")
activities = read(api36_root, "restored-activities.txt").decode(errors="replace")
if "#132" not in activities or "com.dailygram.app/.MainActivity" not in activities:
    fail("restored task evidence is missing")
cleanup = read(api36_root, "cleanup.txt").decode().splitlines()
if cleanup != ["test_package_path:", "app_package_path:", "m6_sdcard_files:"]:
    fail("API 36 cleanup evidence is not empty")

quality = read(api36_root, "quality-gate-final-stdout.txt").decode(errors="replace")
if "+1035: All tests passed!" not in quality or "No issues found!" not in quality:
    fail("fresh Flutter full/analyze evidence is missing")
if "BUILD SUCCESSFUL" not in quality:
    fail("fresh Android artifact build evidence is missing")

artifacts = api36.get("artifacts", {})
if set(artifacts) != {"app_debug", "app_release", "plugin_debug", "plugin_release"}:
    fail("artifact metadata inventory mismatch")
for name, artifact in artifacts.items():
    if not isinstance(artifact.get("size"), int) or artifact["size"] <= 0:
        fail(f"captured artifact size is invalid: {name}")
    if not re.fullmatch(r"[0-9a-f]{64}", artifact.get("sha256", "")):
        fail(f"captured artifact hash is invalid: {name}")
check_checksum_closure(api36_root, api36)

final_artifacts = json.loads(read(
    project / "docs/evidence",
    "m6-task10-final-artifacts.json",
))
check_artifact_manifest(final_artifacts)

for matrix, build_id in (
    (project / "docs/evidence/m6-api28-anniversary-matrix.md", api28["build_id"]),
    (project / "docs/evidence/m6-api36-anniversary-matrix.md", api36["build_id"]),
):
    text = matrix.read_text()
    if "**GREEN**" not in text or build_id not in text:
        fail(f"matrix status/build id mismatch: {matrix}")
PY

printf 'M6 Task9 evidence schema and hashes: GREEN\n'
