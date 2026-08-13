package com.dailygram.app

import android.os.Build
import android.os.Bundle
import android.test.InstrumentationTestCase
import androidx.sqlite.driver.bundled.BundledSQLiteDriver
import androidx.sqlite.driver.bundled.SQLITE_OPEN_FULLMUTEX
import androidx.sqlite.driver.bundled.SQLITE_OPEN_READWRITE
import com.dailygram.reminder.storage.DatabaseContract

@Suppress("DEPRECATION")
class AnniversaryLaunchHostFixtureTest : InstrumentationTestCase() {
    fun testAnniversaryFixtureRequiresExactPhaseAndEmulatorIdentity() {
        assertFalse(
            AnniversaryHostFixtureAuthorization.isAuthorized(
                phase = null,
                fingerprint = "google/sdk_gphone64_arm64/emu64a:16/test-keys",
                model = "sdk_gphone64_arm64",
                hardware = "ranchu",
                product = "sdk_gphone64_arm64",
            ),
        )
        assertFalse(
            AnniversaryHostFixtureAuthorization.isAuthorized(
                phase = SETUP_PHASE,
                fingerprint = "vendor/physical/product:16/release-keys",
                model = "Pixel 9",
                hardware = "tensor",
                product = "komodo",
            ),
        )
        assertTrue(
            AnniversaryHostFixtureAuthorization.isAuthorized(
                phase = SETUP_PHASE,
                fingerprint = "google/sdk_gphone64_arm64/emu64a:16/test-keys",
                model = "sdk_gphone64_arm64",
                hardware = "ranchu",
                product = "sdk_gphone64_arm64",
            ),
        )
    }

    fun testDefaultRunDoesNotInvokeAnniversaryFixtureSetup() {
        if (hostPhase() == SETUP_PHASE) return
        setupInvocationCount = 0

        testInstallCompletedOnboardingWithActiveAnniversary()

        assertEquals(0, setupInvocationCount)
    }

    fun testInstallCompletedOnboardingWithActiveAnniversary() {
        if (!AnniversaryHostFixtureAuthorization.isAuthorized(
                phase = hostPhase(),
                fingerprint = Build.FINGERPRINT,
                model = Build.MODEL,
                hardware = Build.HARDWARE,
                product = Build.PRODUCT,
            )
        ) return
        setupInvocationCount++
        val databaseFile = DatabaseContract.databaseFile(instrumentation.targetContext)
        databaseFile.parentFile?.mkdirs()
        listOf(
            databaseFile,
            databaseFile.resolveSibling("-wal"),
            databaseFile.resolveSibling("-shm"),
            databaseFile.resolveSibling("-journal"),
        ).forEach { it.delete() }
        instrumentation.context.assets.open("schema_v4.sqlite").use { input ->
            databaseFile.outputStream().use(input::copyTo)
        }
        BundledSQLiteDriver().open(
            databaseFile.path,
            SQLITE_OPEN_READWRITE or SQLITE_OPEN_FULLMUTEX,
        ).use { database ->
            database.prepare(
                "UPDATE app_settings SET value_json = 'true' " +
                    "WHERE \"key\" = 'onboarding_complete'",
            ).use { it.step() }
            database.prepare(
                "SELECT name, status FROM anniversaries WHERE id = ?",
            ).use { statement ->
                statement.bindText(1, FIXTURE_ANNIVERSARY_ID)
                assertTrue(statement.step())
                assertEquals("Fixture anniversary", statement.getText(0))
                assertEquals("active", statement.getText(1))
            }
        }
        instrumentation.sendStatus(
            0,
            Bundle().apply { putString(ANNIVERSARY_ID_KEY, FIXTURE_ANNIVERSARY_ID) },
        )
    }

    private fun java.io.File.resolveSibling(suffix: String) =
        requireNotNull(parentFile).resolve(name + suffix)

    private fun hostPhase(): String? =
        DailyGramHostTestRunner.arguments.getString(HOST_PHASE_ARGUMENT)

    private companion object {
        const val HOST_PHASE_ARGUMENT = "dailygram_anniversary_host_phase"
        const val SETUP_PHASE = "setup"
        const val ANNIVERSARY_ID_KEY = "dailygram_anniversary_id"
        const val FIXTURE_ANNIVERSARY_ID = "fixture-anniversary"
        var setupInvocationCount = 0
    }
}

internal object AnniversaryHostFixtureAuthorization {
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
