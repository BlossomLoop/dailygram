package com.dailygram.reminder.widget

import android.app.PendingIntent

internal sealed interface WidgetLaunchTarget {
    val payloadVersion: Int

    data class Today(
        override val payloadVersion: Int = PAYLOAD_VERSION,
    ) : WidgetLaunchTarget

    data class Habit(
        val habitId: String,
        override val payloadVersion: Int = PAYLOAD_VERSION,
    ) : WidgetLaunchTarget

    companion object {
        const val PAYLOAD_VERSION = 1
    }
}

internal data class WidgetLaunchIdentity(
    val packageName: String,
    val providerClassName: String,
    val platformWidgetId: Int,
    val target: WidgetLaunchTarget,
    val launchId: String,
) {
    init {
        require(packageName.isNotBlank())
        require(providerClassName in WidgetActionIdentity.PROVIDER_CLASS_NAMES)
        require(platformWidgetId > 0)
        require(launchId.isNotBlank() && launchId.length <= MAX_ID_LENGTH)
        when (target) {
            is WidgetLaunchTarget.Today -> {
                require(providerClassName == WidgetActionIdentity.TODAY_PROVIDER_CLASS_NAME)
            }
            is WidgetLaunchTarget.Habit -> {
                require(providerClassName == WidgetActionIdentity.SINGLE_PROVIDER_CLASS_NAME)
                require(target.habitId.isNotBlank() && target.habitId.length <= MAX_ID_LENGTH)
            }
        }
    }

    val actionName: String = when (target) {
        is WidgetLaunchTarget.Today -> ACTION_OPEN_TODAY
        is WidgetLaunchTarget.Habit -> ACTION_OPEN_HABIT
    }
    val activityClassName: String = "$packageName.MainActivity"
    val targetValue: String = when (target) {
        is WidgetLaunchTarget.Today -> TARGET_TODAY
        is WidgetLaunchTarget.Habit -> TARGET_HABIT
    }
    val dataUri: String = buildList {
        add(providerClassName)
        add(platformWidgetId.toString())
        add(targetValue)
        if (target is WidgetLaunchTarget.Habit) add(target.habitId)
    }.joinToString(
        separator = "/",
        prefix = "$URI_SCHEME://$URI_AUTHORITY/",
        transform = ::percentEncode,
    )
    val extraValues: Map<String, Any> = linkedMapOf<String, Any>(
        EXTRA_PROVIDER_CLASS to providerClassName,
        EXTRA_WIDGET_ID to platformWidgetId,
        EXTRA_TARGET to targetValue,
        EXTRA_LAUNCH_ID to launchId,
    ).apply {
        if (target is WidgetLaunchTarget.Habit) put(EXTRA_HABIT_ID, target.habitId)
    }
    val requestCode: Int = stableRequestCode(dataUri)
    val pendingIntentFlags: Int = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

    companion object {
        const val ACTION_OPEN_TODAY = "com.dailygram.widget.OPEN_TODAY"
        const val ACTION_OPEN_HABIT = "com.dailygram.widget.OPEN_HABIT"
        const val EXTRA_PROVIDER_CLASS = "dailygram.widget.launch.provider"
        const val EXTRA_WIDGET_ID = "dailygram.widget.launch.id"
        const val EXTRA_TARGET = "dailygram.widget.launch.target"
        const val EXTRA_HABIT_ID = "dailygram.widget.launch.habit_id"
        const val EXTRA_LAUNCH_ID = "dailygram.widget.launch.launch_id"
        const val TARGET_TODAY = "today"
        const val TARGET_HABIT = "habit"
        const val URI_SCHEME = "dailygram"
        const val URI_AUTHORITY = "widget-open"
        private const val MAX_ID_LENGTH = 128
    }
}

internal data class WidgetLaunchCandidate(
    val action: String?,
    val packageName: String?,
    val componentClassName: String?,
    val uriScheme: String?,
    val uriAuthority: String?,
    val uriPathSegments: List<String>,
    val extras: Map<String, Any?>,
    val categories: Set<String>,
    val hasClipData: Boolean,
    val hasSelector: Boolean,
    val intentType: String? = null,
)

internal data class WidgetLaunchFingerprintSnapshot(val value: String)

internal data class WidgetLaunchOwnership(
    val providerClassName: String,
    val platformWidgetId: Int,
    val habitId: String?,
)

internal enum class WidgetLaunchOffer {
    STORED,
    DUPLICATE,
    REJECTED,
}

