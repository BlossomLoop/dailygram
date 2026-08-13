package com.dailygram.reminder.receiver

import android.os.Bundle
import android.test.InstrumentationTestCase

@Suppress("DEPRECATION")
class PermissionIsolatingInstrumentationTestRunnerTest : InstrumentationTestCase() {
    fun testDefaultSelectionUsesPluginPackageAndPreservesExplicitClass() {
        val defaults = Bundle()
        PermissionIsolatingInstrumentationTestRunner.applyDefaultTestSelection(defaults)
        assertEquals("com.dailygram.reminder", defaults.getString("package"))

        val explicit = Bundle().apply { putString("class", "example.FocusedTest") }
        PermissionIsolatingInstrumentationTestRunner.applyDefaultTestSelection(explicit)
        assertEquals("example.FocusedTest", explicit.getString("class"))
        assertNull(explicit.getString("package"))
    }

    fun testNotificationPermissionMutationRequiresExactOptIn() {
        assertFalse(
            NotificationPermissionMutationAuthorization.isAuthorized(
                null,
                "ranchu",
                "sdk_gphone64_arm64",
                "google/sdk_gphone64/test-keys",
                36,
            ),
        )
        assertFalse(
            NotificationPermissionMutationAuthorization.isAuthorized(
                "TRUE",
                "ranchu",
                "sdk_gphone64_arm64",
                "google/sdk_gphone64/test-keys",
                36,
            ),
        )
        assertFalse(
            NotificationPermissionMutationAuthorization.isAuthorized(
                "true",
                "tensor",
                "komodo",
                "vendor/komodo/release-keys",
                36,
            ),
        )
        assertTrue(
            NotificationPermissionMutationAuthorization.isAuthorized(
                "true",
                "ranchu",
                "sdk_gphone64_arm64",
                "google/sdk_gphone64/test-keys",
                36,
            ),
        )
        assertFalse(
            NotificationPermissionMutationAuthorization.isAuthorized(
                "true",
                "ranchu",
                "sdk_gphone_arm64",
                "Android/sdk_gphone_arm64/generic_arm64:9/userdebug/dev-keys",
                28,
            ),
        )
    }

    fun testDefaultConnectedRunDidNotMutateNotificationPermission() {
        if (PermissionIsolatingInstrumentationTestRunner.permissionMutationOptedIn) return
        assertEquals(0, PermissionIsolatingInstrumentationTestRunner.permissionMutationCount)
    }
}
