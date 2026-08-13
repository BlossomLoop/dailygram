package com.dailygram.reminder

object NotificationLaunchIntentStoreJvmTest {
    @JvmStatic
    fun main(args: Array<String>) {
        acceptsAndConsumesOnlyTheMinimalTarget()
        acceptsAnAnniversaryTargetWithoutHabitFields()
        replacesAnUnconsumedTargetWithTheNewestIntent()
        deduplicatesOneFingerprintAndKeepsTheOriginalPendingTarget()
        forwardsUnsupportedPayloadVersionToDartForSafeFallback()
        rejectsEveryMalformedTrustBoundaryField()
        boundsTheConsumedFingerprintHistory()
        restoresBoundedFingerprintHistoryWithoutRestoringPendingTarget()
        validLaunchIsNeutralizedImmediatelyAndSignalsOnce()
        duplicateLaunchIsNeutralizedWithoutSignallingAgain()
        rejectedLaunchDoesNotTouchTheActivityOrDart()
    }

    private fun acceptsAndConsumesOnlyTheMinimalTarget() {
        val store = NotificationLaunchIntentStore()

        check(store.offer(candidate()) == NotificationLaunchOffer.STORED)
        check(
            store.take() ==
                NotificationLaunchTarget(
                    ownerType = NotificationLaunchOwnerType.HABIT,
                    ownerId = "habit/a b",
                    payloadVersion = 1,
                ),
        )
        check(store.take() == null)
    }

    private fun replacesAnUnconsumedTargetWithTheNewestIntent() {
        val store = NotificationLaunchIntentStore()

        check(store.offer(candidate(stableId = "first", ownerId = "habit-first")) ==
            NotificationLaunchOffer.STORED)
        check(store.offer(candidate(stableId = "second", ownerId = "habit-second")) ==
            NotificationLaunchOffer.STORED)

        check(store.take()?.ownerId == "habit-second")
        check(store.take() == null)
    }

    private fun acceptsAnAnniversaryTargetWithoutHabitFields() {
        val store = NotificationLaunchIntentStore()

        check(
            store.offer(
                candidate(
                    ownerType = "anniversary",
                    ownerId = "anniversary/a b",
                    payloadVersion = 2,
                ),
            ) == NotificationLaunchOffer.STORED,
        )
        check(
            store.take() == NotificationLaunchTarget(
                ownerType = NotificationLaunchOwnerType.ANNIVERSARY,
                ownerId = "anniversary/a b",
                payloadVersion = 2,
            ),
        )
    }

    private fun deduplicatesOneFingerprintAndKeepsTheOriginalPendingTarget() {
        val store = NotificationLaunchIntentStore()
        val first = candidate(ownerId = "original")

        check(store.offer(first) == NotificationLaunchOffer.STORED)
        check(
            store.offer(candidate(ownerId = "tampered")) ==
                NotificationLaunchOffer.DUPLICATE,
        )
        check(store.take()?.ownerId == "original")
    }

    private fun forwardsUnsupportedPayloadVersionToDartForSafeFallback() {
        val store = NotificationLaunchIntentStore()
        val unsupported = candidate().copy(
            extras = candidate().extras + ("payloadVersion" to 0),
        )

        check(store.offer(unsupported) == NotificationLaunchOffer.STORED)
        check(
            store.take() == NotificationLaunchTarget(
                ownerType = NotificationLaunchOwnerType.HABIT,
                ownerId = "habit/a b",
                payloadVersion = 0,
            ),
        )
    }

