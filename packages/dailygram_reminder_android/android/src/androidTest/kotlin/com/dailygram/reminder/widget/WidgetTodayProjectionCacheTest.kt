package com.dailygram.reminder.widget

import android.test.InstrumentationTestCase
import java.time.Instant

@Suppress("DEPRECATION")
class WidgetTodayProjectionCacheTest : InstrumentationTestCase() {
    fun testPublishedSnapshotServesEveryWidgetWithoutLoading() {
        val projection = WidgetProjectionResult.Today(
            WidgetTodayProjection("2026-08-11", 0, 0, emptyList(), 0),
        )
        WidgetTodayProjectionCache.publish(
            mapOf(31 to projection, 32 to projection),
            businessDate = "2026-08-11",
            timezoneId = "UTC",
            rolloverMinute = 0,
        )
        val nowUtc = Instant.parse("2026-08-11T12:00:00Z").toEpochMilli()
        var requests = 0

        assertSame(projection, WidgetTodayProjectionCache.getOrRequestRefresh(31, nowUtc, "UTC") { requests++ })
        assertSame(projection, WidgetTodayProjectionCache.getOrRequestRefresh(32, nowUtc, "UTC") { requests++ })
        assertEquals(0, requests)
    }

    fun testBusinessDateAndTimezoneInvalidatePublishedSnapshot() {
        val projection = WidgetProjectionResult.Today(
            WidgetTodayProjection("2026-08-11", 0, 0, emptyList(), 0),
        )
        WidgetTodayProjectionCache.publish(
            mapOf(51 to projection),
            businessDate = "2026-08-11",
            timezoneId = "UTC",
            rolloverMinute = 0,
        )

        val sameDay = Instant.parse("2026-08-11T12:00:00Z").toEpochMilli()
        val nextDay = Instant.parse("2026-08-12T12:00:00Z").toEpochMilli()
        assertTrue(WidgetTodayProjectionCache.isFresh(sameDay, "UTC"))
        assertFalse(WidgetTodayProjectionCache.isFresh(nextDay, "UTC"))
        assertFalse(WidgetTodayProjectionCache.isFresh(sameDay, "Asia/Shanghai"))
    }

    fun testFiftyColdFactoriesRequestOneRefreshWithoutLoadingDatabase() {
        WidgetTodayProjectionCache.publish(emptyMap())
        var requests = 0
        repeat(50) { offset ->
            val result = WidgetTodayProjectionCache.getOrRequestRefresh(
                platformWidgetId = 61 + offset,
                nowUtc = Instant.parse("2026-08-11T12:00:00Z").toEpochMilli(),
                timezoneId = "UTC",
                request = { requests++ },
            )
            assertTrue(result is WidgetProjectionResult.Unavailable)
        }
        assertEquals(1, requests)
        WidgetTodayProjectionCache.publish(emptyMap())
    }
}
