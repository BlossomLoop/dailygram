# M6 Anniversaries Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Deliver local Gregorian/Chinese-lunar anniversaries, recurrence, reminders, Today projection, and P-011～P-013 on the existing offline Flutter/Android architecture.

**Architecture:** Add schema v4 with authoritative anniversary/reminder rows, isolate pinned `lunar 1.7.8` behind a narrow Dart adapter, and extend the existing reminder generation/reconcile/launch pipeline instead of creating a second scheduler. Riverpod projections keep Today habits and anniversaries independently recoverable; Kotlin consumes only strict scheduled payload snapshots.

**Tech Stack:** Flutter 3.44.8, Dart 3.12, Riverpod 3, Drift 2.34, `lunar 1.7.8`, GoRouter 17, Kotlin/AndroidX SQLite Bundled, API 28/36 instrumentation.

---

## File structure

- `lib/features/anniversaries/domain/anniversary.dart` — closed entity/value types.
- `lib/features/anniversaries/domain/anniversary_repository.dart` — read/write command port.
- `lib/features/anniversaries/domain/anniversary_occurrence.dart` — occurrence input/output and calendar port.
- `lib/features/anniversaries/data/lunar_calendar_adapter.dart` — only file importing `package:lunar/lunar.dart`.
- `lib/features/anniversaries/data/drift_anniversary_repository.dart` — Drift row mapping and queries.
- `lib/features/anniversaries/application/anniversary_occurrence_service.dart` — Gregorian/lunar recurrence rules.
- `lib/features/anniversaries/application/anniversary_transaction_service.dart` — atomic CRUD/reminders/generation.
- `lib/features/anniversaries/application/anniversary_projection_service.dart` — list, detail, and Today summaries.
- `lib/features/anniversaries/application/anniversary_management_controller.dart` — UI write state.
- `lib/features/anniversaries/presentation/anniversaries_page.dart` — P-011.
- `lib/features/anniversaries/presentation/anniversary_form_page.dart` — P-012.
- `lib/features/anniversaries/presentation/anniversary_detail_page.dart` — P-013.
- `lib/features/anniversaries/presentation/widgets/` — cards, date/reminder editors, Today section.
- `lib/core/database/tables/anniversaries_table.dart` — schema v4 anniversary table.
- `lib/core/database/tables/anniversary_reminders_table.dart` — schema v4 reminder table.
- Existing reminder files — owner union, snapshot, planner, strict launch target; no duplicate scheduler.
- `test/fixtures/anniversaries/anniversary_cases_v1.json` — fixed cross-platform cases.

### Task 1: Pin and isolate the lunar engine

**Files:**
- Modify: `pubspec.yaml`
- Modify: `pubspec.lock`
- Create: `lib/features/anniversaries/domain/anniversary_occurrence.dart`
- Create: `lib/features/anniversaries/data/lunar_calendar_adapter.dart`
- Create: `test/fixtures/anniversaries/anniversary_cases_v1.json`
- Create: `test/fixtures/anniversaries/anniversary_cases_loader.dart`
- Create: `test/features/anniversaries/data/lunar_calendar_adapter_test.dart`

- [x] **Step 1: Write the failing adapter and fixture tests**

Define DailyGram-owned records and test positive/negative lunar months without exposing package types:

```dart
final leap = adapter.resolveLunarDate(
  lunarYear: 2020,
  month: 4,
  day: 1,
  leapMonth: true,
);
expect(leap, LocalDate(2020, 5, 23));
expect(adapter.monthLength(2020, 4, leapMonth: true), 29);
expect(
  () => adapter.resolveLunarDate(
    lunarYear: 2021,
    month: 4,
    day: 1,
    leapMonth: true,
  ),
  throwsA(isA<UnsupportedLunarDateException>()),
);
```

Fixture JSON has exact fields `id`, `lunar`, `expectedSolar`, `expectedMonthLength` and rejects extra/missing keys.

- [x] **Step 2: Run the focused test and verify RED**

