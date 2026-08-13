package com.dailygram.reminder.widget

import android.content.ContentValues
import android.content.Intent
import com.dailygram.reminder.storage.DailygramSqliteDatabase as SQLiteDatabase
import android.database.sqlite.SQLiteDatabaseLockedException
import android.os.SystemClock
import android.test.InstrumentationTestCase
import com.dailygram.reminder.storage.DatabaseContract
import com.dailygram.reminder.storage.DatabaseLockService
import java.io.File
import java.time.LocalDate
import java.time.ZoneOffset
import org.json.JSONArray
import org.json.JSONObject

@Suppress("DEPRECATION")
class WidgetDatabaseGatewayTest : InstrumentationTestCase() {
    private val targetContext get() = instrumentation.targetContext
    private val databaseFile get() = DatabaseContract.databaseFile(targetContext)

    override fun setUp() {
        super.setUp()
        clearBindingEpochs()
        deleteDatabaseAndSidecars()
    }

    override fun tearDown() {
        deleteDatabaseAndSidecars()
        clearBindingEpochs()
        super.tearDown()
    }

    fun testSmallTodayReturnsOnlyCounts() {
        installFixture("schema_v3.sqlite")
        replaceProjectionFixture()
        val gateway = WidgetDatabaseGateway(targetContext)
        gateway.upsertBinding(101, WidgetKind.TODAY_LIST, null, WidgetSizeClass.SMALL, NOW_UTC)

        val result = gateway.readProjection(101, NOW_UTC, "UTC")

        assertTrue(result is WidgetProjectionResult.Today)
        result as WidgetProjectionResult.Today
        assertEquals("2026-08-11", result.projection.businessDate)
        assertEquals(3L, result.projection.completed)
        assertEquals(5L, result.projection.total)
        assertTrue(result.projection.items.isEmpty())
        assertEquals(0L, result.projection.overflowCount)
    }

    fun testMediumAndLargeAreBoundedAndUseFrozenOrderingAndEligibility() {
        installFixture("schema_v3.sqlite")
        replaceProjectionFixture()
        val gateway = WidgetDatabaseGateway(targetContext)
        gateway.upsertBinding(102, WidgetKind.TODAY_LIST, null, WidgetSizeClass.MEDIUM, NOW_UTC)
        gateway.upsertBinding(103, WidgetKind.TODAY_LIST, null, WidgetSizeClass.LARGE, NOW_UTC)

        val medium = gateway.readProjection(102, NOW_UTC, "UTC") as WidgetProjectionResult.Today
        val large = gateway.readProjection(103, NOW_UTC, "UTC") as WidgetProjectionResult.Today

        assertEquals(listOf("due", "alpha", "complete"), medium.projection.items.map { it.habitId })
        assertEquals(2L, medium.projection.overflowCount)
        assertEquals(
            listOf("due", "alpha", "complete", "complete-later", "long-quota"),
            large.projection.items.map { it.habitId },
        )
        assertEquals(0L, large.projection.overflowCount)
        assertFalse(large.projection.items.any { it.habitId in setOf("paused", "archived", "future", "offday") })
    }

    fun testSingleProjectionKeepsLongValuesAndUsesOneBoundedWeekReadPerTable() {
        installFixture("schema_v3.sqlite")
        replaceProjectionFixture()
        val operations = mutableListOf<String>()
        val gateway = WidgetDatabaseGateway(targetContext) { operation, _ -> operations += operation }
        gateway.upsertBinding(
            104,
            WidgetKind.SINGLE_HABIT,
            "long-quota",
            WidgetSizeClass.LARGE,
            NOW_UTC,
        )

        val result = gateway.readProjection(104, NOW_UTC, "UTC")

        assertTrue(result is WidgetProjectionResult.SingleHabit)
        result as WidgetProjectionResult.SingleHabit
        assertEquals("Long quota", result.projection.name)
        assertEquals(5_000_000_000L, result.projection.valueMilli)
        assertEquals(4_000_000_000L, result.projection.targetValueMilli)
        assertEquals(2L, result.projection.weeklyCompletedDays)
        assertEquals(3L, result.projection.weeklyTargetDays)
        assertEquals(WidgetRecordType.NUMBER, result.projection.recordType)
        assertEquals(3_000_000_000L, result.projection.stepMilli)
        assertEquals(1, operations.count { it == "read_widget_week_records" })
        assertEquals(1, operations.count { it == "read_widget_week_schedule_versions" })
        assertEquals(1, operations.count { it == "read_widget_week_pauses" })
    }

    fun testSingleProjectionExplicitlyDisablesRecordingWhenPausedOrOffWeekday() {
        installFixture("schema_v3.sqlite")
        replaceProjectionFixture()
        val gateway = WidgetDatabaseGateway(targetContext)
        gateway.upsertBinding(104, WidgetKind.SINGLE_HABIT, "alpha", WidgetSizeClass.MEDIUM, NOW_UTC)
        val active = gateway.readProjection(104, NOW_UTC, "UTC")
            as WidgetProjectionResult.SingleHabit
        gateway.upsertBinding(104, WidgetKind.SINGLE_HABIT, "paused", WidgetSizeClass.MEDIUM, NOW_UTC + 1)
        val paused = gateway.readProjection(104, NOW_UTC, "UTC")
            as WidgetProjectionResult.SingleHabit
        gateway.upsertBinding(104, WidgetKind.SINGLE_HABIT, "offday", WidgetSizeClass.MEDIUM, NOW_UTC + 2)
        val offWeekday = gateway.readProjection(104, NOW_UTC, "UTC")
            as WidgetProjectionResult.SingleHabit

        assertEquals(WidgetSingleHabitAvailability.RECORDABLE, active.projection.availability)
        assertEquals(WidgetSingleHabitAvailability.PAUSED, paused.projection.availability)
        assertEquals(
            WidgetSingleHabitAvailability.NOT_SCHEDULED,
            offWeekday.projection.availability,
        )
    }

