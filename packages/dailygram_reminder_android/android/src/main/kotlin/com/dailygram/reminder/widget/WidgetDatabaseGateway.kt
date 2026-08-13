package com.dailygram.reminder.widget

import android.content.Context
import com.dailygram.reminder.storage.DailygramCursor as Cursor
import com.dailygram.reminder.storage.DailygramSqliteDatabase as SQLiteDatabase
import com.dailygram.reminder.storage.ReminderContractException
import com.dailygram.reminder.storage.ReminderDatabaseException
import com.dailygram.reminder.storage.ReminderDatabaseErrorCode
import com.dailygram.reminder.storage.ValidatedDatabaseAccess
import org.json.JSONArray
import java.time.DateTimeException
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId

class WidgetDatabaseGateway internal constructor(
    context: Context,
    private val queryObserver: (String, SQLiteDatabase) -> Unit,
    private val epochStore: WidgetBindingEpochStore,
) {
    internal constructor(
        context: Context,
        queryObserver: (String, SQLiteDatabase) -> Unit,
    ) : this(context, queryObserver, WidgetBindingEpochStore(context))

    constructor(context: Context) : this(
        context,
        queryObserver = { _, _ -> },
        epochStore = WidgetBindingEpochStore(context),
    )

    private val applicationContext = context.applicationContext
    private val databaseAccess = ValidatedDatabaseAccess(applicationContext)

    fun readProjection(
        platformWidgetId: Int,
        nowUtcMillis: Long,
        timezoneId: String,
    ): WidgetProjectionResult {
        if (platformWidgetId <= 0 || nowUtcMillis < 0 || timezoneId.isBlank()) {
            return WidgetProjectionResult.Unavailable(WidgetProjectionUnavailableReason.ERROR)
        }
        return try {
            databaseAccess.readOnly { database, _ ->
                val binding = database.readBinding(platformWidgetId)
                    ?: return@readOnly WidgetProjectionResult.NeedsConfiguration
                val rolloverMinute = database.readRolloverMinute()
                val businessDate = WidgetBusinessDate.resolve(
                    nowUtcMillis,
                    timezoneId,
                    rolloverMinute,
                )
                when (binding.kind) {
                    WidgetKind.TODAY_LIST -> database.readTodayProjection(
                        binding = binding,
                        businessDate = businessDate,
                        nowUtcMillis = nowUtcMillis,
                        timezoneId = timezoneId,
                        rolloverMinute = rolloverMinute,
                    )
                    WidgetKind.SINGLE_HABIT -> database.readSingleProjection(
                        binding = binding,
                        businessDate = businessDate,
                    )
                }
            }
        } catch (error: ReminderDatabaseException) {
            WidgetProjectionResult.Unavailable(error.toWidgetReason())
        } catch (_: ReminderContractException) {
            WidgetProjectionResult.Unavailable(WidgetProjectionUnavailableReason.ERROR)
        } catch (_: IllegalArgumentException) {
            WidgetProjectionResult.Unavailable(WidgetProjectionUnavailableReason.ERROR)
        } catch (_: IllegalStateException) {
            WidgetProjectionResult.Unavailable(WidgetProjectionUnavailableReason.ERROR)
        } catch (_: DateTimeException) {
            WidgetProjectionResult.Unavailable(WidgetProjectionUnavailableReason.ERROR)
        }
    }

    fun readBindings(): WidgetBindingsResult = try {
        databaseAccess.readOnly { database, _ ->
            WidgetBindingsResult.Success(database.readBindings())
        }
    } catch (error: ReminderDatabaseException) {
        WidgetBindingsResult.Failure(error.toWidgetReason())
    } catch (_: ReminderContractException) {
        WidgetBindingsResult.Failure(WidgetProjectionUnavailableReason.ERROR)
    } catch (_: IllegalArgumentException) {
        WidgetBindingsResult.Failure(WidgetProjectionUnavailableReason.ERROR)
    } catch (_: IllegalStateException) {
        WidgetBindingsResult.Failure(WidgetProjectionUnavailableReason.ERROR)
    }

    fun readRefreshSnapshot(
        liveKinds: Map<Int, WidgetKind>,
        nowUtcMillis: Long,
        timezoneId: String,
    ): WidgetRefreshSnapshotResult {
        if (liveKinds.keys.any { it <= 0 } || nowUtcMillis < 0L || timezoneId.isBlank()) {
            return WidgetRefreshSnapshotResult.Failure(WidgetProjectionUnavailableReason.ERROR)
        }
        return try {
            databaseAccess.readOnlySnapshot { database, _ ->
                val bindings = database.readBindings("read_widget_refresh_bindings")
                val rolloverMinute = database.readRolloverMinute(
                    "read_widget_refresh_rollover_setting",
                )
                val businessDate = WidgetBusinessDate.resolve(
                    nowUtcMillis,
                    timezoneId,
                    rolloverMinute,
                )
                val habits = database.readTodayHabits(
                    businessDate,
                    "read_widget_refresh_today_habits",
                )
                val projections = LinkedHashMap<Int, WidgetProjectionResult>(liveKinds.size)
                val todayProjection = if (liveKinds.values.any { it == WidgetKind.TODAY_LIST }) {
                    database.readTodayProjection(
                        binding = RawBinding(
                            platformWidgetId = 1L,
                            kind = WidgetKind.TODAY_LIST,
                            habitId = null,
                            sizeClass = WidgetSizeClass.LARGE,
                            updatedAtUtc = 0L,
                        ),
                        businessDate = businessDate,
                        nowUtcMillis = nowUtcMillis,
                        timezoneId = timezoneId,
                        rolloverMinute = rolloverMinute,
                        habits = habits,
                        refreshSnapshot = true,
                    )
                } else {
                    null
                }
                val bindingsById = bindings.associateBy { it.platformWidgetId }
                val singleHabitIds = liveKinds.mapNotNull { (platformWidgetId, kind) ->
                    bindingsById[platformWidgetId]?.takeIf {
                        kind == WidgetKind.SINGLE_HABIT && it.kind == WidgetKind.SINGLE_HABIT
                    }?.habitId
                }.toSortedSet()
                val singleWeekData = database.readSingleWeekData(singleHabitIds, businessDate)
                val singleByHabit = LinkedHashMap<String, WidgetProjectionResult>()
                liveKinds.toSortedMap().forEach { (platformWidgetId, kind) ->
                    val binding = bindingsById[platformWidgetId]
                    projections[platformWidgetId] = when (kind) {
                        WidgetKind.TODAY_LIST -> requireNotNull(todayProjection)
                        WidgetKind.SINGLE_HABIT -> {
                            val habitId = binding?.takeIf {
                                it.kind == WidgetKind.SINGLE_HABIT
                            }?.habitId
                            if (habitId == null) {
                                WidgetProjectionResult.NeedsConfiguration
                            } else {
                                singleByHabit.getOrPut(habitId) {
                                    database.readSingleProjection(
                                        binding = RawBinding(
                                            platformWidgetId = platformWidgetId.toLong(),
                                            kind = WidgetKind.SINGLE_HABIT,
                                            habitId = habitId,
                                            sizeClass = binding.sizeClass,
                                            updatedAtUtc = binding.updatedAtUtc,
                                        ),
                                        businessDate = businessDate,
                                        habits = habits,
                                        weekData = singleWeekData,
                                    )
                                }
                            }
                        }
                    }
                }
                WidgetRefreshSnapshotResult.Success(
                    bindings = bindings,
                    projections = projections.toMap(),
                    businessDate = businessDate,
                    rolloverMinute = rolloverMinute,
                )
            }
        } catch (error: ReminderDatabaseException) {
            WidgetRefreshSnapshotResult.Failure(error.toWidgetReason())
        } catch (_: WidgetRefreshSnapshotAuthorityException) {
            WidgetRefreshSnapshotResult.Failure(WidgetProjectionUnavailableReason.ERROR)
        } catch (_: ReminderContractException) {
            WidgetRefreshSnapshotResult.Failure(WidgetProjectionUnavailableReason.ERROR)
        } catch (_: RuntimeException) {
            WidgetRefreshSnapshotResult.Failure(WidgetProjectionUnavailableReason.ERROR)
        }
    }

    fun readSingleHabitConfiguration(
        platformWidgetId: Int,
    ): WidgetConfigurationResult {
        if (platformWidgetId <= 0) {
            return WidgetConfigurationResult.Unavailable(WidgetProjectionUnavailableReason.ERROR)
        }
        return try {
            databaseAccess.readOnly { database, _ ->
                val binding = database.readBinding(platformWidgetId)
                if (binding != null && binding.kind != WidgetKind.SINGLE_HABIT) {
                    return@readOnly WidgetConfigurationResult.Unavailable(
                        WidgetProjectionUnavailableReason.ERROR,
                    )
                }
                val habits = database.readTodayHabits(MAX_CONFIGURATION_DATE)
                    .sortedWith(compareBy<RawHabit> { it.sortOrder }.thenBy { it.id })
                    .map { habit -> WidgetConfigurationHabit(habit.id, habit.name) }
                val selectedHabitId = binding?.habitId?.takeIf { selected ->
                    habits.any { it.id == selected }
                }
                WidgetConfigurationResult.Success(
                    WidgetConfigurationSnapshot(
                        habits = habits.toList(),
                        selectedHabitId = selectedHabitId,
                        selectedSizeClass = binding?.sizeClass?.takeIf {
                            selectedHabitId != null
                        },
                        bindingEpoch = binding?.updatedAtUtc,
                    ),
                )
            }
        } catch (error: ReminderDatabaseException) {
            WidgetConfigurationResult.Unavailable(error.toWidgetReason())
        } catch (_: ReminderContractException) {
            WidgetConfigurationResult.Unavailable(WidgetProjectionUnavailableReason.ERROR)
        } catch (_: IllegalArgumentException) {
            WidgetConfigurationResult.Unavailable(WidgetProjectionUnavailableReason.ERROR)
        } catch (_: IllegalStateException) {
            WidgetConfigurationResult.Unavailable(WidgetProjectionUnavailableReason.ERROR)
        }
    }

    fun upsertBinding(
        platformWidgetId: Int,
        kind: WidgetKind,
        habitId: String?,
        sizeClass: WidgetSizeClass,
        updatedAtUtc: Long,
    ): WidgetBindingMutationResult {
        require(platformWidgetId > 0)
        require(updatedAtUtc >= 0)
        when (kind) {
            WidgetKind.TODAY_LIST -> require(habitId == null)
            WidgetKind.SINGLE_HABIT -> require(!habitId.isNullOrBlank())
        }
        return upsertBindingInternal(
            platformWidgetId = platformWidgetId,
            kind = kind,
            habitId = habitId,
            sizeClass = sizeClass,
            updatedAtUtc = updatedAtUtc,
            expectedBindingEpoch = null,
            compareBindingEpoch = false,
        ).let {
            check(it is WidgetConfigurationSaveResult.Applied)
            WidgetBindingMutationResult.APPLIED
        }
    }

    fun saveSingleHabitConfiguration(
        platformWidgetId: Int,
        habitId: String,
        sizeClass: WidgetSizeClass,
        updatedAtUtc: Long,
        expectedBindingEpoch: Long?,
    ): WidgetConfigurationSaveResult {
        require(platformWidgetId > 0)
        require(habitId.isNotBlank())
        require(updatedAtUtc >= 0)
        require(expectedBindingEpoch == null || expectedBindingEpoch >= 0)
        return upsertBindingInternal(
            platformWidgetId = platformWidgetId,
            kind = WidgetKind.SINGLE_HABIT,
            habitId = habitId,
            sizeClass = sizeClass,
            updatedAtUtc = updatedAtUtc,
            expectedBindingEpoch = expectedBindingEpoch,
            compareBindingEpoch = true,
        )
    }

    fun reconcileBindingIfUnchanged(
        platformWidgetId: Int,
        kind: WidgetKind,
        habitId: String?,
        sizeClass: WidgetSizeClass,
        updatedAtUtc: Long,
        expected: WidgetBindingSnapshot?,
    ): WidgetBindingCasResult {
        require(platformWidgetId > 0)
        require(updatedAtUtc >= 0L)
        require(expected == null || expected.platformWidgetId == platformWidgetId)
        when (kind) {
            WidgetKind.TODAY_LIST -> require(habitId == null)
            WidgetKind.SINGLE_HABIT -> require(!habitId.isNullOrBlank())
        }
        return databaseAccess.readWrite { database, _ ->
            database.beginTransactionNonExclusive()
            try {
                val current = database.readBinding(
                    platformWidgetId,
                    "read_widget_reconcile_binding",
                )?.toSnapshot()
                if (current != expected) {
                    database.setTransactionSuccessful()
                    return@readWrite WidgetBindingCasResult.STALE
                }
                val bindingHabit = if (kind == WidgetKind.SINGLE_HABIT) {
                    database.readBindingHabit(habitId, "read_widget_reconcile_habit")
                } else {
                    null
                }
                when (kind) {
                    WidgetKind.TODAY_LIST -> check(bindingHabit == null)
                    WidgetKind.SINGLE_HABIT -> if (bindingHabit?.id != habitId) {
                        throw IllegalArgumentException(
                            "Single-habit binding requires an active habit.",
                        )
                    }
                }
                val allocatedEpoch = epochStore.nextEpoch(
                    platformWidgetId,
                    kind,
                    updatedAtUtc,
                    current?.updatedAtUtc,
                )
                writeBinding(
                    database = database,
                    platformWidgetId = platformWidgetId,
                    kind = kind,
                    habitId = habitId,
                    sizeClass = sizeClass,
                    epoch = allocatedEpoch,
                    observerName = "reconcile_widget_binding",
                )
                database.setTransactionSuccessful()
                WidgetBindingCasResult.APPLIED
            } finally {
                database.endTransaction()
            }
        }
    }

    private fun upsertBindingInternal(
        platformWidgetId: Int,
        kind: WidgetKind,
        habitId: String?,
        sizeClass: WidgetSizeClass,
        updatedAtUtc: Long,
        expectedBindingEpoch: Long?,
        compareBindingEpoch: Boolean,
    ): WidgetConfigurationSaveResult {
        return databaseAccess.readWrite { database, _ ->
            database.beginTransactionNonExclusive()
            try {
                val existingRowEpoch = database.readBindingEpoch(platformWidgetId)
                if (compareBindingEpoch && existingRowEpoch != expectedBindingEpoch) {
                    database.setTransactionSuccessful()
                    return@readWrite WidgetConfigurationSaveResult.Stale
                }
                val bindingHabit = database.readBindingHabit(habitId)
                when (kind) {
                    WidgetKind.TODAY_LIST -> check(bindingHabit == null)
                    WidgetKind.SINGLE_HABIT -> if (bindingHabit?.id != habitId) {
                        throw IllegalArgumentException(
                            "Single-habit binding requires an active habit.",
                        )
                    }
                }
                val allocatedEpoch = epochStore.nextEpoch(
                    platformWidgetId,
                    kind,
                    updatedAtUtc,
                    existingRowEpoch,
                )
                writeBinding(
                    database = database,
                    platformWidgetId = platformWidgetId,
                    kind = kind,
                    habitId = habitId,
                    sizeClass = sizeClass,
                    epoch = allocatedEpoch,
                    observerName = "upsert_widget_binding",
                )
                database.setTransactionSuccessful()
                WidgetConfigurationSaveResult.Applied(allocatedEpoch)
            } finally {
                database.endTransaction()
            }
        }
    }

    internal fun rollbackSingleHabitConfiguration(
        platformWidgetId: Int,
        expectedAppliedEpoch: Long,
        originalBinding: WidgetConfigurationOriginalBinding?,
        requestedNowUtc: Long,
    ): WidgetConfigurationRollbackResult {
        require(platformWidgetId > 0)
        require(expectedAppliedEpoch >= 0)
        require(requestedNowUtc >= 0)
        return databaseAccess.readWrite { database, _ ->
            database.beginTransactionNonExclusive()
            try {
                val originalHabit = originalBinding?.let {
                    database.readBindingHabit(it.habitId, "read_widget_rollback_habit")
                }
                queryObserver("rollback_delete_widget_binding", database)
                val deleted = database.compileStatement(ROLLBACK_BINDING_DELETE_SQL).use {
                    it.bindLong(1, platformWidgetId.toLong())
                    it.bindString(2, WidgetKind.SINGLE_HABIT.databaseValue)
                    it.bindLong(3, expectedAppliedEpoch)
                    it.executeUpdateDelete()
                }
                check(deleted in 0..1) {
                    "Widget binding rollback delete affected an unexpected row count."
                }
                if (deleted == 0) {
                    database.setTransactionSuccessful()
                    return@readWrite WidgetConfigurationRollbackResult.Stale
                }
                val restoredEpoch = if (
                    originalBinding != null && originalHabit?.id == originalBinding.habitId
                ) {
                    val epoch = epochStore.nextEpoch(
                        platformWidgetId,
                        WidgetKind.SINGLE_HABIT,
                        requestedNowUtc,
                        expectedAppliedEpoch,
                    )
                    queryObserver("rollback_restore_widget_binding", database)
                    database.compileStatement(ROLLBACK_BINDING_RESTORE_SQL).use {
                        it.bindLong(1, platformWidgetId.toLong())
                        it.bindString(2, WidgetKind.SINGLE_HABIT.databaseValue)
                        it.bindString(3, originalBinding.habitId)
                        it.bindString(4, originalBinding.sizeClass.databaseValue)
                        it.bindLong(5, epoch)
                        check(it.executeInsert() != -1L) {
                            "Widget binding rollback restore did not insert one row."
                        }
                    }
                    epoch
                } else {
                    null
                }
                database.setTransactionSuccessful()
                WidgetConfigurationRollbackResult.Applied(restoredEpoch)
            } finally {
                database.endTransaction()
            }
        }
    }

    private fun writeBinding(
        database: SQLiteDatabase,
        platformWidgetId: Int,
        kind: WidgetKind,
        habitId: String?,
        sizeClass: WidgetSizeClass,
        epoch: Long,
        observerName: String,
    ) {
        queryObserver(observerName, database)
        database.compileStatement(UPSERT_BINDING_SQL).use {
            it.bindLong(1, platformWidgetId.toLong())
            it.bindString(2, kind.databaseValue)
            if (habitId == null) it.bindNull(3) else it.bindString(3, habitId)
            it.bindString(4, sizeClass.databaseValue)
            it.bindLong(5, epoch)
            if (it.executeUpdateDelete() != 1) {
                throw IllegalStateException("Widget binding upsert affected an unexpected row count.")
            }
        }
    }

    private fun SQLiteDatabase.readBindingEpoch(platformWidgetId: Int): Long? {
        queryObserver("read_widget_binding_epoch", this)
        val rows = rawQuery(
            READ_BINDING_EPOCH_SQL,
            arrayOf(platformWidgetId.toString()),
        ).use { cursor ->
            buildList {
                while (cursor.moveToNext()) {
                    val rowWidgetId = cursor.requiredLong(0)
                    val epoch = cursor.requiredLong(1)
                    if (rowWidgetId != platformWidgetId.toLong() || epoch < 0) {
                        throw IllegalStateException("Invalid widget binding epoch projection.")
                    }
                    add(epoch)
                }
            }
        }
        if (rows.size > 1) throw IllegalStateException("Duplicate widget binding epoch.")
        return rows.singleOrNull()
    }

    private fun SQLiteDatabase.readBindingHabit(
        habitId: String?,
        observerName: String = "read_widget_binding_habit",
    ): RawBindingHabit? {
        queryObserver(observerName, this)
        val rows = rawQuery(
            READ_BINDING_HABIT_SQL,
            arrayOf(habitId),
        ).use { cursor ->
            buildList {
                while (cursor.moveToNext()) {
                    add(
                        RawBindingHabit(
                            id = cursor.requiredNonBlankString(0),
                            status = cursor.requiredString(1),
                        ),
                    )
                }
            }
        }
        if (rows.size > 1) throw IllegalStateException("Invalid binding-habit projection.")
        val row = rows.singleOrNull()
        if (row != null && (row.id != habitId || row.status != "active")) {
            throw IllegalStateException("Invalid active binding-habit projection.")
        }
        return row
    }

    fun deleteBinding(identity: WidgetBindingDeleteIdentity): WidgetBindingMutationResult {
        return databaseAccess.readWrite { database, _ ->
            database.beginTransactionNonExclusive()
            try {
                queryObserver("delete_widget_binding", database)
                val changed = database.delete(
                    "widget_bindings",
                    "platform_widget_id = ? AND kind = ? AND updated_at_utc = ?",
                    arrayOf(
                        identity.platformWidgetId.toString(),
                        identity.kind.databaseValue,
                        identity.updatedAtUtc.toString(),
                    ),
                )
                if (changed !in 0..1) {
                    throw IllegalStateException("Widget binding delete affected an unexpected row count.")
                }
                database.setTransactionSuccessful()
                if (changed == 1) {
                    WidgetBindingMutationResult.APPLIED
                } else {
                    WidgetBindingMutationResult.NOT_FOUND
                }
            } finally {
                database.endTransaction()
            }
        }
    }

    private fun SQLiteDatabase.readBinding(
        platformWidgetId: Int,
        observerName: String = "read_widget_binding",
    ): RawBinding? {
        queryObserver(observerName, this)
        val bindings = rawQuery(
            READ_BINDING_SQL,
            arrayOf(platformWidgetId.toString()),
        ).use { cursor ->
            buildList {
                while (cursor.moveToNext()) {
                    add(
                        RawBinding(
                            platformWidgetId = cursor.requiredLong(0),
                            kind = cursor.requiredEnum(1, WidgetKind.entries) { it.databaseValue },
                            habitId = cursor.optionalNonBlankString(2),
                            sizeClass = cursor.requiredEnum(3, WidgetSizeClass.entries) {
                                it.databaseValue
                            },
                            updatedAtUtc = cursor.requiredNonNegativeLong(4),
                        ),
                    )
                }
            }
        }
        val binding = bindings.singleOrNull()
        if (bindings.size > 1 ||
            (binding != null && (
                binding.platformWidgetId != platformWidgetId.toLong() ||
                    (binding.kind == WidgetKind.TODAY_LIST && binding.habitId != null) ||
                    (binding.kind == WidgetKind.SINGLE_HABIT && binding.habitId == null)
                ))
        ) {
            throw IllegalStateException("Invalid widget binding projection.")
        }
        return binding
    }

    private fun RawBinding.toSnapshot(): WidgetBindingSnapshot = WidgetBindingSnapshot(
        platformWidgetId = platformWidgetId.toInt(),
        kind = kind,
        habitId = habitId,
        sizeClass = sizeClass,
        updatedAtUtc = updatedAtUtc,
    )

    private fun SQLiteDatabase.readBindings(
        observerName: String = "read_widget_bindings",
    ): List<WidgetBindingSnapshot> {
        queryObserver(observerName, this)
        val bindings = rawQuery(READ_BINDINGS_SQL, null).use { cursor ->
            buildList {
                while (cursor.moveToNext()) {
                    val platformWidgetId = cursor.requiredLong(0)
                    if (platformWidgetId !in 1L..Int.MAX_VALUE.toLong()) {
                        throw IllegalStateException("Invalid widget binding ID.")
                    }
                    val kind = cursor.requiredEnum(1, WidgetKind.entries) { it.databaseValue }
                    val habitId = cursor.optionalNonBlankString(2)
                    val sizeClass = cursor.requiredEnum(3, WidgetSizeClass.entries) {
                        it.databaseValue
                    }
                    val updatedAtUtc = cursor.requiredNonNegativeLong(4)
                    if ((kind == WidgetKind.TODAY_LIST && habitId != null) ||
                        (kind == WidgetKind.SINGLE_HABIT && habitId == null)
                    ) {
                        throw IllegalStateException("Invalid widget binding shape.")
                    }
                    add(
                        WidgetBindingSnapshot(
                            platformWidgetId = platformWidgetId.toInt(),
                            kind = kind,
                            habitId = habitId,
                            sizeClass = sizeClass,
                            updatedAtUtc = updatedAtUtc,
                        ),
                    )
                }
            }.sortedBy { it.platformWidgetId }
        }
        if (bindings.map { it.platformWidgetId }.toSet().size != bindings.size) {
            throw IllegalStateException("Duplicate widget binding ID.")
        }
        return bindings.toList()
    }

    private fun SQLiteDatabase.readRolloverMinute(
        observerName: String = "read_rollover_setting",
    ): Long {
        queryObserver(observerName, this)
        return rawQuery(READ_ROLLOVER_SQL, null).use { cursor ->
            if (!cursor.moveToFirst() || cursor.count != 1 ||
                cursor.requiredString(0) != "rollover_minute"
            ) {
                throw IllegalStateException("Invalid rollover setting projection.")
            }
            cursor.requiredString(1).toLongOrNull()?.takeIf { it in 0L..1439L }
                ?: throw IllegalStateException("Invalid rollover setting value.")
        }
    }

    private fun SQLiteDatabase.readTodayProjection(
        binding: RawBinding,
        businessDate: String,
        nowUtcMillis: Long,
        timezoneId: String,
        rolloverMinute: Long,
        habits: List<RawHabit> = readTodayHabits(businessDate),
        refreshSnapshot: Boolean = false,
    ): WidgetProjectionResult.Today {
        if (habits.isEmpty()) {
            return WidgetProjectionResult.Today(
                WidgetTodayProjection(businessDate, 0L, 0L, emptyList(), 0L),
            )
        }
        val habitIdsJson = if (refreshSnapshot) {
            WidgetRefreshHabitIdsJson.encode(habits.map { it.id })
        } else {
            JSONArray(habits.map { it.id }).toString()
        }
        val schedules = readTodaySchedules(
            habitIdsJson,
            businessDate,
            if (refreshSnapshot) {
                "read_widget_refresh_today_schedule_versions"
            } else {
                "read_today_schedule_versions"
            },
        )
        val pauses = readTodayPauses(
            habitIdsJson,
            businessDate,
            if (refreshSnapshot) "read_widget_refresh_today_pauses" else "read_today_pauses",
        )
        val records = readTodayRecords(
            habitIdsJson,
            businessDate,
            if (refreshSnapshot) "read_widget_refresh_today_records" else "read_today_records",
        )
        val reminderConfigs = readReminderConfigs(
            habitIdsJson,
            if (refreshSnapshot) {
                "read_widget_refresh_reminder_configs"
            } else {
                "read_widget_reminder_configs"
            },
        )
        val reminderTimes = readReminderTimes(
            habitIdsJson,
            if (refreshSnapshot) {
                "read_widget_refresh_reminder_times"
            } else {
                "read_widget_reminder_times"
            },
        )
        val schedulesByHabit = schedules.groupBy { it.habitId }
        val pausedHabitIds = pauses.map { it.habitId }.toSet()
        val recordsByHabit = records.associateUniqueBy { it.habitId }
        val configByHabit = reminderConfigs.associateUniqueBy { it.habitId }
        val timesByHabit = reminderTimes.groupBy { it.habitId }

        val eligible = habits.mapNotNull { habit ->
            val schedule = effectiveSchedule(schedulesByHabit[habit.id].orEmpty(), businessDate)
                ?: return@mapNotNull null
            if (habit.id in pausedHabitIds || !isScheduled(schedule, LocalDate.parse(businessDate))) {
                return@mapNotNull null
            }
            val record = recordsByHabit[habit.id]
            val complete = record?.isComplete ?: false
            TodayCandidate(
                item = WidgetTodayItem(
                    habitId = habit.id,
                    name = habit.name,
                    valueMilli = record?.valueMilli ?: 0L,
                    targetValueMilli = schedule.dailyTargetValueMilli,
                    isComplete = complete,
                    recordType = habit.recordType,
                    stepMilli = habit.stepMilli,
                ),
                sortOrder = habit.sortOrder,
                reminderDue = !complete && reminderDue(
                    config = configByHabit[habit.id],
                    times = timesByHabit[habit.id].orEmpty(),
                    businessDate = LocalDate.parse(businessDate),
                    nowUtcMillis = nowUtcMillis,
                    timezoneId = timezoneId,
                    rolloverMinute = rolloverMinute,
                ),
            )
        }.sortedWith(
            compareBy<TodayCandidate> { it.item.isComplete }
                .thenBy { !it.reminderDue }
                .thenBy { it.sortOrder }
                .thenBy { it.item.habitId },
        )
        val completed = eligible.count { it.item.isComplete }.toLong()
        val capacity = binding.sizeClass.itemCapacity
        val items = if (capacity == 0) {
            emptyList()
        } else {
            eligible.take(capacity).map { it.item }
        }
        val overflow = if (capacity == 0) 0L else (eligible.size - items.size).toLong()
        return WidgetProjectionResult.Today(
            WidgetTodayProjection(
                businessDate = businessDate,
                completed = completed,
                total = eligible.size.toLong(),
                items = items.toList(),
                overflowCount = overflow,
            ),
        )
    }

    private fun SQLiteDatabase.readSingleProjection(
        binding: RawBinding,
        businessDate: String,
        habits: List<RawHabit> = readTodayHabits(businessDate),
        weekData: SingleWeekData? = null,
    ): WidgetProjectionResult {
        val habitId = binding.habitId ?: return WidgetProjectionResult.NeedsConfiguration
        val habit = habits.singleOrNull { it.id == habitId }
            ?: return WidgetProjectionResult.NeedsConfiguration
        val date = LocalDate.parse(businessDate)
        val weekStart = date.minusDays((date.dayOfWeek.value - 1).toLong())
        val weekEnd = weekStart.plusDays(6)
        val records = weekData?.recordsByHabit?.get(habitId).orEmpty().ifEmpty {
            if (weekData != null) return@ifEmpty emptyList()
            queryObserver("read_widget_week_records", this)
            rawQuery(
                READ_WEEK_RECORDS_SQL,
                arrayOf(habitId, weekStart.toString(), weekEnd.toString()),
            ).use(::readRecords)
        }
        val schedules = weekData?.schedulesByHabit?.get(habitId).orEmpty().ifEmpty {
            if (weekData != null) return@ifEmpty emptyList()
            queryObserver("read_widget_week_schedule_versions", this)
            rawQuery(
                READ_WEEK_SCHEDULES_SQL,
                arrayOf(habitId, weekEnd.toString(), weekStart.toString()),
            ).use(::readSchedules)
        }
        val pauses = weekData?.pausesByHabit?.get(habitId).orEmpty().ifEmpty {
            if (weekData != null) return@ifEmpty emptyList()
            queryObserver("read_widget_week_pauses", this)
            rawQuery(
                READ_WEEK_PAUSES_SQL,
                arrayOf(habitId, weekEnd.toString(), weekStart.toString()),
            ).use(::readPauses)
        }
        val currentSchedule = effectiveSchedule(schedules, businessDate)
            ?: throw IllegalStateException("Missing current schedule.")
        val recordsByDate = records.associateUniqueBy { it.businessDate }
        var completedDays = 0L
        var availableDays = 0L
        for (offset in 0L..6L) {
            val day = weekStart.plusDays(offset)
            if (day < LocalDate.parse(habit.startsOn)) continue
            val schedule = effectiveSchedule(schedules, day.toString()) ?: continue
            if (isPaused(pauses, day) || !isScheduled(schedule, day)) continue
            availableDays++
            if (day <= date && recordsByDate[day.toString()]?.isComplete == true) {
                completedDays++
            }
        }
        val weeklyTargetDays = if (currentSchedule.kind == ScheduleKind.WEEKLY_QUOTA) {
            minOf(currentSchedule.weeklyTargetDays, availableDays)
        } else {
            availableDays
        }
        val availability = when {
            isPaused(pauses, date) -> WidgetSingleHabitAvailability.PAUSED
            !isScheduled(currentSchedule, date) -> WidgetSingleHabitAvailability.NOT_SCHEDULED
            else -> WidgetSingleHabitAvailability.RECORDABLE
        }
        val today = recordsByDate[businessDate]
        return WidgetProjectionResult.SingleHabit(
            WidgetSingleHabitProjection(
                businessDate = businessDate,
                habitId = habit.id,
                name = habit.name,
                valueMilli = today?.valueMilli ?: 0L,
                targetValueMilli = currentSchedule.dailyTargetValueMilli,
                isComplete = today?.isComplete ?: false,
                weeklyCompletedDays = completedDays,
                weeklyTargetDays = weeklyTargetDays,
                recordType = habit.recordType,
                stepMilli = habit.stepMilli,
                availability = availability,
            ),
        )
    }

    private fun SQLiteDatabase.readSingleWeekData(
        habitIds: Set<String>,
        businessDate: String,
    ): SingleWeekData {
        if (habitIds.isEmpty()) return SingleWeekData.EMPTY
        val date = LocalDate.parse(businessDate)
        val weekStart = date.minusDays((date.dayOfWeek.value - 1).toLong())
        val weekEnd = weekStart.plusDays(6L)
        val ids = WidgetRefreshHabitIdsJson.encode(habitIds)
        queryObserver("read_widget_refresh_week_records_batch", this)
        val records = rawQuery(
            READ_WEEK_RECORDS_BATCH_SQL,
            arrayOf(ids, weekStart.toString(), weekEnd.toString()),
        ).use(::readRecords)
        queryObserver("read_widget_refresh_week_schedule_versions_batch", this)
        val schedules = rawQuery(
            READ_WEEK_SCHEDULES_BATCH_SQL,
            arrayOf(ids, weekEnd.toString(), weekStart.toString()),
        ).use(::readSchedules)
        queryObserver("read_widget_refresh_week_pauses_batch", this)
        val pauses = rawQuery(
            READ_WEEK_PAUSES_BATCH_SQL,
            arrayOf(ids, weekEnd.toString(), weekStart.toString()),
        ).use(::readPauses)
        return SingleWeekData(
            recordsByHabit = records.groupBy { it.habitId },
            schedulesByHabit = schedules.groupBy { it.habitId },
            pausesByHabit = pauses.groupBy { it.habitId },
        )
    }

    private fun SQLiteDatabase.readTodayHabits(
        businessDate: String,
        observerName: String = "read_today_habits",
    ): List<RawHabit> {
        queryObserver(observerName, this)
        return rawQuery(READ_TODAY_HABITS_SQL, arrayOf(businessDate)).use { cursor ->
            buildList {
                while (cursor.moveToNext()) {
                    val recordType = cursor.requiredEnum(2, WidgetRecordType.entries) {
                        it.databaseValue
                    }
                    cursor.requiredNonBlankString(3)
                    val targetMilli = cursor.requiredPositiveLong(4)
                    if (recordType == WidgetRecordType.BOOLEAN && targetMilli != 1_000L) {
                        throw IllegalStateException("Invalid boolean target.")
                    }
                    cursor.requiredNonBlankString(6)
                    if (cursor.requiredString(8) != "active") {
                        throw IllegalStateException("Invalid active-habit projection.")
                    }
                    add(
                        RawHabit(
                            id = cursor.requiredNonBlankString(0),
                            name = cursor.requiredNonBlankString(1),
                            recordType = recordType,
                            targetMilli = targetMilli,
                            stepMilli = cursor.requiredPositiveLong(5),
                            sortOrder = cursor.requiredNonNegativeLong(7),
                            startsOn = cursor.requiredIsoDate(9),
                        ),
                    )
                }
            }
        }
    }

    private fun SQLiteDatabase.readTodaySchedules(
        ids: String,
        date: String,
        observerName: String = "read_today_schedule_versions",
    ): List<RawSchedule> {
        queryObserver(observerName, this)
        return rawQuery(READ_TODAY_SCHEDULES_SQL, arrayOf(ids, date, date)).use(::readSchedules)
    }

    private fun SQLiteDatabase.readTodayPauses(
        ids: String,
        date: String,
        observerName: String = "read_today_pauses",
    ): List<RawPause> {
        queryObserver(observerName, this)
        return rawQuery(READ_TODAY_PAUSES_SQL, arrayOf(ids, date, date)).use { cursor ->
            buildList {
                while (cursor.moveToNext()) {
                    add(
                        RawPause(
                            id = "today-${cursor.position}",
                            habitId = cursor.requiredNonBlankString(0),
                            startsOn = cursor.requiredIsoDate(1),
                            endsOn = cursor.optionalIsoDate(2),
                        ),
                    )
                }
            }
        }
    }

    private fun SQLiteDatabase.readTodayRecords(
        ids: String,
        date: String,
        observerName: String = "read_today_records",
    ): List<RawRecord> {
        queryObserver(observerName, this)
        return rawQuery(READ_TODAY_RECORDS_SQL, arrayOf(ids, date)).use(::readRecords)
    }

    private fun SQLiteDatabase.readReminderConfigs(
        ids: String,
        observerName: String = "read_widget_reminder_configs",
    ): List<RawReminderConfig> {
        queryObserver(observerName, this)
        return rawQuery(READ_REMINDER_CONFIGS_SQL, arrayOf(ids)).use { cursor ->
            buildList {
                while (cursor.moveToNext()) {
                    val habitId = cursor.requiredNonBlankString(0)
                    val enabled = cursor.requiredBoolean(1)
                    cursor.requiredLong(2).also { require(it in 0L..3L) }
                    cursor.requiredLong(3).also { require(it in REMINDER_INTERVALS) }
                    add(RawReminderConfig(habitId, enabled))
                }
            }
        }
    }

    private fun SQLiteDatabase.readReminderTimes(
        ids: String,
        observerName: String = "read_widget_reminder_times",
    ): List<RawReminderTime> {
        queryObserver(observerName, this)
        return rawQuery(READ_REMINDER_TIMES_SQL, arrayOf(ids)).use { cursor ->
            buildList {
                while (cursor.moveToNext()) {
                    cursor.requiredNonBlankString(0)
                    add(RawReminderTime(cursor.requiredNonBlankString(1), cursor.requiredLong(2).also { require(it in 0L..1439L) }))
                }
            }
        }
    }

    private fun readSchedules(cursor: Cursor): List<RawSchedule> = buildList {
        while (cursor.moveToNext()) {
            add(
                RawSchedule(
                    id = cursor.requiredNonBlankString(0),
                    habitId = cursor.requiredNonBlankString(1),
                    kind = cursor.requiredEnum(2, ScheduleKind.entries) { it.databaseValue },
                    weekdaysMask = cursor.requiredLong(3).also { require(it in 0L..127L) },
                    weeklyTargetDays = cursor.requiredLong(4).also { require(it in 0L..7L) },
                    dailyTargetValueMilli = cursor.requiredPositiveLong(5),
                    effectiveFrom = cursor.requiredIsoDate(6),
                    effectiveUntil = cursor.optionalIsoDate(7),
                ),
            )
        }
    }

    private fun readPauses(cursor: Cursor): List<RawPause> = buildList {
        while (cursor.moveToNext()) {
            add(
                RawPause(
                    id = cursor.requiredNonBlankString(0),
                    habitId = cursor.requiredNonBlankString(1),
                    startsOn = cursor.requiredIsoDate(2),
                    endsOn = cursor.optionalIsoDate(3),
                ),
            )
        }
    }

    private fun readRecords(cursor: Cursor): List<RawRecord> = buildList {
        while (cursor.moveToNext()) {
            add(
                RawRecord(
                    habitId = cursor.requiredNonBlankString(0),
                    businessDate = cursor.requiredIsoDate(1),
                    valueMilli = cursor.requiredNonNegativeLong(2),
                    isComplete = cursor.requiredBoolean(3),
                ),
            )
        }
    }

    private fun effectiveSchedule(schedules: List<RawSchedule>, date: String): RawSchedule? {
        val matches = schedules.filter {
            it.effectiveFrom <= date && (it.effectiveUntil == null || date < it.effectiveUntil)
        }
        if (matches.size > 1) throw IllegalStateException("Overlapping schedule versions.")
        return matches.singleOrNull()
    }

    private fun isScheduled(schedule: RawSchedule, date: LocalDate): Boolean =
        schedule.kind == ScheduleKind.WEEKLY_QUOTA ||
            schedule.weekdaysMask and (1L shl (date.dayOfWeek.value - 1)) != 0L

    private fun isPaused(pauses: List<RawPause>, date: LocalDate): Boolean = pauses.any {
        it.startsOn <= date.toString() && (it.endsOn == null || date.toString() <= it.endsOn)
    }

    private fun reminderDue(
        config: RawReminderConfig?,
        times: List<RawReminderTime>,
        businessDate: LocalDate,
        nowUtcMillis: Long,
        timezoneId: String,
        rolloverMinute: Long,
    ): Boolean {
        if (config?.enabled != true) return false
        val zone = ZoneId.of(timezoneId)
        return times.any { reminder ->
            val reminderDate = if (reminder.minuteOfDay < rolloverMinute) {
                businessDate.plusDays(1)
            } else {
                businessDate
            }
            val reminderInstant = reminderDate
                .atTime(LocalTime.ofSecondOfDay(reminder.minuteOfDay * 60L))
                .atZone(zone)
                .toInstant()
            !reminderInstant.isAfter(Instant.ofEpochMilli(nowUtcMillis))
        }
    }

    private fun <K, V> List<V>.associateUniqueBy(key: (V) -> K): Map<K, V> {
        val result = linkedMapOf<K, V>()
        forEach { value ->
            if (result.put(key(value), value) != null) {
                throw IllegalStateException("Duplicate projection row.")
            }
        }
        return result
    }

    private fun Cursor.requiredString(index: Int): String {
        if (getType(index) != Cursor.FIELD_TYPE_STRING) throw IllegalStateException("Expected text.")
        return getString(index)
    }

    private fun Cursor.requiredNonBlankString(index: Int): String =
        requiredString(index).also { require(it.isNotBlank()) }

    private fun Cursor.optionalString(index: Int): String? = when (getType(index)) {
        Cursor.FIELD_TYPE_NULL -> null
        Cursor.FIELD_TYPE_STRING -> getString(index)
        else -> throw IllegalStateException("Expected nullable text.")
    }

    private fun Cursor.optionalNonBlankString(index: Int): String? =
        optionalString(index)?.also { require(it.isNotBlank()) }

    private fun Cursor.requiredLong(index: Int): Long {
        if (getType(index) != Cursor.FIELD_TYPE_INTEGER) throw IllegalStateException("Expected integer.")
        return getLong(index)
    }

    private fun Cursor.requiredNonNegativeLong(index: Int): Long =
        requiredLong(index).also { require(it >= 0) }

    private fun Cursor.requiredPositiveLong(index: Int): Long =
        requiredLong(index).also { require(it > 0) }

    private fun Cursor.requiredBoolean(index: Int): Boolean = when (requiredLong(index)) {
        0L -> false
        1L -> true
        else -> throw IllegalStateException("Expected boolean integer.")
    }

    private fun Cursor.requiredIsoDate(index: Int): String =
        requiredString(index).also { LocalDate.parse(it) }

    private fun Cursor.optionalIsoDate(index: Int): String? =
        optionalString(index)?.also { LocalDate.parse(it) }

    private fun <T> Cursor.requiredEnum(
        index: Int,
        values: List<T>,
        wireValue: (T) -> String,
    ): T = requiredString(index).let { raw ->
        values.singleOrNull { wireValue(it) == raw }
            ?: throw IllegalStateException("Unknown enum value.")
    }

    private data class RawBinding(
        val platformWidgetId: Long,
        val kind: WidgetKind,
        val habitId: String?,
        val sizeClass: WidgetSizeClass,
        val updatedAtUtc: Long,
    )

    private data class RawBindingHabit(
        val id: String,
        val status: String,
    )

    private data class RawHabit(
        val id: String,
        val name: String,
        val recordType: WidgetRecordType,
        val targetMilli: Long,
        val stepMilli: Long,
        val sortOrder: Long,
        val startsOn: String,
    )

    private enum class ScheduleKind(val databaseValue: String) {
        WEEKDAYS("weekdays"),
        WEEKLY_QUOTA("weekly_quota"),
    }

    private data class RawSchedule(
        val id: String,
        val habitId: String,
        val kind: ScheduleKind,
        val weekdaysMask: Long,
        val weeklyTargetDays: Long,
        val dailyTargetValueMilli: Long,
        val effectiveFrom: String,
        val effectiveUntil: String?,
    )

    private data class RawPause(
        val id: String,
        val habitId: String,
        val startsOn: String,
        val endsOn: String?,
    )

    private data class RawRecord(
        val habitId: String,
        val businessDate: String,
        val valueMilli: Long,
        val isComplete: Boolean,
    )

    private data class RawReminderConfig(val habitId: String, val enabled: Boolean)

    private data class RawReminderTime(val habitId: String, val minuteOfDay: Long)

    private data class SingleWeekData(
        val recordsByHabit: Map<String, List<RawRecord>>,
        val schedulesByHabit: Map<String, List<RawSchedule>>,
        val pausesByHabit: Map<String, List<RawPause>>,
    ) {
        companion object {
            val EMPTY = SingleWeekData(emptyMap(), emptyMap(), emptyMap())
        }
    }

    private data class TodayCandidate(
        val item: WidgetTodayItem,
        val sortOrder: Long,
        val reminderDue: Boolean,
    )

    internal companion object {
        const val READ_BINDING_SQL =
            "SELECT platform_widget_id, kind, habit_id, size_class, updated_at_utc " +
                "FROM widget_bindings WHERE platform_widget_id = ?"
        const val READ_BINDINGS_SQL =
            "SELECT platform_widget_id, kind, habit_id, size_class, updated_at_utc " +
                "FROM widget_bindings"
        const val READ_BINDING_EPOCH_SQL =
            "SELECT platform_widget_id, updated_at_utc FROM widget_bindings " +
                "WHERE platform_widget_id = ?"
        const val READ_BINDING_HABIT_SQL =
            "SELECT id, status FROM habits WHERE id = ? AND status = 'active'"
        const val READ_ROLLOVER_SQL =
            "SELECT key, value_json FROM app_settings WHERE key = 'rollover_minute'"
        const val READ_TODAY_HABITS_SQL =
            "SELECT id, name, record_type, unit, target_value_milli, widget_step_milli, " +
                "color_token, sort_order, status, starts_on FROM habits " +
                "WHERE status = 'active' AND starts_on <= ?"
        const val READ_TODAY_SCHEDULES_SQL =
            "SELECT id, habit_id, kind, weekdays_mask, weekly_target_days, " +
                "daily_target_value_milli, effective_from, effective_until " +
                "FROM habit_schedule_versions WHERE habit_id IN " +
                "(SELECT value FROM json_each(?)) AND effective_from <= ? " +
                "AND (effective_until IS NULL OR effective_until > ?)"
        const val READ_TODAY_PAUSES_SQL =
            "SELECT habit_id, starts_on, ends_on FROM habit_pauses WHERE habit_id IN " +
                "(SELECT value FROM json_each(?)) AND starts_on <= ? " +
                "AND (ends_on IS NULL OR ends_on >= ?)"
        const val READ_TODAY_RECORDS_SQL =
            "SELECT habit_id, business_date, value_milli, is_complete FROM habit_records " +
                "WHERE habit_id IN (SELECT value FROM json_each(?)) AND business_date = ?"
        const val READ_REMINDER_CONFIGS_SQL =
            "SELECT habit_id, enabled, follow_up_count, follow_up_interval_minutes " +
                "FROM habit_reminder_configs WHERE habit_id IN (SELECT value FROM json_each(?))"
        const val READ_REMINDER_TIMES_SQL =
            "SELECT id, habit_id, minute_of_day FROM habit_reminder_times " +
                "WHERE habit_id IN (SELECT value FROM json_each(?))"
        const val READ_WEEK_RECORDS_SQL =
            "SELECT habit_id, business_date, value_milli, is_complete FROM habit_records " +
                "WHERE habit_id = ? AND business_date >= ? AND business_date <= ?"
        const val READ_WEEK_SCHEDULES_SQL =
            "SELECT id, habit_id, kind, weekdays_mask, weekly_target_days, " +
                "daily_target_value_milli, effective_from, effective_until " +
                "FROM habit_schedule_versions WHERE habit_id = ? AND effective_from <= ? " +
                "AND (effective_until IS NULL OR effective_until > ?)"
        const val READ_WEEK_PAUSES_SQL =
            "SELECT id, habit_id, starts_on, ends_on FROM habit_pauses " +
                "WHERE habit_id = ? AND starts_on <= ? AND (ends_on IS NULL OR ends_on >= ?)"
        const val READ_WEEK_RECORDS_BATCH_SQL =
            "SELECT habit_id, business_date, value_milli, is_complete FROM habit_records " +
                "WHERE habit_id IN (SELECT value FROM json_each(?)) " +
                "AND business_date >= ? AND business_date <= ?"
        const val READ_WEEK_SCHEDULES_BATCH_SQL =
            "SELECT id, habit_id, kind, weekdays_mask, weekly_target_days, " +
                "daily_target_value_milli, effective_from, effective_until " +
                "FROM habit_schedule_versions WHERE habit_id IN " +
                "(SELECT value FROM json_each(?)) AND effective_from <= ? " +
                "AND (effective_until IS NULL OR effective_until > ?)"
        const val READ_WEEK_PAUSES_BATCH_SQL =
            "SELECT id, habit_id, starts_on, ends_on FROM habit_pauses " +
                "WHERE habit_id IN (SELECT value FROM json_each(?)) AND starts_on <= ? " +
                "AND (ends_on IS NULL OR ends_on >= ?)"
        val REFRESH_SNAPSHOT_SQL_BY_OPERATION_ID = mapOf(
            "read_widget_refresh_bindings" to READ_BINDINGS_SQL,
            "read_widget_refresh_rollover_setting" to READ_ROLLOVER_SQL,
            "read_widget_refresh_today_habits" to READ_TODAY_HABITS_SQL,
            "read_widget_refresh_today_schedule_versions" to READ_TODAY_SCHEDULES_SQL,
            "read_widget_refresh_today_pauses" to READ_TODAY_PAUSES_SQL,
            "read_widget_refresh_today_records" to READ_TODAY_RECORDS_SQL,
            "read_widget_refresh_reminder_configs" to READ_REMINDER_CONFIGS_SQL,
            "read_widget_refresh_reminder_times" to READ_REMINDER_TIMES_SQL,
            "read_widget_refresh_week_records_batch" to READ_WEEK_RECORDS_BATCH_SQL,
            "read_widget_refresh_week_schedule_versions_batch" to
                READ_WEEK_SCHEDULES_BATCH_SQL,
            "read_widget_refresh_week_pauses_batch" to READ_WEEK_PAUSES_BATCH_SQL,
        )
        val REMINDER_INTERVALS = setOf(10L, 30L, 60L, 120L)
        const val MAX_CONFIGURATION_DATE = "9999-12-31"
        const val UPSERT_BINDING_SQL =
            "INSERT INTO widget_bindings " +
                "(platform_widget_id, kind, habit_id, size_class, updated_at_utc) " +
                "VALUES (?, ?, ?, ?, ?) ON CONFLICT(platform_widget_id) DO UPDATE SET " +
                "kind = excluded.kind, habit_id = excluded.habit_id, " +
                "size_class = excluded.size_class, updated_at_utc = CASE " +
                "WHEN widget_bindings.updated_at_utc = 9223372036854775807 THEN NULL " +
                "WHEN excluded.updated_at_utc <= widget_bindings.updated_at_utc " +
                "THEN widget_bindings.updated_at_utc + 1 ELSE excluded.updated_at_utc END"
        const val ROLLBACK_BINDING_DELETE_SQL =
            "DELETE FROM widget_bindings WHERE platform_widget_id = ? " +
                "AND kind = ? AND updated_at_utc = ?"
        const val ROLLBACK_BINDING_RESTORE_SQL =
            "INSERT INTO widget_bindings " +
                "(platform_widget_id, kind, habit_id, size_class, updated_at_utc) " +
                "VALUES (?, ?, ?, ?, ?)"
    }
}