Run: `flutter test --no-pub test/features/anniversaries/data/lunar_calendar_adapter_test.dart`

Expected: compile failure because `LunarCalendarAdapter`, `LocalDate`, and the dependency do not exist.

- [x] **Step 3: Add the exact dependency and minimal adapter**

Add `lunar: 1.7.8`. Use the upstream negative-month convention only inside the adapter:

```dart
final signedMonth = leapMonth ? -month : month;
final lunarMonth = LunarMonth.fromYm(lunarYear, signedMonth);
if (lunarMonth == null) throw const UnsupportedLunarDateException();
final clampedDay = day.clamp(1, lunarMonth.getDayCount());
final solar = Lunar.fromYmd(lunarYear, signedMonth, clampedDay).getSolar();
return LocalDate(solar.getYear(), solar.getMonth(), solar.getDay());
```

Reject years outside 1900～2100 before invoking upstream code.

- [x] **Step 4: Verify GREEN and dependency isolation**

Run:

```bash
flutter test --no-pub test/features/anniversaries/data/lunar_calendar_adapter_test.dart
rg -n "package:lunar" lib --glob '*.dart'
```

Expected: tests pass; `rg` returns exactly one production import in `lunar_calendar_adapter.dart`.

- [x] **Step 5: Commit**

```bash
git add pubspec.yaml pubspec.lock lib/features/anniversaries test/fixtures/anniversaries test/features/anniversaries
git commit -m "feat(anniversary): add isolated lunar calendar adapter" -m "Co-authored-by: codex"
```

### Task 2: Implement occurrence and entity rules

**Files:**
- Create: `lib/features/anniversaries/domain/anniversary.dart`
- Create: `lib/features/anniversaries/application/anniversary_occurrence_service.dart`
- Create: `test/features/anniversaries/domain/anniversary_test.dart`
- Create: `test/features/anniversaries/application/anniversary_occurrence_service_test.dart`

- [x] **Step 1: Write domain and occurrence RED tests**

Cover name trim/length, calendar enum, once-year requirement, leap flag, reminder uniqueness/maximum, Gregorian February fallback, lunar leap fallback, lunar month-end clamp, today/previous/next, yearless accumulated-days omission, and 1900/2100 boundaries.

```dart
final result = service.project(
  spec: AnniversaryDateSpec.lunar(
    year: 2020,
    month: 4,
    day: 30,
    leapMonth: true,
    recurrence: AnniversaryRecurrence.yearly,
  ),
  today: LocalDate(2021, 5, 1),
);
expect(result.next.localDate, LocalDate(2021, 6, 9));
expect(
  result.next.adjustment,
  AnniversaryAdjustment.regularMonthFallbackAndMonthEnd,
);
```

- [x] **Step 2: Verify RED**

Run: `flutter test --no-pub test/features/anniversaries/domain test/features/anniversaries/application/anniversary_occurrence_service_test.dart`

Expected: missing entity/service types.

- [x] **Step 3: Implement minimal closed types and finite projection**

Use immutable lists and enum codes. `project` checks at most lunar years `[localYear-1, localYear, localYear+1, localYear+2]`, filters converted local dates, then chooses nearest previous/next. Gregorian yearly uses:

```dart
final lastDay = DateTime(year, month + 1, 0).day;
return LocalDate(year, month, day.clamp(1, lastDay));
```

Never use `DateTime.now()` inside domain code.

- [x] **Step 4: Verify GREEN**

Run: `flutter test --no-pub test/features/anniversaries/domain test/features/anniversaries/application`

Expected: all tests pass with no wall-clock dependency.

- [x] **Step 5: Commit**

```bash
git add lib/features/anniversaries test/features/anniversaries
git commit -m "feat(anniversary): define recurrence and occurrence rules" -m "Co-authored-by: codex"
```

### Task 3: Add schema v4 and exact migration evidence

