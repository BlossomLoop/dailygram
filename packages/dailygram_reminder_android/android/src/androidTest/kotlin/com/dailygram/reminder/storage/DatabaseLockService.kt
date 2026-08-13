package com.dailygram.reminder.storage

import android.app.Service
import android.content.Intent
import android.database.SQLException
import com.dailygram.reminder.storage.DailygramSqliteDatabase as SQLiteDatabase
import android.database.sqlite.SQLiteDatabaseLockedException
import android.os.IBinder
import java.io.File

class DatabaseLockService : Service() {
    private var database: SQLiteDatabase? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_ACQUIRE -> acquireLock()
            ACTION_ATTEMPT_WIDGET_WRITE -> attemptWidgetWrite(startId)
            ACTION_RELEASE -> {
                releaseLock()
                stopSelf(startId)
            }
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        releaseLock()
        super.onDestroy()
    }

    private fun acquireLock() {
        if (database != null) return
        val opened = SQLiteDatabase.openDatabase(
            DatabaseContract.databaseFile(this).path,
            null,
            SQLiteDatabase.OPEN_READWRITE,
        )
        opened.enableWriteAheadLogging()
        opened.beginTransaction()
        opened.execSQL(
            "UPDATE scheduled_notifications SET updated_at_utc = updated_at_utc WHERE id = ?",
            arrayOf("busy"),
        )
        database = opened
        markerFile(this).writeText("locked")
    }

    private fun releaseLock() {
        database?.let { opened ->
            if (opened.inTransaction()) opened.endTransaction()
            opened.close()
        }
        database = null
        markerFile(this).delete()
    }

    private fun attemptWidgetWrite(startId: Int) {
        val startedMarker = File(filesDir, WIDGET_ATTEMPT_STARTED_FILE)
        val resultMarker = File(filesDir, WIDGET_ATTEMPT_RESULT_FILE)
        resultMarker.delete()
        startedMarker.writeText("started")
        var database: SQLiteDatabase? = null
        var result: String? = null
        try {
            database = SQLiteDatabase.openDatabase(
                DatabaseContract.databaseFile(this).path,
                null,
                SQLiteDatabase.OPEN_READWRITE,
            )
            database.rawQuery("PRAGMA busy_timeout = $WIDGET_BUSY_TIMEOUT_MILLIS", null).use {
                check(it.moveToFirst() && it.getLong(0) == WIDGET_BUSY_TIMEOUT_MILLIS)
            }
            database.beginTransactionNonExclusive()
            val statement = database.compileStatement(
                "UPDATE habits SET status = 'archived' WHERE id = 'alpha' AND status = 'active'",
            )
            statement.use {
                check(it.executeUpdateDelete() == 1)
            }
            database.setTransactionSuccessful()
            result = RESULT_COMMITTED
        } catch (_: SQLiteDatabaseLockedException) {
            result = RESULT_LOCKED
        } catch (error: SQLException) {
            if (error.isBusyFailure()) {
                result = RESULT_LOCKED
            } else {
                throw error
            }
        } finally {
            database?.let { opened ->
                if (opened.inTransaction()) opened.endTransaction()
                opened.close()
            }
            result?.let(resultMarker::writeText)
            stopSelf(startId)
        }
    }

    companion object {
        const val ACTION_ACQUIRE = "com.dailygram.reminder.test.ACQUIRE_DATABASE_LOCK"
        const val ACTION_ATTEMPT_WIDGET_WRITE =
            "com.dailygram.reminder.test.ATTEMPT_WIDGET_WRITE"
        const val ACTION_RELEASE = "com.dailygram.reminder.test.RELEASE_DATABASE_LOCK"
        const val RESULT_LOCKED = "locked"
        const val RESULT_COMMITTED = "committed"
        const val WIDGET_ATTEMPT_STARTED_FILE = "widget-archive-attempt-started"
        const val WIDGET_ATTEMPT_RESULT_FILE = "widget-archive-attempt-result"
        private const val WIDGET_BUSY_TIMEOUT_MILLIS = 500L

        fun markerFile(service: Service): File = File(service.filesDir, "database-lock-ready")
    }
}

private fun SQLException.isBusyFailure(): Boolean {
    val detail = message.orEmpty().lowercase()
    return "database is locked" in detail ||
        "database table is locked" in detail ||
        "sqlite_busy" in detail ||
        "sqlite_locked" in detail
}