    fun testBindingsValidateShapeAndNeverPartiallySave() {
        installFixture("schema_v3.sqlite")
        replaceProjectionFixture()
        val gateway = WidgetDatabaseGateway(targetContext)

        val invalidWrites = listOf<() -> Unit>(
            { gateway.upsertBinding(0, WidgetKind.TODAY_LIST, null, WidgetSizeClass.SMALL, NOW_UTC) },
            { gateway.upsertBinding(105, WidgetKind.TODAY_LIST, "alpha", WidgetSizeClass.SMALL, NOW_UTC) },
            { gateway.upsertBinding(106, WidgetKind.SINGLE_HABIT, null, WidgetSizeClass.SMALL, NOW_UTC) },
            { gateway.upsertBinding(107, WidgetKind.SINGLE_HABIT, "missing", WidgetSizeClass.SMALL, NOW_UTC) },
            { gateway.upsertBinding(108, WidgetKind.SINGLE_HABIT, "archived", WidgetSizeClass.SMALL, NOW_UTC) },
            { gateway.upsertBinding(109, WidgetKind.SINGLE_HABIT, "alpha", WidgetSizeClass.SMALL, -1L) },
        )
        invalidWrites.forEach { operation -> assertTrue(runCatching(operation).isFailure) }
        assertEquals(0L, bindingCountFrom(105))

        assertEquals(WidgetBindingMutationResult.APPLIED, gateway.upsertBinding(110, WidgetKind.SINGLE_HABIT, "alpha", WidgetSizeClass.MEDIUM, NOW_UTC))
        assertEquals(WidgetBindingMutationResult.APPLIED, gateway.upsertBinding(110, WidgetKind.TODAY_LIST, null, WidgetSizeClass.LARGE, NOW_UTC + 1))
        assertEquals(listOf("today_list", null, "large", (NOW_UTC + 2).toString()), bindingSnapshot(110))
        val deleteIdentity = WidgetBindingDeleteIdentity(
            110,
            WidgetKind.TODAY_LIST,
            NOW_UTC + 2,
        )
        assertEquals(WidgetBindingMutationResult.APPLIED, gateway.deleteBinding(deleteIdentity))
        assertEquals(WidgetBindingMutationResult.NOT_FOUND, gateway.deleteBinding(deleteIdentity))
        assertTrue(
            runCatching {
                WidgetBindingDeleteIdentity(0, WidgetKind.TODAY_LIST, NOW_UTC)
            }.isFailure,
        )
    }

    fun testReconcileBindingUsesFullSnapshotCasAndNeverOverwritesReusedId() {
        installFixture("schema_v3.sqlite")
        replaceProjectionFixture()
        val operations = mutableListOf<String>()
        val gateway = WidgetDatabaseGateway(targetContext) { operation, _ ->
            operations += operation
        }
        gateway.upsertBinding(
            149,
            WidgetKind.SINGLE_HABIT,
            "alpha",
            WidgetSizeClass.MEDIUM,
            NOW_UTC,
        )
        val expected = (gateway.readBindings() as WidgetBindingsResult.Success)
            .bindings.single { it.platformWidgetId == 149 }
        gateway.upsertBinding(
            149,
            WidgetKind.TODAY_LIST,
            null,
            WidgetSizeClass.LARGE,
            NOW_UTC + 10,
        )
        operations.clear()

        assertEquals(
            WidgetBindingCasResult.STALE,
            gateway.reconcileBindingIfUnchanged(
                platformWidgetId = 149,
                kind = WidgetKind.SINGLE_HABIT,
                habitId = "alpha",
                sizeClass = WidgetSizeClass.LARGE,
                updatedAtUtc = NOW_UTC + 20,
                expected = expected,
            ),
        )
        assertEquals(listOf("read_widget_reconcile_binding"), operations)
        assertEquals(
            listOf("today_list", null, "large", (NOW_UTC + 11).toString()),
            bindingSnapshot(149),
        )

        val current = (gateway.readBindings() as WidgetBindingsResult.Success)
            .bindings.single { it.platformWidgetId == 149 }
        operations.clear()
        assertEquals(
            WidgetBindingCasResult.APPLIED,
            gateway.reconcileBindingIfUnchanged(
                platformWidgetId = 149,
                kind = WidgetKind.SINGLE_HABIT,
                habitId = "alpha",
                sizeClass = WidgetSizeClass.MEDIUM,
                updatedAtUtc = NOW_UTC + 30,
                expected = current,
            ),
        )
        assertEquals(
            listOf(
                "read_widget_reconcile_binding",
                "read_widget_reconcile_habit",
                "reconcile_widget_binding",
            ),
            operations,
        )
    }

    fun testConfigurationListsAllAndOnlyActiveHabitsAndPreservesExistingSelection() {
        installFixture("schema_v3.sqlite")
        replaceProjectionFixture()
        val gateway = WidgetDatabaseGateway(targetContext)
        gateway.upsertBinding(
            150,
            WidgetKind.SINGLE_HABIT,
            "future",
            WidgetSizeClass.MEDIUM,
            NOW_UTC,
        )

        val result = gateway.readSingleHabitConfiguration(150)

        assertTrue(result is WidgetConfigurationResult.Success)
        result as WidgetConfigurationResult.Success
        assertEquals("future", result.snapshot.selectedHabitId)
        assertEquals(
            listOf(
                "alpha",
                "complete",
                "due",
                "complete-later",
                "paused",
                "future",
                "offday",
                "long-quota",
            ),
            result.snapshot.habits.map { it.id },
        )
        assertFalse(result.snapshot.habits.any { it.id == "archived" })
        assertTrue(requireNotNull(result.snapshot.bindingEpoch) >= NOW_UTC)
    }

