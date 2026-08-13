# M5 API 28 Bundled SQLite Compatibility Implementation Plan

**Status:** Complete on API 28 and API 36; fresh acceptance evidence is linked from the M5 matrices.

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:test-driven-development and superpowers:systematic-debugging to implement this plan task-by-task. Do not stage, commit, or push.

**Goal:** Make the Android native reminder/widget database paths and their test harnesses run on API 28 without changing schema version 3, contract SQL, or the pinned authority SHA.

**Architecture:** Replace direct Android framework SQLite access with one small internal adapter backed by `androidx.sqlite:sqlite-bundled:2.7.0`. Each operation owns a FULLMUTEX connection and keeps the existing short transaction boundaries, validation order, SQL text, and result mapping. Test fixtures use the same adapter; Android-version-specific test APIs are isolated behind test-only compatibility helpers.

**Tech Stack:** Kotlin 2.3.20, AndroidX SQLite Bundled 2.7.0, Android instrumentation on API 28 and API 36, Flutter/Drift schema v3.

---

### Task 1: Freeze the driver capability boundary

**Files:**
- Modify: `packages/dailygram_reminder_android/android/build.gradle`
- Create: `packages/dailygram_reminder_android/android/src/androidTest/kotlin/com/dailygram/reminder/storage/BundledSQLiteCapabilityTest.kt`

- [x] Add an API 28/36 instrumentation test that opens the bundled driver with `SQLITE_OPEN_READWRITE | SQLITE_OPEN_FULLMUTEX` and verifies `sqlite_version()`, `json_valid`, `json_type`, `json_extract`, `json_each`, modern UPSERT, read-only snapshot transactions, and `quick_check(1)`.
- [x] Run the focused API 28 test before the dependency/adapter exists and confirm RED for the missing bundled capability entry point.
- [x] Add the pinned official dependency `androidx.sqlite:sqlite-bundled:2.7.0`.
- [x] Implement only the capability helper needed by the test and rerun on API 28 and API 36 until GREEN.

### Task 2: Introduce the internal database adapter

**Files:**
- Create: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/storage/DailygramSqlite.kt`
- Create: `packages/dailygram_reminder_android/android/src/test/kotlin/com/dailygram/reminder/storage/DailygramSqliteJvmContractTest.kt`

- [x] Freeze a minimal connection API: open read-only/read-write, execute, query rows, prepared statement binding, affected-row count, begin/commit/rollback, close, and primary/extended result-code mapping.
- [x] Verify RED because the adapter does not exist.
- [x] Implement the adapter using one FULLMUTEX bundled connection per access scope; do not add a pool or schema-management behavior.
- [x] Verify statement reset/clear/close behavior and that exceptions never expose raw SQL or bound values.

### Task 3: Migrate validated access and production gateways

**Files:**
- Modify: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/storage/ValidatedDatabaseAccess.kt`
- Modify: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/storage/ReminderDatabaseGateway.kt`
- Modify: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/widget/WidgetDatabaseGateway.kt`
- Modify: `packages/dailygram_reminder_android/android/src/main/kotlin/com/dailygram/reminder/widget/WidgetRecordWriter.kt`
- Modify: affected JVM/instrumentation tests and observers only where their connection type changes.

- [x] Add a static contract test that production code has no `android.database.sqlite.SQLiteDatabase` import and that schemaVersion, contractVersion, authority JSON, and SHA remain unchanged.
- [x] Run the contract test and confirm RED against current direct framework imports.
- [x] Migrate `ValidatedDatabaseAccess` first, preserving open/configure/validate/quick-check/transaction ordering and closed error categories.
- [x] Migrate each gateway without changing any SQL literal or operation observer identifier.
- [x] Run focused API 28 database, reminder gateway, widget gateway, record writer, busy/corrupt/future-schema tests.

### Task 4: Migrate fixture and lock helpers

**Files:**
- Modify: Android plugin/app instrumentation fixture helpers that currently import `android.database.sqlite.SQLiteDatabase`.
- Modify: lock-service helpers only where needed to exercise the production bundled engine.

- [x] Add a fixture capability test that performs the real scheduled-notification insert, app-settings update, binding UPSERT, and record UPSERT on API 28.
- [x] Confirm current framework fixture path RED with the recorded JSON1/UPSERT errors.
- [x] Move fixture DML to the adapter while retaining the existing copied database bytes and cleanup behavior.
- [x] Verify cross-process busy, corrupt, future-schema, WAL reopen, and cleanup tests on API 28 and API 36.

### Task 5: Isolate test-only API-level differences

**Files:**
- Create or modify test-only compatibility helpers under `src/androidTest`.
- Modify the exact call sites found by the API audit.

- [x] Add focused RED tests for PackageManager typed/legacy flags, app-widget bind shell authorization and cleanup, notification permission behavior, exact-alarm capability, and mutable-list dequeue.
- [x] Use SDK-gated legacy overloads on API 28 and typed overloads on API 33+.
- [x] Replace `List.removeFirst()` with `removeAt(0)` where the static type is `MutableList`.
- [x] Keep notification mutation fail-closed: API 33+ requires explicit opt-in; API 28 must perform zero runtime-notification permission mutation.
- [x] Run each helper test on API 28 and API 36 before the full suite.

### Task 6: Verify interoperability and artifacts

**Files:**
- Modify: `tool/quality_gate.sh`
- Modify: `docs/contracts/DATABASE_CONTRACT.md`
- Modify: `docs/ARCHITECTURE.md`
- Modify: `docs/TOOLCHAIN.md`
- Modify: M5 API 28 evidence/status documents after fresh results exist.

- [x] Run Flutter-write/native-read, native-write/Flutter-read, read/read, busy timeout, crash/reopen, WAL checkpoint, and corruption mapping tests against the same file.
- [x] Run API 28 plugin/app full instrumentation, then API 36 plugin/app full instrumentation.
- [x] Run JVM contract tasks, Flutter full tests/analyze, and the complete quality gate.
- [x] Verify Debug/Release APK and AAR contain the expected bundled native libraries for supported ABIs and no test fixtures/classes.
- [x] Re-record performance/PSS baselines only if the frozen comparison process requires it; never learn a baseline from the verification run.
- [x] Update documentation with verified results. M5 is GO; physical-device checks remain in the frozen M9 scope.

## Self-review

- Schema/contract preservation is explicit in Tasks 1, 3, and 6.
- Production engine migration and test-only API compatibility are separate, so test fixes cannot mask production incompatibility.
- No migration, connection pool, Room adoption, schema rewrite, or authority SQL rewrite is introduced.
- Every behavior change starts with a focused failing test and receives API 28 plus API 36 verification.
- Git staging, commits, pushes, branch changes, and physical-device work are outside this plan.
