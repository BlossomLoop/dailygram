# M7 Calendar and Statistics Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Deliver schema-v5 lifecycle correctness, a global business-month calendar, bounded week/month statistics overview, and accessible single-habit trends derived only from authoritative habit data.

**Architecture:** Upgrade lifecycle metadata without adding a statistics table, read habit/schedule/pause/record rows in one bounded Drift transaction, and project them with linear pure-domain cursors. Keep lifetime statistics in a discardable in-memory month-segment store, route every mutation through one projection invalidator, and render only the visible week/month while preserving textual and semantic equivalents.

**Tech Stack:** Flutter 3.44.8, Dart 3.12, Riverpod 3, Drift 2.34, GoRouter 17, CustomPainter/Material 3, Kotlin/AndroidX SQLite Bundled, API 28/36 instrumentation.

**Approved Design:** [`2026-08-14-m7-calendar-statistics-design.md`](../specs/2026-08-14-m7-calendar-statistics-design.md)

---

## File structure

- `lib/features/habits/domain/daily_requirement_projector.dart` — lifecycle-aware linear daily projection shared by history and statistics.
- `lib/features/habits/domain/weekly_quota_calculator.dart` — complete-week quota results plus legacy mixed-kind compatibility.
- `lib/features/habits/domain/continuity_calculator.dart` — open-business-day weekday continuity and quota-week continuity.
- `lib/features/habits/application/habit_schedule_preview.dart` — one effective-date rule for every schedule-kind transition.
- `lib/features/habits/application/habit_transaction_service.dart` — archive/restore pause boundaries and schedule enforcement.
- `lib/features/statistics/domain/statistics_snapshot.dart` — immutable read snapshot and period keys.
- `lib/features/statistics/domain/statistics_projection.dart` — daily, period, lifetime, trend and segment outputs.
- `lib/features/statistics/application/statistics_projection_service.dart` — pure aggregation over grouped daily requirements.
- `lib/features/statistics/application/habit_statistics_store.dart` — discardable per-habit month segments and generation fencing.
- `lib/features/statistics/application/habit_projection_invalidator.dart` — one mutation-to-provider/store invalidation port.
- `lib/features/statistics/data/statistics_read_repository.dart` — read port.
- `lib/features/statistics/data/drift_statistics_read_repository.dart` — fixed four-query Drift transaction.
- `lib/features/statistics/presentation/statistics_page.dart` — P-009 bounded active overview.
- `lib/features/statistics/presentation/habit_statistics_page.dart` — P-010 lifetime cards and week/month trends.
- `lib/features/statistics/presentation/widgets/statistics_trend_chart.dart` — painter plus full textual/semantic equivalent.
- `lib/features/calendar/application/calendar_projection_service.dart` — calendar-cell and selected-day projection.
- `lib/features/calendar/presentation/calendar_page.dart` — P-008 month grid and day details.
- `lib/core/database/app_database.dart` — schema v5 data migration; no statistics table.
- `docs/contracts/database-contract-v5.json` — schema/Android authority synchronized with v5 metadata.
- `test/fixtures/statistics/statistics_cases_v1.json` — fixed lifecycle, quota and period cases.
- `packages/dailygram_reminder_android/` — metadata/contract v5 only; no native statistics implementation.

### Task 1: Freeze schema v5 lifecycle migration and Android authority

