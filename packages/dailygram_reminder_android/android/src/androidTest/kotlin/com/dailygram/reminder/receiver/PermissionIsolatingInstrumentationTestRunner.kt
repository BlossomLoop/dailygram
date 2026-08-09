package com.dailygram.reminder.receiver

import android.Manifest
import android.content.pm.PackageManager
import android.os.Bundle
import android.os.ParcelFileDescriptor
import android.test.InstrumentationTestRunner

@Suppress("DEPRECATION")
class PermissionIsolatingInstrumentationTestRunner : InstrumentationTestRunner() {
    private var restoreDeniedPermission = false

    override fun onStart() {
        val packageName = targetContext.packageName
        restoreDeniedPermission = !notificationPermissionGranted(packageName)
        if (restoreDeniedPermission) {
            executeShell(
                "pm grant $packageName ${Manifest.permission.POST_NOTIFICATIONS}",
            )
            check(notificationPermissionGranted(packageName))
        }
        super.onStart()
    }

    override fun finish(resultCode: Int, results: Bundle?) {
        if (restoreDeniedPermission) {
            val packageName = targetContext.packageName
            uiAutomation.executeShellCommand(
                "(sleep 2; pm revoke $packageName " +
                    "${Manifest.permission.POST_NOTIFICATIONS}) >/dev/null 2>&1 &",
            ).close()
        }
        super.finish(resultCode, results)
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
}
