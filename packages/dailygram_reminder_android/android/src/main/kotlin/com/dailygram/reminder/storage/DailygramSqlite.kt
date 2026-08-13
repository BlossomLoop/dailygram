package com.dailygram.reminder.storage

import android.content.ContentValues
import androidx.sqlite.SQLiteConnection
import androidx.sqlite.SQLiteStatement
import androidx.sqlite.driver.bundled.BundledSQLiteDriver
import androidx.sqlite.driver.bundled.SQLITE_OPEN_CREATE
import androidx.sqlite.driver.bundled.SQLITE_OPEN_FULLMUTEX
import androidx.sqlite.driver.bundled.SQLITE_OPEN_READONLY
import androidx.sqlite.driver.bundled.SQLITE_OPEN_READWRITE
import java.io.File

internal class DailygramSqliteDatabase private constructor(
    private val connection: SQLiteConnection,
) : AutoCloseable {
    private var transactionActive = false
    private var transactionSuccessful = false

    fun inTransaction(): Boolean = connection.inTransaction()

    fun execSQL(sql: String) {
        execute(sql, emptyArray())
    }

    fun execSQL(sql: String, bindArgs: Array<out Any?>) {
        execute(sql, bindArgs)
    }

    fun rawQuery(
        sql: String,
        selectionArgs: Array<out Any?>?,
    ): DailygramCursor = connection.prepare(sql).use { statement ->
        statement.bindAll(selectionArgs.orEmpty().asList())
        val columnCount = statement.getColumnCount()
        val rows = mutableListOf<List<Any?>>()
        while (statement.step()) {
            rows += List(columnCount) { index ->
                when (statement.getColumnType(index)) {
                    androidx.sqlite.SQLITE_DATA_NULL -> null
                    androidx.sqlite.SQLITE_DATA_INTEGER -> statement.getLong(index)
                    androidx.sqlite.SQLITE_DATA_FLOAT -> statement.getDouble(index)
                    androidx.sqlite.SQLITE_DATA_TEXT -> statement.getText(index)
                    androidx.sqlite.SQLITE_DATA_BLOB -> statement.getBlob(index)
                    else -> error("Unsupported SQLite column type.")
                }
            }
        }
        DailygramCursor(rows, columnCount)
    }

    fun compileStatement(sql: String): DailygramSqliteStatement =
        DailygramSqliteStatement(connection, connection.prepare(sql))

    fun beginTransactionNonExclusive() {
        beginTransaction("BEGIN IMMEDIATE TRANSACTION")
    }

    fun beginTransaction() {
        beginTransaction("BEGIN EXCLUSIVE TRANSACTION")
    }

    private fun beginTransaction(sql: String) {
        check(!transactionActive) { "Nested transactions are not supported." }
        execute(sql, emptyArray())
        transactionActive = true
        transactionSuccessful = false
    }

    fun setTransactionSuccessful() {
        check(transactionActive) { "No transaction is active." }
        transactionSuccessful = true
    }

    fun endTransaction() {
        check(transactionActive) { "No transaction is active." }
        try {
            execute(if (transactionSuccessful) "COMMIT" else "ROLLBACK", emptyArray())
        } finally {
            transactionActive = false
            transactionSuccessful = false
        }
    }

    fun enableWriteAheadLogging(): Boolean =
        rawQuery("PRAGMA journal_mode = WAL", null).use { cursor ->
            cursor.moveToFirst() && cursor.getString(0).equals("wal", ignoreCase = true)
        }

    fun update(
        table: String,
        values: ContentValues,
        whereClause: String,
        whereArgs: Array<out Any?>?,
    ): Int {
        requireIdentifier(table)
        require(values.size() > 0)
        val entries = values.stableEntries()
        entries.forEach { requireIdentifier(it.first) }
        val assignments = entries.joinToString(", ") { "${it.first} = ?" }
        return compileStatement("UPDATE $table SET $assignments WHERE $whereClause").use {
            val args = entries.map { entry -> entry.second } + whereArgs.orEmpty()
            it.bindAll(args)
            it.executeUpdateDelete()
        }
    }

    fun delete(
        table: String,
        whereClause: String,
        whereArgs: Array<out Any?>,
    ): Int {
        requireIdentifier(table)
        return compileStatement("DELETE FROM $table WHERE $whereClause").use {
            it.bindAll(whereArgs.asList())
            it.executeUpdateDelete()
        }
    }

    fun insertOrThrow(
        table: String,
        @Suppress("UNUSED_PARAMETER") nullColumnHack: String?,
        values: ContentValues,
    ): Long {
        requireIdentifier(table)
        require(values.size() > 0)
        val entries = values.stableEntries()
        entries.forEach { requireIdentifier(it.first) }
        val columns = entries.joinToString(", ") { it.first }
        val placeholders = List(entries.size) { "?" }.joinToString(", ")
        return compileStatement(
            "INSERT INTO $table($columns) VALUES ($placeholders)",
        ).use {
            it.bindAll(entries.map { entry -> entry.second })
            it.executeInsert()
        }
    }

    fun query(
        table: String,
        columns: Array<String>,
        selection: String?,
        selectionArgs: Array<out Any?>?,
        groupBy: String?,
        having: String?,
        orderBy: String?,
    ): DailygramCursor {
        requireIdentifier(table)
        require(columns.isNotEmpty())
        columns.forEach(::requireIdentifier)
        require(having == null || groupBy != null)
        val sql = buildString {
            append("SELECT ")
            append(columns.joinToString(", "))
            append(" FROM ")
            append(table)
            if (selection != null) append(" WHERE ").append(selection)
            if (groupBy != null) append(" GROUP BY ").append(groupBy)
            if (having != null) append(" HAVING ").append(having)
            if (orderBy != null) append(" ORDER BY ").append(orderBy)
        }
        return rawQuery(sql, selectionArgs)
    }

    override fun close() {
        if (transactionActive) {
            runCatching { execute("ROLLBACK", emptyArray()) }
            transactionActive = false
            transactionSuccessful = false
        }
        connection.close()
    }

    private fun execute(sql: String, args: Array<out Any?>) {
        connection.prepare(sql).use { statement ->
            statement.bindAll(args.asList())
            while (statement.step()) {
                // Statements such as PRAGMA may return rows; execution still completes here.
            }
        }
    }

    companion object {
        private val driver = BundledSQLiteDriver()

        fun openReadOnly(file: File): DailygramSqliteDatabase = DailygramSqliteDatabase(
            driver.open(
                file.path,
                SQLITE_OPEN_READONLY or SQLITE_OPEN_FULLMUTEX,
            ),
        )

        fun openReadWrite(file: File): DailygramSqliteDatabase = DailygramSqliteDatabase(
            driver.open(
                file.path,
                SQLITE_OPEN_READWRITE or SQLITE_OPEN_CREATE or SQLITE_OPEN_FULLMUTEX,
            ),
        )

        fun openDatabase(
            path: String,
            @Suppress("UNUSED_PARAMETER") cursorFactory: Any?,
            flags: Int,
        ): DailygramSqliteDatabase = if (flags and OPEN_READONLY != 0) {
            openReadOnly(File(path))
        } else {
            openReadWrite(File(path))
        }

        fun openOrCreateDatabase(
            file: File,
            @Suppress("UNUSED_PARAMETER") cursorFactory: Any?,
        ): DailygramSqliteDatabase = openReadWrite(file)

        const val OPEN_READONLY = 1
        const val OPEN_READWRITE = 0

        private fun requireIdentifier(value: String) {
            require(IDENTIFIER.matches(value)) { "Invalid SQLite identifier." }
        }

        private val IDENTIFIER = Regex("[A-Za-z_][A-Za-z0-9_]*")
    }
}

