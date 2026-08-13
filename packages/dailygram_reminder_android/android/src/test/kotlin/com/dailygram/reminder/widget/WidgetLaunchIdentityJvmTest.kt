package com.dailygram.reminder.widget

object WidgetLaunchIdentityJvmTest {
    @JvmStatic
    fun main(args: Array<String>) {
        acceptsClosedTodayAndHabitTargetsWithoutRoutes()
        rejectsEveryMalformedTrustBoundaryField()
        keepsPendingTargetNewestAndConsumesItOnce()
        deduplicatesLaunchFingerprintsAcrossSavedStateRestore()
        deliveryNeutralizesBeforeOwnershipAndSignalsOnlyOwnedNewestTarget()
        pendingDuplicateNeverCreatesATakeNullWindowOrRevivesAfterTake()
        deliveryRejectsMalformedWithoutTouchingActivity()
    }

    private fun acceptsClosedTodayAndHabitTargetsWithoutRoutes() {
        val store = WidgetLaunchStore("com.dailygram.app")

        check(store.offer(candidate()) == WidgetLaunchOffer.STORED)
        check(
            store.take() == WidgetLaunchTarget.Today(payloadVersion = 1),
        )
        check(store.take() == null)

        check(
            store.offer(
                candidate(
                    action = WidgetLaunchIdentity.ACTION_OPEN_HABIT,
                    target = "habit",
                    habitId = "habit /汉字",
                    launchId = "launch-2",
                ),
            ) == WidgetLaunchOffer.STORED,
        )
        check(
            store.take() == WidgetLaunchTarget.Habit(
                habitId = "habit /汉字",
                payloadVersion = 1,
            ),
        )
        check(store.takeForDart() == null)
    }

    private fun rejectsEveryMalformedTrustBoundaryField() {
        val valid = candidate()
        val malformed = listOf(
            valid.copy(action = null),
            valid.copy(action = "future.action"),
            valid.copy(packageName = "other.package"),
            valid.copy(componentClassName = "other.Activity"),
            valid.copy(uriScheme = "https"),
            valid.copy(uriAuthority = "future-open"),
            valid.copy(uriPathSegments = valid.uriPathSegments.dropLast(1)),
            valid.copy(uriPathSegments = valid.uriPathSegments + "extra"),
            valid.copy(uriPathSegments = valid.uriPathSegments.toMutableList().also { it[1] = "0" }),
            valid.copy(extras = valid.extras - WidgetLaunchIdentity.EXTRA_LAUNCH_ID),
            valid.copy(extras = valid.extras + ("route" to "/habits/private")),
            valid.copy(extras = valid.extras + (WidgetLaunchIdentity.EXTRA_WIDGET_ID to 7L)),
            valid.copy(extras = valid.extras + (WidgetLaunchIdentity.EXTRA_LAUNCH_ID to " ")),
            valid.copy(categories = setOf("future.category")),
            valid.copy(hasClipData = true),
            valid.copy(hasSelector = true),
            candidate(
                action = WidgetLaunchIdentity.ACTION_OPEN_HABIT,
                target = "habit",
                habitId = null,
            ),
            candidate(
                action = WidgetLaunchIdentity.ACTION_OPEN_TODAY,
                target = "today",
                habitId = "unexpected",
            ),
        )

        malformed.forEachIndexed { index, value ->
            val store = WidgetLaunchStore("com.dailygram.app")
            check(store.offer(value) == WidgetLaunchOffer.REJECTED) {
                "Malformed widget launch $index was accepted: $value"
            }
            check(store.take() == null)
        }
    }

    private fun keepsPendingTargetNewestAndConsumesItOnce() {
        val store = WidgetLaunchStore("com.dailygram.app")
        check(store.offer(candidate(launchId = "first")) == WidgetLaunchOffer.STORED)
        check(
            store.offer(
                candidate(
                    action = WidgetLaunchIdentity.ACTION_OPEN_HABIT,
                    target = "habit",
                    habitId = "latest",
                    launchId = "second",
                ),
            ) == WidgetLaunchOffer.STORED,
        )
        check(store.take() == WidgetLaunchTarget.Habit("latest", 1))
        check(store.take() == null)
    }

    private fun deduplicatesLaunchFingerprintsAcrossSavedStateRestore() {
        val first = WidgetLaunchStore("com.dailygram.app", fingerprintCapacity = 2)
        val launch = candidate()
        check(first.offer(launch) == WidgetLaunchOffer.STORED)
        check(first.offer(launch) == WidgetLaunchOffer.DUPLICATE)

        val restored = WidgetLaunchStore("com.dailygram.app", fingerprintCapacity = 2)
        restored.restoreFingerprints(first.fingerprintSnapshot())
        check(restored.take() == null)
        check(restored.offer(launch) == WidgetLaunchOffer.DUPLICATE)
        check(restored.offer(candidate(launchId = "second")) == WidgetLaunchOffer.STORED)
        check(restored.offer(candidate(launchId = "third")) == WidgetLaunchOffer.STORED)
        check(restored.offer(launch) == WidgetLaunchOffer.STORED)
    }