**Files:**
- Modify: `lib/core/database/app_database.dart`
- Regenerate: `lib/core/database/app_database.g.dart`
- Create: `test/drift/drift_schema_v5.json`
- Modify: `tool/generate_database_fixtures.dart`
- Modify: `test/tool/generate_database_fixtures_test.dart`
- Regenerate: `test/fixtures/database/schema_v5.sqlite`
- Modify: `test/core/database/app_database_schema_test.dart`
- Modify: `test/core/database/migration_test.dart`
- Create: `docs/contracts/database-contract-v5.json`
- Modify: `docs/contracts/DATABASE_CONTRACT.md`
- Modify: `lib/core/database/database_contract.dart`
- Modify: `test/contract/database_contract_test.dart`
- Modify: `packages/dailygram_reminder_android/android/build.gradle`
- Modify: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/storage/DatabaseContract.kt`
- Modify: `packages/dailygram_reminder_android/android/src/test/kotlin/com/dailygram/reminder/storage/DatabaseContractTest.kt`
- Modify: `tool/quality_gate.sh`

- [x] **Step 1: Write schema and migration RED tests**

Freeze `schemaVersion == 5`, `minimumReaderVersion == 5`, v1/v2/v3/v4→v5, and the closed compatibility rules for archived-habit pauses:

```dart
test('v4 archived habit gains one deterministic open lifecycle pause', () async {
  final migrated = await openMigratedFixture(
    'test/fixtures/database/schema_v4.sqlite',
    timezoneId: 'Asia/Shanghai',
    rolloverMinute: 240,
  );
  final rows = await migrated.customSelect(
    "SELECT habit_id, starts_on, ends_on FROM habit_pauses "
    "WHERE habit_id = 'archived-habit' ORDER BY starts_on",
  ).get();
  expect(rows.map((row) => row.data), [
    {'habit_id': 'archived-habit', 'starts_on': '2026-08-12', 'ends_on': null},
  ]);
});
```

Also assert an existing open pause is preserved, the unique closed pause covering the derived archive business date is reopened, otherwise a deterministic open pause is inserted, active habits gain none, duplicate/overlapping pauses and stale scheduled projections fail closed, invalid metadata rolls back, trigger changes roll back on failure, and every pre-v5 business row remains byte-for-byte equal except metadata and the intentional pause compatibility change.

- [x] **Step 2: Write Dart/Kotlin authority RED tests**

Expect contract/root version 5, schema 5, minimum reader 5, exact table shapes unchanged, and exact v5 authority bytes. Mutate each version and require fail-closed rejection.

Run:

```bash
flutter test --no-pub test/core/database/app_database_schema_test.dart test/core/database/migration_test.dart test/contract/database_contract_test.dart
cd android && ./gradlew :dailygram_reminder_android:databaseContractJvmTest --rerun-tasks
```

Expected: RED because schema/authority remain v4.

- [x] **Step 3: Implement the single v5 migration**

Set `schemaVersion => 5`. `_migrateV4ToV5` validates metadata `4/4`, resolves the configured timezone/rollover, preserves an existing unique open pause, otherwise reopens the unique closed pause covering the derived archive business date or inserts one deterministic open pause, and finally updates metadata to `5/5` in the same transaction. Multiple open/covering pauses and archived habits with a still-scheduled notification projection fail closed. Pause-trigger reminder invalidation is suppressed only inside the migration transaction and restored before commit, so no unrelated business rows change:

```dart
Future<void> _migrateV4ToV5() async {
  final metadata = (await _readMetadataRows()).single;
  if (metadata.read<int>('schema_version') != 4 ||
      metadata.read<int>('minimum_reader_version') != 4) {
    throw const UnsupportedDatabaseVersionException(
      'Expected schema v4 metadata before the v4 to v5 migration.',
    );
  }
  await _insertLegacyArchivePauses();
  await customStatement(
    'UPDATE schema_metadata SET schema_version = 5, '
    'minimum_reader_version = 5, migrated_at_utc = ? '
    'WHERE singleton_id = 1',
    [DateTime.now().toUtc().millisecondsSinceEpoch],
  );
}
```

Use the project `BusinessDateCalculator`; do not derive the date with UTC substring or local `DateTime` arithmetic.

- [x] **Step 4: Generate v5 schema, fixtures and synchronized authority**

Run:

```bash
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/dart run build_runner build --delete-conflicting-outputs
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/dart run drift_dev schema dump lib/core/database/app_database.dart test/drift/drift_schema_v5.json
/Users/DG39XCTVJV/work/tools/flutter/3.44.8/bin/dart run tool/generate_database_fixtures.dart
shasum -a 256 docs/contracts/database-contract-v5.json test/fixtures/database/schema_v5.sqlite
```

Copy only the intentional v4 authority shape changes into v5, update Dart/Kotlin pinned SHA from exact bytes, and make Android assets consume `database-contract-v5.json` plus `schema_v5.sqlite`.

- [x] **Step 5: Verify GREEN and commit**

Run the two RED commands plus `flutter test --no-pub test/tool/generate_database_fixtures_test.dart`. Expected: all pass; schema v4 fixture remains readable and v5 is the only current fixture.

```bash
git add lib/core/database docs/contracts packages/dailygram_reminder_android test/core/database test/contract test/drift test/fixtures/database test/tool tool
git commit -m "feat(database): migrate habit lifecycle to schema v5" -m "Co-authored-by: codex"
```

### Task 2: Make archive, restore and schedule transitions lifecycle-correct

**Files:**
- Modify: `lib/features/habits/application/habit_schedule_preview.dart`
- Modify: `lib/features/habits/application/habit_transaction_service.dart`
- Modify: `lib/features/habits/domain/pause_repository.dart`
- Modify: `lib/features/habits/data/drift_pause_repository.dart`
- Modify: `lib/features/habits/presentation/habit_form_page.dart`
- Modify: `test/features/habits/application/habit_transaction_service_test.dart`
- Modify: `test/features/habits/data/drift_pause_repository_test.dart`
- Modify: `test/features/habits/domain/habit_repository_contract_test.dart`
- Modify: `test/features/habits/presentation/habit_form_page_test.dart`

- [x] **Step 1: Write lifecycle transaction RED tests**

Cover active→archive creates an open pause on the exact current business date, paused→archive preserves its open pause, restore closes it, duplicates conflict without a partial status write, and rollback preserves the original row.

```dart
await service.archiveHabit(const ArchiveHabitRequest(habitId: 'h1'));
expect(await pauseRepository.listInRange(habitId: 'h1', fromInclusive: today, toInclusive: today), hasLength(1));
await service.restoreHabit(const RestoreHabitRequest(habitId: 'h1'));
expect((await pauseRepository.findOnDate(habitId: 'h1', onDate: today))?.endsOn, today);
```

- [x] **Step 2: Write schedule transition RED tests**

Freeze this matrix:

```dart
expect(previewScheduleEffectiveDate(today: friday, startsOn: monday, from: weekdays, to: weekdays), saturday);
expect(previewScheduleEffectiveDate(today: friday, startsOn: monday, from: weekdays, to: weeklyQuota), nextMonday);
expect(previewScheduleEffectiveDate(today: friday, startsOn: monday, from: weeklyQuota, to: weekdays), nextMonday);
expect(previewScheduleEffectiveDate(today: friday, startsOn: monday, from: weeklyQuota, to: weeklyQuota), nextMonday);
```

Run focused application and form tests. Expected: old preview permits a quota→weekdays Saturday and archive closes instead of preserving the exclusion interval.

- [x] **Step 3: Implement one transition function and atomic archive/restore**

Replace separate preview decisions with:

```dart
BusinessDate previewScheduleEffectiveDate({
  required BusinessDate today,
  required BusinessDate habitStartsOn,
  required ScheduleKind from,
  required ScheduleKind to,
  required bool hasCurrentWeekRecord,
}) {
  if (from == ScheduleKind.weeklyQuota || to == ScheduleKind.weeklyQuota) {
    final monday = today.addDays(1 - today.weekday);
    return monday.addDays(7);
  }
  final tomorrow = today.addDays(1);
  return habitStartsOn > tomorrow ? habitStartsOn : tomorrow;
}
```

Keep the existing no-record Monday optimization only when both current and replacement remain quota and the effective boundary is exactly that Monday. Archive active creates a pause; archive paused leaves it open; restore closes it before status update.

- [x] **Step 4: Verify UI copy and GREEN**

Reuse the existing generic exact-date copy and run the focused suites. Expected: exact effective date is visible, archive/restore state remains atomic, and existing weekdays-only edits keep next-day behavior.

- [x] **Step 5: Commit**

```bash
git add lib/features/habits lib/l10n test/features/habits
git commit -m "fix(habit): preserve lifecycle and weekly boundaries" -m "Co-authored-by: codex"
```

### Task 3: Replace daily projection with lifecycle-aware linear cursors

**Files:**
- Modify: `lib/features/habits/domain/daily_requirement_projector.dart`
- Modify: `lib/features/habits/application/history_projection_service.dart`
- Modify: `lib/features/habits/domain/weekly_quota_calculator.dart`
- Modify: `lib/features/habits/domain/continuity_calculator.dart`
- Modify: `test/features/habits/domain/daily_requirement_projector_test.dart`
- Modify: `test/features/habits/domain/weekly_quota_calculator_test.dart`
- Modify: `test/features/habits/domain/continuity_calculator_test.dart`
- Modify: `test/features/habits/application/history_projection_service_test.dart`
- Modify: `test/features/habits/application/history_projection_performance_test.dart`

- [x] **Step 1: Write projector RED tests**

Add `habitStartsOn`, `lifecycleExcluded`, unsorted schedule/pause/record inputs, dense boundaries, and no input mutation. Assert one daily result per requested date and start-before dates excluded rather than throwing.

```dart
final result = projector.project(
  habitId: 'h1',
  habitStartsOn: BusinessDate.parse('2026-08-05'),
  from: BusinessDate.parse('2026-08-03'),
  to: BusinessDate.parse('2026-08-07'),
  scheduleVersions: [quotaFromMonday],
  pauses: const [],
  records: const [],
);
expect(result.take(2).map((day) => day.source), everyElement(DailyRequirementSource.lifecycleExcluded));
expect(result.where((day) => day.eligibleForProgress), hasLength(3));
```

- [x] **Step 2: Write quota/continuity RED tests**

Cover a legacy mixed quota/weekday week, current open required date, skipped quota week, and kind boundaries. The open-date call must preserve yesterday’s streak:

```dart
final result = calculator.calculateWeekdays(
  requirements: days,
  throughInclusive: today,
  openBusinessDate: today,
);
expect(result.currentRequiredDayStreak, 4);
```

- [x] **Step 3: Verify RED**

Run all five focused files. Expected: missing `habitStartsOn/openBusinessDate`, mixed-week exception, and old quadratic performance instrumentation.

- [x] **Step 4: Implement sorted linear cursors**

Copy and sort inputs, validate duplicate IDs/dates, then advance indexes once:

```dart
while (scheduleIndex + 1 < schedules.length && schedules[scheduleIndex + 1].effectiveFrom <= date) {
  scheduleIndex++;
}
while (pauseIndex < pauses.length && pauses[pauseIndex].endsOn != null && pauses[pauseIndex].endsOn! < date) {
  pauseIndex++;
}
```

Mixed weeks partition quota and weekday days instead of throwing. `ContinuityCalculator` ignores an incomplete `openBusinessDate` but includes it immediately when complete.

`HistoryProjectionService.projectDailyRange` adds the required lifecycle boundary and passes it unchanged to the projector:

```dart
Future<List<DailyRequirement>> projectDailyRange({
  required String habitId,
  required BusinessDate habitStartsOn,
  required BusinessDate fromInclusive,
  required BusinessDate toInclusive,
}) => _projector.project(
  habitId: habitId,
  habitStartsOn: habitStartsOn,
  from: fromInclusive,
  to: toInclusive,
  scheduleVersions: schedules,
  pauses: pauses,
  records: records,
);
```

- [x] **Step 5: Add a hard linearity gate and verify GREEN**

Instrument schedule/pause cursor comparisons for 10 years, 500 schedule versions, 500 pauses and 3,653 records. Assert comparisons are bounded by `days + schedules + pauses + records`, not only wall-clock logging. Run the five focused files.

- [x] **Step 6: Commit**

```bash
git add lib/features/habits test/features/habits
git commit -m "refactor(statistics): linearize lifecycle projection" -m "Co-authored-by: codex"
```

### Task 4: Define fixed statistics fixtures and pure projections

**Files:**
- Create: `test/fixtures/statistics/statistics_cases_v1.json`
- Create: `test/fixtures/statistics/statistics_cases_loader.dart`
- Create: `test/fixtures/statistics/statistics_cases_loader_test.dart`
- Create: `lib/features/statistics/domain/statistics_snapshot.dart`
- Create: `lib/features/statistics/domain/statistics_projection.dart`
- Create: `lib/features/statistics/application/statistics_projection_service.dart`
- Create: `test/features/statistics/application/statistics_projection_service_test.dart`

- [x] **Step 1: Write fixture-loader RED tests**

Use exact root fields `version/cases` and exact case fields `id/asOf/habits/schedules/pauses/records/expected`. Reject unknown fields, duplicate dates, invalid enum codes and version != 1. Include cases for weekdays, quota, start midweek, archived pause, mixed legacy week, cross-month Monday ownership, provisional/skipped and all four record types.

- [x] **Step 2: Write pure projection RED tests**

Freeze immutable outputs:

```dart
final class PeriodStatistics {
  const PeriodStatistics({
    required this.completedUnits,
    required this.targetUnits,
    required this.eligibleHabitCount,
    required this.provisional,
  });
  final int completedUnits;
  final int targetUnits;
  final int eligibleHabitCount;
  final bool provisional;
  double? get completionRate => targetUnits == 0 ? null : completedUnits / targetUnits;
}
```

Define `CalendarDayProjection`, `HabitLifetimeStatistics`, `TrendPoint`, `StatisticsPeriod.week/month`, and ensure quota cumulative uses achieved habit-days while continuity uses weeks.

- [x] **Step 3: Verify RED**

Run fixture loader and projection tests. Expected: missing files/types.

- [x] **Step 4: Implement minimal deterministic projection**

Group requirements by habit and date. Week period is Monday–Sunday; month quota selects weeks whose Monday belongs to the month. Cap quota numerator, skip zero targets, carry provisional separately, and produce chart points with raw value plus effective target.

```dart
PeriodStatistics projectPeriod({
  required StatisticsSnapshot snapshot,
  required StatisticsPeriodKey key,
  required BusinessDate asOf,
}) {
  final requirements = _projectRequirements(snapshot, key.closedRange(asOf));
  final contributions = _periodContributions(requirements, key, asOf);
  return PeriodStatistics(
    completedUnits: contributions.fold(0, (sum, value) => sum + value.completed),
    targetUnits: contributions.fold(0, (sum, value) => sum + value.target),
    eligibleHabitCount: contributions.map((value) => value.habitId).toSet().length,
    provisional: contributions.any((value) => value.provisional),
  );
}
```

- [x] **Step 5: Verify all fixture cases and commit**

Run `flutter test --no-pub test/fixtures/statistics test/features/statistics/application`. Expected: every JSON expected value equals projection and returned lists reject mutation.

```bash
git add lib/features/statistics test/fixtures/statistics test/features/statistics
git commit -m "feat(statistics): add deterministic period projections" -m "Co-authored-by: codex"
```

### Task 5: Add the fixed-query statistics read repository

**Files:**
- Create: `lib/features/statistics/data/statistics_read_repository.dart`
- Create: `lib/features/statistics/data/drift_statistics_read_repository.dart`
- Create: `test/features/statistics/data/drift_statistics_read_repository_test.dart`
- Modify: `lib/app/providers/app_providers.dart`

- [ ] **Step 1: Write repository RED tests**

Use Drift query observation to assert exactly four logical operations in one database transaction for 1/50/51/500 IDs, immutable stable ordering, overlapping schedules/pauses, record bounds, empty IDs with zero SQL, and inverted range with zero SQL. Block after query 1, mutate from a second connection, then prove the snapshot stays consistent.

- [ ] **Step 2: Verify RED**

Run: `flutter test --no-pub test/features/statistics/data/drift_statistics_read_repository_test.dart`

Expected: repository types are missing.

- [ ] **Step 3: Implement closed request/result types**

```dart
abstract interface class StatisticsReadRepository {
  Future<StatisticsSnapshot> loadPeriod({
    required Set<String> habitIds,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  });
  Future<StatisticsSnapshot> loadHabitHistory({
    required String habitId,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  });
}
```

`DriftStatisticsReadRepository` performs habits, schedules, pauses and records queries inside one `_database.transaction`. Map rows through existing habit/schedule/pause/record mappers; do not duplicate target or attainment rules in SQL.

- [ ] **Step 4: Verify GREEN and provider wiring**

Run the focused repository test plus `test/app/app_providers_test.dart`. Expected: fixed operation sequence and one repository instance backed by the shared `AppDatabase`.

- [ ] **Step 5: Commit**

```bash
git add lib/features/statistics lib/app/providers/app_providers.dart test/features/statistics test/app/app_providers_test.dart
git commit -m "feat(statistics): add consistent batch snapshots" -m "Co-authored-by: codex"
```

### Task 6: Implement month segments, generation fencing and precise invalidation

**Files:**
- Create: `lib/features/statistics/application/habit_statistics_store.dart`
- Create: `lib/features/statistics/application/habit_projection_invalidator.dart`
- Create: `test/features/statistics/application/habit_statistics_store_test.dart`
- Create: `test/features/statistics/application/habit_projection_invalidator_test.dart`
- Modify: `lib/app/providers/app_providers.dart`
- Modify: `lib/app/app.dart`
- Modify: `lib/features/records/application/historical_record_controller.dart`
- Modify: `lib/features/habits/application/habit_management_controller.dart`
- Modify: `lib/features/today/application/today_record_controller.dart`

- [ ] **Step 1: Write segment-store RED tests**

Build three month segments where a streak crosses both boundaries. Assert segment fold equals full-history projection, a record edit reloads only its month plus an adjacent quota boundary, a schedule edit invalidates from effective month, stale async generation cannot overwrite newer data, and disposing a habit drops its entries.

- [ ] **Step 2: Write invalidation-matrix RED tests**

Freeze `ProjectionMutation.record/schedule/pause/archiveRestore/delete/externalResume` and exact affected keys. Example:

```dart
expect(
  invalidator.keysForRecord(habitId: 'h1', date: BusinessDate.parse('2026-08-31'), quotaWeekCrossesMonth: true),
  containsAll([CalendarMonthKey(2026, 8), CalendarMonthKey(2026, 9), HabitLifetimeKey('h1')]),
);
```

- [ ] **Step 3: Verify RED**

Run the two new tests. Expected: store/invalidator missing.

- [ ] **Step 4: Implement immutable segments and one invalidation port**

Store entries by `(habitId, year, month)` and attach a monotonic generation. Mutation callbacks call the invalidator only after committed writes. App resume calls `invalidateExternalCurrentPeriod` so native Widget writes refresh indexed-stack pages; it must not scan all historical months.

```dart
abstract interface class HabitProjectionInvalidator {
  void recordCommitted({required String habitId, required BusinessDate date});
  void scheduleCommitted({required String habitId, required BusinessDate effectiveFrom});
  void pauseCommitted({required String habitId, required BusinessDate from, BusinessDate? to});
  void lifecycleCommitted({required String habitId, required BusinessDate from});
  void habitDeleted(String habitId);
  void externalCurrentPeriodChanged(BusinessDate today);
}

