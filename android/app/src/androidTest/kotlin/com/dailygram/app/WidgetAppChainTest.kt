package com.dailygram.app

import android.appwidget.AppWidgetHost
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.os.Build
import android.os.Bundle
import android.test.InstrumentationTestCase
import com.dailygram.reminder.storage.DatabaseContract
import com.dailygram.reminder.widget.SingleHabitWidgetProvider
import com.dailygram.reminder.widget.TodayWidgetProvider
import com.dailygram.reminder.widget.WidgetDatabaseGateway
import com.dailygram.reminder.widget.WidgetKind
import com.dailygram.reminder.widget.WidgetSizeClass
import androidx.sqlite.driver.bundled.BundledSQLiteDriver
import androidx.sqlite.driver.bundled.SQLITE_OPEN_FULLMUTEX
import androidx.sqlite.driver.bundled.SQLITE_OPEN_READWRITE

@Suppress("DEPRECATION")
class WidgetAppChainTest : InstrumentationTestCase() {
    fun testHostFixtureAuthorizationRequiresExactPhaseAndEmulatorIdentity() {
        assertFalse(
            WidgetHostFixtureAuthorization.isAuthorized(
                phase = null,
                fingerprint = "google/sdk_gphone64_arm64/emu64a:16/test-keys",
                model = "sdk_gphone64_arm64",
                hardware = "ranchu",
                product = "sdk_gphone64_arm64",
            ),
        )
        assertFalse(
            WidgetHostFixtureAuthorization.isAuthorized(
                phase = SETUP_PHASE,
                fingerprint = "vendor/physical/product:16/release-keys",
                model = "Pixel 9",
                hardware = "tensor",
                product = "komodo",
            ),
        )
        assertTrue(
            WidgetHostFixtureAuthorization.isAuthorized(
                phase = SETUP_PHASE,
                fingerprint = "google/sdk_gphone64_arm64/emu64a:16/test-keys",
                model = "sdk_gphone64_arm64",
                hardware = "ranchu",
                product = "sdk_gphone64_arm64",
            ),
        )
    }

    fun testDefaultRunDoesNotInvokeWidgetHostFixtureSetup() {
        if (hostPhase() == SETUP_PHASE) return
        setupInvocationCount = 0

        testInstallCompletedOnboardingAndBoundSingleWidget()

        assertEquals(0, setupInvocationCount)
    }

