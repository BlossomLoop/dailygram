package com.dailygram.reminder.storage

import android.content.ContentValues
import android.test.InstrumentationTestCase
import androidx.sqlite.execSQL
import androidx.sqlite.driver.bundled.BundledSQLiteDriver
import androidx.sqlite.driver.bundled.SQLITE_OPEN_CREATE
import androidx.sqlite.driver.bundled.SQLITE_OPEN_FULLMUTEX
import androidx.sqlite.driver.bundled.SQLITE_OPEN_READONLY
import androidx.sqlite.driver.bundled.SQLITE_OPEN_READWRITE
import java.io.File

class BundledSQLiteCapabilityTest : InstrumentationTestCase() {
    fun testDailygramAdapterDoesNotDependOnContentValuesEntrySetToArray() {
        val databaseFile = File(
            instrumentation.targetContext.cacheDir,
            "dailygram-content-values-${System.nanoTime()}.sqlite",
        )
        try {
            DailygramSqliteDatabase.openReadWrite(databaseFile).use { database ->
                database.execSQL(
                    "CREATE TABLE sample(id INTEGER PRIMARY KEY, value TEXT NOT NULL) STRICT",
                )
                assertEquals(
                    1L,
                    database.insertOrThrow(
                        "sample",
                        null,
                        ContentValues().apply {
                            put("id", 1L)
                            put("value", "before")
                        },
                    ),
                )
                assertEquals(
                    1,
                    database.update(
                        "sample",
                        ContentValues().apply { put("value", "after") },
                        "id = ?",
                        arrayOf(1L),
                    ),
                )
                database.rawQuery("SELECT value FROM sample WHERE id = 1", null).use { cursor ->
                    assertTrue(cursor.moveToFirst())
                    assertEquals("after", cursor.getString(0))
                }
            }
        } finally {
            databaseFile.delete()
            File("${databaseFile.path}-wal").delete()
            File("${databaseFile.path}-shm").delete()
        }
    }

    fun testDailygramAdapterPreservesCursorStatementAndTransactionSemantics() {
        val databaseFile = File(
            instrumentation.targetContext.cacheDir,
            "dailygram-sqlite-adapter-${System.nanoTime()}.sqlite",
        )
        try {
            DailygramSqliteDatabase.openReadWrite(databaseFile).use { database ->
                database.execSQL(
                    "CREATE TABLE sample(id INTEGER PRIMARY KEY, value TEXT NOT NULL) STRICT",
                )
                database.beginTransactionNonExclusive()
                try {
                    database.compileStatement(
                        "INSERT INTO sample(id, value) VALUES(?, ?) " +
                            "ON CONFLICT(id) DO UPDATE SET value=excluded.value",
                    ).use { statement ->
                        statement.bindLong(1, 1L)
                        statement.bindString(2, "first")
                        assertEquals(1, statement.executeUpdateDelete())
                    }
                    database.setTransactionSuccessful()
                } finally {
                    database.endTransaction()
                }
                database.rawQuery(
                    "SELECT id, value FROM sample WHERE id = ?",
                    arrayOf("1"),
                ).use { cursor ->
                    assertEquals(1, cursor.count)
                    assertTrue(cursor.moveToFirst())
                    assertEquals(DailygramCursor.FIELD_TYPE_INTEGER, cursor.getType(0))
                    assertEquals(1L, cursor.getLong(0))
                    assertEquals(DailygramCursor.FIELD_TYPE_STRING, cursor.getType(1))
                    assertEquals("first", cursor.getString(1))
                    assertFalse(cursor.moveToNext())
                }
            }
        } finally {
            databaseFile.delete()
            File("${databaseFile.path}-wal").delete()
            File("${databaseFile.path}-shm").delete()
        }
    }

    fun testBundledDriverSupportsSchemaV3SqlOnApi28AndApi36() {
        val context = instrumentation.targetContext
        val databaseFile = File(
            context.cacheDir,
            "bundled-sqlite-capability-${System.nanoTime()}.sqlite",
        )

        try {
            val driver = BundledSQLiteDriver()
            driver.open(
                databaseFile.path,
                SQLITE_OPEN_READWRITE or
                    SQLITE_OPEN_CREATE or
                    SQLITE_OPEN_FULLMUTEX,
            ).use { connection ->
                connection.execSQL(
                    """
                    CREATE TABLE capability (
                        id INTEGER PRIMARY KEY,
                        payload TEXT NOT NULL CHECK (
                            json_valid(payload) = 1
                            AND json_type(payload, '$.kind') = 'text'
                        ),
                        value TEXT NOT NULL
                    ) STRICT
                    """.trimIndent(),
                )
                connection.execSQL(
                    "INSERT INTO capability(id, payload, value) " +
                        "VALUES(1, '{\"kind\":\"first\"}', 'before')",
                )
                connection.execSQL(
                    "INSERT INTO capability(id, payload, value) " +
                        "VALUES(1, '{\"kind\":\"second\"}', 'after') " +
                        "ON CONFLICT(id) DO UPDATE SET " +
                        "payload=excluded.payload, value=excluded.value",
                )

                connection.prepare(
                    "SELECT sqlite_version(), json_extract(payload, '$.kind'), " +
                        "(SELECT COUNT(*) FROM json_each('[1,2,3]')), value " +
                        "FROM capability WHERE id = 1",
                ).use { statement ->
                    assertTrue(statement.step())
                    assertTrue(statement.getText(0).isNotBlank())
                    assertEquals("second", statement.getText(1))
                    assertEquals(3L, statement.getLong(2))
                    assertEquals("after", statement.getText(3))
                    assertFalse(statement.step())
                }

                connection.prepare("PRAGMA quick_check(1)").use { statement ->
                    assertTrue(statement.step())
                    assertEquals("ok", statement.getText(0))
                    assertFalse(statement.step())
                }
            }

            driver.open(
                databaseFile.path,
                SQLITE_OPEN_READONLY or SQLITE_OPEN_FULLMUTEX,
            ).use { connection ->
                connection.execSQL("BEGIN DEFERRED TRANSACTION")
                connection.prepare("SELECT COUNT(*) FROM capability").use { statement ->
                    assertTrue(statement.step())
                    assertEquals(1L, statement.getLong(0))
                }
                connection.execSQL("COMMIT")
            }
        } finally {
            databaseFile.delete()
            File("${databaseFile.path}-wal").delete()
            File("${databaseFile.path}-shm").delete()
        }
    }
}