**Files:**
- Create: `lib/core/database/tables/anniversaries_table.dart`
- Create: `lib/core/database/tables/anniversary_reminders_table.dart`
- Modify: `lib/core/database/app_database.dart`
- Regenerate: `lib/core/database/app_database.g.dart`
- Create: `test/drift/drift_schema_v4.json`
- Modify: `test/core/database/app_database_schema_test.dart`
- Modify: `test/core/database/migration_test.dart`
- Modify: `tool/generate_database_fixtures.dart`
- Regenerate: `test/fixtures/database/schema_v4.sqlite`

- [x] **Step 1: Write schema and migration RED tests**

Freeze `schemaVersion == 4`, exact table/index/check/FK shapes, v1/v2/v3→v4 preservation, rollback on invalid metadata, and a current v4 fixture. Include SQL attempts for blank name, Gregorian leap flag, once without year, sixth enabled reminder, duplicate reminder tuple, and cascade delete.

- [x] **Step 2: Verify RED**

Run:

```bash
flutter test --no-pub test/core/database/app_database_schema_test.dart
flutter test --no-pub test/core/database/migration_test.dart
```

Expected: schema version/table assertions fail because v4 is absent.

- [x] **Step 3: Implement tables and v4 migration**

Register both tables in `@DriftDatabase`. Upgrade flow becomes sequential:

```dart
if (from == 1) await _migrateV1ToV2();
if (from <= 2) await _migrateV2ToV3(migrator);
await _migrateV3ToV4(migrator);
```

`_migrateV3ToV4` validates metadata `3/3`, creates the two tables, updates metadata to `4/4`, and does no business-row backfill.

- [x] **Step 4: Generate Drift code and fixtures**

Run:

```bash
dart run build_runner build --delete-conflicting-outputs
flutter test --no-pub test/tool/generate_database_fixtures_test.dart
dart run tool/generate_database_fixtures.dart
```

Expected: generated code and schema v4 fixture are deterministic; prior fixture hashes change only where the generator contract requires it.

- [x] **Step 5: Verify GREEN**

Run: `flutter test --no-pub test/core/database test/tool/generate_database_fixtures_test.dart`

Expected: all schema/migration/configuration tests pass.

- [x] **Step 6: Commit**

```bash
git add lib/core/database test/core/database test/drift test/fixtures/database tool/generate_database_fixtures.dart
git commit -m "feat(database): migrate anniversary data to schema v4" -m "Co-authored-by: codex"
```

### Task 4: Add repository and atomic management transactions

**Files:**
- Create: `lib/features/anniversaries/domain/anniversary_repository.dart`
- Create: `lib/features/anniversaries/data/drift_anniversary_repository.dart`
- Create: `lib/features/anniversaries/application/anniversary_transaction_service.dart`
- Create: `lib/features/anniversaries/application/anniversary_management_controller.dart`
- Modify: `lib/app/providers/app_providers.dart`
- Create: `test/features/anniversaries/data/drift_anniversary_repository_test.dart`
- Create: `test/features/anniversaries/application/anniversary_transaction_service_test.dart`
- Create: `test/features/anniversaries/application/anniversary_management_controller_test.dart`

- [x] **Step 1: Write repository/transaction RED tests**

Freeze sorted immutable reads, exact row mapping, create/edit stable reminder IDs, rollback, active/archived reorder, archive/restore/delete preconditions, generation increment in the same transaction, and post-commit enqueue semantics.

```dart
expect(await service.delete(active.id), AnniversaryWriteResult.invalidState);
await service.archive(active.id);
await service.delete(active.id);
expect(await repository.getById(active.id), isNull);
expect(enqueuedGenerations, [before + 1, before + 2]);
```

- [x] **Step 2: Verify RED**

Run: `flutter test --no-pub test/features/anniversaries/data test/features/anniversaries/application/anniversary_transaction_service_test.dart`

Expected: repository/service types missing.

- [x] **Step 3: Implement repository and transaction boundary**