    fun testConfigurationSaveUsesExpectedEpochAndCannotOverwriteAReusedId() {
        installFixture("schema_v3.sqlite")
        replaceProjectionFixture()
        val gateway = WidgetDatabaseGateway(targetContext)
        gateway.upsertBinding(
            151,
            WidgetKind.SINGLE_HABIT,
            "alpha",
            WidgetSizeClass.MEDIUM,
            NOW_UTC,
        )
        val loaded = (gateway.readSingleHabitConfiguration(151) as WidgetConfigurationResult.Success)
            .snapshot

        gateway.upsertBinding(
            151,
            WidgetKind.SINGLE_HABIT,
            "future",
            WidgetSizeClass.LARGE,
            NOW_UTC + 1,
        )
        assertEquals(
            WidgetConfigurationSaveResult.Stale,
            gateway.saveSingleHabitConfiguration(
                platformWidgetId = 151,
                habitId = "paused",
                sizeClass = WidgetSizeClass.SMALL,
                updatedAtUtc = NOW_UTC + 2,
                expectedBindingEpoch = loaded.bindingEpoch,
            ),
        )
        val current = (gateway.readBindings() as WidgetBindingsResult.Success).bindings.single()
        assertEquals("future", current.habitId)
        assertEquals(WidgetSizeClass.LARGE, current.sizeClass)

        assertTrue(
            gateway.saveSingleHabitConfiguration(
                platformWidgetId = 151,
                habitId = "paused",
                sizeClass = WidgetSizeClass.SMALL,
                updatedAtUtc = NOW_UTC + 3,
                expectedBindingEpoch = current.updatedAtUtc,
            ) is WidgetConfigurationSaveResult.Applied,
        )
        assertEquals(
            "paused",
            (gateway.readBindings() as WidgetBindingsResult.Success).bindings.single().habitId,
        )
    }

    fun testConfigurationSaveReturnsAllocatedEpochAndRollbackIsSingleCasMutation() {
        installFixture("schema_v3.sqlite")
        replaceProjectionFixture()
        val gateway = WidgetDatabaseGateway(targetContext)

        val created = gateway.saveSingleHabitConfiguration(
            platformWidgetId = 152,
            habitId = "alpha",
            sizeClass = WidgetSizeClass.SMALL,
            updatedAtUtc = NOW_UTC,
            expectedBindingEpoch = null,
        ) as WidgetConfigurationSaveResult.Applied
        val createdRow = (gateway.readBindings() as WidgetBindingsResult.Success).bindings.single()
        assertEquals(created.bindingEpoch, createdRow.updatedAtUtc)

        val removed = gateway.rollbackSingleHabitConfiguration(
            platformWidgetId = 152,
            expectedAppliedEpoch = created.bindingEpoch,
            originalBinding = null,
            requestedNowUtc = NOW_UTC + 1L,
        )
        assertEquals(WidgetConfigurationRollbackResult.Applied(bindingEpoch = null), removed)
        assertTrue((gateway.readBindings() as WidgetBindingsResult.Success).bindings.isEmpty())

        val original = gateway.saveSingleHabitConfiguration(
            platformWidgetId = 152,
            habitId = "alpha",
            sizeClass = WidgetSizeClass.SMALL,
            updatedAtUtc = NOW_UTC + 2L,
            expectedBindingEpoch = null,
        ) as WidgetConfigurationSaveResult.Applied
        val replacement = gateway.saveSingleHabitConfiguration(
            platformWidgetId = 152,
            habitId = "future",
            sizeClass = WidgetSizeClass.LARGE,
            updatedAtUtc = NOW_UTC + 3L,
            expectedBindingEpoch = original.bindingEpoch,
        ) as WidgetConfigurationSaveResult.Applied
        val restored = gateway.rollbackSingleHabitConfiguration(
            platformWidgetId = 152,
            expectedAppliedEpoch = replacement.bindingEpoch,
            originalBinding = WidgetConfigurationOriginalBinding(
                habitId = "alpha",
                sizeClass = WidgetSizeClass.SMALL,
                epoch = original.bindingEpoch,
            ),
            requestedNowUtc = NOW_UTC + 4L,
        ) as WidgetConfigurationRollbackResult.Applied
        val restoredRow = (gateway.readBindings() as WidgetBindingsResult.Success).bindings.single()
        assertEquals(restored.bindingEpoch, restoredRow.updatedAtUtc)
        assertEquals("alpha", restoredRow.habitId)
        assertEquals(WidgetSizeClass.SMALL, restoredRow.sizeClass)

        val concurrent = gateway.saveSingleHabitConfiguration(
            platformWidgetId = 152,
            habitId = "future",
            sizeClass = WidgetSizeClass.MEDIUM,
            updatedAtUtc = NOW_UTC + 5L,
            expectedBindingEpoch = restored.bindingEpoch,
        ) as WidgetConfigurationSaveResult.Applied
        assertEquals(
            WidgetConfigurationRollbackResult.Stale,
            gateway.rollbackSingleHabitConfiguration(
                platformWidgetId = 152,
                expectedAppliedEpoch = replacement.bindingEpoch,
                originalBinding = WidgetConfigurationOriginalBinding(
                    habitId = "alpha",
                    sizeClass = WidgetSizeClass.SMALL,
                    epoch = checkNotNull(restored.bindingEpoch),
                ),
                requestedNowUtc = NOW_UTC + 6L,
            ),
        )
        assertEquals(
            concurrent.bindingEpoch,
            (gateway.readBindings() as WidgetBindingsResult.Success).bindings.single().updatedAtUtc,
        )
    }

