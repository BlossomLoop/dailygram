package com.dailygram.reminder.widget

import android.appwidget.AppWidgetHost
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import com.dailygram.reminder.storage.DailygramSqliteDatabase as SQLiteDatabase
import android.net.Uri
import android.os.Bundle
import android.os.Looper
import android.test.InstrumentationTestCase
import com.dailygram.reminder.withAppWidgetBindPermissionCompat
import com.dailygram.reminder.NotificationLaunchIntentAdapter
import com.dailygram.reminder.NotificationLaunchIntentStore
import com.dailygram.reminder.NotificationLaunchOffer
import com.dailygram.reminder.storage.DatabaseContract
import java.io.File
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

@Suppress("DEPRECATION")
class WidgetLaunchIntentAdapterTest : InstrumentationTestCase() {
    private val targetContext get() = instrumentation.targetContext
    private val databaseFile get() = DatabaseContract.databaseFile(targetContext)

    override fun tearDown() {
        listOf(databaseFile, File(databaseFile.path + "-wal"), File(databaseFile.path + "-shm"))
            .forEach { it.delete() }
        super.tearDown()
    }

    fun testRealIntentAdapterPreservesOnlyClosedIdentityFields() {
        val identity = WidgetLaunchIdentity(
            packageName = targetContext.packageName,
            providerClassName = WidgetActionIdentity.TODAY_PROVIDER_CLASS_NAME,
            platformWidgetId = 77,
            target = WidgetLaunchTarget.Today(),
            launchId = "launch-77",
        )
        val intent = WidgetLaunchIntentAdapter.intentFor(targetContext, identity)
        val candidate = WidgetLaunchIntentAdapter.candidate(intent)
        val store = WidgetLaunchStore(targetContext.packageName)

        assertEquals(WidgetLaunchOffer.STORED, store.offer(candidate))
        assertEquals(
            mapOf("kind" to "today", "payloadVersion" to 1),
            store.takeForDart(),
        )
        assertEquals(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP, intent.flags)
        assertNull(candidate.extras["route"])

        listOf(
            Intent(intent).putExtra("route", "/private"),
            Intent(intent).setData(Uri.parse(intent.dataString + "/drift")),
            Intent(intent).setDataAndType(intent.data, "text/plain"),
            Intent(intent).setComponent(ComponentName(targetContext, SingleHabitWidgetConfigureActivity::class.java)),
        ).forEach { malformed ->
            assertEquals(
                WidgetLaunchOffer.REJECTED,
                WidgetLaunchStore(targetContext.packageName).offer(
                    WidgetLaunchIntentAdapter.candidate(malformed),
                ),
            )
        }
    }