internal class WidgetRefreshSnapshotAuthorityException : IllegalArgumentException()

internal object WidgetRefreshHabitIdsJson {
    private const val MAXIMUM_ITEMS = 500

    fun encode(values: Collection<String>): String {
        val snapshot = values.toList()
        validate(snapshot)
        return JSONArray(snapshot).toString()
    }

    internal fun decodeForTests(raw: String): List<String> = try {
        val array = JSONArray(raw)
        buildList {
            for (index in 0 until array.length()) {
                add(
                    (array.get(index) as? String)?.takeIf { it.isNotBlank() }
                        ?: throw WidgetRefreshSnapshotAuthorityException(),
                )
            }
        }.also(::validate)
    } catch (error: WidgetRefreshSnapshotAuthorityException) {
        throw error
    } catch (_: RuntimeException) {
        throw WidgetRefreshSnapshotAuthorityException()
    }

    private fun validate(values: List<String>) {
        if (values.isEmpty() || values.size > MAXIMUM_ITEMS ||
            values.any { it.isBlank() } || values.toSet().size != values.size
        ) {
            throw WidgetRefreshSnapshotAuthorityException()
        }
    }
}

internal fun ReminderDatabaseException.toWidgetReason(): WidgetProjectionUnavailableReason =
    when (code) {
        ReminderDatabaseErrorCode.DATABASE_MISSING -> {
            WidgetProjectionUnavailableReason.DATABASE_MISSING
        }
        ReminderDatabaseErrorCode.DATABASE_BUSY -> WidgetProjectionUnavailableReason.DATABASE_BUSY
        ReminderDatabaseErrorCode.SCHEMA_INCOMPATIBLE -> {
            WidgetProjectionUnavailableReason.UPGRADE_REQUIRED
        }
        ReminderDatabaseErrorCode.SCHEMA_CORRUPT,
        ReminderDatabaseErrorCode.GENERATION_CONFLICT,
        ReminderDatabaseErrorCode.DATABASE_FAILURE -> WidgetProjectionUnavailableReason.ERROR
    }