    fun testConditionalDeleteCannotRemoveAReusedWidgetBinding() {
        installFixture("schema_v3.sqlite")
        replaceProjectionFixture()
        val gateway = WidgetDatabaseGateway(targetContext)
        gateway.upsertBinding(
            111,
            WidgetKind.SINGLE_HABIT,
            "alpha",
            WidgetSizeClass.MEDIUM,
            NOW_UTC,
        )
        val oldEpoch = (gateway.readBindings() as WidgetBindingsResult.Success)
            .bindings.single().updatedAtUtc
        val oldIdentity = WidgetBindingDeleteIdentity(
            111,
            WidgetKind.SINGLE_HABIT,
            oldEpoch,
        )
        gateway.upsertBinding(
            111,
            WidgetKind.SINGLE_HABIT,
            "alpha",
            WidgetSizeClass.MEDIUM,
            NOW_UTC,
        )

        assertEquals(WidgetBindingMutationResult.NOT_FOUND, gateway.deleteBinding(oldIdentity))
        val current = (gateway.readBindings() as WidgetBindingsResult.Success).bindings.single()
        assertEquals("alpha", current.habitId)
        assertEquals(WidgetSizeClass.MEDIUM, current.sizeClass)
        assertEquals(NOW_UTC + 2, current.updatedAtUtc)
    }

    fun testBindingUpsertAtMaximumTimestampFailsClosedWithoutPartialWrite() {
        installFixture("schema_v3.sqlite")
        replaceProjectionFixture()
        val gateway = WidgetDatabaseGateway(targetContext)
        exec(
            "INSERT INTO widget_bindings " +
                "(platform_widget_id, kind, habit_id, size_class, updated_at_utc) " +
                "VALUES (?, ?, ?, ?, ?)",
            arrayOf(112, "single_habit", "alpha", "medium", Long.MAX_VALUE),
        )

        assertTrue(
            runCatching {
                gateway.upsertBinding(
                    112,
                    WidgetKind.SINGLE_HABIT,
                    "long-quota",
                    WidgetSizeClass.LARGE,
                    NOW_UTC,
                )
            }.isFailure,
        )
        val current = (gateway.readBindings() as WidgetBindingsResult.Success).bindings.single()
        assertEquals("alpha", current.habitId)
        assertEquals(WidgetSizeClass.MEDIUM, current.sizeClass)
        assertEquals(Long.MAX_VALUE, current.updatedAtUtc)
    }

    fun testBindingEpochPersistsAcrossStoreRecreation() {
        val first = WidgetBindingEpochStore(targetContext).nextEpoch(
            113,
            WidgetKind.SINGLE_HABIT,
            NOW_UTC,
            existingRowEpoch = null,
        )
        val second = WidgetBindingEpochStore(targetContext).nextEpoch(
            113,
            WidgetKind.SINGLE_HABIT,
            NOW_UTC,
            existingRowEpoch = null,
        )

        assertEquals(NOW_UTC + 1, first)
        assertEquals(NOW_UTC + 2, second)
    }

    fun testEpochCommitFailureAndMaximumPreventEveryDatabaseWrite() {
        installFixture("schema_v3.sqlite")
        replaceProjectionFixture()
        val operations = mutableListOf<String>()
        val failingStore = WidgetBindingEpochStore(
            targetContext,
            commitOverride = { _, _ -> false },
        )
        val gateway = WidgetDatabaseGateway(
            targetContext,
            queryObserver = { operation, _ -> operations += operation },
            epochStore = failingStore,
        )

        assertTrue(
            runCatching {
                gateway.upsertBinding(
                    114,
                    WidgetKind.SINGLE_HABIT,
                    "alpha",
                    WidgetSizeClass.MEDIUM,
                    NOW_UTC,
                )
            }.isFailure,
        )
        assertFalse("upsert_widget_binding" in operations)
        assertEquals(0L, bindingCountFrom(114))
        assertTrue(
            runCatching {
                WidgetBindingEpochStore(targetContext).nextEpoch(
                    115,
                    WidgetKind.TODAY_LIST,
                    Long.MAX_VALUE,
                    existingRowEpoch = null,
                )
            }.isFailure,
        )
        assertEquals(0L, bindingCountFrom(115))
    }

    fun testMissingOrStaleBindingsAndUnsafeDatabasesReturnClosedResults() {
        installFixture("schema_v3.sqlite")
        replaceProjectionFixture()
        val gateway = WidgetDatabaseGateway(targetContext)
        assertEquals(WidgetProjectionResult.NeedsConfiguration, gateway.readProjection(999, NOW_UTC, "UTC"))
        gateway.upsertBinding(111, WidgetKind.SINGLE_HABIT, "alpha", WidgetSizeClass.SMALL, NOW_UTC)
        exec("UPDATE habits SET status = 'archived' WHERE id = 'alpha'")
        assertEquals(WidgetProjectionResult.NeedsConfiguration, gateway.readProjection(111, NOW_UTC, "UTC"))
        exec("DELETE FROM habits WHERE id = 'alpha'")
        assertEquals(WidgetProjectionResult.NeedsConfiguration, gateway.readProjection(111, NOW_UTC, "UTC"))

        listOf<Pair<String, () -> List<Pair<File, ByteArray>>>>(
            "missing" to { deleteDatabaseAndSidecars(); emptyList() },
            "future" to {
                deleteDatabaseAndSidecars()
                installFixture("future_schema.sqlite")
                preservedDatabaseFiles("future")
            },
            "corrupt" to {
                deleteDatabaseAndSidecars()
                databaseFile.parentFile?.mkdirs()
                databaseFile.writeBytes("corrupt-main-database".toByteArray())
                preservedDatabaseFiles("corrupt")
            },
        ).forEach { (_, arrange) ->
            val preservedFiles = arrange()
            assertTrue(
                WidgetDatabaseGateway(targetContext).readProjection(1, NOW_UTC, "UTC") is
                    WidgetProjectionResult.Unavailable,
            )
            preservedFiles.forEach { (file, expectedBytes) ->
                assertTrue("Removed ${file.name}", file.isFile)
                assertTrue("Changed ${file.name}", expectedBytes.contentEquals(file.readBytes()))
            }
        }
    }

