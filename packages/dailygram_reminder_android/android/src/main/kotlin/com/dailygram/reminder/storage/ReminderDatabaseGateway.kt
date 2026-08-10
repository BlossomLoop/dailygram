package com.dailygram.reminder.storage

import android.content.ContentValues
import android.content.Context
import android.database.Cursor
import android.database.DatabaseErrorHandler
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteDatabaseCorruptException
import android.database.sqlite.SQLiteDatabaseLockedException
import android.database.sqlite.SQLiteException
import android.util.Log
import java.io.File
import java.io.IOException

enum class ReminderDatabaseErrorCode {
    DATABASE_MISSING,
    SCHEMA_INCOMPATIBLE,
    SCHEMA_CORRUPT,
    DATABASE_BUSY,
    GENERATION_CONFLICT,
    DATABASE_FAILURE,
}

class ReminderDatabaseException(
    val code: ReminderDatabaseErrorCode,
    cause: Throwable? = null,
) : IllegalStateException(code.name.lowercase(), cause)

data class ReminderDatabaseDiagnostics(
    val userVersion: Int,
    val schemaVersion: Int,
    val minimumReaderVersion: Int,
    val journalMode: String,
    val foreignKeysEnabled: Boolean,
    val busyTimeoutMillis: Int,
)

enum class SystemRecoveryEvent(val databaseValue: String) {
    BOOT("boot"),
    TIME_CHANGED("time_changed"),
    TIMEZONE_CHANGED("timezone_changed"),
    EXACT_ALARM_PERMISSION_CHANGED("exact_alarm_permission_changed"),
}

data class ReminderProjectionIdentity(
    val id: String,
    val scheduleRevision: Long,
)