    private fun rejectsEveryMalformedTrustBoundaryField() {
        val valid = candidate()
        val malformed = listOf(
            valid.copy(action = null),
            valid.copy(action = "future.action"),
            valid.copy(uriScheme = "https"),
            valid.copy(uriAuthority = "future-open"),
            valid.copy(uriPathSegments = listOf("stable")),
            valid.copy(uriPathSegments = listOf("stable", "7", "extra")),
            valid.copy(uriPathSegments = listOf("other", "7")),
            valid.copy(uriPathSegments = listOf("stable", "not-a-long")),
            valid.copy(extras = valid.extras - "ownerType"),
            valid.copy(extras = valid.extras - "ownerId"),
            valid.copy(extras = valid.extras + ("route" to "/habits/private")),
            valid.copy(extras = valid.extras + ("ownerType" to "future")),
            valid.copy(extras = valid.extras + ("ownerId" to 1)),
            valid.copy(extras = valid.extras + ("ownerId" to "  ")),
            valid.copy(extras = valid.extras + ("payloadVersion" to 1L)),
            valid.copy(extras = valid.extras + ("stableId" to "other")),
            valid.copy(extras = valid.extras + ("revision" to 7)),
            valid.copy(extras = valid.extras + ("revision" to 8L)),
            valid.copy(extras = valid.extras + ("revision" to 0L), uriPathSegments = listOf("stable", "0")),
        )

        malformed.forEach { value ->
            val store = NotificationLaunchIntentStore()
            check(store.offer(value) == NotificationLaunchOffer.REJECTED) {
                "Expected malformed notification launch candidate to be rejected: $value"
            }
            check(store.take() == null)
        }
    }

    private fun boundsTheConsumedFingerprintHistory() {
        val store = NotificationLaunchIntentStore(fingerprintCapacity = 2)

        check(store.offer(candidate(stableId = "first")) == NotificationLaunchOffer.STORED)
        check(store.offer(candidate(stableId = "second")) == NotificationLaunchOffer.STORED)
        check(store.offer(candidate(stableId = "third")) == NotificationLaunchOffer.STORED)
        check(store.offer(candidate(stableId = "first")) == NotificationLaunchOffer.STORED)
    }

    private fun restoresBoundedFingerprintHistoryWithoutRestoringPendingTarget() {
        val previousProcess = NotificationLaunchIntentStore()
        check(previousProcess.offer(candidate()) == NotificationLaunchOffer.STORED)

        val restoredProcess = NotificationLaunchIntentStore()
        restoredProcess.restoreFingerprints(previousProcess.fingerprintSnapshot())

        check(restoredProcess.take() == null)
        check(restoredProcess.offer(candidate()) == NotificationLaunchOffer.DUPLICATE)
    }

    private fun validLaunchIsNeutralizedImmediatelyAndSignalsOnce() {
        var neutralizations = 0
        var signals = 0
        val delivery = NotificationLaunchDelivery(
            neutralizeActivityIntent = { neutralizations++ },
            notifyTargetAvailable = { signals++ },
        )

        check(delivery.receive(candidate()))
        check(neutralizations == 1)
        check(signals == 1)
        check(
            delivery.takeForDart() == mapOf(
                "ownerType" to "habit",
                "ownerId" to "habit/a b",
                "payloadVersion" to 1,
            ),
        )
        check(delivery.takeForDart() == null)
    }

    private fun duplicateLaunchIsNeutralizedWithoutSignallingAgain() {
        var neutralizations = 0
        var signals = 0
        val delivery = NotificationLaunchDelivery(
            neutralizeActivityIntent = { neutralizations++ },
            notifyTargetAvailable = { signals++ },
        )
        val value = candidate()

        check(delivery.receive(value))
        check(delivery.receive(value))

        check(neutralizations == 2)
        check(signals == 1)
    }

    private fun rejectedLaunchDoesNotTouchTheActivityOrDart() {
        var neutralizations = 0
        var signals = 0
        val delivery = NotificationLaunchDelivery(
            neutralizeActivityIntent = { neutralizations++ },
            notifyTargetAvailable = { signals++ },
        )

        check(!delivery.receive(candidate().copy(action = "future.action")))
        check(neutralizations == 0)
        check(signals == 0)
        check(delivery.takeForDart() == null)
    }

    private fun candidate(
        stableId: String = "stable",
        revision: Long = 7L,
        ownerType: String = "habit",
        ownerId: String = "habit/a b",
        payloadVersion: Int = 1,
    ): NotificationLaunchCandidate = NotificationLaunchCandidate(
        action = "com.dailygram.reminder.OPEN_REMINDER",
        uriScheme = "dailygram",
        uriAuthority = "reminder-open",
        uriPathSegments = listOf(stableId, revision.toString()),
        extras = mapOf(
            "ownerType" to ownerType,
            "ownerId" to ownerId,
            "payloadVersion" to payloadVersion,
            "stableId" to stableId,
            "revision" to revision,
        ),
    )
}