    fun testBusyProjectionReturnsClosedResultWithoutChangingDatabase() {
        installFixture("schema_v3.sqlite")
        replaceProjectionFixture()
        WidgetDatabaseGateway(targetContext).upsertBinding(112, WidgetKind.TODAY_LIST, null, WidgetSizeClass.MEDIUM, NOW_UTC)
        val before = databaseFile.readBytes()
        val gateway = WidgetDatabaseGateway(targetContext) { operation, _ ->
            if (operation == "read_widget_binding") {
                throw SQLiteDatabaseLockedException("injected busy classification")
            }
        }
        val result = gateway.readProjection(112, NOW_UTC, "UTC")

        assertEquals(
            WidgetProjectionUnavailableReason.DATABASE_BUSY,
            (result as WidgetProjectionResult.Unavailable).reason,
        )
        assertTrue(before.contentEquals(databaseFile.readBytes()))
    }

    fun testProjectionFailureReasonsDistinguishMissingBusyUpgradeAndError() {
        deleteDatabaseAndSidecars()
        assertEquals(
            WidgetProjectionUnavailableReason.DATABASE_MISSING,
            (WidgetDatabaseGateway(targetContext).readProjection(1, NOW_UTC, "UTC") as
                WidgetProjectionResult.Unavailable).reason,
        )

        installFixture("future_schema.sqlite")
        assertEquals(
            WidgetProjectionUnavailableReason.UPGRADE_REQUIRED,
            (WidgetDatabaseGateway(targetContext).readProjection(1, NOW_UTC, "UTC") as
                WidgetProjectionResult.Unavailable).reason,
        )

        deleteDatabaseAndSidecars()
        databaseFile.parentFile?.mkdirs()
        databaseFile.writeBytes("corrupt-main-database".toByteArray())
        assertEquals(
            WidgetProjectionUnavailableReason.ERROR,
            (WidgetDatabaseGateway(targetContext).readProjection(1, NOW_UTC, "UTC") as
                WidgetProjectionResult.Unavailable).reason,
        )

        deleteDatabaseAndSidecars()
        installFixture("schema_v3.sqlite")
        replaceProjectionFixture()
        WidgetDatabaseGateway(targetContext).upsertBinding(
            116,
            WidgetKind.TODAY_LIST,
            null,
            WidgetSizeClass.MEDIUM,
            NOW_UTC,
        )
        val busy = WidgetDatabaseGateway(targetContext) { operation, _ ->
            if (operation == "read_widget_binding") {
                throw SQLiteDatabaseLockedException("injected busy classification")
            }
        }
        assertEquals(
            WidgetProjectionUnavailableReason.DATABASE_BUSY,
            (busy.readProjection(116, NOW_UTC, "UTC") as WidgetProjectionResult.Unavailable).reason,
        )
    }

    fun testReadBindingsUsesOneFrozenQueryAndReturnsValidatedImmutableSnapshots() {
        installFixture("schema_v3.sqlite")
        replaceProjectionFixture()
        val operations = mutableListOf<String>()
        val gateway = WidgetDatabaseGateway(targetContext) { operation, _ -> operations += operation }
        gateway.upsertBinding(117, WidgetKind.TODAY_LIST, null, WidgetSizeClass.MEDIUM, NOW_UTC)
        gateway.upsertBinding(
            118,
            WidgetKind.SINGLE_HABIT,
            "alpha",
            WidgetSizeClass.SMALL,
            NOW_UTC + 1,
        )
        operations.clear()

        val result = gateway.readBindings()

        assertTrue(result is WidgetBindingsResult.Success)
        result as WidgetBindingsResult.Success
        assertEquals(listOf(117, 118), result.bindings.map { it.platformWidgetId })
        assertEquals(
            listOf(WidgetKind.TODAY_LIST, WidgetKind.SINGLE_HABIT),
            result.bindings.map { it.kind },
        )
        assertEquals(listOf(null, "alpha"), result.bindings.map { it.habitId })
        assertEquals(listOf(WidgetSizeClass.MEDIUM, WidgetSizeClass.SMALL), result.bindings.map { it.sizeClass })
        assertEquals(1, operations.count { it == "read_widget_bindings" })
        assertTrue(result.bindings is java.util.RandomAccess)
    }

    fun testSingleBindingValidatesActiveHabitInsideExactWriteTransactionBeforeUpsert() {
        installFixture("schema_v3.sqlite")
        replaceProjectionFixture()
        val observations = mutableListOf<Pair<String, Boolean>>()
        val gateway = WidgetDatabaseGateway(targetContext) { operation, database ->
            if (operation in setOf("read_widget_binding_habit", "upsert_widget_binding")) {
                observations += operation to database.inTransaction()
            }
        }

        gateway.upsertBinding(
            114,
            WidgetKind.SINGLE_HABIT,
            "alpha",
            WidgetSizeClass.MEDIUM,
            NOW_UTC,
        )

        assertEquals(
            listOf(
                "read_widget_binding_habit" to true,
                "upsert_widget_binding" to true,
            ),
            observations,
        )
    }

