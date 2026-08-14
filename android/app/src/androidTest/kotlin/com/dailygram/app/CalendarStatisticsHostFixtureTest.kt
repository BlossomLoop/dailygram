package com.dailygram.app

import android.content.Context
import android.os.Build
import android.os.Bundle
import android.test.InstrumentationTestCase
import androidx.sqlite.SQLiteConnection
import androidx.sqlite.driver.bundled.BundledSQLiteDriver
import androidx.sqlite.driver.bundled.SQLITE_OPEN_FULLMUTEX
import androidx.sqlite.driver.bundled.SQLITE_OPEN_READWRITE
import com.dailygram.reminder.storage.DatabaseContract

@Suppress("DEPRECATION")
class CalendarStatisticsHostFixtureTest : InstrumentationTestCase() {
    fun testFixtureRequiresExactPhaseAndEmulatorIdentity() {
        assertFalse(
            CalendarStatisticsHostFixtureAuthorization.isAuthorized(
                phase = null,
                fingerprint = "google/sdk_gphone64_arm64/emu64a:16/test-keys",
                model = "sdk_gphone64_arm64",
                hardware = "ranchu",
                product = "sdk_gphone64_arm64",
            ),
        )
        assertFalse(
            CalendarStatisticsHostFixtureAuthorization.isAuthorized(
                phase = SETUP_PHASE,
                fingerprint = "vendor/physical/product:16/release-keys",
                model = "Pixel 9",
                hardware = "tensor",
                product = "komodo",
            ),
        )
        assertTrue(
            CalendarStatisticsHostFixtureAuthorization.isAuthorized(
                phase = SETUP_PHASE,
                fingerprint = "google/sdk_gphone64_arm64/emu64a:16/test-keys",
                model = "sdk_gphone64_arm64",
                hardware = "ranchu",
                product = "sdk_gphone64_arm64",
            ),
        )
    }

    fun testDefaultRunDoesNotInvokeCalendarStatisticsFixtureSetup() {
        if (hostPhase() == SETUP_PHASE) return
        setupInvocationCount = 0

        testInstallCompletedOnboardingWithCalendarStatisticsData()

        assertEquals(0, setupInvocationCount)
    }

    fun testInstallCompletedOnboardingWithCalendarStatisticsData() {
        if (!CalendarStatisticsHostFixtureAuthorization.isAuthorized(
                phase = hostPhase(),
                fingerprint = Build.FINGERPRINT,
                model = Build.MODEL,
                hardware = Build.HARDWARE,
                product = Build.PRODUCT,
            )
        ) return
        setupInvocationCount++
        CalendarStatisticsHostFixture.install(
            targetContext = instrumentation.targetContext,
            assetContext = instrumentation.context,
        )
        instrumentation.sendStatus(
            0,
            Bundle().apply {
                putString("dailygram_m7_fixture_habit_id", FIXTURE_HABIT_ID)
                putString("dailygram_m7_fixture_quota_habit_id", FIXTURE_QUOTA_HABIT_ID)
            },
        )
    }

    private fun hostPhase(): String? =
        DailyGramHostTestRunner.arguments.getString(HOST_PHASE_ARGUMENT)

    private companion object {
        const val HOST_PHASE_ARGUMENT = "dailygram_m7_host_phase"
        const val SETUP_PHASE = "setup"
        const val FIXTURE_HABIT_ID = "fixture-habit"
        const val FIXTURE_QUOTA_HABIT_ID = "fixture-quota-habit"
        var setupInvocationCount = 0
    }
}

internal object CalendarStatisticsHostFixtureAuthorization {
    fun isAuthorized(
        phase: String?,
        fingerprint: String,
        model: String,
        hardware: String,
        product: String,
    ): Boolean = phase == "setup" &&
        WidgetHostFixtureAuthorization.isAuthorizedEmulator(
            fingerprint = fingerprint,
            model = model,
            hardware = hardware,
            product = product,
        )
}

