package com.dailygram.reminder.storage

import android.app.Service
import android.content.Intent
import android.database.sqlite.SQLiteDatabase
import android.os.IBinder
import java.io.File

class DatabaseLockService : Service() {
    private var database: SQLiteDatabase? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_ACQUIRE -> acquireLock()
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
            getDatabasePath(DatabaseContract.DATABASE_FILE_NAME).path,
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

    companion object {
        const val ACTION_ACQUIRE = "com.dailygram.reminder.test.ACQUIRE_DATABASE_LOCK"
        const val ACTION_RELEASE = "com.dailygram.reminder.test.RELEASE_DATABASE_LOCK"

        fun markerFile(service: Service): File = File(service.filesDir, "database-lock-ready")
    }
}
