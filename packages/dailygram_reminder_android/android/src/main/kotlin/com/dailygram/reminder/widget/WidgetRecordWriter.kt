package com.dailygram.reminder.widget

import android.content.Context
import com.dailygram.reminder.storage.DailygramCursor as Cursor
import com.dailygram.reminder.storage.DailygramSqliteDatabase as SQLiteDatabase
import com.dailygram.reminder.storage.ReminderDatabaseErrorCode
import com.dailygram.reminder.storage.ReminderDatabaseException
import com.dailygram.reminder.storage.ValidatedDatabaseAccess
import com.dailygram.reminder.work.ReminderWorkEnqueuer
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

internal enum class WidgetRecordWriteCode {
    APPLIED,
    DUPLICATE,
    STALE_BUSINESS_DATE,
    INELIGIBLE,
    RETRYABLE_FAILURE,
    PERMANENT_FAILURE,
    ENQUEUE_FAILED,
}

internal data class WidgetRecordWriteResult(
    val code: WidgetRecordWriteCode,
    val generation: Long? = null,
)

internal data class WidgetRecordWriteRequest(
    val identity: WidgetActionIdentity,
    val appliedAtUtc: Long,
    val nowUtc: Long,
    val timezoneId: String,
) {
    init {
        require(appliedAtUtc >= 0L)
        require(nowUtc >= 0L)
        require(timezoneId.isNotBlank())
        ZoneId.of(timezoneId)
    }
}