internal object CalendarStatisticsHostFixture {
    fun install(targetContext: Context, assetContext: Context) {
        val databaseFile = DatabaseContract.databaseFile(targetContext)
        databaseFile.parentFile?.mkdirs()
        listOf(
            databaseFile,
            databaseFile.resolveSibling("-wal"),
            databaseFile.resolveSibling("-shm"),
            databaseFile.resolveSibling("-journal"),
        ).forEach { file ->
            check(!file.exists() || file.delete()) {
                "Unable to delete fixture database file: ${file.name}"
            }
        }
        assetContext.assets.open("schema_v5.sqlite").use { input ->
            databaseFile.outputStream().use(input::copyTo)
        }
        BundledSQLiteDriver().open(
            databaseFile.path,
            SQLITE_OPEN_READWRITE or SQLITE_OPEN_FULLMUTEX,
        ).use { database ->
            database.execute("PRAGMA foreign_keys = ON")
            database.execute(
                "UPDATE app_settings SET value_json = 'true' " +
                    "WHERE \"key\" = 'onboarding_complete'",
            )
            database.execute(
                "UPDATE app_settings SET value_json = '0' " +
                    "WHERE \"key\" = 'rollover_minute'",
            )
            database.execute(
                "UPDATE habits SET name = '每日回顾', color_token = 'blue', " +
                    "sort_order = 0, status = 'active' WHERE id = 'fixture-habit'",
            )
            database.execute(
                "INSERT INTO habits " +
                    "(id, name, record_type, unit, target_value_milli, widget_step_milli, " +
                    "color_token, sort_order, status, starts_on, created_at_utc, updated_at_utc) " +
                    "VALUES ('fixture-quota-habit', '每周运动', 'count', '次', 1000, 1000, " +
                    "'green', 1, 'active', '2026-08-10', 1786320000000, 1786320000000)",
            )
            database.execute(
                "INSERT INTO habit_schedule_versions " +
                    "(id, habit_id, kind, weekdays_mask, weekly_target_days, " +
                    "daily_target_value_milli, effective_from, effective_until, created_at_utc) " +
                    "VALUES ('fixture-quota-schedule', 'fixture-quota-habit', 'weekly_quota', " +
                    "0, 3, 1000, '2026-08-10', NULL, 1786320000000)",
            )
            listOf(
                Record("fixture-habit", "2026-08-10", 1000, 1),
                Record("fixture-habit", "2026-08-11", 0, 0),
                Record("fixture-habit", "2026-08-12", 1000, 1),
                Record("fixture-habit", "2026-08-13", 1000, 1),
                Record("fixture-habit", "2026-08-14", 1000, 1),
                Record("fixture-quota-habit", "2026-08-10", 1000, 1),
                Record("fixture-quota-habit", "2026-08-12", 1000, 1),
                Record("fixture-quota-habit", "2026-08-14", 1000, 1),
            ).forEach { record -> database.insertRecord(record) }
            check(database.queryLong("PRAGMA user_version") == 5L)
            check(
                database.queryLong(
                    "SELECT COUNT(*) FROM schema_metadata " +
                        "WHERE singleton_id = 1 AND schema_version = 5 " +
                        "AND minimum_reader_version = 5",
                ) == 1L,
            )
            check(
                database.queryLong(
                    "SELECT COUNT(*) FROM habits WHERE status = 'active' " +
                        "AND id IN ('fixture-habit', 'fixture-quota-habit')",
                ) == 2L,
            )
            check(
                database.queryLong(
                    "SELECT COUNT(*) FROM habit_schedule_versions " +
                        "WHERE habit_id IN ('fixture-habit', 'fixture-quota-habit')",
                ) == 2L,
            )
            check(
                database.queryLong(
                    "SELECT COUNT(*) FROM habit_records " +
                        "WHERE habit_id IN ('fixture-habit', 'fixture-quota-habit')",
                ) == 9L,
            )
        }
    }

    private fun SQLiteConnection.execute(sql: String) {
        prepare(sql).use { statement -> check(!statement.step()) }
    }

    private fun SQLiteConnection.queryLong(sql: String): Long =
        prepare(sql).use { statement ->
            check(statement.step())
            statement.getLong(0)
        }

    private fun SQLiteConnection.insertRecord(record: Record) {
        prepare(
            "INSERT INTO habit_records " +
                "(habit_id, business_date, value_milli, is_complete, timezone_id, " +
                "utc_offset_minutes, created_at_utc, updated_at_utc, write_source) " +
                "VALUES (?, ?, ?, ?, 'Asia/Shanghai', 480, 1786320000000, " +
                "1786320000000, 'app')",
        ).use { statement ->
            statement.bindText(1, record.habitId)
            statement.bindText(2, record.businessDate)
            statement.bindLong(3, record.valueMilli.toLong())
            statement.bindLong(4, record.complete.toLong())
            check(!statement.step())
        }
    }

    private fun java.io.File.resolveSibling(suffix: String) =
        requireNotNull(parentFile).resolve(name + suffix)

    private data class Record(
        val habitId: String,
        val businessDate: String,
        val valueMilli: Int,
        val complete: Int,
    )
}
