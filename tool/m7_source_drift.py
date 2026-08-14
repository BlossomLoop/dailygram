#!/usr/bin/env python3
from __future__ import annotations

import subprocess
import sys
from pathlib import Path


ALLOWED_DOCS = {
    "README.md",
    "docs/ARCHITECTURE.md",
    "docs/DATA_MODEL.md",
    "docs/DELIVERY_STATUS.md",
    "docs/IMPLEMENTATION_PLAN.md",
    "docs/PAGES.md",
    "docs/REQUIREMENTS_TRACEABILITY.md",
    "docs/TOOLCHAIN.md",
    "docs/superpowers/plans/2026-08-14-m7-calendar-statistics.md",
}


def fail(message: str) -> None:
    raise SystemExit(f"M7 source drift: {message}")


def run_git(project: Path, *arguments: str) -> bytes:
    return subprocess.run(
        ["git", "-C", str(project), *arguments],
        check=True,
        capture_output=True,
    ).stdout


def parse_porcelain_paths(data: bytes) -> list[str]:
    fields = data.split(b"\0")
    paths: list[str] = []
    index = 0
    while index < len(fields) and fields[index]:
        record = fields[index].decode()
        if len(record) < 4 or record[2] != " ":
            fail(f"invalid porcelain record: {record!r}")
        status = record[:2]
        paths.append(record[3:])
        index += 1
        if "R" in status or "C" in status:
            if index >= len(fields) or not fields[index]:
                fail("rename/copy source path is missing")
            paths.append(fields[index].decode())
            index += 1
    return paths


def parse_name_status_paths(data: bytes) -> list[str]:
    fields = data.split(b"\0")
    paths: list[str] = []
    index = 0
    while index < len(fields) and fields[index]:
        status = fields[index].decode()
        index += 1
        count = 2 if status.startswith(("R", "C")) else 1
        for _ in range(count):
            if index >= len(fields) or not fields[index]:
                fail(f"path is missing for committed status: {status}")
            paths.append(fields[index].decode())
            index += 1
    return paths


def is_document_path(path: str) -> bool:
    return path in ALLOWED_DOCS or path.startswith("docs/evidence/m7/")


def check_package(project: Path, evidence: Path) -> None:
    try:
        evidence_relative = evidence.relative_to(project).as_posix()
    except ValueError:
        fail("evidence directory must be inside the project")
    for path in parse_porcelain_paths(
        run_git(project, "status", "--porcelain=v1", "-z", "--untracked-files=all")
    ):
        if path == evidence_relative or path.startswith(evidence_relative + "/"):
            continue
        fail(f"source tree is dirty outside evidence: {path}")


def check_evidence(project: Path, source_commit: str) -> None:
    ancestor = subprocess.run(
        ["git", "-C", str(project), "merge-base", "--is-ancestor", source_commit, "HEAD"],
        check=False,
    )
    if ancestor.returncode != 0:
        fail("source_commit is not an ancestor of HEAD")
    committed = parse_name_status_paths(
        run_git(
            project,
            "diff",
            "--name-status",
            "-z",
            "--find-renames",
            f"{source_commit}..HEAD",
        )
    )
    for path in committed:
        if not is_document_path(path):
            fail(f"build input changed after source_commit: {path}")
    dirty = parse_porcelain_paths(
        run_git(project, "status", "--porcelain=v1", "-z", "--untracked-files=all")
    )
    for path in dirty:
        if not is_document_path(path):
            fail(f"uncommitted build input drifted after source_commit: {path}")


def main() -> None:
    if len(sys.argv) < 4:
        fail("usage: m7_source_drift.py package PROJECT EVIDENCE | check PROJECT SHA")
    mode = sys.argv[1]
    project = Path(sys.argv[2]).resolve()
    if mode == "package":
        check_package(project, Path(sys.argv[3]).resolve())
    elif mode == "check":
        check_evidence(project, sys.argv[3])
    else:
        fail(f"unknown mode: {mode}")


if __name__ == "__main__":
    main()
