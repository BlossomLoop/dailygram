package com.dailygram.reminder

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.test.InstrumentationTestCase
import com.dailygram.reminder.notification.ReminderNotificationFactory

@Suppress("DEPRECATION")
class NotificationLaunchIntentAdapterTest : InstrumentationTestCase() {
    fun testClosedIntentIsConvertedWithoutAddingRouteData() {
        val stableId = "dg1|habit/a b|2026-08-10|primary|0"
        val intent = Intent(ReminderNotificationFactory.ACTION_OPEN_REMINDER).apply {
            data = Uri.Builder()
                .scheme("dailygram")
                .authority("reminder-open")
                .appendPath(stableId)
                .appendPath("7")
                .build()
            putExtra(ReminderNotificationFactory.EXTRA_OWNER_TYPE, "habit")
            putExtra(ReminderNotificationFactory.EXTRA_OWNER_ID, "habit/a b")
            putExtra(ReminderNotificationFactory.EXTRA_PAYLOAD_VERSION, 1)
            putExtra(ReminderNotificationFactory.EXTRA_STABLE_ID, stableId)
            putExtra(ReminderNotificationFactory.EXTRA_REVISION, 7L)
        }

        val candidate = NotificationLaunchIntentAdapter.candidate(intent)

        assertEquals(ReminderNotificationFactory.ACTION_OPEN_REMINDER, candidate.action)
        assertEquals("dailygram", candidate.uriScheme)
        assertEquals("reminder-open", candidate.uriAuthority)
        assertEquals(listOf(stableId, "7"), candidate.uriPathSegments)
        assertEquals(
            setOf("ownerType", "ownerId", "payloadVersion", "stableId", "revision"),
            candidate.extras.keys,
        )
        assertFalse(candidate.extras.containsKey("route"))
        assertEquals(NotificationLaunchOffer.STORED, NotificationLaunchIntentStore().offer(candidate))
    }

    fun testUnknownIntentRemainsRejectedByTheClosedStore() {
        val candidate = NotificationLaunchIntentAdapter.candidate(
            Intent("future.action", Uri.parse("https://example.invalid/private"))
                .putExtra("route", "/habits/private"),
        )

        assertEquals(NotificationLaunchOffer.REJECTED, NotificationLaunchIntentStore().offer(candidate))
    }

    fun testSavedStateContainsOnlyBoundedOpaqueFingerprintIdentity() {
        val snapshots = listOf(
            NotificationLaunchFingerprintSnapshot("first", 1L),
            NotificationLaunchFingerprintSnapshot("second", 2L),
        )
        val bundle = Bundle()

        NotificationLaunchSavedState.write(bundle, snapshots)

        assertEquals(setOf("notificationLaunchStableIds", "notificationLaunchRevisions"), bundle.keySet())
        assertEquals(snapshots, NotificationLaunchSavedState.read(bundle))
        assertFalse(bundle.toString().contains("habit"))
        assertFalse(bundle.toString().contains("route"))
    }
}