    fun testIndependentProcessArchiveIsLockedBetweenActiveValidationAndBindingUpsert() {
        val testStartedAt = SystemClock.elapsedRealtime()
        val testDeadline = testStartedAt + 5_000L
        installFixture("schema_v3.sqlite")
        replaceProjectionFixture()
        val controlAttempt = runIndependentArchiveAttempt(testDeadline)

        assertEquals(DatabaseLockService.RESULT_COMMITTED, controlAttempt.first)
        assertTrue("Control archive attempt exceeded 2 seconds.", controlAttempt.second <= 2_000L)
        assertEquals("archived", queryString("SELECT status FROM habits WHERE id = 'alpha'"))

        deleteDatabaseAndSidecars()
        installFixture("schema_v3.sqlite")
        replaceProjectionFixture()
        var lockedAttempt: Pair<String, Long>? = null
        val gateway = WidgetDatabaseGateway(targetContext) { operation, _ ->
            if (operation == "read_widget_binding_habit") {
                lockedAttempt = runIndependentArchiveAttempt(testDeadline)
            }
        }
        val mutation = gateway.upsertBinding(
            115,
            WidgetKind.SINGLE_HABIT,
            "alpha",
            WidgetSizeClass.MEDIUM,
            NOW_UTC,
        )
        val blocked = checkNotNull(lockedAttempt)

        assertEquals(DatabaseLockService.RESULT_LOCKED, blocked.first)
        assertTrue("Locked archive attempt exceeded 2 seconds.", blocked.second <= 2_000L)
        assertEquals(WidgetBindingMutationResult.APPLIED, mutation)
        assertEquals("active", queryString("SELECT status FROM habits WHERE id = 'alpha'"))
        assertEquals(1L, bindingCountFrom(115))
        assertTrue(
            "Control and locked archive attempts exceeded 5 seconds.",
            SystemClock.elapsedRealtime() <= testDeadline,
        )
    }

    fun testProjectionRejectsInvalidValuesInEverySelectedColumn() {
        val corruptions = listOf(
            "UPDATE habits SET unit = '' WHERE id = 'alpha'",
            "UPDATE habits SET color_token = '' WHERE id = 'alpha'",
            "UPDATE habit_reminder_configs SET follow_up_count = 4 WHERE habit_id = 'due'",
            "UPDATE habit_reminder_configs SET follow_up_interval_minutes = 11 WHERE habit_id = 'due'",
            "UPDATE widget_bindings SET updated_at_utc = -1 WHERE platform_widget_id = 113",
        )
        corruptions.forEach { corruption ->
            deleteDatabaseAndSidecars()
            installFixture("schema_v3.sqlite")
            replaceProjectionFixture()
            WidgetDatabaseGateway(targetContext).upsertBinding(
                113,
                WidgetKind.TODAY_LIST,
                null,
                WidgetSizeClass.MEDIUM,
                NOW_UTC,
            )
            execIgnoringChecks(corruption)

            assertEquals(
                corruption,
                WidgetProjectionUnavailableReason.ERROR,
                (WidgetDatabaseGateway(targetContext).readProjection(113, NOW_UTC, "UTC") as
                    WidgetProjectionResult.Unavailable).reason,
            )
        }
    }

    fun testSharedProjectionCasesDriveRealGatewayExpectedResults() {
        val projectionCases = JSONObject(
            targetContext.assets.open("widget_rules_v1.json").bufferedReader().use { it.readText() },
        ).getJSONArray("projection_cases")
        val expectedCapacities = mapOf("small" to 0, "medium" to 3, "large" to 50)

        for (index in 0 until projectionCases.length()) {
            deleteDatabaseAndSidecars()
            installFixture("schema_v3.sqlite")
            val case = projectionCases.getJSONObject(index)
            installSharedProjectionCase(case)
            val sizeClass = WidgetSizeClass.entries.single {
                it.databaseValue == case.getString("size_class")
            }
            val kind = case.getString("kind")
            val expected = case.getJSONObject("expected")
            val expectedVisible = expected.getJSONArray("visible_habit_ids").strings()
            val widgetId = 200 + index
            val gateway = WidgetDatabaseGateway(targetContext)
            gateway.upsertBinding(
                widgetId,
                if (kind == "today") WidgetKind.TODAY_LIST else WidgetKind.SINGLE_HABIT,
                if (kind == "today") null else expectedVisible.single(),
                sizeClass,
                NOW_UTC + index,
            )
            val businessDate = LocalDate.parse(case.getString("business_date"))
            val nowUtc = businessDate.atTime(12, 0).toInstant(ZoneOffset.UTC).toEpochMilli()
            val result = gateway.readProjection(widgetId, nowUtc, "UTC")

            if (kind == "today") {
                assertTrue(case.getString("id"), result is WidgetProjectionResult.Today)
                result as WidgetProjectionResult.Today
                val actualIds = result.projection.items.map { it.habitId }
                assertEquals(case.getString("id"), expectedVisible, actualIds)
                assertEquals(expected.getLong("overflow_count"), result.projection.overflowCount)
                assertEquals(
                    expected.getJSONArray("completed_habit_ids").length().toLong(),
                    result.projection.completed,
                )
                assertEquals(expected.getJSONArray("today_order").strings(), actualIds)
                assertTrue(
                    actualIds.none { it in expected.getJSONArray("paused_habit_ids").strings() },
                )
            } else {
                assertTrue(case.getString("id"), result is WidgetProjectionResult.SingleHabit)
                result as WidgetProjectionResult.SingleHabit
                assertEquals(expectedVisible.single(), result.projection.habitId)
                assertEquals(
                    expected.getLong("weekly_completed_days"),
                    result.projection.weeklyCompletedDays,
                )
            }
            assertEquals(
                expectedCapacities.getValue(sizeClass.databaseValue),
                case.getInt("capacity"),
            )
        }
    }