    private fun deliveryNeutralizesBeforeOwnershipAndSignalsOnlyOwnedNewestTarget() {
        val events = mutableListOf<String>()
        val delivery = WidgetLaunchDelivery(
            expectedPackageName = "com.dailygram.app",
            neutralizeActivityIntent = { events += "neutralize" },
            notifyTargetAvailable = { events += "signal" },
        )
        var scheduled: Runnable? = null

        check(
            delivery.receive(
                candidate(),
                execute = { scheduled = it },
                validateOwnership = {
                    events += "ownership:${it.platformWidgetId}"
                    true
                },
            ),
        )
        check(events == listOf("neutralize"))
        requireNotNull(scheduled).run()
        check(events == listOf("neutralize", "ownership:7", "signal"))
        check(
            delivery.takeForDart() == mapOf(
                "kind" to "today",
                "payloadVersion" to 1,
            ),
        )

        check(
            delivery.receive(
                candidate(launchId = "unowned"),
                execute = { it.run() },
                validateOwnership = { false },
            ),
        )
        check(delivery.takeForDart() == null)
        check(events.last() == "neutralize")

        val duplicate = candidate(launchId = "duplicate")
        repeat(2) {
            check(
                delivery.receive(
                    duplicate,
                    execute = { it.run() },
                    validateOwnership = { true },
                ),
            )
        }
        check(events.count { it == "signal" } == 2)
        check(delivery.takeForDart() != null)
        check(delivery.takeForDart() == null)
    }

    private fun pendingDuplicateNeverCreatesATakeNullWindowOrRevivesAfterTake() {
        var signals = 0
        val scheduled = mutableListOf<Runnable>()
        val delivery = WidgetLaunchDelivery(
            expectedPackageName = "com.dailygram.app",
            neutralizeActivityIntent = {},
            notifyTargetAvailable = { signals++ },
        )
        val duplicate = candidate(launchId = "pending-duplicate")

        check(
            delivery.receive(
                duplicate,
                execute = { it.run() },
                validateOwnership = { true },
            ),
        )
        check(signals == 1)
        check(
            delivery.receive(
                duplicate,
                execute = { scheduled += it },
                validateOwnership = { true },
            ),
        )

        check(
            delivery.takeForDart() == mapOf(
                "kind" to "today",
                "payloadVersion" to 1,
            ),
        )
        check(delivery.takeForDart() == null)
        scheduled.single().run()
        check(signals == 1)
        check(delivery.takeForDart() == null)
    }

    private fun deliveryRejectsMalformedWithoutTouchingActivity() {
        var neutralizations = 0
        var executions = 0
        val delivery = WidgetLaunchDelivery(
            expectedPackageName = "com.dailygram.app",
            neutralizeActivityIntent = { neutralizations++ },
            notifyTargetAvailable = { error("malformed launch must not signal") },
        )

        check(
            !delivery.receive(
                candidate().copy(extras = candidate().extras + ("route" to "/private")),
                execute = { executions++ },
                validateOwnership = { error("malformed launch must not validate ownership") },
            ),
        )
        check(neutralizations == 0)
        check(executions == 0)
    }

    private fun candidate(
        action: String = WidgetLaunchIdentity.ACTION_OPEN_TODAY,
        target: String = "today",
        habitId: String? = null,
        launchId: String = "launch-1",
    ): WidgetLaunchCandidate {
        val provider = if (action == WidgetLaunchIdentity.ACTION_OPEN_HABIT) {
            WidgetActionIdentity.SINGLE_PROVIDER_CLASS_NAME
        } else {
            WidgetActionIdentity.TODAY_PROVIDER_CLASS_NAME
        }
        val widgetId = 7
        val path = buildList {
            add(provider)
            add(widgetId.toString())
            add(target)
            if (habitId != null) add(habitId)
        }
        val extras = linkedMapOf<String, Any?>(
            WidgetLaunchIdentity.EXTRA_PROVIDER_CLASS to provider,
            WidgetLaunchIdentity.EXTRA_WIDGET_ID to widgetId,
            WidgetLaunchIdentity.EXTRA_TARGET to target,
            WidgetLaunchIdentity.EXTRA_LAUNCH_ID to launchId,
        ).apply {
            if (habitId != null) put(WidgetLaunchIdentity.EXTRA_HABIT_ID, habitId)
        }
        return WidgetLaunchCandidate(
            action = action,
            packageName = "com.dailygram.app",
            componentClassName = "com.dailygram.app.MainActivity",
            uriScheme = "dailygram",
            uriAuthority = "widget-open",
            uriPathSegments = path,
            extras = extras,
            categories = emptySet(),
            hasClipData = false,
            hasSelector = false,
        )
    }
}
