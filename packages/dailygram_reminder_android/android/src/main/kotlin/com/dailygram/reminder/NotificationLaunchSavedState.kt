package com.dailygram.reminder

import android.os.Bundle

object NotificationLaunchSavedState {
    fun write(
        bundle: Bundle,
        snapshots: List<NotificationLaunchFingerprintSnapshot>,
    ) {
        val bounded = snapshots.takeLast(MAX_FINGERPRINTS)
        bundle.putStringArrayList(
            STABLE_IDS_KEY,
            ArrayList(bounded.map(NotificationLaunchFingerprintSnapshot::stableId)),
        )
        bundle.putLongArray(
            REVISIONS_KEY,
            bounded.map(NotificationLaunchFingerprintSnapshot::revision).toLongArray(),
        )
    }

    fun read(bundle: Bundle?): List<NotificationLaunchFingerprintSnapshot> {
        if (bundle == null) return emptyList()
        val stableIds = bundle.getStringArrayList(STABLE_IDS_KEY) ?: return emptyList()
        val revisions = bundle.getLongArray(REVISIONS_KEY) ?: return emptyList()
        if (stableIds.size != revisions.size) return emptyList()
        val firstIndex = (stableIds.size - MAX_FINGERPRINTS).coerceAtLeast(0)
        return (firstIndex until stableIds.size).mapNotNull { index ->
            val stableId = stableIds[index]
            val revision = revisions[index]
            if (stableId.isBlank() || revision <= 0) {
                null
            } else {
                NotificationLaunchFingerprintSnapshot(stableId, revision)
            }
        }
    }

    private const val MAX_FINGERPRINTS = 128
    private const val STABLE_IDS_KEY = "notificationLaunchStableIds"
    private const val REVISIONS_KEY = "notificationLaunchRevisions"
}
