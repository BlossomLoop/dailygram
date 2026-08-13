package com.dailygram.reminder.widget

import android.os.Bundle

internal object WidgetLaunchSavedState {
    fun write(bundle: Bundle, snapshots: List<WidgetLaunchFingerprintSnapshot>) {
        bundle.putStringArrayList(
            FINGERPRINTS_KEY,
            ArrayList(snapshots.takeLast(MAX_FINGERPRINTS).map { it.value }),
        )
    }

    fun read(bundle: Bundle?): List<WidgetLaunchFingerprintSnapshot> {
        val values = bundle?.getStringArrayList(FINGERPRINTS_KEY) ?: return emptyList()
        return values.takeLast(MAX_FINGERPRINTS).mapNotNull { value ->
            value.takeIf { it.isNotBlank() }?.let(::WidgetLaunchFingerprintSnapshot)
        }
    }

    private const val MAX_FINGERPRINTS = 128
    private const val FINGERPRINTS_KEY = "widgetLaunchFingerprints"
}
