package com.dailygram.reminder.widget

import android.content.Context

internal enum class WidgetRefreshResultCode(val value: String) {
    IDLE("idle"),
    SUCCESS("success"),
    DATABASE_BUSY("database_busy"),
    DATABASE_MISSING("database_missing"),
    UPGRADE_REQUIRED("upgrade_required"),
    ERROR("error"),
}

internal data class WidgetDiagnosticsSnapshot(
    val configuredCount: Int,
    val liveTodayCount: Int,
    val liveSingleCount: Int,
    val staleBindingCount: Int,
    val lastResult: WidgetRefreshResultCode,
    val lastUpdatedAtUtc: Long?,
) {
    init {
        require(configuredCount >= 0)
        require(liveTodayCount >= 0)
        require(liveSingleCount >= 0)
        require(staleBindingCount >= 0)
        require(lastUpdatedAtUtc == null || lastUpdatedAtUtc >= 0L)
        require((lastResult == WidgetRefreshResultCode.IDLE) == (lastUpdatedAtUtc == null))
    }

    fun toClosedMap(): Map<String, Any?> = mapOf(
        "configuredCount" to configuredCount,
        "liveTodayCount" to liveTodayCount,
        "liveSingleCount" to liveSingleCount,
        "staleBindingCount" to staleBindingCount,
        "lastResult" to lastResult.value,
        "lastUpdatedAtUtc" to lastUpdatedAtUtc,
    )
}

internal class WidgetDiagnosticsStore(context: Context) {
    private val preferences = context.applicationContext.getSharedPreferences(
        PREFERENCES_NAME,
        Context.MODE_PRIVATE,
    )

    fun read(): WidgetDiagnosticsSnapshot = synchronized(LOCK) {
        readLocked()
    }

    fun record(
        result: WidgetRefreshResultCode,
        liveTodayCount: Int,
        liveSingleCount: Int,
        nowUtc: Long,
        configuredCount: Int? = null,
        staleBindingCount: Int? = null,
    ) = synchronized(LOCK) {
        require(liveTodayCount >= 0)
        require(liveSingleCount >= 0)
        require(nowUtc >= 0L)
        val previous = readLocked()
        check(
            preferences.edit()
            .putInt(KEY_CONFIGURED, configuredCount ?: previous.configuredCount)
            .putInt(KEY_LIVE_TODAY, liveTodayCount)
            .putInt(KEY_LIVE_SINGLE, liveSingleCount)
            .putInt(KEY_STALE, staleBindingCount ?: previous.staleBindingCount)
            .putString(KEY_RESULT, result.value)
            .putLong(KEY_UPDATED_AT, nowUtc)
            .commit(),
        )
    }

    private fun readLocked(): WidgetDiagnosticsSnapshot = WidgetDiagnosticsSnapshot(
        configuredCount = preferences.getInt(KEY_CONFIGURED, 0).coerceAtLeast(0),
        liveTodayCount = preferences.getInt(KEY_LIVE_TODAY, 0).coerceAtLeast(0),
        liveSingleCount = preferences.getInt(KEY_LIVE_SINGLE, 0).coerceAtLeast(0),
        staleBindingCount = preferences.getInt(KEY_STALE, 0).coerceAtLeast(0),
        lastResult = WidgetRefreshResultCode.entries.singleOrNull {
            it.value == preferences.getString(KEY_RESULT, null)
        } ?: WidgetRefreshResultCode.IDLE,
        lastUpdatedAtUtc = if (preferences.contains(KEY_UPDATED_AT)) {
            preferences.getLong(KEY_UPDATED_AT, 0L).coerceAtLeast(0L)
        } else {
            null
        },
    )

    internal companion object {
        private val LOCK = Any()
        const val PREFERENCES_NAME = "dailygram_widget_diagnostics"
        private const val KEY_CONFIGURED = "configured_count"
        private const val KEY_LIVE_TODAY = "live_today_count"
        private const val KEY_LIVE_SINGLE = "live_single_count"
        private const val KEY_STALE = "stale_binding_count"
        private const val KEY_RESULT = "last_result"
        private const val KEY_UPDATED_AT = "last_updated_at_utc"
    }
}