    fun testInstallCompletedOnboardingAndBoundSingleWidget() {
        if (!WidgetHostFixtureAuthorization.isAuthorized(
                phase = hostPhase(),
                fingerprint = Build.FINGERPRINT,
                model = Build.MODEL,
                hardware = Build.HARDWARE,
                product = Build.PRODUCT,
            )
        ) return
        setupInvocationCount++
        val context = instrumentation.targetContext
        val databaseFile = DatabaseContract.databaseFile(context)
        databaseFile.parentFile?.mkdirs()
        listOf(databaseFile, databaseFile.resolveSibling("-wal"), databaseFile.resolveSibling("-shm"), databaseFile.resolveSibling("-journal"))
            .forEach { it.delete() }
        instrumentation.context.assets.open("schema_v3.sqlite").use { input ->
            databaseFile.outputStream().use(input::copyTo)
        }
        BundledSQLiteDriver().open(
            databaseFile.path,
            SQLITE_OPEN_READWRITE or SQLITE_OPEN_FULLMUTEX,
        ).use { database ->
            database.prepare("DELETE FROM widget_bindings").use { it.step() }
            database.prepare(
                "UPDATE app_settings SET value_json = 'true' WHERE \"key\" = 'onboarding_complete'",
            ).use { it.step() }
            database.prepare("UPDATE habits SET status = 'active' WHERE id = ?").use {
                it.bindText(1, FIXTURE_HABIT_ID)
                it.step()
            }
        }

        val manager = AppWidgetManager.getInstance(context)
        val host = AppWidgetHost(context, HOST_ID)
        val preferences = context.getSharedPreferences(HOST_PREFERENCES, Context.MODE_PRIVATE)
        val previousWidgetId = preferences.getInt(WIDGET_ID_KEY, 0)
        val previousTodayWidgetId = preferences.getInt(TODAY_WIDGET_ID_KEY, 0)
        if (previousWidgetId > 0) runCatching { host.deleteAppWidgetId(previousWidgetId) }
        if (previousTodayWidgetId > 0) runCatching { host.deleteAppWidgetId(previousTodayWidgetId) }
        val (widgetId, todayWidgetId) = instrumentation.withAppWidgetBindPermissionCompat {
            val singleId = host.allocateAppWidgetId().also { allocatedId ->
                assertTrue(
                    manager.bindAppWidgetIdIfAllowed(
                        allocatedId,
                        ComponentName(context, SingleHabitWidgetProvider::class.java),
                    ),
                )
            }
            val todayId = host.allocateAppWidgetId().also { allocatedId ->
                assertTrue(
                    manager.bindAppWidgetIdIfAllowed(
                        allocatedId,
                        ComponentName(context, TodayWidgetProvider::class.java),
                    ),
                )
            }
            singleId to todayId
        }
        val gateway = WidgetDatabaseGateway(context)
        gateway.upsertBinding(
            widgetId,
            WidgetKind.SINGLE_HABIT,
            FIXTURE_HABIT_ID,
            WidgetSizeClass.MEDIUM,
            System.currentTimeMillis(),
        )
        gateway.upsertBinding(
            todayWidgetId,
            WidgetKind.TODAY_LIST,
            null,
            WidgetSizeClass.LARGE,
            System.currentTimeMillis() + 1,
        )
        assertTrue(
            preferences.edit()
                .putInt(WIDGET_ID_KEY, widgetId)
                .putInt(TODAY_WIDGET_ID_KEY, todayWidgetId)
                .commit(),
        )
        val status = Bundle().apply {
            putInt(WIDGET_ID_KEY, widgetId)
            putInt(TODAY_WIDGET_ID_KEY, todayWidgetId)
        }
        instrumentation.sendStatus(0, status)
    }

    private fun java.io.File.resolveSibling(suffix: String) =
        requireNotNull(parentFile).resolve(name + suffix)

    private fun hostPhase(): String? =
        DailyGramHostTestRunner.arguments.getString(HOST_PHASE_ARGUMENT)

    private companion object {
        const val HOST_PHASE_ARGUMENT = "dailygram_widget_host_phase"
        const val SETUP_PHASE = "setup"
        const val HOST_PREFERENCES = "dailygram_widget_host"
        const val WIDGET_ID_KEY = "dailygram_widget_id"
        const val TODAY_WIDGET_ID_KEY = "dailygram_today_widget_id"
        const val FIXTURE_HABIT_ID = "fixture-habit"
        const val HOST_ID = 0xD623
        var setupInvocationCount = 0
    }
}

internal object WidgetHostFixtureAuthorization {
    fun isAuthorized(
        phase: String?,
        fingerprint: String,
        model: String,
        hardware: String,
        product: String,
    ): Boolean {
        if (phase != "setup") return false
        return isAuthorizedEmulator(fingerprint, model, hardware, product)
    }

    fun isAuthorizedEmulator(
        fingerprint: String,
        model: String,
        hardware: String,
        product: String,
    ): Boolean {
        val normalizedFingerprint = fingerprint.lowercase()
        val normalizedModel = model.lowercase()
        val normalizedHardware = hardware.lowercase()
        val normalizedProduct = product.lowercase()
        val emulatorHardware = normalizedHardware in setOf("goldfish", "ranchu", "cuttlefish")
        val emulatorProduct = normalizedProduct.startsWith("sdk_") ||
            normalizedProduct.contains("emulator") ||
            normalizedProduct.contains("generic")
        val emulatorBuild = normalizedFingerprint.contains("sdk_gphone") ||
            normalizedFingerprint.contains("emulator") ||
            normalizedFingerprint.startsWith("generic") ||
            normalizedModel.contains("sdk_gphone") ||
            normalizedModel.contains("android sdk built for")
        return emulatorHardware && emulatorProduct && emulatorBuild
    }
}