class ReminderDatabaseGateway internal constructor(
    context: Context,
    private val corruptionObserver: () -> Unit,
) {
    constructor(context: Context) : this(context, corruptionObserver = {})

    private val databasePath: File = DatabaseContract.databaseFile(context)
    private val nonDestructiveCorruptionHandler = DatabaseErrorHandler { database ->
        corruptionObserver()
        Log.e(LOG_TAG, "SQLite corruption reported for ${database.path}; files preserved.")
    }

    fun verifyReady(): ReminderDatabaseDiagnostics = withValidatedDatabase { database, metadata ->
        ReminderDatabaseDiagnostics(
            userVersion = metadata.userVersion,
            schemaVersion = metadata.schemaVersion,
            minimumReaderVersion = metadata.minimumReaderVersion,
            journalMode = database.singleString("PRAGMA journal_mode"),
            foreignKeysEnabled = database.singleLong("PRAGMA foreign_keys") == 1L,
            busyTimeoutMillis = database.singleLong("PRAGMA busy_timeout").toInt(),
        )
    }

    fun readDue(nowUtc: Long): List<ReminderProjection> {
        requireNonNegative(nowUtc)
        return withValidatedDatabase { database, _ ->
            database.rawQuery(READ_DUE_SQL, arrayOf(nowUtc.toString())).use { cursor ->
                cursor.readProjections()
            }
        }
    }

    fun readFuture(nowUtc: Long): List<FutureReminderProjection> {
        requireNonNegative(nowUtc)
        return withValidatedDatabase { database, _ ->
            database.rawQuery(READ_FUTURE_SQL, arrayOf(nowUtc.toString())).use { cursor ->
                cursor.readFutureProjections()
            }
        }
    }

    fun readSystemRecoveryFuture(nowUtc: Long): List<FutureReminderProjection> {
        requireNonNegative(nowUtc)
        return withValidatedDatabase { database, _ ->
            database.rawQuery(
                READ_SYSTEM_RECOVERY_FUTURE_SQL,
                arrayOf(nowUtc.toString()),
            ).use { cursor -> cursor.readFutureProjections() }
        }
    }

    fun recordSystemRecovery(
        event: SystemRecoveryEvent,
        failed: List<ReminderProjectionIdentity>,
        nowUtc: Long,
    ): Long {
        requireNonNegative(nowUtc)
        validateFailedRecoveryIdentities(failed)
        return withValidatedDatabase { database, _ ->
            database.beginTransactionNonExclusive()
            try {
                val expectedGeneration = database.readSystemRecoveryGeneration()
                val nextGeneration = nextGeneration(expectedGeneration)
                failed.forEach { identity ->
                    val values = ContentValues().apply {
                        put("status", "planned")
                        putNull("scheduled_mode")
                        put("updated_at_utc", nowUtc)
                    }
                    requireRecoveryWrite(
                        database.update(
                            DatabaseContract.SCHEDULED_NOTIFICATIONS_TABLE,
                            values,
                            RECOVERY_RESET_PREDICATE,
                            arrayOf(identity.id, identity.scheduleRevision.toString()),
                        ),
                    )
                }
                val runtimeValues = ContentValues().apply {
                    put("last_recovery_event", event.databaseValue)
                    put("last_recovery_at_utc", nowUtc)
                    put("requested_generation", nextGeneration)
                }
                requireGenerationWrite(
                    database.update(
                        REMINDER_RUNTIME_STATE_TABLE,
                        runtimeValues,
                        GENERATION_CAS_PREDICATE,
                        arrayOf(expectedGeneration.toString()),
                    ),
                )
                database.setTransactionSuccessful()
                nextGeneration
            } finally {
                database.endTransaction()
            }
        }
    }

    fun advanceSystemGeneration(): Long = withValidatedDatabase { database, _ ->
        database.beginTransactionNonExclusive()
        try {
            val expectedGeneration = database.readSystemGeneration()
            val nextGeneration = nextGeneration(expectedGeneration)
            val values = ContentValues().apply {
                put("requested_generation", nextGeneration)
            }
            requireGenerationWrite(
                database.update(
                    REMINDER_RUNTIME_STATE_TABLE,
                    values,
                    GENERATION_CAS_PREDICATE,
                    arrayOf(expectedGeneration.toString()),
                ),
            )
            database.setTransactionSuccessful()
            nextGeneration
        } finally {
            database.endTransaction()
        }
    }

    fun markFired(
        id: String,
        scheduleRevision: Long,
        updatedAtUtc: Long,
    ): ReminderProjectionMutationResult {
        validateMutation(id, scheduleRevision, updatedAtUtc)
        val values = ContentValues().apply {
            put("status", "fired")
            put("updated_at_utc", updatedAtUtc)
        }
        return executeConditionalUpdate(id, scheduleRevision, values)
    }

    fun suppress(
        id: String,
        scheduleRevision: Long,
        reason: ReminderSuppressionReason,
        updatedAtUtc: Long,
    ): ReminderProjectionMutationResult {
        validateMutation(id, scheduleRevision, updatedAtUtc)
        val values = ContentValues().apply {
            put("status", "suppressed")
            put("terminal_reason", reason.databaseValue)
            put("updated_at_utc", updatedAtUtc)
        }
        return executeConditionalUpdate(id, scheduleRevision, values)
    }

    fun claimReceiverDelivery(
        id: String,
        scheduleRevision: Long,
        fireAtUtc: Long,
        expiresAtUtc: Long,
        payloadVersion: Int,
        payloadJson: String,
        nowUtc: Long,
        blockedReason: ReminderSuppressionReason? = null,
    ): ReceiverDeliveryClaimResult {
        if (id.isBlank() || scheduleRevision <= 0 || fireAtUtc < 0 ||
            expiresAtUtc <= fireAtUtc || payloadVersion != 1
        ) {
            throw ReminderContractException(ContractViolationCode.INVALID_VALUE)
        }
        requireNonNegative(nowUtc)
        return withValidatedDatabase { database, _ ->
            database.beginTransactionNonExclusive()
            try {
                val trigger = database.rawQuery(
                    READ_RECEIVER_TRIGGER_SQL,
                    arrayOf(id, scheduleRevision.toString(), nowUtc.toString()),
                ).use { cursor -> cursor.readProjections().singleOrNull() }
                if (trigger == null || trigger.fireAtUtc != fireAtUtc ||
                    trigger.expiresAtUtc != expiresAtUtc ||
                    trigger.payloadVersion != payloadVersion ||
                    trigger.payloadJson != payloadJson
                ) {
                    database.setTransactionSuccessful()
                    return@withValidatedDatabase ReceiverDeliveryClaimResult.NoOp
                }
                if (blockedReason != null) {
                    val changed = updateReceiverSuppression(
                        database = database,
                        projection = trigger,
                        reason = blockedReason.databaseValue,
                        updatedAtUtc = nowUtc,
                    )
                    if (changed !in 0..1) {
                        throw ReminderDatabaseException(
                            ReminderDatabaseErrorCode.SCHEMA_CORRUPT,
                        )
                    }
                    database.setTransactionSuccessful()
                    return@withValidatedDatabase if (changed == 1) {
                        ReceiverDeliveryClaimResult.Blocked
                    } else {
                        ReceiverDeliveryClaimResult.NoOp
                    }
                }
                val candidates = database.rawQuery(
                    READ_RECEIVER_CANDIDATES_SQL,
                    arrayOf(trigger.ownerId, trigger.businessDate, nowUtc.toString()),
                ).use { cursor -> cursor.readProjections() }
                val liveCandidates = candidates
                    .filter { it.expiresAtUtc > nowUtc }
                    .sortedWith(
                        compareByDescending<ReminderProjection> { it.fireAtUtc }
                            .thenBy { it.id },
                    )
                val selected = liveCandidates.firstOrNull()
                val suppressions = candidates.mapNotNull { candidate ->
                    when {
                        candidate.expiresAtUtc <= nowUtc ->
                            candidate to ReceiverSuppressionReason.STALE
                        candidate.id != selected?.id ->
                            candidate to ReceiverSuppressionReason.SUPERSEDED
                        else -> null
                    }
                }
                suppressions.forEach { (candidate, reason) ->
                    requireReceiverWrite(
                        updateReceiverSuppression(
                            database,
                            candidate,
                            reason.databaseValue,
                            nowUtc,
                        ),
                    )
                }
                selected?.let { updateReceiverFired(database, it, nowUtc) }
                database.setTransactionSuccessful()
                selected?.let { ReceiverDeliveryClaimResult.Selected(it) }
                    ?: ReceiverDeliveryClaimResult.NoOp
            } finally {
                database.endTransaction()
            }
        }
    }

    private fun validateMutation(
        id: String,
        scheduleRevision: Long,
        updatedAtUtc: Long,
    ) {
        if (id.isBlank() || scheduleRevision <= 0) {
            throw ReminderContractException(ContractViolationCode.INVALID_VALUE)
        }
        requireNonNegative(updatedAtUtc)
    }

    private fun validateFailedRecoveryIdentities(failed: List<ReminderProjectionIdentity>) {
        if (failed.size > MAX_RECOVERY_FAILURES ||
            failed.any { it.id.isBlank() || it.scheduleRevision <= 0 } ||
            failed.map { it.id }.toSet().size != failed.size
        ) {
            throw ReminderContractException(ContractViolationCode.INVALID_VALUE)
        }
    }

    private fun nextGeneration(expectedGeneration: Long): Long {
        if (expectedGeneration < 0) {
            throw ReminderDatabaseException(ReminderDatabaseErrorCode.SCHEMA_CORRUPT)
        }
        if (expectedGeneration == Long.MAX_VALUE) {
            throw ReminderContractException(ContractViolationCode.INVALID_VALUE)
        }
        return expectedGeneration + 1
    }

    private fun requireRecoveryWrite(changed: Int) {
        if (changed != 1) {
            throw ReminderDatabaseException(ReminderDatabaseErrorCode.GENERATION_CONFLICT)
        }
    }

    private fun requireGenerationWrite(changed: Int) {
        if (changed != 1) {
            throw ReminderDatabaseException(ReminderDatabaseErrorCode.GENERATION_CONFLICT)
        }
    }

    private fun executeConditionalUpdate(
        id: String,
        scheduleRevision: Long,
        values: ContentValues,
    ): ReminderProjectionMutationResult = withValidatedDatabase { database, _ ->
        val changed = database.update(
            DatabaseContract.SCHEDULED_NOTIFICATIONS_TABLE,
            values,
            "id = ? AND status = 'scheduled' AND schedule_revision = ?",
            arrayOf(id, scheduleRevision.toString()),
        )
        if (changed !in 0..1) {
            throw ReminderDatabaseException(ReminderDatabaseErrorCode.SCHEMA_CORRUPT)
        }
        if (changed == 1) {
            ReminderProjectionMutationResult.Applied
        } else {
            ReminderProjectionMutationResult.NotApplied
        }
    }

    private fun updateReceiverSuppression(
        database: SQLiteDatabase,
        projection: ReminderProjection,
        reason: String,
        updatedAtUtc: Long,
    ): Int {
        val values = ContentValues().apply {
            put("status", "suppressed")
            put("terminal_reason", reason)
            put("updated_at_utc", updatedAtUtc)
        }
        return database.update(
            DatabaseContract.SCHEDULED_NOTIFICATIONS_TABLE,
            values,
            RECEIVER_TERMINAL_PREDICATE,
            arrayOf(projection.id, projection.scheduleRevision.toString()),
        )
    }

    private fun updateReceiverFired(
        database: SQLiteDatabase,
        projection: ReminderProjection,
        updatedAtUtc: Long,
    ) {
        val values = ContentValues().apply {
            put("status", "fired")
            put("updated_at_utc", updatedAtUtc)
        }
        requireReceiverWrite(
            database.update(
                DatabaseContract.SCHEDULED_NOTIFICATIONS_TABLE,
                values,
                RECEIVER_TERMINAL_PREDICATE,
                arrayOf(projection.id, projection.scheduleRevision.toString()),
            ),
        )
    }

    private fun requireReceiverWrite(changed: Int) {
        if (changed != 1) {
            throw ReminderDatabaseException(ReminderDatabaseErrorCode.DATABASE_FAILURE)
        }
    }

    private fun <T> withValidatedDatabase(
        operation: (SQLiteDatabase, SchemaMetadata) -> T,
    ): T {
        if (!databasePath.isFile) {
            throw ReminderDatabaseException(ReminderDatabaseErrorCode.DATABASE_MISSING)
        }
        try {
            validateDatabaseHeader()
            SQLiteDatabase.openDatabase(
                databasePath.path,
                null,
                SQLiteDatabase.OPEN_READONLY,
                nonDestructiveCorruptionHandler,
            ).use { readOnly ->
                configureConnection(readOnly)
                validateSchema(readOnly)
            }
            return SQLiteDatabase.openDatabase(
                databasePath.path,
                null,
                SQLiteDatabase.OPEN_READWRITE,
                nonDestructiveCorruptionHandler,
            ).use { writable ->
                configureConnection(writable)
                val metadata = validateSchema(writable)
                if (!writable.enableWriteAheadLogging()) {
                    throw ReminderDatabaseException(ReminderDatabaseErrorCode.DATABASE_FAILURE)
                }
                configureConnection(writable)
                operation(writable, metadata)
            }
        } catch (error: ReminderDatabaseException) {
            throw error
        } catch (error: ReminderContractException) {
            throw error
        } catch (error: IOException) {
            throw ReminderDatabaseException(ReminderDatabaseErrorCode.DATABASE_FAILURE, error)
        } catch (error: SQLiteDatabaseCorruptException) {
            throw ReminderDatabaseException(ReminderDatabaseErrorCode.SCHEMA_CORRUPT, error)
        } catch (error: SQLiteDatabaseLockedException) {
            throw ReminderDatabaseException(ReminderDatabaseErrorCode.DATABASE_BUSY, error)
        } catch (error: SQLiteException) {
            val code = if (error.isCorruptionFailure()) {
                ReminderDatabaseErrorCode.SCHEMA_CORRUPT
            } else {
                ReminderDatabaseErrorCode.DATABASE_FAILURE
            }
            throw ReminderDatabaseException(code, error)
        }
    }

    private fun validateDatabaseHeader() {
        val valid = databasePath.inputStream().use(SQLiteFileHeaderValidator::isValid)
        if (!valid) {
            throw ReminderDatabaseException(ReminderDatabaseErrorCode.SCHEMA_CORRUPT)
        }
    }

    private fun configureConnection(database: SQLiteDatabase) {
        database.execSQL("PRAGMA foreign_keys = ON")
        database.rawQuery(
            "PRAGMA busy_timeout = ${DatabaseContract.BUSY_TIMEOUT_MILLIS}",
            null,
        ).use { cursor ->
            if (!cursor.moveToFirst() || cursor.requiredInt(0) != DatabaseContract.BUSY_TIMEOUT_MILLIS) {
                throw ReminderDatabaseException(ReminderDatabaseErrorCode.DATABASE_FAILURE)
            }
        }
    }

    private fun validateSchema(database: SQLiteDatabase): SchemaMetadata {
        val userVersion = database.singleLong("PRAGMA user_version")
        val rows = mutableListOf<RawSchemaMetadata>()
        database.rawQuery(READ_SCHEMA_METADATA_SQL, null).use { cursor ->
            while (cursor.moveToNext()) {
                rows += RawSchemaMetadata(
                    singletonId = cursor.requiredLong(0),
                    schemaVersion = cursor.requiredLong(1),
                    minimumReaderVersion = cursor.requiredLong(2),
                )
            }
        }
        if (rows.size != 1 ||
            rows.single().singletonId != DatabaseContract.METADATA_SINGLETON_ID.toLong()
        ) {
            throw ReminderDatabaseException(ReminderDatabaseErrorCode.SCHEMA_CORRUPT)
        }
        val metadata = rows.single()
        if (userVersion != DatabaseContract.SCHEMA_VERSION.toLong() ||
            metadata.schemaVersion != DatabaseContract.SCHEMA_VERSION.toLong() ||
            metadata.minimumReaderVersion != DatabaseContract.MINIMUM_READER_VERSION.toLong()
        ) {
            throw ReminderDatabaseException(ReminderDatabaseErrorCode.SCHEMA_INCOMPATIBLE)
        }
        return SchemaMetadata(
            userVersion = userVersion.toInt(),
            schemaVersion = metadata.schemaVersion.toInt(),
            minimumReaderVersion = metadata.minimumReaderVersion.toInt(),
        )
    }

    private fun Cursor.readProjections(): List<ReminderProjection> {
        val projections = mutableListOf<ReminderProjection>()
        while (moveToNext()) {
            val id = requiredString(0)
            val ownerType = requiredString(1)
            val ownerId = requiredString(2)
            val sourceTimeId = requiredString(3)
            val businessDate = requiredString(4)
            val fireAtUtc = requiredLong(5)
            val expiresAtUtc = requiredLong(6)
            val kind = requiredString(7)
            val sequence = requiredInt(8)
            val scheduleRevision = requiredLong(10)
            val scheduledMode = requiredString(11)
            val payloadVersion = requiredInt(12)
            projections += ReminderProjection.fromDatabase(
                id = id,
                ownerType = ownerType,
                ownerId = ownerId,
                sourceTimeId = sourceTimeId,
                businessDate = businessDate,
                fireAtUtc = fireAtUtc,
                expiresAtUtc = expiresAtUtc,
                kind = kind,
                sequence = sequence,
                scheduleRevision = scheduleRevision,
                scheduledMode = scheduledMode,
                payloadVersion = payloadVersion,
                payloadJson = requiredString(13),
            )
        }
        return projections
    }

    private fun Cursor.readFutureProjections(): List<FutureReminderProjection> {
        val projections = mutableListOf<FutureReminderProjection>()
        while (moveToNext()) {
            projections += FutureReminderProjection.fromDatabase(
                id = requiredString(0),
                fireAtUtc = requiredLong(1),
                expiresAtUtc = requiredLong(2),
                status = requiredString(3),
                scheduleRevision = requiredLong(4),
                scheduledMode = requiredString(5),
                payloadVersion = requiredInt(6),
                payloadJson = requiredString(7),
            )
        }
        return projections
    }

    private fun Cursor.requiredString(index: Int): String {
        if (getType(index) != Cursor.FIELD_TYPE_STRING) {
            throw ReminderContractException(ContractViolationCode.FIELD_TYPE_STRING)
        }
        return getString(index)
    }

    private fun Cursor.requiredLong(index: Int): Long {
        if (getType(index) != Cursor.FIELD_TYPE_INTEGER) {
            throw ReminderContractException(ContractViolationCode.FIELD_TYPE_INTEGER)
        }
        return getLong(index)
    }

    private fun Cursor.requiredInt(index: Int): Int {
        val value = requiredLong(index)
        if (value !in Int.MIN_VALUE.toLong()..Int.MAX_VALUE.toLong()) {
            throw ReminderContractException(ContractViolationCode.INVALID_VALUE)
        }
        return value.toInt()
    }

    private fun SQLiteDatabase.singleLong(sql: String): Long =
        rawQuery(sql, null).use { cursor ->
            if (!cursor.moveToFirst() || cursor.count != 1) {
                throw ReminderDatabaseException(ReminderDatabaseErrorCode.SCHEMA_CORRUPT)
            }
            cursor.requiredLong(0)
        }

    private fun SQLiteDatabase.singleString(sql: String): String =
        rawQuery(sql, null).use { cursor ->
            if (!cursor.moveToFirst() || cursor.count != 1) {
                throw ReminderDatabaseException(ReminderDatabaseErrorCode.SCHEMA_CORRUPT)
            }
            cursor.requiredString(0)
        }

    private fun SQLiteDatabase.readSystemRecoveryGeneration(): Long =
        readGeneration(READ_SYSTEM_RECOVERY_GENERATION_SQL)

    private fun SQLiteDatabase.readSystemGeneration(): Long =
        readGeneration(READ_SYSTEM_GENERATION_SQL)

    private fun SQLiteDatabase.readGeneration(sql: String): Long =
        rawQuery(sql, null).use { cursor ->
            if (!cursor.moveToFirst() || cursor.count != 1 ||
                cursor.requiredLong(0) != DatabaseContract.METADATA_SINGLETON_ID.toLong()
            ) {
                throw ReminderDatabaseException(ReminderDatabaseErrorCode.SCHEMA_CORRUPT)
            }
            cursor.requiredLong(1)
        }

    private fun requireNonNegative(value: Long) {
        if (value < 0) {
            throw ReminderContractException(ContractViolationCode.INVALID_VALUE)
        }
    }

    private data class SchemaMetadata(
        val userVersion: Int,
        val schemaVersion: Int,
        val minimumReaderVersion: Int,
    )

    private data class RawSchemaMetadata(
        val singletonId: Long,
        val schemaVersion: Long,
        val minimumReaderVersion: Long,
    )

    private companion object {
        const val LOG_TAG = "DailygramReminderDb"
        const val MAX_RECOVERY_FAILURES = 128
        const val REMINDER_RUNTIME_STATE_TABLE = "reminder_runtime_state"
        const val READ_SCHEMA_METADATA_SQL =
            "SELECT singleton_id, schema_version, minimum_reader_version " +
                "FROM schema_metadata WHERE singleton_id = 1"
        const val READ_DUE_SQL =
            "SELECT id, owner_type, owner_id, source_time_id, business_date, " +
                "fire_at_utc, expires_at_utc, kind, sequence, status, " +
                "schedule_revision, scheduled_mode, payload_version, payload " +
                "FROM scheduled_notifications " +
                "WHERE status = 'scheduled' AND fire_at_utc <= ?"
        const val READ_FUTURE_SQL =
            "SELECT id, fire_at_utc, expires_at_utc, status, schedule_revision, " +
                "scheduled_mode, payload_version, payload " +
                "FROM scheduled_notifications " +
                "WHERE status = 'scheduled' AND fire_at_utc >= ?"
        const val READ_SYSTEM_RECOVERY_FUTURE_SQL =
            "SELECT id, fire_at_utc, expires_at_utc, status, schedule_revision, " +
                "scheduled_mode, payload_version, payload " +
                "FROM scheduled_notifications " +
                "WHERE status = 'scheduled' AND fire_at_utc > ?"
        const val READ_SYSTEM_RECOVERY_GENERATION_SQL =
            "SELECT singleton_id, requested_generation FROM reminder_runtime_state " +
                "WHERE singleton_id = 1"
        const val READ_SYSTEM_GENERATION_SQL =
            "SELECT singleton_id, requested_generation FROM reminder_runtime_state " +
                "WHERE singleton_id = 1"
        const val READ_RECEIVER_TRIGGER_SQL =
            "SELECT id, owner_type, owner_id, source_time_id, business_date, " +
                "fire_at_utc, expires_at_utc, kind, sequence, status, " +
                "schedule_revision, scheduled_mode, payload_version, payload " +
                "FROM scheduled_notifications WHERE id = ? AND status = 'scheduled' " +
                "AND schedule_revision = ? AND fire_at_utc <= ?"
        const val READ_RECEIVER_CANDIDATES_SQL =
            "SELECT id, owner_type, owner_id, source_time_id, business_date, " +
                "fire_at_utc, expires_at_utc, kind, sequence, status, " +
                "schedule_revision, scheduled_mode, payload_version, payload " +
                "FROM scheduled_notifications WHERE owner_type = 'habit' AND owner_id = ? " +
                "AND business_date = ? AND status = 'scheduled' AND fire_at_utc <= ?"
        const val RECEIVER_TERMINAL_PREDICATE =
            "id = ? AND status = 'scheduled' AND schedule_revision = ?"
        const val RECOVERY_RESET_PREDICATE = RECEIVER_TERMINAL_PREDICATE
        const val GENERATION_CAS_PREDICATE =
            "singleton_id = 1 AND requested_generation = ? " +
                "AND requested_generation < 9223372036854775807"
    }
}

private fun SQLiteException.isCorruptionFailure(): Boolean {
    val detail = message.orEmpty().lowercase()
    return "sqlite_corrupt" in detail ||
        "sqlite_notadb" in detail ||
        "database disk image is malformed" in detail ||
        "file is not a database" in detail
}
