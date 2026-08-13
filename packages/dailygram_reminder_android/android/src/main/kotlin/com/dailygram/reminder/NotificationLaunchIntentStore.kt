package com.dailygram.reminder

import com.dailygram.reminder.notification.ReminderNotificationFactory

data class NotificationLaunchCandidate(
    val action: String?,
    val uriScheme: String?,
    val uriAuthority: String?,
    val uriPathSegments: List<String>,
    val extras: Map<String, Any?>,
)

enum class NotificationLaunchOwnerType(val wireValue: String) {
    HABIT("habit"),
    ANNIVERSARY("anniversary");

    companion object {
        fun fromWireValue(value: String): NotificationLaunchOwnerType? =
            entries.singleOrNull { it.wireValue == value }
    }
}

data class NotificationLaunchTarget(
    val ownerType: NotificationLaunchOwnerType,
    val ownerId: String,
    val payloadVersion: Int,
)

data class NotificationLaunchFingerprintSnapshot(
    val stableId: String,
    val revision: Long,
)

enum class NotificationLaunchOffer {
    STORED,
    DUPLICATE,
    REJECTED,
}

class NotificationLaunchIntentStore(
    private val fingerprintCapacity: Int = DEFAULT_FINGERPRINT_CAPACITY,
) {
    private val fingerprints = linkedSetOf<NotificationLaunchFingerprint>()
    private var pendingTarget: NotificationLaunchTarget? = null

    init {
        require(fingerprintCapacity > 0) { "fingerprintCapacity must be positive" }
    }

    @Synchronized
    fun offer(candidate: NotificationLaunchCandidate): NotificationLaunchOffer {
        val parsed = parse(candidate) ?: return NotificationLaunchOffer.REJECTED
        if (parsed.fingerprint in fingerprints) {
            return NotificationLaunchOffer.DUPLICATE
        }
        fingerprints += parsed.fingerprint
        while (fingerprints.size > fingerprintCapacity) {
            fingerprints.remove(fingerprints.first())
        }
        pendingTarget = parsed.target
        return NotificationLaunchOffer.STORED
    }

    @Synchronized
    fun take(): NotificationLaunchTarget? = pendingTarget.also {
        pendingTarget = null
    }

    @Synchronized
    fun fingerprintSnapshot(): List<NotificationLaunchFingerprintSnapshot> =
        fingerprints.map { fingerprint ->
            NotificationLaunchFingerprintSnapshot(
                stableId = fingerprint.stableId,
                revision = fingerprint.revision,
            )
        }

    @Synchronized
    fun restoreFingerprints(snapshot: List<NotificationLaunchFingerprintSnapshot>) {
        snapshot.forEach { value ->
            if (value.stableId.isNotBlank() && value.revision > 0) {
                fingerprints += NotificationLaunchFingerprint(
                    stableId = value.stableId,
                    revision = value.revision,
                )
            }
        }
        while (fingerprints.size > fingerprintCapacity) {
            fingerprints.remove(fingerprints.first())
        }
    }

    private fun parse(
        candidate: NotificationLaunchCandidate,
    ): ParsedNotificationLaunch? {
        if (candidate.action != ReminderNotificationFactory.ACTION_OPEN_REMINDER ||
            candidate.uriScheme != CONTENT_URI_SCHEME ||
            candidate.uriAuthority != CONTENT_URI_AUTHORITY ||
            candidate.uriPathSegments.size != 2 ||
            candidate.extras.keys != REQUIRED_EXTRA_KEYS
        ) {
            return null
        }
        val ownerTypeValue = candidate.extras[ReminderNotificationFactory.EXTRA_OWNER_TYPE]
            as? String ?: return null
        val ownerType = NotificationLaunchOwnerType.fromWireValue(ownerTypeValue) ?: return null
        val ownerId = candidate.extras[ReminderNotificationFactory.EXTRA_OWNER_ID]
            as? String ?: return null
        val payloadVersion = candidate.extras[
            ReminderNotificationFactory.EXTRA_PAYLOAD_VERSION
        ] as? Int ?: return null
        val stableId = candidate.extras[ReminderNotificationFactory.EXTRA_STABLE_ID]
            as? String ?: return null
        val revision = candidate.extras[ReminderNotificationFactory.EXTRA_REVISION]
            as? Long ?: return null
        if (ownerId.isBlank() ||
            stableId.isBlank() ||
            revision <= 0 ||
            candidate.uriPathSegments[0] != stableId ||
            candidate.uriPathSegments[1] != revision.toString()
        ) {
            return null
        }
        return ParsedNotificationLaunch(
            target = NotificationLaunchTarget(
                ownerType = ownerType,
                ownerId = ownerId,
                payloadVersion = payloadVersion,
            ),
            fingerprint = NotificationLaunchFingerprint(stableId, revision),
        )
    }

    private data class ParsedNotificationLaunch(
        val target: NotificationLaunchTarget,
        val fingerprint: NotificationLaunchFingerprint,
    )

    private data class NotificationLaunchFingerprint(
        val stableId: String,
        val revision: Long,
    )

    private companion object {
        const val CONTENT_URI_SCHEME = "dailygram"
        const val CONTENT_URI_AUTHORITY = "reminder-open"
        const val DEFAULT_FINGERPRINT_CAPACITY = 128
        val REQUIRED_EXTRA_KEYS = setOf(
            ReminderNotificationFactory.EXTRA_OWNER_TYPE,
            ReminderNotificationFactory.EXTRA_OWNER_ID,
            ReminderNotificationFactory.EXTRA_PAYLOAD_VERSION,
            ReminderNotificationFactory.EXTRA_STABLE_ID,
            ReminderNotificationFactory.EXTRA_REVISION,
        )
    }
}

class NotificationLaunchDelivery(
    private val neutralizeActivityIntent: () -> Unit,
    private val notifyTargetAvailable: () -> Unit,
    private val store: NotificationLaunchIntentStore = NotificationLaunchIntentStore(),
) {
    fun receive(candidate: NotificationLaunchCandidate): Boolean =
        when (store.offer(candidate)) {
            NotificationLaunchOffer.REJECTED -> false
            NotificationLaunchOffer.DUPLICATE -> {
                neutralizeActivityIntent()
                true
            }
            NotificationLaunchOffer.STORED -> {
                neutralizeActivityIntent()
                notifyTargetAvailable()
                true
            }
        }

    fun takeForDart(): Map<String, Any>? = store.take()?.let { target ->
        mapOf(
            "ownerType" to target.ownerType.wireValue,
            "ownerId" to target.ownerId,
            "payloadVersion" to target.payloadVersion,
        )
    }

    fun fingerprintSnapshot(): List<NotificationLaunchFingerprintSnapshot> =
        store.fingerprintSnapshot()

    fun restoreFingerprints(snapshot: List<NotificationLaunchFingerprintSnapshot>) {
        store.restoreFingerprints(snapshot)
    }
}
