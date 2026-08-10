package com.dailygram.reminder

import android.content.Intent

object NotificationLaunchIntentAdapter {
    @Suppress("DEPRECATION")
    fun candidate(intent: Intent): NotificationLaunchCandidate {
        val data = intent.data
        val extras = intent.extras
        return NotificationLaunchCandidate(
            action = intent.action,
            uriScheme = data?.scheme,
            uriAuthority = data?.authority,
            uriPathSegments = data?.pathSegments.orEmpty(),
            extras = extras?.keySet()?.associateWith(extras::get).orEmpty(),
        )
    }
}
