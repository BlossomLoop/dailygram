package com.dailygram.reminder.widget

import android.content.Context
import java.time.ZoneId
import java.util.concurrent.atomic.AtomicLong
import java.util.concurrent.atomic.AtomicBoolean

internal object WidgetTodayProjectionCache {
    private val lock = Any()
    private val refreshRequests = AtomicLong()
    private val refreshRequested = AtomicBoolean(false)

    @Volatile
    private var state = State()

    fun publish(
        values: Map<Int, WidgetProjectionResult>,
        businessDate: String? = null,
        timezoneId: String? = null,
        rolloverMinute: Long? = null,
    ) {
        synchronized(lock) {
            state = State(
                generation = state.generation + 1L,
                projections = values.toMap(),
                businessDate = businessDate,
                timezoneId = timezoneId,
                rolloverMinute = rolloverMinute,
            )
            refreshRequested.set(false)
        }
    }

    fun getOrLoad(context: Context, platformWidgetId: Int): WidgetProjectionResult {
        val applicationContext = context.applicationContext
        return getOrRequestRefresh(
            platformWidgetId = platformWidgetId,
            nowUtc = System.currentTimeMillis(),
            timezoneId = ZoneId.systemDefault().id,
        ) {
            WidgetRefreshCoordinator.request(
                applicationContext,
                complete = { refreshRequested.set(false) },
                finish = {},
            )
        }
    }

    internal fun getOrRequestRefresh(
        platformWidgetId: Int,
        nowUtc: Long,
        timezoneId: String,
        request: () -> Unit,
    ): WidgetProjectionResult {
        if (isFresh(state, nowUtc, timezoneId)) {
            state.projections[platformWidgetId]?.let { return it }
        }
        if (refreshRequested.compareAndSet(false, true)) {
            refreshRequests.incrementAndGet()
            request()
        }
        return WidgetProjectionResult.Unavailable(WidgetProjectionUnavailableReason.DATABASE_BUSY)
    }

    internal fun isFresh(nowUtc: Long, timezoneId: String): Boolean =
        isFresh(state, nowUtc, timezoneId)

    internal fun refreshRequestCount(): Long = refreshRequests.get()

    private fun isFresh(value: State, nowUtc: Long, timezoneId: String): Boolean {
        val rolloverMinute = value.rolloverMinute ?: return false
        return value.timezoneId == timezoneId &&
            value.businessDate == WidgetBusinessDate.resolve(nowUtc, timezoneId, rolloverMinute)
    }

    private data class State(
        val generation: Long = 0L,
        val projections: Map<Int, WidgetProjectionResult> = emptyMap(),
        val businessDate: String? = null,
        val timezoneId: String? = null,
        val rolloverMinute: Long? = null,
    )
}
