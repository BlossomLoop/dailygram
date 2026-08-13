#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
EVIDENCE_ROOT="${1:-${M5_EVIDENCE_DIR:-}}"
API28_EVIDENCE_ROOT="${2:-${M5_API28_EVIDENCE_DIR:-}}"

fail() {
  printf 'M5 Task7 evidence: %s\n' "$1" >&2
  exit 1
}

[[ -n "${EVIDENCE_ROOT}" ]] || fail 'evidence directory argument is required'
[[ -d "${EVIDENCE_ROOT}" ]] || fail "evidence directory is missing: ${EVIDENCE_ROOT}"
EVIDENCE_ROOT="$(cd -- "${EVIDENCE_ROOT}" && pwd)"

require_nonempty() {
  [[ -s "${EVIDENCE_ROOT}/$1" ]] || fail "required evidence is missing or empty: $1"
}

check_result_xml() {
  local file="$1"
  local expected_tests="$2"
  local root="${3:-${EVIDENCE_ROOT}}"
  [[ -s "${root}/${file}" ]] || fail "required evidence is missing or empty: ${file}"
  perl -0777 -e '
    use strict;
    use warnings;
    my ($path, $expected) = @ARGV;
    open my $handle, "<", $path or die "Unable to read $path: $!";
    local $/;
    my $xml = <$handle>;
    exit 1 unless $xml =~ /<testsuite\b[^>]*\btests="\Q$expected\E"/s;
    exit 1 unless $xml =~ /<testsuite\b[^>]*\bfailures="0"/s;
    exit 1 unless $xml =~ /<testsuite\b[^>]*\berrors="0"/s;
    exit 1 unless $xml =~ /<testsuite\b[^>]*\bskipped="0"/s;
  ' "${root}/${file}" "${expected_tests}" ||
    fail "instrumentation result mismatch: ${file}"
}

require_nonempty 'evidence-metadata.json'
perl -MJSON::PP -0777 -e '
  use strict;
  use warnings;
  my $document = decode_json(<>);
  exit 1 unless $document->{schema_version} eq "m5-task7-evidence-v1";
  exit 1 unless $document->{build_id} eq "20260811T151800-api36-cache-v1";
  exit 1 unless $document->{device}->{serial} eq "emulator-5554";
  exit 1 unless $document->{device}->{api} == 36;
  exit 1 unless $document->{api36_status} eq "GREEN";
  exit 1 unless $document->{api28_status} eq "BLOCKED";
  exit 1 unless $document->{test_counts}->{app} == 10;
  exit 1 unless $document->{test_counts}->{plugin} == 176;
' "${EVIDENCE_ROOT}/evidence-metadata.json" || fail 'metadata schema mismatch'

check_result_xml 'app-full-final-result.xml' 10
check_result_xml 'plugin-full-final-result.xml' 176

for file in \
  performance-default-focused.txt \
  performance-explicit-focused.txt \
  performance-explicit-focused-logcat.txt \
  widget-performance-api36-baseline.json \
  alarm-default-focused.txt \
  alarm-explicit-focused.txt \
  alarm-explicit-focused-logcat.txt \
  alarm-after-cleanup-dumpsys.txt \
  quality-gate-final-stdout.txt; do
  require_nonempty "${file}"
done

grep -Fq 'OK (2 tests)' "${EVIDENCE_ROOT}/performance-default-focused.txt" ||
  fail 'performance default focused result is not GREEN'
grep -Fq 'OK (2 tests)' "${EVIDENCE_ROOT}/performance-explicit-focused.txt" ||
  fail 'performance explicit focused result is not GREEN'
perl -ne '
  if (/WIDGET_PERF mode=verify run=([1-3])\/3 api=36 habits=(0|1|50|51|500) widgets=(1|10|50) queries=([0-9]+)/) {
    my ($run, $habits, $widgets, $queries) = ($1, $2, $3, $4);
    my $expected = $habits == 0 ? 3 : 8;
    exit 2 unless $queries == $expected;
    my $key = "$run:$habits:$widgets";
    exit 3 if $seen{$key}++;
    $count++;
  }
  END {
    exit 4 unless $count == 45;
    for my $run (1 .. 3) {
      for my $habits (0, 1, 50, 51, 500) {
        for my $widgets (1, 10, 50) {
          exit 5 unless $seen{"$run:$habits:$widgets"} == 1;
        }
      }
    }
  }
' "${EVIDENCE_ROOT}/performance-explicit-focused-logcat.txt" ||
  fail 'performance evidence is not the exact 3 x 5 x 3 matrix with SQL 3/8'