    private fun replaceProjectionFixture() {
        clearProjectionData()
        insertHabit("due", "Due", "count", 10_000, 1_000, 2, "active", "2026-08-01")
        insertHabit("alpha", "Alpha", "boolean", 1_000, 1_000, 0, "active", "2026-08-01")
        insertHabit("complete", "Complete", "duration", 60_000, 10_000, 1, "active", "2026-08-01")
        insertHabit("complete-later", "Complete later", "count", 2_000, 1_000, 3, "active", "2026-08-01")
        insertHabit("paused", "Paused", "boolean", 1_000, 1_000, 4, "active", "2026-08-01")
        insertHabit("archived", "Archived", "boolean", 1_000, 1_000, 5, "archived", "2026-08-01")
        insertHabit("future", "Future", "boolean", 1_000, 1_000, 6, "active", "2026-08-12")
        insertHabit("offday", "Off day", "boolean", 1_000, 1_000, 7, "active", "2026-08-01")
        insertHabit("long-quota", "Long quota", "number", 4_000_000_000L, 3_000_000_000L, 8, "active", "2026-08-01")
        listOf("due", "alpha", "complete", "complete-later", "paused", "archived", "future").forEach { insertWeekdaysSchedule(it, 127) }
        insertWeekdaysSchedule("offday", 1)
        insertQuotaSchedule("long-quota", 3, 4_000_000_000L)
        insertPause("paused", "2026-08-11", "2026-08-11")
        insertRecord("complete", "2026-08-11", 60_000, true)
        insertRecord("complete-later", "2026-08-11", 2_000, true)
        insertRecord("long-quota", "2026-08-10", 4_000_000_000L, true)
        insertRecord("long-quota", "2026-08-11", 5_000_000_000L, true)
        insertReminder("due", minuteOfDay = 0)
        insertReminder("alpha", minuteOfDay = 1439)
    }

    private fun clearProjectionData() {
        exec("DELETE FROM widget_bindings")
        exec("DELETE FROM habit_reminder_times")
        exec("DELETE FROM habit_reminder_configs")
        exec("DELETE FROM habit_pauses")
        exec("DELETE FROM habit_records")
        exec("DELETE FROM habit_schedule_versions")
        exec("DELETE FROM habits")
    }

    private fun installSharedProjectionCase(case: JSONObject) {
        clearProjectionData()
        val startsOn = case.getString("week_start")
        case.getJSONArray("habits").objects().forEach { habit ->
            insertHabit(
                habit.getString("id"),
                habit.getString("name"),
                habit.getString("record_type"),
                habit.getLong("target_value_milli"),
                habit.getLong("widget_step_milli"),
                habit.getLong("sort_order"),
                "active",
                startsOn,
            )
        }
        case.getJSONArray("schedule_versions").objects().forEach { schedule ->
            exec(
                "INSERT INTO habit_schedule_versions (id,habit_id,kind,weekdays_mask,weekly_target_days,daily_target_value_milli,effective_from,effective_until,created_at_utc) VALUES (?,?,?,?,?,?,?,?,?)",
                arrayOf(
                    schedule.getString("id"),
                    schedule.getString("habit_id"),
                    schedule.getString("kind"),
                    schedule.getLong("weekdays_mask"),
                    schedule.getLong("weekly_target_days"),
                    schedule.getLong("daily_target_value_milli"),
                    schedule.getString("effective_from"),
                    schedule.optString("effective_until").takeUnless { schedule.isNull("effective_until") },
                    NOW_UTC,
                ),
            )
        }
        case.getJSONArray("pauses").objects().forEach { pause ->
            insertPause(
                pause.getString("habit_id"),
                pause.getString("starts_on"),
                pause.optString("ends_on").takeUnless { pause.isNull("ends_on") },
            )
        }
        case.getJSONArray("records").objects().forEach { record ->
            insertRecord(
                record.getString("habit_id"),
                record.getString("business_date"),
                record.getLong("value_milli"),
                record.getInt("is_complete") == 1,
            )
        }
    }

    private fun insertHabit(id: String, name: String, type: String, target: Long, step: Long, order: Long, status: String, startsOn: String) {
        exec("INSERT INTO habits (id,name,record_type,unit,target_value_milli,widget_step_milli,color_token,sort_order,status,starts_on,created_at_utc,updated_at_utc) VALUES (?,?,?,?,?,?,?,?,?,?,?,?)", arrayOf(id, name, type, "unit", target, step, "blue", order, status, startsOn, NOW_UTC, NOW_UTC))
    }

    private fun insertWeekdaysSchedule(habitId: String, mask: Long) {
        val target = if (habitId == "complete") 60_000L else if (habitId == "complete-later") 2_000L else if (habitId == "due") 10_000L else 1_000L
        exec("INSERT INTO habit_schedule_versions (id,habit_id,kind,weekdays_mask,weekly_target_days,daily_target_value_milli,effective_from,effective_until,created_at_utc) VALUES (?,?,?,?,?,?,?,?,?)", arrayOf("schedule-$habitId", habitId, "weekdays", mask, java.lang.Long.bitCount(mask).toLong(), target, "2026-08-01", null, NOW_UTC))
    }

    private fun insertQuotaSchedule(habitId: String, targetDays: Long, target: Long) {
        exec("INSERT INTO habit_schedule_versions (id,habit_id,kind,weekdays_mask,weekly_target_days,daily_target_value_milli,effective_from,effective_until,created_at_utc) VALUES (?,?,?,?,?,?,?,?,?)", arrayOf("schedule-$habitId", habitId, "weekly_quota", 0, targetDays, target, "2026-08-03", null, NOW_UTC))
    }