All commands call one `database.transaction`. Reminder rows are merged by tuple and generation is incremented with the same CAS pattern used by habit management. Return allocated generation from the transaction; enqueue only after commit. Map raw exceptions to `AppFailure` without names or SQL.

- [x] **Step 4: Implement controller and providers**

Expose `allAnniversariesProvider`, `anniversaryByIdProvider`, and one auto-dispose management controller. On success invalidate anniversary list/detail/Today providers; on enqueue failure preserve success and report a fixed diagnostic.

- [x] **Step 5: Verify GREEN**

Run: `flutter test --no-pub test/features/anniversaries/data test/features/anniversaries/application`

Expected: CRUD, transaction, rollback and controller tests pass.

- [x] **Step 6: Commit**

```bash
git add lib/features/anniversaries lib/app/providers/app_providers.dart test/features/anniversaries
git commit -m "feat(anniversary): add atomic lifecycle management" -m "Co-authored-by: codex"
```

### Task 5: Build list, form, detail, and Today projections

**Files:**
- Create: `lib/features/anniversaries/application/anniversary_projection_service.dart`
- Create: `lib/features/anniversaries/presentation/anniversaries_page.dart`
- Create: `lib/features/anniversaries/presentation/anniversary_form_page.dart`
- Create: `lib/features/anniversaries/presentation/anniversary_detail_page.dart`
- Create: `lib/features/anniversaries/presentation/widgets/anniversary_card.dart`
- Create: `lib/features/anniversaries/presentation/widgets/anniversary_date_editor.dart`
- Create: `lib/features/anniversaries/presentation/widgets/anniversary_reminder_editor.dart`
- Create: `lib/features/anniversaries/presentation/widgets/today_anniversaries_section.dart`
- Modify: `lib/features/today/presentation/today_page.dart`
- Modify: `lib/features/today/presentation/widgets/today_empty_state.dart`
- Modify: `lib/app/routing/app_router.dart`
- Modify: `lib/l10n/app_zh.arb`
- Regenerate: `lib/l10n/app_localizations*.dart`
- Create: `test/features/anniversaries/presentation/anniversary_pages_test.dart`
- Modify: `test/features/today/presentation/today_page_test.dart`
- Modify: `test/app/app_shell_test.dart`

- [x] **Step 1: Write projection and route RED tests**

Assert active/archived sorting, maximum three Today cards, habit summary independence, all routes, dual-empty-state actions, loading/error isolation, edit state, archived delete confirmation, and invalid route fallback.

- [x] **Step 2: Write accessibility/layout RED tests**

Pump every page at fontScale 2.0, 240dp, dark theme. Traverse semantics and assert title → date → difference → action order, non-empty labels, and minimum 48dp controls.

- [x] **Step 3: Verify RED**

Run: `flutter test --no-pub test/features/anniversaries/presentation test/features/today/presentation/today_page_test.dart test/app/app_shell_test.dart`

Expected: pages/routes/localizations absent.

- [x] **Step 4: Implement projections and pages**

Use the existing Material theme and error patterns. Today watches habits and anniversaries separately so an anniversary read failure renders only the anniversary section. Use `CustomScrollView`/slivers rather than nested unbounded lists. Do not add a fifth navigation destination.

- [x] **Step 5: Generate l10n and verify GREEN**

Run:

```bash
flutter gen-l10n
flutter test --no-pub test/features/anniversaries/presentation test/features/today/presentation/today_page_test.dart test/app/app_shell_test.dart
```

Expected: route, behavior, semantics and constrained-layout tests pass.

- [x] **Step 6: Commit**

```bash
git add lib/features/anniversaries lib/features/today lib/app/routing lib/l10n test/features/anniversaries test/features/today test/app
git commit -m "feat(ui): add anniversary management and Today summaries" -m "Co-authored-by: codex"
```

### Task 6: Extend shared reminder planning and authority