grep -Fq 'OK (1 test)' "${EVIDENCE_ROOT}/alarm-default-focused.txt" ||
  fail 'alarm default focused result is not GREEN'
grep -Fq 'OK (1 test)' "${EVIDENCE_ROOT}/alarm-explicit-focused.txt" ||
  fail 'alarm explicit focused result is not GREEN'
grep -Fq 'ALARM_BOUND iterations=1000 matching_lines=1' \
  "${EVIDENCE_ROOT}/alarm-explicit-focused-logcat.txt" ||
  fail 'bounded 1,000 alarm schedule evidence is missing'
if grep -Fq 'dailygram://reminder-alarm/dg1' \
  "${EVIDENCE_ROOT}/alarm-after-cleanup-dumpsys.txt"; then
  fail 'bounded alarm identity remains after cleanup'
fi

grep -Fq 'OK (2 tests)' "${EVIDENCE_ROOT}/visual/default-focused.txt" ||
  fail 'visual default focused result is not GREEN'
grep -Fq 'OK (1 test)' "${EVIDENCE_ROOT}/visual/fixture-instrumentation.txt" ||
  fail 'visual explicit fixture result is not GREEN'
for scenario in \
  today-day-large \
  today-night-large \
  today-font2-medium \
  single-narrow; do
  require_nonempty "visual/${scenario}.png"
  require_nonempty "visual/${scenario}.xml"
done
[[ ! -s "${EVIDENCE_ROOT}/visual/cleanup-pm-path.txt" ]] ||
  fail 'visual test APK remained installed after cleanup'

for file in \
  cold-process/identity-before-kill.txt \
  cold-process/identity-after-restore.txt \
  cold-process/pid-empty-samples.txt \
  cold-process/pre-home-today-ui.xml \
  cold-process/restored-ui.xml \
  cold-process/after-kill-logcat.txt; do
  require_nonempty "${file}"
done
[[ -f "${EVIDENCE_ROOT}/cold-process/am-kill.txt" ]] ||
  fail 'am kill command result file is missing'
before_task="$(sed -n 's/^task_id=//p' \
  "${EVIDENCE_ROOT}/cold-process/identity-before-kill.txt")"
after_task="$(sed -n 's/^restored_task_id=//p' \
  "${EVIDENCE_ROOT}/cold-process/identity-after-restore.txt")"
cold_pid="$(sed -n 's/^cold_pid=//p' \
  "${EVIDENCE_ROOT}/cold-process/identity-after-restore.txt")"
restored_pid="$(sed -n 's/^restored_pid=//p' \
  "${EVIDENCE_ROOT}/cold-process/identity-after-restore.txt")"
[[ -n "${before_task}" && "${before_task}" == "${after_task}" ]] ||
  fail 'cold restore did not preserve the task id'
[[ -n "${cold_pid}" && -n "${restored_pid}" && "${cold_pid}" != "${restored_pid}" ]] ||
  fail 'cold restore did not produce a new process id'
[[ "$(grep -Ec '^sample=[123] pid=$' \
  "${EVIDENCE_ROOT}/cold-process/pid-empty-samples.txt")" == 3 ]] ||
  fail 'cold process was not absent in all three kill samples'
grep -Eq 'Killing [0-9]+:com\.dailygram\.app.*kill background' \
  "${EVIDENCE_ROOT}/cold-process/after-kill-logcat.txt" ||
  fail 'am kill background evidence is missing'
grep -Fq 'content-desc="今天"' "${EVIDENCE_ROOT}/cold-process/pre-home-today-ui.xml" ||
  fail 'Today UI is missing before process death'
grep -Fq 'content-desc="今天"' "${EVIDENCE_ROOT}/cold-process/restored-ui.xml" ||
  fail 'Today UI is missing after Recents restore'
if grep -Fq '习惯详情' "${EVIDENCE_ROOT}/cold-process/restored-ui.xml"; then
  fail 'stale Single widget navigation was consumed again after restore'
fi

grep -Fq '+984: All tests passed!' "${EVIDENCE_ROOT}/quality-gate-final-stdout.txt" ||
  fail 'Flutter full-suite evidence is missing'
grep -Fq 'No issues found!' "${EVIDENCE_ROOT}/quality-gate-final-stdout.txt" ||
  fail 'static-analysis evidence is missing'
grep -Fq 'BUILD SUCCESSFUL' "${EVIDENCE_ROOT}/quality-gate-final-stdout.txt" ||
  fail 'Android artifact build evidence is missing'