    private fun insertPause(habitId: String, startsOn: String, endsOn: String?) {
        exec("INSERT INTO habit_pauses (id,habit_id,starts_on,ends_on,created_at_utc) VALUES (?,?,?,?,?)", arrayOf("pause-$habitId", habitId, startsOn, endsOn, NOW_UTC))
    }

    private fun insertRecord(habitId: String, date: String, value: Long, complete: Boolean) {
        exec("INSERT INTO habit_records (habit_id,business_date,value_milli,is_complete,timezone_id,utc_offset_minutes,created_at_utc,updated_at_utc,write_source) VALUES (?,?,?,?,?,?,?,?,?)", arrayOf(habitId, date, value, if (complete) 1 else 0, "UTC", 0, NOW_UTC, NOW_UTC, "app"))
    }

    private fun insertReminder(habitId: String, minuteOfDay: Long) {
        exec("INSERT INTO habit_reminder_configs (habit_id,enabled,follow_up_count,follow_up_interval_minutes,created_at_utc,updated_at_utc) VALUES (?,1,0,30,?,?)", arrayOf(habitId, NOW_UTC, NOW_UTC))
        exec("INSERT INTO habit_reminder_times (id,habit_id,minute_of_day,created_at_utc,updated_at_utc) VALUES (?,?,?,?,?)", arrayOf("time-$habitId", habitId, minuteOfDay, NOW_UTC, NOW_UTC))
    }

    private fun exec(sql: String, args: Array<Any?> = emptyArray()) {
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { it.execSQL(sql, args) }
    }

    private fun execIgnoringChecks(sql: String) {
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READWRITE).use {
            it.execSQL("PRAGMA ignore_check_constraints = ON")
            try {
                it.execSQL(sql)
            } finally {
                it.execSQL("PRAGMA ignore_check_constraints = OFF")
            }
        }
    }

    private fun bindingCountFrom(widgetId: Int): Long = queryLong("SELECT COUNT(*) FROM widget_bindings WHERE platform_widget_id >= ?", arrayOf(widgetId.toString()))

    private fun clearBindingEpochs() {
        assertTrue(
            targetContext.getSharedPreferences(
                WidgetBindingEpochStore.PREFERENCES_NAME,
                android.content.Context.MODE_PRIVATE,
            ).edit().clear().commit(),
        )
    }

    private fun bindingSnapshot(widgetId: Int): List<String?> = SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READONLY).use { database ->
        database.rawQuery("SELECT kind,habit_id,size_class,updated_at_utc FROM widget_bindings WHERE platform_widget_id = ?", arrayOf(widgetId.toString())).use { cursor ->
            check(cursor.moveToFirst())
            (0 until cursor.columnCount).map { if (cursor.isNull(it)) null else cursor.getString(it) }
        }
    }

    private fun queryLong(sql: String, args: Array<String>): Long = SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READONLY).use { database ->
        database.rawQuery(sql, args).use { cursor -> check(cursor.moveToFirst()); cursor.getLong(0) }
    }

    private fun queryString(sql: String): String = SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READONLY).use { database ->
        database.rawQuery(sql, null).use { cursor -> check(cursor.moveToFirst()); cursor.getString(0) }
    }

    private fun awaitMarkerBeforeDeadline(marker: File, deadline: Long) {
        while (SystemClock.elapsedRealtime() < deadline) {
            if (marker.isFile) return
            Thread.sleep(20)
        }
        fail("Timed out waiting for ${marker.name}.")
    }

    private fun runIndependentArchiveAttempt(testDeadline: Long): Pair<String, Long> {
        val startedMarker = File(
            targetContext.filesDir,
            DatabaseLockService.WIDGET_ATTEMPT_STARTED_FILE,
        )
        val resultMarker = File(
            targetContext.filesDir,
            DatabaseLockService.WIDGET_ATTEMPT_RESULT_FILE,
        )
        startedMarker.delete()
        resultMarker.delete()
        val startedAt = SystemClock.elapsedRealtime()
        val attemptDeadline = minOf(startedAt + 2_000L, testDeadline)
        return try {
            targetContext.startService(
                Intent(targetContext, DatabaseLockService::class.java).setAction(
                    DatabaseLockService.ACTION_ATTEMPT_WIDGET_WRITE,
                ),
            )
            awaitMarkerBeforeDeadline(startedMarker, attemptDeadline)
            awaitMarkerBeforeDeadline(resultMarker, attemptDeadline)
            resultMarker.readText() to (SystemClock.elapsedRealtime() - startedAt)
        } finally {
            targetContext.stopService(Intent(targetContext, DatabaseLockService::class.java))
            startedMarker.delete()
            resultMarker.delete()
        }
    }

    private fun installFixture(name: String) {
        databaseFile.parentFile?.mkdirs()
        targetContext.assets.open(name).use { input -> databaseFile.outputStream().use(input::copyTo) }
    }

    private fun preservedDatabaseFiles(label: String): List<Pair<File, ByteArray>> {
        val files = mutableListOf(databaseFile to databaseFile.readBytes())
        listOf("-wal", "-shm", "-journal").forEach { suffix ->
            val bytes = "$label$suffix".toByteArray()
            val file = File(databaseFile.path + suffix)
            file.writeBytes(bytes)
            files += file to bytes
        }
        return files
    }

    private fun deleteDatabaseAndSidecars() {
        listOf("", "-journal", "-wal", "-shm").forEach { File(databaseFile.path + it).delete() }
    }

    companion object {
        private const val NOW_UTC = 1786420800000L
    }
}

private fun JSONArray.objects(): List<JSONObject> =
    (0 until length()).map(::getJSONObject)

private fun JSONArray.strings(): List<String> =
    (0 until length()).map(::getString)
