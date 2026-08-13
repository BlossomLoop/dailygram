package com.dailygram.reminder.storage

import android.content.Context
import android.database.SQLException
import android.database.sqlite.SQLiteDatabaseCorruptException
import android.database.sqlite.SQLiteDatabaseLockedException
import android.util.Log
import com.dailygram.reminder.storage.DailygramCursor as Cursor
import com.dailygram.reminder.storage.DailygramSqliteDatabase as SQLiteDatabase
import java.io.File
import java.io.IOException

internal data class ValidatedSchemaMetadata(
    val userVersion: Int,
    val schemaVersion: Int,
    val minimumReaderVersion: Int,
)

internal class ValidatedDatabaseAccess(
    context: Context,
    private val corruptionObserver: () -> Unit = {},
    private val snapshotTransactionObserver: (SQLiteDatabase) -> Unit = {},
) {
    private val databasePath: File = DatabaseContract.databaseFile(context)
    fun <T> readOnly(
        operation: (SQLiteDatabase, ValidatedSchemaMetadata) -> T,
    ): T = mapped {
        requireDatabaseFile()
        validateDatabaseHeader()
        openReadOnly().use { database ->
            configureConnection(database)
            val metadata = validateDatabase(database)
            operation(database, metadata)
        }
    }

    fun <T> readOnlySnapshot(
        operation: (SQLiteDatabase, ValidatedSchemaMetadata) -> T,
    ): T = mapped {
        requireDatabaseFile()
        validateDatabaseHeader()
        openReadOnly().use { database ->
            configureConnection(database)
            database.execSQL("BEGIN DEFERRED TRANSACTION")
            try {
                val metadata = validateDatabase(database)
                snapshotTransactionObserver(database)
                operation(database, metadata).also {
                    database.execSQL("COMMIT")
                }
            } catch (error: Throwable) {
                runCatching { database.execSQL("ROLLBACK") }
                throw error
            }
        }
    }

    fun <T> readWrite(
        operation: (SQLiteDatabase, ValidatedSchemaMetadata) -> T,
    ): T = mapped {
        requireDatabaseFile()
        validateDatabaseHeader()
        openReadOnly().use { readOnly ->
            configureConnection(readOnly)
            validateDatabase(readOnly)
        }
        SQLiteDatabase.openReadWrite(databasePath).use { writable ->
            configureConnection(writable)
            val metadata = validateDatabase(writable)
            if (!writable.enableWriteAheadLogging()) {
                throw ReminderDatabaseException(ReminderDatabaseErrorCode.DATABASE_FAILURE)
            }
            configureConnection(writable)
            operation(writable, metadata)
        }
    }

    private fun openReadOnly(): SQLiteDatabase =
        SQLiteDatabase.openReadOnly(databasePath)

    private fun requireDatabaseFile() {
        if (!databasePath.isFile) {
            throw ReminderDatabaseException(ReminderDatabaseErrorCode.DATABASE_MISSING)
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
            if (!cursor.moveToFirst() ||
                cursor.requiredInt() != DatabaseContract.BUSY_TIMEOUT_MILLIS
            ) {
                throw ReminderDatabaseException(ReminderDatabaseErrorCode.DATABASE_FAILURE)
            }
        }
    }

    private fun validateDatabase(database: SQLiteDatabase): ValidatedSchemaMetadata {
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
        validateIntegrity(database)
        return ValidatedSchemaMetadata(
            userVersion = userVersion.toInt(),
            schemaVersion = metadata.schemaVersion.toInt(),
            minimumReaderVersion = metadata.minimumReaderVersion.toInt(),
        )
    }

    private fun validateIntegrity(database: SQLiteDatabase) {
        database.execSQL("PRAGMA ignore_check_constraints = ON")
        try {
            database.rawQuery("PRAGMA quick_check(1)", null).use { cursor ->
                if (!cursor.moveToFirst() || cursor.count != 1 ||
                    cursor.getType(0) != Cursor.FIELD_TYPE_STRING || cursor.getString(0) != "ok"
                ) {
                    throw ReminderDatabaseException(ReminderDatabaseErrorCode.SCHEMA_CORRUPT)
                }
            }
        } finally {
            database.execSQL("PRAGMA ignore_check_constraints = OFF")
        }
    }

    private fun SQLiteDatabase.singleLong(sql: String): Long =
        rawQuery(sql, null).use { cursor ->
            if (!cursor.moveToFirst() || cursor.count != 1) {
                throw ReminderDatabaseException(ReminderDatabaseErrorCode.SCHEMA_CORRUPT)
            }
            cursor.requiredLong(0)
        }

    private fun Cursor.requiredLong(index: Int): Long {
        if (getType(index) != Cursor.FIELD_TYPE_INTEGER) {
            throw ReminderDatabaseException(ReminderDatabaseErrorCode.SCHEMA_CORRUPT)
        }
        return getLong(index)
    }

    private fun Cursor.requiredInt(): Int {
        val value = requiredLong(0)
        if (value !in Int.MIN_VALUE.toLong()..Int.MAX_VALUE.toLong()) {
            throw ReminderDatabaseException(ReminderDatabaseErrorCode.SCHEMA_CORRUPT)
        }
        return value.toInt()
    }

    private inline fun <T> mapped(operation: () -> T): T {
        try {
            return operation()
        } catch (error: ReminderDatabaseException) {
            throw error
        } catch (error: ReminderContractException) {
            throw error
        } catch (error: IOException) {
            throw ReminderDatabaseException(ReminderDatabaseErrorCode.DATABASE_FAILURE, error)
        } catch (error: SQLException) {
            val code = when {
                error.isCorruptionFailure() -> ReminderDatabaseErrorCode.SCHEMA_CORRUPT
                error.isBusyFailure() -> ReminderDatabaseErrorCode.DATABASE_BUSY
                else -> ReminderDatabaseErrorCode.DATABASE_FAILURE
            }
            if (code == ReminderDatabaseErrorCode.SCHEMA_CORRUPT) {
                corruptionObserver()
                Log.e(LOG_TAG, "SQLite corruption reported; database files preserved.")
            }
            throw ReminderDatabaseException(code, error)
        }
    }

    private data class RawSchemaMetadata(
        val singletonId: Long,
        val schemaVersion: Long,
        val minimumReaderVersion: Long,
    )

    private companion object {
        const val LOG_TAG = "DailygramDatabase"
        const val READ_SCHEMA_METADATA_SQL =
            "SELECT singleton_id, schema_version, minimum_reader_version " +
                "FROM schema_metadata WHERE singleton_id = 1"
    }
}

private fun SQLException.isCorruptionFailure(): Boolean {
    val detail = message.orEmpty().lowercase()
    return this is SQLiteDatabaseCorruptException ||
        "sqlite_corrupt" in detail ||
        "sqlite_notadb" in detail ||
        "database disk image is malformed" in detail ||
        "file is not a database" in detail
}

private fun SQLException.isBusyFailure(): Boolean {
    val detail = message.orEmpty().lowercase()
    return this is SQLiteDatabaseLockedException ||
        "database is locked" in detail ||
        "database table is locked" in detail ||
        "sqlite_busy" in detail ||
        "sqlite_locked" in detail
}
