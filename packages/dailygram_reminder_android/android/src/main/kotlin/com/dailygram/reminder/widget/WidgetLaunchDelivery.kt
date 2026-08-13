package com.dailygram.reminder.widget

import android.content.Intent
import android.os.Handler
import android.os.Looper
import java.util.concurrent.SynchronousQueue
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit

internal class WidgetLaunchDelivery(
    expectedPackageName: String,
    private val neutralizeActivityIntent: () -> Unit,
    private val notifyTargetAvailable: () -> Unit,
    private val store: WidgetLaunchStore = WidgetLaunchStore(expectedPackageName),
) {
    private val arrivalLock = Any()
    private var latestArrival = 0L

    fun receive(
        candidate: WidgetLaunchCandidate,
        execute: (Runnable) -> Unit,
        validateOwnership: (WidgetLaunchOwnership) -> Boolean,
    ): Boolean {
        val ownership = store.ownership(candidate) ?: return false
        val arrival = synchronized(arrivalLock) {
            latestArrival += 1
            val pendingDuplicate = store.hasPendingFingerprint(candidate)
            if (!pendingDuplicate) {
                store.clearPending()
            }
            latestArrival
        }
        neutralizeActivityIntent()
        try {
            execute(
                Runnable {
                    if (!validateOwnership(ownership)) return@Runnable
                    val offer = synchronized(arrivalLock) {
                        if (arrival != latestArrival) return@synchronized false
                        when (store.offer(candidate)) {
                            WidgetLaunchOffer.STORED -> true
                            WidgetLaunchOffer.DUPLICATE -> false
                            WidgetLaunchOffer.REJECTED -> false
                        }
                    }
                    if (offer) {
                        notifyTargetAvailable()
                    }
                },
            )
        } catch (_: RuntimeException) {
            return true
        }
        return true
    }

    fun takeForDart(): Map<String, Any>? = store.takeForDart()

    fun fingerprintSnapshot(): List<WidgetLaunchFingerprintSnapshot> =
        store.fingerprintSnapshot()

    fun restoreFingerprints(snapshot: List<WidgetLaunchFingerprintSnapshot>) {
        store.restoreFingerprints(snapshot)
    }
}

internal class WidgetLaunchMainThreadNotifier(
    private val mainHandler: Handler = Handler(Looper.getMainLooper()),
    private val notifyTargetAvailable: () -> Unit,
) {
    fun notifyTargetAvailable() {
        if (Looper.myLooper() == mainHandler.looper) {
            notifyTargetAvailable()
        } else {
            mainHandler.post(notifyTargetAvailable)
        }
    }
}

internal class WidgetLaunchPluginBridge(
    expectedPackageName: String,
    neutralizeActivityIntent: () -> Unit,
    notifyTargetAvailable: () -> Unit,
    private val execute: (Runnable) -> Unit,
    private val validateOwnership: (WidgetLaunchOwnership) -> Boolean,
) {
    private val delivery = WidgetLaunchDelivery(
        expectedPackageName,
        neutralizeActivityIntent,
        notifyTargetAvailable,
    )

    fun receive(intent: Intent): Boolean = try {
        delivery.receive(
            WidgetLaunchIntentAdapter.candidate(intent),
            execute,
            validateOwnership,
        )
    } catch (_: RuntimeException) {
        false
    }

    fun takeForDart(): Map<String, Any>? = delivery.takeForDart()

    fun fingerprintSnapshot(): List<WidgetLaunchFingerprintSnapshot> =
        delivery.fingerprintSnapshot()

    fun restoreFingerprints(snapshot: List<WidgetLaunchFingerprintSnapshot>) {
        delivery.restoreFingerprints(snapshot)
    }
}

internal object WidgetLaunchAsync {
    val executor = ThreadPoolExecutor(
        2,
        2,
        0L,
        TimeUnit.MILLISECONDS,
        SynchronousQueue(),
        { task -> Thread(task, "dailygram-widget-launch").apply { isDaemon = true } },
        ThreadPoolExecutor.AbortPolicy(),
    )
}