internal class DailygramSqliteStatement(
    private val connection: SQLiteConnection,
    private val statement: SQLiteStatement,
) : AutoCloseable {
    fun bindLong(index: Int, value: Long) = statement.bindLong(index, value)

    fun bindString(index: Int, value: String) = statement.bindText(index, value)

    fun bindNull(index: Int) = statement.bindNull(index)

    fun bindDouble(index: Int, value: Double) = statement.bindDouble(index, value)

    fun bindBlob(index: Int, value: ByteArray) = statement.bindBlob(index, value)

    fun bindAll(values: List<Any?>) {
        statement.bindAll(values)
    }

    fun executeUpdateDelete(): Int {
        while (statement.step()) {
            // DML has no result rows.
        }
        return connection.singleLong("SELECT changes()").toInt()
    }

    fun executeInsert(): Long {
        while (statement.step()) {
            // INSERT has no result rows.
        }
        return connection.singleLong("SELECT last_insert_rowid()")
    }

    override fun close() = statement.close()
}

internal class DailygramCursor(
    private val rows: List<List<Any?>>,
    val columnCount: Int,
) : AutoCloseable {
    var position: Int = -1
        private set

    val count: Int get() = rows.size

    fun moveToFirst(): Boolean {
        position = if (rows.isEmpty()) rows.size else 0
        return rows.isNotEmpty()
    }

    fun moveToNext(): Boolean {
        val next = position + 1
        position = if (next < rows.size) next else rows.size
        return position < rows.size
    }

    fun getType(index: Int): Int = when (currentValue(index)) {
        null -> FIELD_TYPE_NULL
        is Long -> FIELD_TYPE_INTEGER
        is Double -> FIELD_TYPE_FLOAT
        is String -> FIELD_TYPE_STRING
        is ByteArray -> FIELD_TYPE_BLOB
        else -> error("Unsupported cursor value type.")
    }

    fun getLong(index: Int): Long = (currentValue(index) as Number).toLong()

    fun getInt(index: Int): Int = (currentValue(index) as Number).toInt()

    fun getString(index: Int): String = when (val value = currentValue(index)) {
        is String -> value
        is Number -> value.toString()
        else -> error("SQLite value cannot be read as text.")
    }

    fun isNull(index: Int): Boolean = currentValue(index) == null

    override fun close() = Unit

    private fun currentValue(index: Int): Any? {
        check(position in rows.indices) { "Cursor is not positioned on a row." }
        return rows[position][index]
    }

    companion object {
        const val FIELD_TYPE_NULL = 0
        const val FIELD_TYPE_INTEGER = 1
        const val FIELD_TYPE_FLOAT = 2
        const val FIELD_TYPE_STRING = 3
        const val FIELD_TYPE_BLOB = 4
    }
}