internal class WidgetRecordWriter(
    context: Context,
    private val queryObserver: (String, SQLiteDatabase) -> Unit = { _, _ -> },
    private val enqueueGeneration: (Long) -> Unit = ReminderWorkEnqueuer(context)::enqueue,
    private val refresh: (() -> Unit)? = null,
) {
    private val applicationContext = context.applicationContext
    private val databaseAccess = ValidatedDatabaseAccess(applicationContext)

    fun write(request: WidgetRecordWriteRequest): WidgetRecordWriteResult {
        val currentBusinessDate = try {
            WidgetBusinessDate.resolve(
                nowUtcMillis = request.nowUtc,
                timezoneId = request.timezoneId,
                rolloverMinute = readRolloverMinute(),
            )
        } catch (error: ReminderDatabaseException) {
            return databaseFailure(error)
        } catch (_: RuntimeException) {
            return WidgetRecordWriteResult(WidgetRecordWriteCode.PERMANENT_FAILURE)
        }
        if (currentBusinessDate != request.identity.businessDate) {
            refreshWidget(request.identity)
            return WidgetRecordWriteResult(WidgetRecordWriteCode.STALE_BUSINESS_DATE)
        }

        val outcome = try {
            writeTransaction(request)
        } catch (_: IneligibleWriteException) {
            refreshWidget(request.identity)
            return WidgetRecordWriteResult(WidgetRecordWriteCode.INELIGIBLE)
        } catch (error: ReminderDatabaseException) {
            return databaseFailure(error)
        } catch (_: RuntimeException) {
            return WidgetRecordWriteResult(WidgetRecordWriteCode.PERMANENT_FAILURE)
        }

        refreshWidget(request.identity)
        val generation = try {
            readRequestedGeneration()
        } catch (error: ReminderDatabaseException) {
            return databaseFailure(error)
        } catch (_: RuntimeException) {
            return WidgetRecordWriteResult(WidgetRecordWriteCode.PERMANENT_FAILURE)
        }
        return try {
            enqueueGeneration(generation)
            WidgetRecordWriteResult(outcome, generation)
        } catch (_: RuntimeException) {
            WidgetRecordWriteResult(WidgetRecordWriteCode.ENQUEUE_FAILED, generation)
        }
    }

    private fun writeTransaction(request: WidgetRecordWriteRequest): WidgetRecordWriteCode =
        databaseAccess.readWrite { database, _ ->
            database.beginTransactionNonExclusive()
            try {
                val registerCount = registerOperation(database, request)
                val receipt = readReceipt(database, request.identity.operationId)
                validateReceipt(receipt, request.identity)
                if (registerCount == 0L) {
                    database.setTransactionSuccessful()
                    return@readWrite WidgetRecordWriteCode.DUPLICATE
                }

                val habit = readHabit(database, request.identity)
                    ?: throw IneligibleWriteException()
                val schedule = readSchedule(database, request.identity)
                    ?: throw IneligibleWriteException()
                val paused = readPauses(database, request.identity)
                val current = readCurrentRecord(database, request.identity)
                validateEligibility(request.identity, habit, schedule, paused)
                readRecordWriteGeneration(database)
                val nextValue = when (request.identity.recordAction) {
                    WidgetRecordAction.TOGGLE -> if (current == 0L) {
                        request.identity.operandMilli
                    } else {
                        0L
                    }
                    WidgetRecordAction.INCREMENT -> Math.addExact(
                        current,
                        request.identity.operandMilli,
                    )
                }
                upsertRecord(database, request, nextValue, nextValue >= schedule.dailyTargetValueMilli)
                database.setTransactionSuccessful()
                WidgetRecordWriteCode.APPLIED
            } finally {
                database.endTransaction()
            }
        }

    private fun readRolloverMinute(): Long = databaseAccess.readOnly { database, _ ->
        queryObserver(OP_READ_ROLLOVER, database)
        database.rawQuery(READ_ROLLOVER_SQL, null).use { cursor ->
            requireExactlyOne(cursor)
            require(cursor.requiredString(0) == "rollover_minute")
            cursor.requiredString(1).toLongOrNull()?.takeIf { it in 0L..1439L }
                ?: throw IllegalStateException("Invalid rollover setting.")
        }
    }

    private fun registerOperation(
        database: SQLiteDatabase,
        request: WidgetRecordWriteRequest,
    ): Long {
        queryObserver(OP_REGISTER, database)
        val identity = request.identity
        return database.compileStatement(REGISTER_OPERATION_SQL).use { statement ->
            statement.bindString(1, identity.operationId)
            statement.bindString(2, identity.habitId)
            statement.bindString(3, identity.businessDate)
            statement.bindString(4, identity.recordAction.databaseValue)
            statement.bindLong(5, identity.operandMilli)
            statement.bindLong(6, request.appliedAtUtc)
            statement.bindString(7, WRITE_SOURCE)
            statement.executeUpdateDelete().toLong().also { require(it == 0L || it == 1L) }
        }
    }

    private fun readReceipt(database: SQLiteDatabase, operationId: String): Receipt {
        queryObserver(OP_READ_RECEIPT, database)
        return database.rawQuery(READ_RECEIPT_SQL, arrayOf(operationId)).use { cursor ->
            requireExactlyOne(cursor)
            Receipt(
                operationId = cursor.requiredNonBlankString(0),
                habitId = cursor.requiredNonBlankString(1),
                businessDate = cursor.requiredIsoDate(2),
                operationType = cursor.requiredString(3),
                operandMilli = cursor.requiredLong(4),
                appliedAtUtc = cursor.requiredNonNegativeLong(5),
                writeSource = cursor.requiredString(6),
            )
        }
    }

    private fun validateReceipt(receipt: Receipt, identity: WidgetActionIdentity) {
        require(
            receipt.operationId == identity.operationId &&
                receipt.habitId == identity.habitId &&
                receipt.businessDate == identity.businessDate &&
                receipt.operationType == identity.recordAction.databaseValue &&
                receipt.operandMilli == identity.operandMilli &&
                receipt.writeSource == WRITE_SOURCE,
        )
    }

    private fun readHabit(
        database: SQLiteDatabase,
        identity: WidgetActionIdentity,
    ): Habit? {
        queryObserver(OP_READ_HABIT, database)
        return database.rawQuery(
            READ_HABIT_SQL,
            arrayOf(identity.habitId, identity.businessDate),
        ).use { cursor ->
            if (!cursor.moveToFirst()) return@use null
            val habit = Habit(
                id = cursor.requiredNonBlankString(0),
                recordType = cursor.requiredString(1),
                targetValueMilli = cursor.requiredPositiveLong(2),
                widgetStepMilli = cursor.requiredPositiveLong(3),
                status = cursor.requiredString(4),
                startsOn = cursor.requiredIsoDate(5),
            )
            require(!cursor.moveToNext())
            habit
        }
    }

    private fun readSchedule(
        database: SQLiteDatabase,
        identity: WidgetActionIdentity,
    ): Schedule? {
        queryObserver(OP_READ_SCHEDULE, database)
        return database.rawQuery(
            READ_SCHEDULE_SQL,
            arrayOf(identity.habitId, identity.businessDate, identity.businessDate),
        ).use { cursor ->
            if (!cursor.moveToFirst()) return@use null
            val schedule = Schedule(
                id = cursor.requiredNonBlankString(0),
                habitId = cursor.requiredNonBlankString(1),
                kind = cursor.requiredString(2),
                weekdaysMask = cursor.requiredLong(3).also { require(it in 0L..127L) },
                weeklyTargetDays = cursor.requiredLong(4).also { require(it in 0L..7L) },
                dailyTargetValueMilli = cursor.requiredPositiveLong(5),
                effectiveFrom = cursor.requiredIsoDate(6),
                effectiveUntil = cursor.optionalIsoDate(7),
            )
            require(!cursor.moveToNext())
            schedule
        }
    }

    private fun readPauses(
        database: SQLiteDatabase,
        identity: WidgetActionIdentity,
    ): Boolean {
        queryObserver(OP_READ_PAUSE, database)
        return database.rawQuery(
            READ_PAUSE_SQL,
            arrayOf(identity.habitId, identity.businessDate, identity.businessDate),
        ).use { cursor ->
            var paused = false
            while (cursor.moveToNext()) {
                cursor.requiredNonBlankString(0)
                require(cursor.requiredNonBlankString(1) == identity.habitId)
                cursor.requiredIsoDate(2)
                cursor.optionalIsoDate(3)
                paused = true
            }
            paused
        }
    }

    private fun readCurrentRecord(
        database: SQLiteDatabase,
        identity: WidgetActionIdentity,
    ): Long {
        queryObserver(OP_READ_CURRENT, database)
        return database.rawQuery(
            READ_CURRENT_SQL,
            arrayOf(identity.habitId, identity.businessDate),
        ).use { cursor ->
            if (!cursor.moveToFirst()) return@use 0L
            require(cursor.requiredNonBlankString(0) == identity.habitId)
            require(cursor.requiredIsoDate(1) == identity.businessDate)
            val value = cursor.requiredNonNegativeLong(2)
            cursor.requiredBoolean(3)
            require(!cursor.moveToNext())
            value
        }
    }

    private fun validateEligibility(
        identity: WidgetActionIdentity,
        habit: Habit,
        schedule: Schedule,
        paused: Boolean,
    ) {
        if (paused || habit.id != identity.habitId || habit.status != "active" ||
            habit.startsOn > identity.businessDate || schedule.habitId != identity.habitId
        ) {
            throw IneligibleWriteException()
        }
        val typeMatches = when (habit.recordType) {
            "boolean" -> identity.recordAction == WidgetRecordAction.TOGGLE &&
                identity.operandMilli == 1_000L
            "count", "number", "duration" ->
                identity.recordAction == WidgetRecordAction.INCREMENT &&
                    identity.operandMilli == habit.widgetStepMilli
            else -> false
        }
        if (!typeMatches) throw IneligibleWriteException()
        val date = LocalDate.parse(identity.businessDate)
        val scheduled = schedule.kind == "weekly_quota" ||
            schedule.kind == "weekdays" &&
            schedule.weekdaysMask and (1L shl (date.dayOfWeek.value - 1)) != 0L
        if (!scheduled) throw IneligibleWriteException()
    }

    private fun upsertRecord(
        database: SQLiteDatabase,
        request: WidgetRecordWriteRequest,
        nextValue: Long,
        isComplete: Boolean,
    ) {
        queryObserver(OP_UPSERT, database)
        val offsetMinutes = Instant.ofEpochMilli(request.appliedAtUtc)
            .atZone(ZoneId.of(request.timezoneId)).offset.totalSeconds / 60
        database.compileStatement(UPSERT_RECORD_SQL).use { statement ->
            statement.bindString(1, request.identity.habitId)
            statement.bindString(2, request.identity.businessDate)
            statement.bindLong(3, nextValue)
            statement.bindLong(4, if (isComplete) 1L else 0L)
            statement.bindString(5, request.timezoneId)
            statement.bindLong(6, offsetMinutes.toLong())
            statement.bindLong(7, request.appliedAtUtc)
            statement.bindLong(8, request.appliedAtUtc)
            statement.bindString(9, WRITE_SOURCE)
            require(statement.executeUpdateDelete() == 1)
        }
    }

    private fun readRequestedGeneration(): Long = databaseAccess.readOnly { database, _ ->
        queryObserver(OP_READ_GENERATION, database)
        database.rawQuery(READ_GENERATION_SQL, null).use { cursor ->
            requireExactlyOne(cursor)
            require(cursor.requiredLong(0) == 1L)
            cursor.requiredNonNegativeLong(1)
        }
    }

    private fun readRecordWriteGeneration(database: SQLiteDatabase) {
        queryObserver(OP_READ_RECORD_GENERATION, database)
        database.rawQuery(READ_GENERATION_SQL, null).use { cursor ->
            requireExactlyOne(cursor)
            require(cursor.requiredLong(0) == 1L)
            require(cursor.requiredNonNegativeLong(1) < Long.MAX_VALUE)
        }
    }

    private fun refreshWidget(@Suppress("UNUSED_PARAMETER") identity: WidgetActionIdentity) {
        try {
            refresh?.invoke() ?: WidgetRefreshCoordinator.refreshBlocking(applicationContext)
        } catch (_: RuntimeException) {
            // Widget refresh is best-effort and must not affect a committed database write.
        }
    }

    private fun databaseFailure(error: ReminderDatabaseException): WidgetRecordWriteResult =
        WidgetRecordWriteResult(
            if (error.code == ReminderDatabaseErrorCode.DATABASE_BUSY) {
                WidgetRecordWriteCode.RETRYABLE_FAILURE
            } else {
                WidgetRecordWriteCode.PERMANENT_FAILURE
            },
        )

    private fun requireExactlyOne(cursor: Cursor) {
        require(cursor.moveToFirst())
        require(!cursor.moveToNext())
        require(cursor.moveToFirst())
    }

    private fun Cursor.requiredString(index: Int): String {
        require(getType(index) == Cursor.FIELD_TYPE_STRING)
        return getString(index)
    }

    private fun Cursor.requiredNonBlankString(index: Int): String =
        requiredString(index).also { require(it.isNotBlank()) }

    private fun Cursor.requiredLong(index: Int): Long {
        require(getType(index) == Cursor.FIELD_TYPE_INTEGER)
        return getLong(index)
    }

    private fun Cursor.requiredNonNegativeLong(index: Int): Long =
        requiredLong(index).also { require(it >= 0L) }

    private fun Cursor.requiredPositiveLong(index: Int): Long =
        requiredLong(index).also { require(it > 0L) }

    private fun Cursor.requiredBoolean(index: Int): Boolean = when (requiredLong(index)) {
        0L -> false
        1L -> true
        else -> throw IllegalStateException("Invalid boolean integer.")
    }

    private fun Cursor.requiredIsoDate(index: Int): String =
        requiredString(index).also { require(LocalDate.parse(it).toString() == it) }

    private fun Cursor.optionalIsoDate(index: Int): String? = when (getType(index)) {
        Cursor.FIELD_TYPE_NULL -> null
        Cursor.FIELD_TYPE_STRING -> requiredIsoDate(index)
        else -> throw IllegalStateException("Invalid nullable date.")
    }

    private data class Receipt(
        val operationId: String,
        val habitId: String,
        val businessDate: String,
        val operationType: String,
        val operandMilli: Long,
        val appliedAtUtc: Long,
        val writeSource: String,
    )

    private data class Habit(
        val id: String,
        val recordType: String,
        val targetValueMilli: Long,
        val widgetStepMilli: Long,
        val status: String,
        val startsOn: String,
    )

    private data class Schedule(
        val id: String,
        val habitId: String,
        val kind: String,
        val weekdaysMask: Long,
        val weeklyTargetDays: Long,
        val dailyTargetValueMilli: Long,
        val effectiveFrom: String,
        val effectiveUntil: String?,
    )

    private class IneligibleWriteException : IllegalStateException()

    private companion object {
        const val WRITE_SOURCE = "widget"
        const val OP_READ_ROLLOVER = "read_rollover_setting"
        const val OP_REGISTER = "register_record_operation"
        const val OP_READ_RECEIPT = "read_widget_record_operation"
        const val OP_READ_HABIT = "read_widget_record_habit"
        const val OP_READ_SCHEDULE = "read_widget_record_schedule"
        const val OP_READ_PAUSE = "read_widget_record_pause"
        const val OP_READ_CURRENT = "read_widget_record_current"
        const val OP_READ_RECORD_GENERATION = "read_widget_record_generation"
        const val OP_UPSERT = "upsert_habit_record"
        const val OP_READ_GENERATION = "read_widget_requested_generation"
        const val READ_ROLLOVER_SQL =
            "SELECT key, value_json FROM app_settings WHERE key = 'rollover_minute'"
        const val REGISTER_OPERATION_SQL =
            "INSERT OR IGNORE INTO habit_record_operations " +
                "(operation_id, habit_id, business_date, operation_type, operand_milli, " +
                "applied_at_utc, write_source) VALUES (?, ?, ?, ?, ?, ?, ?)"
        const val READ_RECEIPT_SQL =
            "SELECT operation_id, habit_id, business_date, operation_type, operand_milli, " +
                "applied_at_utc, write_source FROM habit_record_operations WHERE operation_id = ?"
        const val READ_HABIT_SQL =
            "SELECT id, record_type, target_value_milli, widget_step_milli, status, starts_on " +
                "FROM habits WHERE id = ? AND status = 'active' AND starts_on <= ?"
        const val READ_SCHEDULE_SQL =
            "SELECT id, habit_id, kind, weekdays_mask, weekly_target_days, " +
                "daily_target_value_milli, effective_from, effective_until " +
                "FROM habit_schedule_versions WHERE habit_id = ? AND effective_from <= ? " +
                "AND (effective_until IS NULL OR effective_until > ?)"
        const val READ_PAUSE_SQL =
            "SELECT id, habit_id, starts_on, ends_on FROM habit_pauses WHERE habit_id = ? " +
                "AND starts_on <= ? AND (ends_on IS NULL OR ends_on >= ?)"
        const val READ_CURRENT_SQL =
            "SELECT habit_id, business_date, value_milli, is_complete FROM habit_records " +
                "WHERE habit_id = ? AND business_date = ?"
        const val UPSERT_RECORD_SQL =
            "INSERT INTO habit_records " +
                "(habit_id, business_date, value_milli, is_complete, timezone_id, " +
                "utc_offset_minutes, created_at_utc, updated_at_utc, write_source) " +
                "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?) ON CONFLICT(habit_id, business_date) " +
                "DO UPDATE SET value_milli = excluded.value_milli, " +
                "is_complete = excluded.is_complete, timezone_id = excluded.timezone_id, " +
                "utc_offset_minutes = excluded.utc_offset_minutes, " +
                "updated_at_utc = excluded.updated_at_utc, write_source = excluded.write_source"
        const val READ_GENERATION_SQL =
            "SELECT singleton_id, requested_generation FROM reminder_runtime_state " +
                "WHERE singleton_id = 1"
    }
}
