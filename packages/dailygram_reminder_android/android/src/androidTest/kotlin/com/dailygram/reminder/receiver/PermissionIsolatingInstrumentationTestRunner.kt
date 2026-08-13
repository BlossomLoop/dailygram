package com.dailygram.reminder.receiver

import android.Manifest
import android.content.pm.PackageManager
import android.os.Bundle
import android.os.Build
import android.os.ParcelFileDescriptor
import android.test.InstrumentationTestRunner

@Suppress("DEPRECATION")
class PermissionIsolatingInstrumentationTestRunner : InstrumentationTestRunner() {
    override fun onCreate(arguments: Bundle) {
        Companion.arguments = Bundle(arguments)
        permissionMutationOptedIn = NotificationPermissionMutationAuthorization.isAuthorized(
            arguments.getString(NOTIFICATION_PERMISSION_MUTATION_ARGUMENT),
            Build.HARDWARE,
            Build.PRODUCT,
            Build.FINGERPRINT,
            Build.VERSION.SDK_INT,
        )
        permissionMutationCount = 0
        val effectiveArguments = Bundle(arguments)
        applyDefaultTestSelection(effectiveArguments)
        super.onCreate(effectiveArguments)
    }

    override fun onStart() {
        val packageName = targetContext.packageName
        val grantRequired = permissionMutationOptedIn &&
            !notificationPermissionGranted(packageName)
        if (grantRequired) {
            executeShell(
                "pm grant $packageName ${Manifest.permission.POST_NOTIFICATIONS}",
            )
            permissionMutationCount++
            check(notificationPermissionGranted(packageName))
        }
        super.onStart()
    }

    private fun notificationPermissionGranted(packageName: String): Boolean =
        targetContext.packageManager.checkPermission(
            Manifest.permission.POST_NOTIFICATIONS,
            packageName,
        ) == PackageManager.PERMISSION_GRANTED

    private fun executeShell(command: String) {
        ParcelFileDescriptor.AutoCloseInputStream(
            uiAutomation.executeShellCommand(command),
        ).use { it.readBytes() }
    }

    companion object {
        private const val NOTIFICATION_PERMISSION_MUTATION_ARGUMENT =
            "dailygram_notification_permission_mutation"

        @Volatile
        var permissionMutationOptedIn = false
            private set

        @Volatile
        var permissionMutationCount = 0
            private set

        var arguments = Bundle()
            private set

        internal fun applyDefaultTestSelection(arguments: Bundle) {
            if (arguments.getString("class").isNullOrBlank() &&
                arguments.getString("package").isNullOrBlank()
            ) {
                arguments.putString("package", "com.dailygram.reminder")
            }
        }
    }
}

internal object NotificationPermissionMutationAuthorization {
    fun isAuthorized(
        value: String?,
        hardware: String,
        product: String,
        fingerprint: String,
        sdkInt: Int,
    ): Boolean {
        if (value != "true" || sdkInt < Build.VERSION_CODES.TIRAMISU) return false
        val normalizedHardware = hardware.lowercase()
        val normalizedProduct = product.lowercase()
        val normalizedFingerprint = fingerprint.lowercase()
        return normalizedHardware in setOf("goldfish", "ranchu", "cuttlefish") &&
            (normalizedProduct.startsWith("sdk_") ||
                normalizedProduct.contains("emulator") ||
                normalizedProduct.contains("generic")) &&
            (normalizedFingerprint.contains("sdk_gphone") ||
                normalizedFingerprint.contains("emulator") ||
                normalizedFingerprint.startsWith("generic"))
    }
}
