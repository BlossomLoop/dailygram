package com.dailygram.reminder

import android.Manifest
import android.app.Instrumentation
import android.os.Build
import android.os.ParcelFileDescriptor

internal fun <T> Instrumentation.withAppWidgetBindPermissionCompat(block: () -> T): T {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
        uiAutomation.adoptShellPermissionIdentity(Manifest.permission.BIND_APPWIDGET)
        try {
            return block()
        } finally {
            uiAutomation.dropShellPermissionIdentity()
        }
    }

    check(AppWidgetBindPermissionCompat.isEmulator(Build.HARDWARE, Build.PRODUCT, Build.FINGERPRINT)) {
        "legacy AppWidget bind permission mutation is emulator-only"
    }
    val packageName = targetContext.packageName
    check(packageName.matches(Regex("[A-Za-z0-9_.]+")))
    executeShellAndDrain("appwidget grantbind --package $packageName --user 0")
    try {
        return block()
    } finally {
        executeShellAndDrain("appwidget revokebind --package $packageName --user 0")
    }
}

private fun Instrumentation.executeShellAndDrain(command: String) {
    ParcelFileDescriptor.AutoCloseInputStream(uiAutomation.executeShellCommand(command)).use {
        it.readBytes()
    }
}

internal object AppWidgetBindPermissionCompat {
    fun isEmulator(hardware: String, product: String, fingerprint: String): Boolean {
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