artifact_inventory="$(
  perl -MJSON::PP -0777 -e '
    my $document = decode_json(<>);
    my @expected = qw(app_debug app_release plugin_debug plugin_release);
    my @actual = sort keys %{$document->{artifacts} // {}};
    exit 1 unless join("\n", sort @expected) eq join("\n", @actual);
    for my $name (@expected) {
      my $artifact = $document->{artifacts}->{$name};
      exit 2 unless defined $artifact->{path};
      exit 2 unless defined $artifact->{size};
      exit 2 unless defined $artifact->{sha256};
      print join("\t", $name, @{$artifact}{qw(path size sha256)}), "\n";
    }
  ' "${EVIDENCE_ROOT}/evidence-metadata.json"
)" || fail 'artifact metadata schema mismatch'
[[ "$(printf '%s\n' "${artifact_inventory}" | grep -c .)" == 4 ]] ||
  fail 'artifact metadata must contain exactly four entries'

while IFS=$'\t' read -r artifact_name artifact_path artifact_size artifact_hash; do
  [[ -n "${artifact_name}" ]] || fail 'artifact name is missing'
  [[ -n "${artifact_path}" && -n "${artifact_size}" && -n "${artifact_hash}" ]] ||
    fail 'artifact metadata is incomplete'
  artifact_file="${PROJECT_ROOT}/${artifact_path}"
  [[ -f "${artifact_file}" ]] || fail "artifact is missing: ${artifact_path}"
  [[ "$(stat -f '%z' "${artifact_file}")" == "${artifact_size}" ]] ||
    fail "artifact size mismatch: ${artifact_path}"
  [[ "$(shasum -a 256 "${artifact_file}" | awk '{print $1}')" == "${artifact_hash}" ]] ||
    fail "artifact hash mismatch: ${artifact_path}"
done <<<"${artifact_inventory}"

require_nonempty 'evidence-sha256.txt'
(
  cd "${EVIDENCE_ROOT}"
  shasum -a 256 -c 'evidence-sha256.txt'
) >/dev/null || fail 'evidence checksum verification failed'

[[ -n "${API28_EVIDENCE_ROOT}" ]] || fail 'API 28 evidence directory argument is required'
[[ -d "${API28_EVIDENCE_ROOT}" ]] ||
  fail "API 28 evidence directory is missing: ${API28_EVIDENCE_ROOT}"
API28_EVIDENCE_ROOT="$(cd -- "${API28_EVIDENCE_ROOT}" && pwd)"

[[ -s "${API28_EVIDENCE_ROOT}/evidence-metadata.json" ]] ||
  fail 'API 28 evidence metadata is missing'
perl -MJSON::PP -0777 -e '
  use strict;
  use warnings;
  my $document = decode_json(<>);
  exit 1 unless $document->{schema_version} eq "m5-task7-api28-evidence-v1";
  exit 1 unless $document->{build_id} eq "20260813T120015-api28-bundled-v1";
  exit 1 unless $document->{device}->{serial} eq "emulator-5554";
  exit 1 unless $document->{device}->{avd} eq "DailyGram_API_28";
  exit 1 unless $document->{device}->{api} == 28;
  exit 1 unless $document->{api28_status} eq "GREEN";
  exit 1 unless $document->{test_counts}->{plugin} == 179;
  exit 1 unless $document->{test_counts}->{app_default} == 10;
  exit 1 unless $document->{test_counts}->{app_widget_fixture} == 3;
' "${API28_EVIDENCE_ROOT}/evidence-metadata.json" ||
  fail 'API 28 metadata schema mismatch'

check_result_xml 'plugin-full-result.xml' 179 "${API28_EVIDENCE_ROOT}"
check_result_xml 'app-default-result.xml' 10 "${API28_EVIDENCE_ROOT}"
check_result_xml 'app-widget-fixture-result.xml' 3 "${API28_EVIDENCE_ROOT}"

[[ -s "${API28_EVIDENCE_ROOT}/evidence-sha256.txt" ]] ||
  fail 'API 28 evidence checksum manifest is missing'
(
  cd "${API28_EVIDENCE_ROOT}"
  shasum -a 256 -c 'evidence-sha256.txt'
) >/dev/null || fail 'API 28 evidence checksum verification failed'

grep -Fq '**GREEN' "${PROJECT_ROOT}/docs/evidence/m5-api28-widget-matrix.md" ||
  fail 'API 28 GREEN boundary is missing'
grep -Fq '20260813T120015-api28-bundled-v1' \
  "${PROJECT_ROOT}/docs/evidence/m5-api28-widget-matrix.md" ||
  fail 'API 28 evidence build id is missing from the matrix'
printf 'M5 Task7 evidence schema and hashes: GREEN\n'