private fun SQLiteStatement.bindAll(values: Collection<Any?>) {
    values.forEachIndexed { index, value ->
        when (value) {
            null -> bindNull(index + 1)
            is String -> bindText(index + 1, value)
            is Long -> bindLong(index + 1, value)
            is Int -> bindLong(index + 1, value.toLong())
            is Short -> bindLong(index + 1, value.toLong())
            is Byte -> bindLong(index + 1, value.toLong())
            is Boolean -> bindLong(index + 1, if (value) 1L else 0L)
            is Double -> bindDouble(index + 1, value)
            is Float -> bindDouble(index + 1, value.toDouble())
            is ByteArray -> bindBlob(index + 1, value)
            else -> throw IllegalArgumentException("Unsupported SQLite bind value type.")
        }
    }
}

private fun ContentValues.stableEntries(): List<Pair<String, Any?>> {
    val entries = ArrayList<Pair<String, Any?>>(size())
    for (entry in valueSet()) {
        entries += entry.key to entry.value
    }
    return entries
}

private fun SQLiteConnection.singleLong(sql: String): Long = prepare(sql).use { statement ->
    check(statement.step()) { "SQLite scalar query returned no row." }
    val value = statement.getLong(0)
    check(!statement.step()) { "SQLite scalar query returned multiple rows." }
    value
}