Future<T?> guardedLoad<T>(Future<T> Function() load) async {
  final generation = ++_requestedGeneration;
  final value = await load();
  if (generation != _requestedGeneration) return null;
  _publishedGeneration = generation;
  return value;
}
```

- [ ] **Step 5: Verify controller and lifecycle GREEN**

Run store/invalidator tests plus Today, historical-record, habit-management and app-lifecycle tests. Assert every successful path emits once, every failed/rolled-back path emits zero times, and resume invalidates current observed keys.

- [ ] **Step 6: Commit**

```bash
git add lib/features/statistics lib/app lib/features/records lib/features/habits lib/features/today test/features/statistics test/app test/features/records test/features/habits test/features/today
git commit -m "feat(statistics): add precise projection invalidation" -m "Co-authored-by: codex"
```

### Task 7: Wire Riverpod period/lifetime providers and routes

**Files:**
- Modify: `lib/app/providers/app_providers.dart`
- Modify: `lib/app/routing/app_router.dart`
- Modify: `lib/features/habits/presentation/habit_detail_page.dart`
- Modify: `test/app/app_providers_test.dart`
- Modify: `test/app/app_shell_test.dart`
- Modify: `test/features/habits/presentation/habit_detail_page_test.dart`

- [ ] **Step 1: Write provider and route RED tests**

Freeze families for `CalendarMonthKey`, `StatisticsPeriodKey`, `HabitTrendKey`, `HabitLifetimeKey`; verify auto-dispose, stable equality, selected archived habit lookup, missing habit, retry invalidation, `/statistics/:habitId`, and the habit-detail statistics button.

- [ ] **Step 2: Verify RED**

Run the three focused test files. Expected: provider families and route are absent.

- [ ] **Step 3: Implement bounded providers**

Period providers read only the visible range. Lifetime provider delegates to `HabitStatisticsStore`. Capture `currentBusinessDateProvider` once per request and reject a result if its generation changed before completion. Map storage errors to fixed `AppFailure` user text.

```dart
final statisticsPeriodProvider = FutureProvider.autoDispose.family<PeriodStatistics, StatisticsPeriodKey>((ref, key) async {
  final today = await ref.watch(currentBusinessDateProvider.future);
  final repository = ref.watch(statisticsReadRepositoryProvider);
  final snapshot = await repository.loadPeriod(
    habitIds: (await ref.watch(allHabitsProvider.future))
        .where((habit) => habit.status == HabitStatus.active)
        .map((habit) => habit.id)
        .toSet(),
    fromInclusive: key.fromInclusive(today),
    toInclusive: key.toInclusive(today),
  );
  return ref.watch(statisticsProjectionServiceProvider).projectPeriod(
    snapshot: snapshot,
    key: key,
    asOf: today,
  );
});
```

- [ ] **Step 4: Implement route and entry point**

Add `/statistics/:habitId` outside the indexed shell detail stack, construct `HabitStatisticsPage(habitId: ...)`, and add a tonal “查看统计” button to `HabitDetailPage` without moving destructive status actions.

- [ ] **Step 5: Verify GREEN and commit**

Run the three focused test files and `flutter analyze --no-pub`. Expected: no route ambiguity and no unbounded read on `/statistics` initial load.

```bash
git add lib/app lib/features/habits lib/features/statistics test/app test/features/habits
git commit -m "feat(statistics): wire projections and navigation" -m "Co-authored-by: codex"
```

### Task 8: Build P-008 calendar with quota-aware day details

**Files:**
- Create: `lib/features/calendar/application/calendar_projection_service.dart`
- Replace: `lib/features/calendar/presentation/calendar_page.dart`
- Create: `lib/features/calendar/presentation/widgets/business_month_grid.dart`
- Create: `lib/features/calendar/presentation/widgets/calendar_day_details.dart`
- Modify: `lib/l10n/app_zh.arb`
- Regenerate: `lib/l10n/app_localizations*.dart`
- Create: `test/features/calendar/application/calendar_projection_service_test.dart`
- Create: `test/features/calendar/presentation/calendar_page_test.dart`

- [ ] **Step 1: Write calendar projection RED tests**

Cover six-row grid bounds, today/future, hard-goal `noGoal/complete/partial/missed`, separate completed quota record count, selected-day stable sorting, week progress, startsOn, pause, archived interval, off-schedule and month navigation.

- [ ] **Step 2: Write page behavior RED tests**

Pump loading/error/empty/normal, tap previous/next month, select a day, and verify only valid non-future rows navigate to `/habits/:id/history/:date`. A quota-only completed date must expose both “无每日必做目标” and “1 条记录已达标”.

- [ ] **Step 3: Verify RED**

Run both calendar tests. Expected: placeholder page and missing projection types.

- [ ] **Step 4: Implement month projection and page**

Use a 42-cell `GridView` with fixed semantics labels; render selected-day details in the same scrollable page. Month changes update the provider key rather than filtering old data locally. Do not nest two unbounded vertical scrollables.

```dart
class CalendarPage extends ConsumerStatefulWidget {
  const CalendarPage({super.key});
  @override
  ConsumerState<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends ConsumerState<CalendarPage> {
  late CalendarMonthKey _month;
  BusinessDate? _selected;

  @override
  Widget build(BuildContext context) {
    final projection = ref.watch(calendarMonthProvider(_month));
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context).calendarTab)),
      body: projection.when(
        data: (value) => CustomScrollView(slivers: [
          SliverToBoxAdapter(child: BusinessMonthGrid(value: value, selected: _selected, onSelected: _select)),
          SliverToBoxAdapter(child: CalendarDayDetails(day: value.day(_selected), onEdit: _openHistory)),
        ]),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => CalendarReadFailure(onRetry: _retry),
      ),
    );
  }
}
```

- [ ] **Step 5: Generate l10n, verify GREEN and commit**

Run `flutter gen-l10n` and both calendar tests plus app shell tests. Expected: route remains the second navigation destination and all states are recoverable.

```bash
git add lib/features/calendar lib/l10n test/features/calendar test/app
git commit -m "feat(calendar): add business-month history view" -m "Co-authored-by: codex"
```

### Task 9: Build P-009 overview and P-010 accessible trends

**Files:**
- Replace: `lib/features/statistics/presentation/statistics_page.dart`
- Create: `lib/features/statistics/presentation/habit_statistics_page.dart`
- Create: `lib/features/statistics/presentation/widgets/statistics_summary_card.dart`
- Create: `lib/features/statistics/presentation/widgets/statistics_trend_chart.dart`
- Create: `lib/features/statistics/presentation/widgets/statistics_point_list.dart`
- Modify: `lib/l10n/app_zh.arb`
- Regenerate: `lib/l10n/app_localizations*.dart`
- Create: `test/features/statistics/presentation/statistics_page_test.dart`
- Create: `test/features/statistics/presentation/habit_statistics_page_test.dart`
- Create: `test/features/statistics/presentation/statistics_trend_chart_test.dart`

- [ ] **Step 1: Write overview RED tests**

Freeze active-only aggregate, week/month segmented control, active/paused/archived habit chooser, target-zero “不适用”, provisional copy, data-insufficient state, retry and bounded provider requests.

- [ ] **Step 2: Write detail/chart RED tests**

Cover weekdays “天”, quota “周”, cumulative habit-days, all four record types, target changes, raw over-target values, seven-day/month points, textual summary and exact point labels.

```dart
expect(
  semanticsOf(find.byKey(const ValueKey('trend-point-2026-08-05'))).label,
  '8月5日，实际 12 次，目标 10 次，已达标',
);
```

- [ ] **Step 3: Verify RED**

Run all statistics presentation tests. Expected: placeholder/missing pages and chart widgets.

- [ ] **Step 4: Implement Material pages and semantic chart**

Painter receives immutable points and is `excludeFromSemantics`; the wrapper supplies chart summary and a real point list in traversal order. Use icons/patterns plus colors. Week/month controls remain visible at 240dp and wrap instead of clipping.

```dart
Semantics(
  container: true,
  label: projection.summaryLabel,
  child: ExcludeSemantics(
    child: CustomPaint(
      painter: StatisticsTrendPainter(points: projection.points, colors: colors),
      size: Size(chartWidth, 180),
    ),
  ),
),
StatisticsPointList(points: projection.points),
```

`StatisticsPointList` uses one `Semantics(button: false, label: point.semanticLabel)` row per date so TalkBack receives the exact date/actual/target/status values represented by the painter.

- [ ] **Step 5: Generate l10n and verify GREEN**

Run all statistics presentation tests and habit detail/app shell tests. Expected: P-009/P-010 behavior, semantics and no placeholder imports.

- [ ] **Step 6: Commit**

```bash
git add lib/features/statistics lib/l10n test/features/statistics test/features/habits test/app
git commit -m "feat(ui): add statistics overview and trends" -m "Co-authored-by: codex"
```

### Task 10: Close layout, accessibility and performance acceptance

**Files:**
- Create: `test/integration/m7_calendar_statistics_flow_test.dart`
- Create: `test/features/statistics/application/statistics_performance_test.dart`
- Modify: `test/features/calendar/presentation/calendar_page_test.dart`
- Modify: `test/features/statistics/presentation/statistics_page_test.dart`
- Modify: `test/features/statistics/presentation/habit_statistics_page_test.dart`
- Modify: `tool/quality_gate.sh`
- Create: `docs/evidence/m7/.gitkeep`

- [ ] **Step 1: Add full user-flow RED test**

Drive create weekday/quota habits → record → calendar → backfill → overview → trend → archive → restore. Assert the edited date/month changes immediately, the quota week is recalculated, and archived interval does not create misses.

- [ ] **Step 2: Add real layout/semantics RED tests**

Pump P-008～P-010 at 240 logical dp, font scale 2.0 and dark theme. Fail on Flutter layout exceptions, controls under 48dp, clipped primary values, color-only status or traversal differing from title → period → summary → chart → points/details.

- [ ] **Step 3: Add hard performance RED tests**

Create versioned fixture cells for 1/50/51/500 habits and one 10-year dense habit. Warm twice, sample five times, repeat three verification runs, and require quorum 2 for the fixed 2× P95 gate. Assert exact SQL sequence `[habits,schedules,pauses,records]`, linear cursor comparison bound, no initial lifetime scan on overview, and one-month reload after a record edit.

- [ ] **Step 4: Run focused acceptance and stop on any measured regression**

Run:

```bash
flutter test --no-pub test/integration/m7_calendar_statistics_flow_test.dart
flutter test --no-pub test/features/statistics/application/statistics_performance_test.dart
flutter test --no-pub test/features/calendar/presentation test/features/statistics/presentation
```

Expected: all pass with 45 performance cells and zero overflow/layout/semantics failures. Any failure blocks this task and must first receive a new focused RED test describing the measured path; do not record a new baseline or add a persisted cache to hide it.

- [ ] **Step 5: Commit**

```bash
git add test/integration test/features/calendar test/features/statistics tool/quality_gate.sh docs/evidence/m7
git commit -m "test(m7): lock calendar statistics acceptance" -m "Co-authored-by: codex"
```

### Task 11: Run API 28/36, artifact, documentation and independent review gates

**Files:**
- Modify: `README.md`
- Modify: `docs/ARCHITECTURE.md`
- Modify: `docs/DATA_MODEL.md`
- Modify: `docs/DELIVERY_STATUS.md`
- Modify: `docs/IMPLEMENTATION_PLAN.md`
- Modify: `docs/PAGES.md`
- Modify: `docs/REQUIREMENTS_TRACEABILITY.md`
- Modify: `docs/TOOLCHAIN.md`
- Update: `docs/superpowers/plans/2026-08-14-m7-calendar-statistics.md`
- Create: `docs/evidence/m7/<build-id>/metadata.json`
- Create: `docs/evidence/m7/<build-id>/sha256.txt`

- [ ] **Step 1: Run fresh non-device gates**

Run:

```bash
flutter test --no-pub
flutter analyze --no-pub
cd packages/dailygram_reminder_android/android && ./gradlew testDebugUnitTest databaseContractJvmTest --rerun-tasks
bash tool/quality_gate.sh
git diff --check
```

Expected: all Flutter tests pass, both analyzers report zero issues, JVM/contract pass, Debug/Release APK+AAR and exact manifests pass, and artifacts contain no test/fixture classes.

- [ ] **Step 2: Run API 28 and API 36 controlled emulator matrices**

On emulator serials proven by `adb -s <serial> shell getprop ro.kernel.qemu == 1`, run plugin/app connected tests plus M7 calendar/statistics integration and performance fixtures. No physical device, `pm clear`, system-image download or AVD creation is allowed. Persist XML/stdout/logcat before any focused rerun.

Expected: both API levels pass; missing infrastructure remains an explicit milestone blocker rather than a synthetic pass.

- [ ] **Step 3: Capture visual and process-recovery evidence**

Use exact emulator-only instrumentation args to capture P-008～P-010 day/night/font2x/240dp screenshots and UI XML. Kill only the background app process after demotion, restore from Recents, and prove the same selected period without duplicate navigation or stale pre-edit projection. Cleanup test APK/host bindings in a trap and hash every file.

- [ ] **Step 4: Update docs from current evidence only**

Mark FR-STATS-001～006, FR-RECORD-004 and P-005/P-008～P-010 complete only after their named evidence exists. Record schema v5, exact test counts, artifact hashes, API level status and remaining M8/M9 scope. Do not copy prior milestone counts.

- [ ] **Step 5: Request two independent read-only reviews**

One reviewer checks spec/requirement coverage and one checks code quality/concurrency/SQL/intent/artifact isolation. Fix every confirmed P0/P1/P2 with focused RED→GREEN evidence, then ask the same reviewers to recheck the final diff.

- [ ] **Step 6: Run final fresh gate and commit M7 closure**

Re-run affected focused tests, full Flutter/JVM/device gates, quality gate, evidence checker, `git diff --check`, and working-tree inventory. Expected: both reviewers GO, no running commands, no unstaged source, and M7 evidence hashes bind to the reviewed source commit.

First commit any final reviewed source fix with its exact files. Build and hash artifacts from that source commit. Then stage only the milestone documents, plan checkbox updates and immutable evidence manifest:

```bash
git add README.md docs/ARCHITECTURE.md docs/DATA_MODEL.md docs/DELIVERY_STATUS.md docs/IMPLEMENTATION_PLAN.md docs/PAGES.md docs/REQUIREMENTS_TRACEABILITY.md docs/TOOLCHAIN.md docs/evidence/m7 docs/superpowers/plans/2026-08-14-m7-calendar-statistics.md
git commit -m "docs(m7): close calendar statistics milestone" -m "Co-authored-by: codex"
```

## Self-review checklist

- [ ] Every design section maps to at least one task: lifecycle/schema (1–3), projection/formulas (3–4), batch reads (5), segments/invalidation (6), routes (7), pages (8–9), accessibility/performance (10), device/artifact/docs/review (11).
- [ ] No task adds a statistics table, network dependency, M8 lock/backup API or M9 physical-device shortcut.
- [ ] `habitStartsOn`, `openBusinessDate`, `StatisticsPeriodKey`, `HabitTrendKey`, `HabitLifetimeKey` and `HabitProjectionInvalidator` names are consistent across tasks.
- [ ] Every behavior change begins with a failing test, has an exact focused command, reaches GREEN and has a commit boundary.
- [ ] API 28/36, 500 habits, ten-year dense history, textual chart summaries and real Semantics traversal are explicit completion gates rather than comments.