    fun testOwnershipValidatorRequiresLiveProviderAndExactCurrentBinding() {
        installFixture("schema_v3.sqlite")
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READWRITE).use {
            it.execSQL("DELETE FROM widget_bindings")
        }
        val manager = AppWidgetManager.getInstance(targetContext)
        val host = AppWidgetHost(targetContext, 0xD621)
        instrumentation.withAppWidgetBindPermissionCompat {
            val widgetId = host.allocateAppWidgetId()
            try {
                assertTrue(
                    manager.bindAppWidgetIdIfAllowed(
                        widgetId,
                        ComponentName(targetContext, SingleHabitWidgetProvider::class.java),
                    ),
                )
                val gateway = WidgetDatabaseGateway(targetContext)
                gateway.upsertBinding(
                    widgetId,
                    WidgetKind.SINGLE_HABIT,
                    "fixture-habit",
                    WidgetSizeClass.MEDIUM,
                    1_767_225_600_000L,
                )
                assertTrue(
                    "single provider must own the allocated widget",
                    SingleHabitWidgetProvider.ownsWidgetId(targetContext, manager, widgetId),
                )
                val bindings = gateway.readBindings()
                assertTrue("bindings must be readable: $bindings", bindings is WidgetBindingsResult.Success)
                assertTrue(
                    "exact binding must exist: $bindings",
                    (bindings as WidgetBindingsResult.Success).bindings.any {
                        it.platformWidgetId == widgetId &&
                            it.kind == WidgetKind.SINGLE_HABIT &&
                            it.habitId == "fixture-habit"
                    },
                )
                val validator = WidgetLaunchOwnershipValidator(targetContext, manager, gateway)

                assertTrue(
                    validator.validate(
                        WidgetLaunchOwnership(
                            WidgetActionIdentity.SINGLE_PROVIDER_CLASS_NAME,
                            widgetId,
                            "fixture-habit",
                        ),
                    ),
                )
                assertFalse(
                    validator.validate(
                        WidgetLaunchOwnership(
                            WidgetActionIdentity.SINGLE_PROVIDER_CLASS_NAME,
                            widgetId,
                            "other-habit",
                        ),
                    ),
                )
                assertFalse(
                    validator.validate(
                        WidgetLaunchOwnership(
                            WidgetActionIdentity.TODAY_PROVIDER_CLASS_NAME,
                            widgetId,
                            null,
                        ),
                    ),
                )
            } finally {
                runCatching { host.deleteAppWidgetId(widgetId) }
                runCatching { host.deleteHost() }
            }
        }
    }

    fun testPluginBridgeIsOneShotIndependentAndRestoresOnlyOpaqueFingerprints() {
        var neutralized = 0
        var notified = 0
        val bridge = WidgetLaunchPluginBridge(
            expectedPackageName = targetContext.packageName,
            neutralizeActivityIntent = { neutralized += 1 },
            notifyTargetAvailable = { notified += 1 },
            execute = { it.run() },
            validateOwnership = { true },
        )
        val intent = WidgetLaunchIntentAdapter.intentFor(
            targetContext,
            WidgetLaunchIdentity(
                targetContext.packageName,
                WidgetActionIdentity.TODAY_PROVIDER_CLASS_NAME,
                88,
                WidgetLaunchTarget.Today(),
                "launch-88",
            ),
        )

        assertTrue(bridge.receive(intent))
        assertEquals(1, neutralized)
        assertEquals(1, notified)
        assertEquals(mapOf("kind" to "today", "payloadVersion" to 1), bridge.takeForDart())
        assertNull(bridge.takeForDart())
        assertEquals(
            NotificationLaunchOffer.REJECTED,
            NotificationLaunchIntentStore().offer(NotificationLaunchIntentAdapter.candidate(intent)),
        )

        val bundle = Bundle()
        WidgetLaunchSavedState.write(bundle, bridge.fingerprintSnapshot())
        assertEquals(setOf("widgetLaunchFingerprints"), bundle.keySet())
        assertFalse(bundle.toString().contains("habit"))
        assertFalse(bundle.toString().contains("route"))
        val restored = WidgetLaunchPluginBridge(
            expectedPackageName = targetContext.packageName,
            neutralizeActivityIntent = { neutralized += 1 },
            notifyTargetAvailable = { notified += 1 },
            execute = { it.run() },
            validateOwnership = { true },
        )
        restored.restoreFingerprints(WidgetLaunchSavedState.read(bundle))
        assertTrue(restored.receive(intent))
        assertEquals(2, neutralized)
        assertEquals(1, notified)
        assertNull(restored.takeForDart())
    }

    fun testPluginBridgeKeepsNewestArrivalWhenOwnershipCompletesOutOfOrder() {
        val tasks = mutableListOf<Runnable>()
        val bridge = WidgetLaunchPluginBridge(
            expectedPackageName = targetContext.packageName,
            neutralizeActivityIntent = {},
            notifyTargetAvailable = {},
            execute = tasks::add,
            validateOwnership = { true },
        )
        fun intent(widgetId: Int, habitId: String, launchId: String) =
            WidgetLaunchIntentAdapter.intentFor(
                targetContext,
                WidgetLaunchIdentity(
                    targetContext.packageName,
                    WidgetActionIdentity.SINGLE_PROVIDER_CLASS_NAME,
                    widgetId,
                    WidgetLaunchTarget.Habit(habitId),
                    launchId,
                ),
            )

        assertTrue(bridge.receive(intent(91, "older", "launch-older")))
        assertTrue(bridge.receive(intent(92, "newer", "launch-newer")))
        assertEquals(2, tasks.size)
        tasks[1].run()
        tasks[0].run()

        assertEquals(
            mapOf("kind" to "habit", "habitId" to "newer", "payloadVersion" to 1),
            bridge.takeForDart(),
        )
    }

    fun testWidgetLaunchNotifierPostsCallbackToMainThread() {
        val callback = CountDownLatch(1)
        var ranOnMain = false
        val notifier = WidgetLaunchMainThreadNotifier {
            ranOnMain = Looper.myLooper() == Looper.getMainLooper()
            callback.countDown()
        }

        Thread({ notifier.notifyTargetAvailable() }, "widget-launch-test").start()

        assertTrue(callback.await(5, TimeUnit.SECONDS))
        assertTrue(ranOnMain)
    }

    private fun installFixture(name: String) {
        databaseFile.parentFile?.mkdirs()
        targetContext.assets.open(name).use { input ->
            databaseFile.outputStream().use(input::copyTo)
        }
    }
}
