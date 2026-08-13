package com.dailygram.reminder.widget

import android.test.InstrumentationTestCase
import com.dailygram.reminder.DailygramReminderPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

@Suppress("DEPRECATION")
class WidgetPluginMethodTest : InstrumentationTestCase() {
    private val targetContext get() = instrumentation.targetContext

    override fun setUp() {
        super.setUp()
        targetContext.getSharedPreferences(
            WidgetDiagnosticsStore.PREFERENCES_NAME,
            android.content.Context.MODE_PRIVATE,
        ).edit().clear().commit()
    }

    fun testReadDiagnosticsReturnsOnlyTheClosedSnapshotAndRejectsArguments() {
        WidgetDiagnosticsStore(targetContext).record(
            result = WidgetRefreshResultCode.DATABASE_BUSY,
            configuredCount = 3,
            liveTodayCount = 2,
            liveSingleCount = 1,
            staleBindingCount = 4,
            nowUtc = 1_786_435_200_000L,
        )
        val plugin = attachedPlugin()
        val result = RecordingResult()

        invoke(plugin, MethodCall("readWidgetDiagnostics", null), result)

        assertTrue(result.await())
        @Suppress("UNCHECKED_CAST")
        val value = result.value as Map<String, Any>
        assertEquals(
            setOf(
                "configuredCount",
                "liveTodayCount",
                "liveSingleCount",
                "staleBindingCount",
                "lastResult",
                "lastUpdatedAtUtc",
            ),
            value.keys,
        )
        assertEquals("database_busy", value["lastResult"])

        val invalid = RecordingResult()
        invoke(plugin, MethodCall("readWidgetDiagnostics", emptyMap<String, Any>()), invalid)
        assertTrue(invalid.await())
        assertEquals("invalid_widget_arguments", invalid.errorCode)
        assertNull(invalid.errorDetails)
    }

    fun testReadDiagnosticsReturnsIdleWithoutAFakeEpochTimestampBeforeFirstRefresh() {
        val plugin = attachedPlugin()
        val result = RecordingResult()

        invoke(plugin, MethodCall("readWidgetDiagnostics", null), result)

        assertTrue(result.await())
        @Suppress("UNCHECKED_CAST")
        val value = result.value as Map<String, Any?>
        assertEquals("idle", value["lastResult"])
        assertNull(value["lastUpdatedAtUtc"])
        assertEquals(0, value["configuredCount"])
        assertEquals(0, value["liveTodayCount"])
        assertEquals(0, value["liveSingleCount"])
        assertEquals(0, value["staleBindingCount"])
    }

    fun testRefreshWidgetsIsAsynchronousAndReturnsOnlyNull() {
        val plugin = attachedPlugin()
        val result = RecordingResult()

        invoke(plugin, MethodCall("refreshWidgets", null), result)

        assertTrue(result.await())
        assertEquals(1, result.successCount)
        assertNull(result.value)
        assertNull(result.errorCode)
    }

    private fun attachedPlugin(): DailygramReminderPlugin = DailygramReminderPlugin().also {
        DailygramReminderPlugin::class.java.getDeclaredField("applicationContext").apply {
            isAccessible = true
            set(it, targetContext.applicationContext)
        }
    }

    private fun invoke(
        plugin: DailygramReminderPlugin,
        call: MethodCall,
        result: MethodChannel.Result,
    ) {
        DailygramReminderPlugin::class.java.getDeclaredMethod(
            "onWidgetMethodCall",
            MethodCall::class.java,
            MethodChannel.Result::class.java,
        ).apply { isAccessible = true }.invoke(plugin, call, result)
    }

    private class RecordingResult : MethodChannel.Result {
        private val latch = CountDownLatch(1)
        var successCount = 0
        var value: Any? = Unit
        var errorCode: String? = null
        var errorDetails: Any? = Unit

        override fun success(result: Any?) {
            successCount += 1
            value = result
            latch.countDown()
        }

        override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
            this.errorCode = errorCode
            this.errorDetails = errorDetails
            latch.countDown()
        }

        override fun notImplemented() {
            errorCode = "not_implemented"
            latch.countDown()
        }

        fun await(): Boolean = latch.await(5, TimeUnit.SECONDS)
    }
}
