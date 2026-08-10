package com.dailygram.reminder

import android.content.Context
import android.content.Intent
import android.net.Uri

internal object ReminderSettingsAndroidGateway {
    fun intentFor(context: Context, spec: ReminderSettingsIntentSpec): Intent =
        Intent(spec.action).apply {
            spec.dataUri?.let { data = Uri.parse(it) }
            spec.extras.forEach(::putExtra)
            setPackage(null)
        }
}
