package com.dailygram.app

import android.appwidget.AppWidgetHost
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.os.Build
import android.test.InstrumentationTestCase
import com.dailygram.reminder.storage.DatabaseContract
import com.dailygram.reminder.widget.WidgetDatabaseGateway
import com.dailygram.reminder.widget.WidgetKind
import com.dailygram.reminder.widget.WidgetSizeClass
import java.io.File

@Suppress("DEPRECATION")
class WidgetVisualAcceptanceFixture : InstrumentationTestCase() {
    fun testAuthorizationRequiresExactPhaseAndEmulatorIdentity() {
        assertFalse(
            WidgetVisualHostActivity.isAuthorized(
                null,
                "sdk_gphone64_arm64",
                "ranchu",
                "sdk_gphone64_arm64",
            ),
        )
        assertFalse(
            WidgetVisualHostActivity.isAuthorized(
                WidgetVisualHostActivity.PHASE_CAPTURE,
                "Pixel 9",
                "tensor",
                "komodo",
            ),
        )
        assertTrue(
            WidgetVisualHostActivity.isAuthorized(
                WidgetVisualHostActivity.PHASE_CAPTURE,
                "sdk_gphone64_arm64",
                "ranchu",
                "sdk_gphone64_arm64",
            ),
        )
    }

    fun testPrepareVisualDatabaseAndSingleBinding() {
        if (!authorized()) return
        val singleId = DailyGramHostTestRunner.arguments.getString(SINGLE_ID_ARGUMENT)?.toIntOrNull()
            ?: return
        assertTrue(singleId > 0)
        val target = instrumentation.targetContext
        runCatching { AppWidgetHost(target, WidgetVisualHostActivity.HOST_ID).deleteHost() }
        installFixture(target)
        assertEquals(
            com.dailygram.reminder.widget.WidgetBindingMutationResult.APPLIED,
            WidgetDatabaseGateway(target).upsertBinding(
                singleId,
                WidgetKind.SINGLE_HABIT,
                FIXTURE_HABIT_ID,
                WidgetSizeClass.SMALL,
                System.currentTimeMillis(),
            ),
        )
    }

    private fun installFixture(context: Context) {
        val database = DatabaseContract.databaseFile(context)
        database.parentFile?.mkdirs()
        listOf(database, File(database.path + "-wal"), File(database.path + "-shm"), File(database.path + "-journal"))
            .forEach { it.delete() }
        instrumentation.context.assets.open("schema_v3.sqlite").use { input ->
            database.outputStream().use(input::copyTo)
        }
        SQLiteDatabase.openDatabase(database.path, null, SQLiteDatabase.OPEN_READWRITE).use { sqlite ->
            sqlite.execSQL("DELETE FROM widget_bindings")
            sqlite.execSQL(
                "UPDATE app_settings SET value_json = 'true' WHERE \"key\" = 'onboarding_complete'",
            )
            sqlite.execSQL(
                "UPDATE habits SET status = 'active' WHERE id = ?",
                arrayOf(FIXTURE_HABIT_ID),
            )
        }
    }

    private fun authorized(): Boolean = WidgetVisualHostActivity.isAuthorized(
        DailyGramHostTestRunner.arguments.getString(WidgetVisualHostActivity.EXTRA_PHASE),
        Build.MODEL,
        Build.HARDWARE,
        Build.PRODUCT,
    )

    private companion object {
        const val SINGLE_ID_ARGUMENT = "dailygram_widget_single_id"
        const val FIXTURE_HABIT_ID = "fixture-habit"
    }
}