**Files:**
- Modify: `lib/features/reminders/domain/reminder_plan.dart`
- Modify: `lib/features/reminders/domain/reminder_planner.dart`
- Modify: `lib/features/reminders/data/drift_reminder_planning_snapshot_repository.dart`
- Modify: `lib/features/reminders/data/drift_reminder_planning_repository.dart`
- Modify: `lib/features/reminders/application/reminder_headless_composition_root.dart`
- Create: `docs/contracts/database-contract-v4.json`
- Modify: `docs/contracts/DATABASE_CONTRACT.md`
- Modify: `lib/core/database/database_contract.dart`
- Modify: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/storage/DatabaseContract.kt`
- Modify: Dart/Kotlin contract tests
- Create: `test/features/reminders/domain/anniversary_reminder_planner_test.dart`
- Modify: `test/features/reminders/application/reminder_planner_performance_test.dart`

- [x] **Step 1: Freeze owner-union planner RED tests**

Replace habit-only plan identity with `ReminderOwner(type, id)` while preserving habit getters through explicit mapping. Test occurrence offset, wall time, DST gap/overlap, 366-day window, stable ID/revision, shared capacity fairness, archive cancellation, and 500-owner fixed query count.

- [x] **Step 2: Freeze authority structure RED tests**

Add exact anniversary snapshot operations/columns, same-source constraints, JSON payload shape, transaction order and mutation rejection to Dart and Kotlin validators before editing authority JSON.

- [x] **Step 3: Verify both RED gates**

Run:

```bash
flutter test --no-pub test/features/reminders/domain/anniversary_reminder_planner_test.dart
flutter test --no-pub test/contract/database_contract_test.dart
cd android && ./gradlew :dailygram_reminder_android:databaseContractJvmTest --rerun-tasks
```

Expected: owner/authority operations are missing.

- [x] **Step 4: Implement owner union and anniversary candidates**

Add `ReminderKind.anniversary`, nullable source semantics only for anniversary, and payload codec with exact keys:

```json
{"ownerType":"anniversary","ownerId":"a1","name":"生日","occurrenceDate":"2027-02-10","payloadVersion":2,"scheduleRevision":4}
```

Planner uses `AnniversaryOccurrenceService` and existing timezone resolver; shared selection first takes each owner’s nearest plan, then remaining plans by `(fireAtUtc, id)`.

- [x] **Step 5: Update authority and pinned SHA**

Keep schema version 4 and create a v4 authority file rather than silently changing v3 semantics. Synchronize exact JSON bytes, Dart/Kotlin constants, docs, fixtures, and both structure-only validators.

- [x] **Step 6: Verify GREEN and habit regressions**

Run all reminder domain/data/application tests, both contract suites, and the 500-owner performance test. Expected: anniversary and existing habit reminders pass; query count remains fixed.

- [x] **Step 7: Commit**

```bash
git add lib/features/reminders lib/core/database docs/contracts packages/dailygram_reminder_android test/features/reminders test/contract
git commit -m "feat(reminder): schedule anniversary occurrences" -m "Co-authored-by: codex"
```

### Task 7: Add strict native notification display and launch

**Files:**
- Modify: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/notification/ReminderNotificationFactory.kt`
- Modify: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/NotificationLaunchIntentAdapter.kt`
- Modify: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/NotificationLaunchIntentStore.kt`
- Modify: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/receiver/ReminderAlarmReceiver.kt`
- Modify: `lib/features/reminders/application/pending_notification_target.dart`
- Modify: `lib/features/reminders/data/method_channel_notification_launch_source.dart`
- Modify: `lib/app/routing/app_router.dart`
- Modify: native/Dart launch tests

- [x] **Step 1: Write Kotlin payload/identity RED tests**

Test exact habit v1 and anniversary v2 payload sets, title/body, immutable explicit content intent, wrong owner/type/id/date/revision rejection, duplicate fingerprint behavior, and no raw payload in errors.

- [x] **Step 2: Write Dart launch-union RED tests**

Test exact `{ownerType, ownerId, payloadVersion}` decoding, active anniversary lookup, archived/missing/error fallback, hot-generation fence, cold start, saved-state duplicate rejection, and existing habit compatibility.

- [x] **Step 3: Verify RED**

Run focused Kotlin compile/JVM tests and Dart pending-target tests. Expected: anniversary branch missing.

- [x] **Step 4: Implement strict native and Dart unions**

Use sealed/enum owner types; never accept both `habitId` and `anniversaryId`. Native notification text comes only from payload snapshot. Dart resolves target against current repository before navigating to `/anniversaries/:id`.

- [x] **Step 5: Verify GREEN on JVM and API 28/36 focused instrumentation**

Run launch/payload/receiver focused tests on both AVDs. Expected: habit and anniversary matrices pass with zero skipped tests.

- [x] **Step 6: Commit**

```bash
git add packages/dailygram_reminder_android lib/features/reminders lib/app/routing test packages/dailygram_reminder_android/android/src/androidTest
git commit -m "feat(notification): open strict anniversary targets" -m "Co-authored-by: codex"
```

### Task 8: Close M6 integration, performance, and recovery

**Files:**
- Create: `test/integration/m6_anniversary_user_flow_test.dart`
- Create: `test/integration/m6_anniversary_reminder_flow_test.dart`
- Create: `test/features/anniversaries/application/anniversary_performance_test.dart`
- Modify: `test/app/app_lifecycle_test.dart`
- Modify: Android system-event/reconcile instrumentation tests
- Modify: `tool/quality_gate.sh`

- [x] **Step 1: Write full user-flow RED test**

Create Gregorian and lunar anniversaries, verify Today ordering, open detail, edit reminder, archive/restore/reorder/delete, and assert old scheduled identities are cancelled.

- [x] **Step 2: Write recovery RED tests**

Cover database busy, future schema, corrupt file, enqueue failure, BOOT/TIME_SET/TIMEZONE_CHANGED, process death, and stale notification target. No failure may modify the wrong entity or expose names in diagnostics.

- [x] **Step 3: Write fixed performance RED test**

Seed 500 anniversaries and 5 reminders each; assert one batch read, fixed SQL operation sequence, bounded planning, and a versioned baseline with 2x P95 quorum rules. Do not learn the baseline from verification runs.

- [x] **Step 4: Implement only missing integration wiring**

Wire durable writes to existing reminder enqueue, lifecycle resumed reconcile, and system recovery. Do not add new background workers or alarms.

- [x] **Step 5: Verify focused GREEN**

Run M6 integration/performance tests and existing M4/M5 integration suites. Expected: all pass and old reminder/widget flows remain unchanged.

- [x] **Step 6: Extend fail-closed quality gate**

Add v4 fixture/hash checks, M6 exact test inventory, production artifact test-fixture scanning and Release no-INTERNET verification.

- [x] **Step 7: Commit**

```bash
git add test/integration test/features/anniversaries test/app packages/dailygram_reminder_android tool/quality_gate.sh
git commit -m "test(m6): close anniversary recovery and performance" -m "Co-authored-by: codex"
```

### Task 9: Run API 28/36 acceptance and product artifact gates

**Files:**
- Create: `docs/evidence/m6-api28-anniversary-matrix.md`
- Create: `docs/evidence/m6-api36-anniversary-matrix.md`
- Create: `docs/evidence/m6-task9/<build-id>/...`
- Modify: `tool/quality_gate.sh`

- [x] **Step 1: Run fresh non-device gates**

Run format, analyze, full Flutter tests, Drift/JVM contracts, Debug/Release APK+AAR, exact Manifest and artifact isolation. Record actual counts and hashes; never copy M5 numbers.

- [x] **Step 2: Run API 28 full plugin/app suites**

Use only the existing confirmed AVD. Run default no-mutation inventory plus explicit anniversary fixture. Persist XML/stdout/logcat before any focused run can overwrite them.

- [x] **Step 3: Run API 36 full plugin/app suites**

Repeat the same matrix, including cold/hot anniversary notification launch, HOME→kill→Recents non-replay, BOOT/timezone reschedule, 2x/narrow/night semantics, and cleanup evidence.

- [x] **Step 4: Verify evidence hashes fail closed**

Add a checker that validates metadata, result counts, artifact path/size/SHA, API status, and every referenced evidence file hash. Missing tools/files must fail.

- [x] **Step 5: Commit**

```bash
git add docs/evidence tool/quality_gate.sh
git commit -m "test(m6): record anniversary acceptance evidence" -m "Co-authored-by: codex"
```

### Task 10: Review and close M6 status

> 状态（2026-08-13）：需求自审、农历持久化校验缺口修复、文档和 fresh 最终质量门已完成；
> 独立只读规格/质量双评审未闭合。`gstack-review` 本地安装缺少其声明的必读依赖，当前也没有
> 创建评审子代理的授权；备用 `gstack-claude` 又因 Claude CLI 无登录凭据/API key 按规则停止。
> 因此 Task 10 与 M6 总体保持 NO-GO。

审计映射：FR-ANNIV-001/002/003/005/006 与 P-011～P-013 由 Task 1～5 的适配器、occurrence、
schema v4、事务服务、页面/Today 投影覆盖；FR-ANNIV-004 由 Task 6～8 的 owner union、固定
authority、Android payload/strict launch 与 recovery 覆盖；FR-TODAY-004/006 由 Task 5 的独立
Today provider 与空/失败状态覆盖；性能、PII、test isolation、API 28/36 与正式产物由 Task 8～9
覆盖。Task 10 自审新增农历不存在闰月/月长写前拒绝回归，不存在已知未映射需求。

**Files:**
- Modify: `README.md`
- Modify: `docs/ARCHITECTURE.md`
- Modify: `docs/DATA_MODEL.md`
- Modify: `docs/DELIVERY_STATUS.md`
- Modify: `docs/IMPLEMENTATION_PLAN.md`
- Modify: `docs/PAGES.md`
- Modify: `docs/REQUIREMENTS_TRACEABILITY.md`
- Modify: `docs/TOOLCHAIN.md`
- Modify: `docs/superpowers/plans/2026-08-13-m6-anniversaries.md`

- [x] **Step 1: Perform requirement-by-requirement audit**

Map FR-ANNIV-001～006, FR-TODAY-004/006, P-011～P-013 and every design invariant to fresh source/test/device/artifact evidence. Any missing evidence keeps M6 incomplete.

- [ ] **Step 2: Run independent read-only spec and quality reviews**

Review schema/migrations, lunar boundaries, reminder identity, goAsync/PI trust boundary, navigation generation fence, PII, accessibility, performance and test isolation. Fix every P0/P1/P2 through RED→GREEN before proceeding.

- [x] **Step 3: Update docs with verified facts only**

Mark M6 complete only if every gate is proved. Leave M7～M9 unchanged and keep iOS/Xiaomi/real TalkBack/real Launcher in their frozen later scope.

- [x] **Step 4: Run final quality gate and stale/link scans**

Expected: full quality gate exit 0, evidence checker GREEN, Markdown links GREEN, `git diff --check` clean, and no stale “M6 未开始” current-state claims.

- [x] **Step 5: Commit**

```bash
git add README.md docs
git commit -m "docs(m6): close anniversary milestone status" -m "Co-authored-by: codex"
```

## Plan self-review

- Every M6 design section maps to at least one task: calendar/occurrence (1～2), schema (3), lifecycle (4), pages/Today (5), reminder authority/runtime (6～7), recovery/performance (8), device/artifact evidence (9), status/review (10).
- Third-party types stay in one adapter; no M7/M8 schema or UI is prebuilt.
- Habit reminder compatibility is verified at Tasks 6～9 rather than inferred.
- Every production behavior begins with a focused RED and receives a GREEN command plus a commit checkpoint.
- API 28 and API 36 are both required; iOS build and Xiaomi remain explicitly deferred to M9.
