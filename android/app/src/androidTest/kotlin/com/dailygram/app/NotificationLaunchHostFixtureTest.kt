package com.dailygram.app

import android.database.sqlite.SQLiteDatabase
import android.test.InstrumentationTestCase
import com.dailygram.reminder.storage.DatabaseContract

@Suppress("DEPRECATION")
class NotificationLaunchHostFixtureTest : InstrumentationTestCase() {
    fun testDefaultRunDoesNotInvokeHostFixtureSetup() {
        if (hostPhase() == SETUP_PHASE) return
        setupInvocationCount = 0

        testInstallCompletedOnboardingWithOneActiveHabit()

        assertEquals(0, setupInvocationCount)
    }

    fun testInstallCompletedOnboardingWithOneActiveHabit() {
        if (hostPhase() != SETUP_PHASE) return
        setupInvocationCount++
        val targetContext = instrumentation.targetContext
        val databaseFile = DatabaseContract.databaseFile(targetContext)
        databaseFile.parentFile?.mkdirs()
        listOf("-wal", "-shm", "-journal").forEach { suffix ->
            databaseFile.resolveSibling(suffix).delete()
        }
        instrumentation.context.assets.open("schema_v3.sqlite").use { input ->
            databaseFile.outputStream().use(input::copyTo)
        }
        SQLiteDatabase.openDatabase(
            databaseFile.path,
            null,
            SQLiteDatabase.OPEN_READWRITE,
        ).use { database ->
            database.execSQL(
                "UPDATE app_settings SET value_json = 'true' " +
                    "WHERE \"key\" = 'onboarding_complete'",
            )
            database.execSQL(
                "UPDATE habits SET status = 'active' WHERE id = ?",
                arrayOf(FIXTURE_HABIT_ID),
            )
            database.rawQuery(
                "SELECT value_json FROM app_settings " +
                    "WHERE \"key\" = 'onboarding_complete'",
                null,
            ).use { cursor ->
                assertTrue(cursor.moveToFirst())
                assertEquals("true", cursor.getString(0))
            }
            database.rawQuery(
                "SELECT status FROM habits WHERE id = ?",
                arrayOf(FIXTURE_HABIT_ID),
            ).use { cursor ->
                assertTrue(cursor.moveToFirst())
                assertEquals("active", cursor.getString(0))
            }
        }
    }

    private fun java.io.File.resolveSibling(suffix: String) =
        requireNotNull(parentFile).resolve(name + suffix)

    private fun hostPhase(): String? =
        DailyGramHostTestRunner.arguments.getString(HOST_PHASE_ARGUMENT)

    private companion object {
        const val FIXTURE_HABIT_ID = "fixture-habit"
        const val HOST_PHASE_ARGUMENT = "dailygram_notification_host_phase"
        const val SETUP_PHASE = "setup"
        var setupInvocationCount = 0
    }
}