internal class WidgetLaunchStore(
    private val expectedPackageName: String,
    private val fingerprintCapacity: Int = DEFAULT_FINGERPRINT_CAPACITY,
) {
    private val fingerprints = linkedSetOf<String>()
    private var pendingTarget: WidgetLaunchTarget? = null
    private var pendingFingerprint: String? = null

    init {
        require(expectedPackageName.isNotBlank())
        require(fingerprintCapacity > 0)
    }

    @Synchronized
    fun offer(candidate: WidgetLaunchCandidate): WidgetLaunchOffer {
        val parsed = parse(candidate) ?: return WidgetLaunchOffer.REJECTED
        if (parsed.fingerprint in fingerprints) return WidgetLaunchOffer.DUPLICATE
        fingerprints += parsed.fingerprint
        while (fingerprints.size > fingerprintCapacity) fingerprints.remove(fingerprints.first())
        pendingTarget = parsed.target
        pendingFingerprint = parsed.fingerprint
        return WidgetLaunchOffer.STORED
    }

    @Synchronized
    fun hasPendingFingerprint(candidate: WidgetLaunchCandidate): Boolean =
        parse(candidate)?.fingerprint == pendingFingerprint

    @Synchronized
    fun restorePendingDuplicate(candidate: WidgetLaunchCandidate): Boolean {
        val parsed = parse(candidate) ?: return false
        if (parsed.fingerprint !in fingerprints) return false
        pendingTarget = parsed.target
        pendingFingerprint = parsed.fingerprint
        return true
    }

    fun ownership(candidate: WidgetLaunchCandidate): WidgetLaunchOwnership? =
        parse(candidate)?.ownership

    @Synchronized
    fun take(): WidgetLaunchTarget? {
        val target = pendingTarget
        pendingTarget = null
        pendingFingerprint = null
        return target
    }

    @Synchronized
    fun clearPending() {
        pendingTarget = null
        pendingFingerprint = null
    }

    @Synchronized
    fun takeForDart(): Map<String, Any>? = take()?.let { target ->
        when (target) {
            is WidgetLaunchTarget.Today -> mapOf(
                "kind" to WidgetLaunchIdentity.TARGET_TODAY,
                "payloadVersion" to target.payloadVersion,
            )
            is WidgetLaunchTarget.Habit -> mapOf(
                "kind" to WidgetLaunchIdentity.TARGET_HABIT,
                "habitId" to target.habitId,
                "payloadVersion" to target.payloadVersion,
            )
        }
    }

    @Synchronized
    fun fingerprintSnapshot(): List<WidgetLaunchFingerprintSnapshot> =
        fingerprints.map(::WidgetLaunchFingerprintSnapshot)

    @Synchronized
    fun restoreFingerprints(snapshot: List<WidgetLaunchFingerprintSnapshot>) {
        snapshot.forEach { value ->
            if (value.value.isNotBlank()) fingerprints += value.value
        }
        while (fingerprints.size > fingerprintCapacity) fingerprints.remove(fingerprints.first())
    }

    private fun parse(candidate: WidgetLaunchCandidate): ParsedWidgetLaunch? {
        if (candidate.packageName != expectedPackageName ||
            candidate.componentClassName != "$expectedPackageName.MainActivity" ||
            candidate.uriScheme != WidgetLaunchIdentity.URI_SCHEME ||
            candidate.uriAuthority != WidgetLaunchIdentity.URI_AUTHORITY ||
            candidate.intentType != null ||
            candidate.categories.isNotEmpty() ||
            candidate.hasClipData ||
            candidate.hasSelector
        ) {
            return null
        }
        val targetValue = when (candidate.action) {
            WidgetLaunchIdentity.ACTION_OPEN_TODAY -> WidgetLaunchIdentity.TARGET_TODAY
            WidgetLaunchIdentity.ACTION_OPEN_HABIT -> WidgetLaunchIdentity.TARGET_HABIT
            else -> return null
        }
        val expectedExtraKeys = if (targetValue == WidgetLaunchIdentity.TARGET_HABIT) {
            HABIT_EXTRA_KEYS
        } else {
            TODAY_EXTRA_KEYS
        }
        if (candidate.extras.keys != expectedExtraKeys) return null
        val provider = candidate.extras[WidgetLaunchIdentity.EXTRA_PROVIDER_CLASS] as? String
            ?: return null
        val widgetId = candidate.extras[WidgetLaunchIdentity.EXTRA_WIDGET_ID] as? Int
            ?: return null
        val extraTarget = candidate.extras[WidgetLaunchIdentity.EXTRA_TARGET] as? String
            ?: return null
        val launchId = candidate.extras[WidgetLaunchIdentity.EXTRA_LAUNCH_ID] as? String
            ?: return null
        val habitId = candidate.extras[WidgetLaunchIdentity.EXTRA_HABIT_ID] as? String
        val expectedProvider = if (targetValue == WidgetLaunchIdentity.TARGET_TODAY) {
            WidgetActionIdentity.TODAY_PROVIDER_CLASS_NAME
        } else {
            WidgetActionIdentity.SINGLE_PROVIDER_CLASS_NAME
        }
        val expectedPath = buildList {
            add(provider)
            add(widgetId.toString())
            add(targetValue)
            if (habitId != null) add(habitId)
        }
        if (provider != expectedProvider ||
            widgetId <= 0 ||
            extraTarget != targetValue ||
            launchId.isBlank() ||
            launchId.length > MAX_ID_LENGTH ||
            candidate.uriPathSegments != expectedPath
        ) {
            return null
        }
        val target = if (targetValue == WidgetLaunchIdentity.TARGET_TODAY) {
            if (habitId != null) return null
            WidgetLaunchTarget.Today()
        } else {
            if (habitId.isNullOrBlank() || habitId.length > MAX_ID_LENGTH) return null
            WidgetLaunchTarget.Habit(habitId)
        }
        return ParsedWidgetLaunch(
            target = target,
            fingerprint = canonicalFieldsSha256(
                listOf(provider, widgetId.toString(), targetValue, habitId.orEmpty(), launchId),
            ),
            ownership = WidgetLaunchOwnership(
                providerClassName = provider,
                platformWidgetId = widgetId,
                habitId = habitId,
            ),
        )
    }

    private data class ParsedWidgetLaunch(
        val target: WidgetLaunchTarget,
        val fingerprint: String,
        val ownership: WidgetLaunchOwnership,
    )

    private companion object {
        const val DEFAULT_FINGERPRINT_CAPACITY = 128
        const val MAX_ID_LENGTH = 128
        val TODAY_EXTRA_KEYS = setOf(
            WidgetLaunchIdentity.EXTRA_PROVIDER_CLASS,
            WidgetLaunchIdentity.EXTRA_WIDGET_ID,
            WidgetLaunchIdentity.EXTRA_TARGET,
            WidgetLaunchIdentity.EXTRA_LAUNCH_ID,
        )
        val HABIT_EXTRA_KEYS = TODAY_EXTRA_KEYS + WidgetLaunchIdentity.EXTRA_HABIT_ID
    }
}
