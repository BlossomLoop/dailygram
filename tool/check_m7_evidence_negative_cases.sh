#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
EVIDENCE_ROOT="${1:-${M7_EVIDENCE_DIR:-}}"
CHECKER="${PROJECT_ROOT}/tool/check_m7_evidence.sh"

fail() {
  printf 'M7 evidence negative cases: %s\n' "$1" >&2
  exit 1
}

[[ -n "${EVIDENCE_ROOT}" ]] || fail 'evidence directory is required'
[[ -d "${EVIDENCE_ROOT}" ]] || fail "evidence directory is missing: ${EVIDENCE_ROOT}"

python3 - "${PROJECT_ROOT}" "${EVIDENCE_ROOT}" "${CHECKER}" <<'PY'
import hashlib
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

project, source, checker = map(Path, sys.argv[1:])

def refresh(root: Path) -> None:
    metadata_path = root / "metadata.json"
    metadata = json.loads(metadata_path.read_text())
    metadata_path.write_text(
        json.dumps(metadata, ensure_ascii=False, indent=2, sort_keys=True) + "\n"
    )
    names = [*metadata["evidence_files"], "metadata.json"]
    (root / "sha256.txt").write_text(
        "".join(
            f"{hashlib.sha256((root / name).read_bytes()).hexdigest()}  {name}\n"
            for name in names
        )
    )

def run_case(name: str, mutate, expected: str) -> None:
    with tempfile.TemporaryDirectory(prefix=f"m7-{name}-") as directory:
        root = Path(directory) / source.name
        shutil.copytree(source, root)
        mutate(root)
        refresh(root)
        result = subprocess.run(
            ["bash", str(checker), str(root)],
            cwd=project,
            capture_output=True,
            text=True,
        )
        output = result.stdout + result.stderr
        if result.returncode == 0 or expected not in output:
            raise SystemExit(
                f"M7 evidence negative cases: {name} did not fail closed: "
                f"status={result.returncode} output={output!r}"
            )

def cleanup_mismatch(root: Path) -> None:
    path = root / "api36/cleanup.txt"
    lines = path.read_text().splitlines()
    updated = []
    replaced = False
    for line in lines:
        if line.startswith("restored_display_density:"):
            updated.append("restored_display_density:tampered")
            replaced = True
        else:
            updated.append(line)
    if not replaced:
        raise SystemExit("M7 evidence negative cases: cleanup density is missing")
    path.write_text("\n".join(updated) + "\n")

def wrong_test_apk(root: Path) -> None:
    metadata = json.loads((root / "metadata.json").read_text())
    metadata["android_test_apk_sha256"] = "0" * 64
    (root / "metadata.json").write_text(json.dumps(metadata))

def missing_fixture(root: Path) -> None:
    name = "api36/fixture-instrumentation.txt"
    (root / name).unlink()
    metadata = json.loads((root / "metadata.json").read_text())
    metadata["evidence_files"].remove(name)
    (root / "metadata.json").write_text(json.dumps(metadata))

def stale_source(root: Path) -> None:
    metadata = json.loads((root / "metadata.json").read_text())
    metadata["source_commit"] = subprocess.run(
        ["git", "-C", str(project), "rev-parse", f"{metadata['source_commit']}^"],
        check=True,
        capture_output=True,
        text=True,
    ).stdout.strip()
    (root / "metadata.json").write_text(json.dumps(metadata))

def impersonated_api28(root: Path) -> None:
    for name in ("plugin-full-result.xml", "app-default-result.xml"):
        shutil.copy2(root / "api36" / name, root / "api28" / name)
    shutil.copy2(root / "api36/device-identity.txt", root / "api28/device-identity.txt")

def run_uncommitted_source_case() -> None:
    probe = project / "lib/.m7-evidence-uncommitted-probe"
    if probe.exists():
        raise SystemExit("M7 evidence negative cases: uncommitted probe already exists")
    probe.write_text("probe\n")
    try:
        result = subprocess.run(
            ["bash", str(checker), str(source)],
            cwd=project,
            capture_output=True,
            text=True,
        )
    finally:
        probe.unlink(missing_ok=True)
    output = result.stdout + result.stderr
    if result.returncode == 0 or "uncommitted build input drifted" not in output:
        raise SystemExit(
            "M7 evidence negative cases: uncommitted source did not fail closed: "
            f"status={result.returncode} output={output!r}"
        )

def run_staged_rename_case() -> None:
    source_path = project / "lib/app/app.dart"
    destination = project / "docs/evidence/m7/.m7-rename-probe.dart"
    if destination.exists():
        raise SystemExit("M7 evidence negative cases: rename probe already exists")
    subprocess.run(
        ["git", "-C", str(project), "mv", str(source_path), str(destination)],
        check=True,
    )
    try:
        result = subprocess.run(
            ["bash", str(checker), str(source)],
            cwd=project,
            capture_output=True,
            text=True,
        )
    finally:
        subprocess.run(
            ["git", "-C", str(project), "mv", str(destination), str(source_path)],
            check=True,
        )
    output = result.stdout + result.stderr
    if result.returncode == 0 or "uncommitted build input drifted" not in output:
        raise SystemExit(
            "M7 evidence negative cases: staged rename did not fail closed: "
            f"status={result.returncode} output={output!r}"
        )
    for arguments in (
        ["diff", "--quiet", "--", "lib/app/app.dart"],
        ["diff", "--cached", "--quiet", "--", "lib/app/app.dart"],
    ):
        if subprocess.run(["git", "-C", str(project), *arguments]).returncode != 0:
            raise SystemExit("M7 evidence negative cases: staged rename was not restored")

run_case("cleanup", cleanup_mismatch, "cleanup configuration was not restored")
run_case("test-apk", wrong_test_apk, "android test APK hash mismatch")
run_case("inventory", missing_fixture, "frozen evidence inventory")
run_case("source", stale_source, "build input changed after source_commit")
run_case("api-identity", impersonated_api28, "instrumentation device mismatch")
run_uncommitted_source_case()
run_staged_rename_case()
PY

printf 'M7 evidence fail-closed negative cases: GREEN\n'
