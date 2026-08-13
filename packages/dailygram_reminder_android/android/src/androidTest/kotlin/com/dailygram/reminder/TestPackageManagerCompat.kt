package com.dailygram.reminder

import android.content.ComponentName
import android.content.Intent
import android.content.pm.ActivityInfo
import android.content.pm.PackageManager
import android.content.pm.ResolveInfo
import android.content.pm.ServiceInfo
import android.os.Build

internal fun PackageManager.getReceiverInfoCompat(
    component: ComponentName,
    flags: Int = 0,
): ActivityInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
    getReceiverInfo(component, PackageManager.ComponentInfoFlags.of(flags.toLong()))
} else {
    @Suppress("DEPRECATION")
    getReceiverInfo(component, flags)
}

internal fun PackageManager.getServiceInfoCompat(
    component: ComponentName,
    flags: Int = 0,
): ServiceInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
    getServiceInfo(component, PackageManager.ComponentInfoFlags.of(flags.toLong()))
} else {
    @Suppress("DEPRECATION")
    getServiceInfo(component, flags)
}

internal fun PackageManager.queryBroadcastReceiversCompat(
    intent: Intent,
    flags: Int = 0,
): List<ResolveInfo> = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
    queryBroadcastReceivers(intent, PackageManager.ResolveInfoFlags.of(flags.toLong()))
} else {
    @Suppress("DEPRECATION")
    queryBroadcastReceivers(intent, flags)
}
