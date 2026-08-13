package com.dailygram.reminder.widget

import android.app.Activity
import android.appwidget.AppWidgetHost
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.content.res.Configuration
import com.dailygram.reminder.storage.DailygramSqliteDatabase as SQLiteDatabase
import android.os.SystemClock
import android.test.InstrumentationTestCase
import com.dailygram.reminder.withAppWidgetBindPermissionCompat
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import android.widget.RadioButton
import android.widget.RadioGroup
import android.widget.TextView
import com.dailygram.reminder.R
import com.dailygram.reminder.storage.DatabaseContract
import java.io.File

@Suppress("DEPRECATION")
class WidgetConfigureActivityTest : InstrumentationTestCase() {
    private val targetContext get() = instrumentation.targetContext
    private val databaseFile get() = DatabaseContract.databaseFile(targetContext)

    override fun setUp() {
        super.setUp()
        awaitAsyncIdle()
        deleteDatabaseAndSidecars()
        clearBindingEpochs()
        clearRollbackDebts()
    }

    override fun tearDown() {
        instrumentation.waitForIdleSync()
        awaitAsyncIdle()
        deleteDatabaseAndSidecars()
        clearBindingEpochs()
        clearRollbackDebts()
        super.tearDown()
    }

    private fun awaitAsyncIdle() {
        val deadline = SystemClock.elapsedRealtime() + 5_000L
        while (SystemClock.elapsedRealtime() < deadline) {
            if (WidgetProviderAsync.executor.activeCount == 0 &&
                WidgetRefreshCoordinator.EXECUTOR.activeCount == 0
            ) {
                return
            }
            SystemClock.sleep(20L)
        }
        fail("widget async work did not become idle")
    }

    fun testRequestParserAcceptsOnlyOwnedSingleWidgetAndExactConfigureIntent() {
        withBoundSingleWidget { manager, widgetId ->
            val valid = configureIntent(widgetId)
            assertEquals(
                widgetId,
                SingleHabitWidgetConfigureActivity.parseRequest(
                    targetContext,
                    manager,
                    valid,
                ),
            )
            listOf(false to Activity.RESULT_CANCELED, true to Activity.RESULT_OK).forEach {
                (saved, expectedCode) ->
                val result = SingleHabitWidgetConfigureActivity.result(widgetId, saved)
                assertEquals(expectedCode, result.code)
                assertEquals(
                    setOf(AppWidgetManager.EXTRA_APPWIDGET_ID),
                    result.data.extras?.keySet(),
                )
                assertEquals(
                    widgetId,
                    result.data.getIntExtra(
                        AppWidgetManager.EXTRA_APPWIDGET_ID,
                        AppWidgetManager.INVALID_APPWIDGET_ID,
                    ),
                )
            }
            listOf<Intent>(
                Intent(valid).setAction("future.action"),
                Intent(valid).setPackage("other.package"),
                Intent(valid).setComponent(ComponentName(targetContext, TodayWidgetProvider::class.java)),
                Intent(valid).setData(android.net.Uri.parse("dailygram://unexpected")),
                Intent(valid).addCategory("future.category"),
                Intent(valid).putExtra("route", "/habits/private"),
                Intent(valid).putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, 0),
                Intent(valid).apply {
                    clipData = android.content.ClipData.newPlainText("x", "y")
                },
                Intent(AppWidgetManager.ACTION_APPWIDGET_CONFIGURE).apply {
                    selector = Intent(Intent.ACTION_VIEW)
                    putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId)
                },
            ).forEachIndexed { index, candidate ->
                assertNull(
                    "malformed configure request $index",
                    SingleHabitWidgetConfigureActivity.parseRequest(
                        targetContext,
                        manager,
                        candidate,
                    ),
                )
            }
        }

        assertNull(
            SingleHabitWidgetConfigureActivity.parseRequest(
                targetContext,
                AppWidgetManager.getInstance(targetContext),
                configureIntent(Int.MAX_VALUE),
            ),
        )
    }

    fun testSystemAppWidgetHostStartsAospStandardConfigureIntent() {
        installConfigurationFixture()
        withBoundSingleWidget { _, widgetId ->
            val hostActivity = startConfigureActivity(widgetId)
            awaitText(hostActivity, R.id.dailygram_widget_configure_status, "选择一个习惯")
            val monitor = instrumentation.addMonitor(
                SingleHabitWidgetConfigureActivity::class.java.name,
                null,
                false,
            )
            try {
                instrumentation.runOnMainSync {
                    AppWidgetHost(targetContext, 0xD620)
                        .startAppWidgetConfigureActivityForResult(
                            hostActivity,
                            widgetId,
                            0,
                            0xD620,
                            null,
                        )
                }
                val configured = instrumentation.waitForMonitorWithTimeout(monitor, 5_000L)
                    as? SingleHabitWidgetConfigureActivity
                assertNotNull(configured)
                val configuredActivity = configured!!
                assertNull(configuredActivity.intent.`package`)
                assertEquals(
                    ComponentName(targetContext, SingleHabitWidgetConfigureActivity::class.java),
                    configuredActivity.intent.component,
                )
                assertEquals(
                    setOf(AppWidgetManager.EXTRA_APPWIDGET_ID),
                    configuredActivity.intent.extras?.keySet(),
                )
                assertTrue(configuredActivity.intent.categories.isNullOrEmpty())
                assertNull(configuredActivity.intent.data)
                awaitText(configuredActivity, R.id.dailygram_widget_configure_status, "选择一个习惯")
                configuredActivity.finish()
            } finally {
                instrumentation.removeMonitor(monitor)
                hostActivity.finish()
            }
        }
    }

    fun testCancelListsOnlyActiveHabitsAndLeavesNoBinding() {
        installConfigurationFixture()
        withBoundSingleWidget { manager, widgetId ->
            val activity = startConfigureActivity(widgetId)
            awaitText(activity, R.id.dailygram_widget_configure_status, "选择一个习惯")
            val labels = radioButtons(activity).map { it.text.toString() }
            assertEquals(listOf("当前习惯", "未来习惯"), labels)
            assertFalse(labels.contains("已归档习惯"))
            radioButtons(activity).forEach { button ->
                assertTrue(button.contentDescription.toString().contains(button.text.toString()))
                assertTrue(button.minimumHeight >= 56.dp)
            }

            click(activity.findViewById(R.id.dailygram_widget_configure_cancel))
            awaitFinishing(activity)
            assertTrue(
                (WidgetDatabaseGateway(targetContext).readBindings() as WidgetBindingsResult.Success)
                    .bindings.none { it.platformWidgetId == widgetId },
            )
        }
    }

    fun testSavePersistsSelectedBindingRefreshesProviderAndReturnsSuccess() {
        installConfigurationFixture()
        withBoundSingleWidget { manager, widgetId ->
            val activity = startConfigureActivity(widgetId)
            awaitText(activity, R.id.dailygram_widget_configure_status, "选择一个习惯")
            val future = radioButtons(activity).single { it.text.toString() == "未来习惯" }
            click(future)
            click(activity.findViewById(R.id.dailygram_widget_configure_save))
            awaitFinishing(activity)

            val binding = (WidgetDatabaseGateway(targetContext).readBindings()
                as WidgetBindingsResult.Success).bindings.single { it.platformWidgetId == widgetId }
            assertEquals(WidgetKind.SINGLE_HABIT, binding.kind)
            assertEquals("future", binding.habitId)
            val options = manager.getAppWidgetOptions(widgetId)
            assertEquals(
                WidgetSizeClassifier.classify(
                    options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0),
                    options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0),
                ),
                binding.sizeClass,
            )
        }
    }

    fun testRefreshFailureRollsBackNewAndExistingBindingWithEpochCas() {
        installConfigurationFixture()
        withBoundSingleWidget { _, widgetId ->
            val gateway = WidgetDatabaseGateway(targetContext)
            val created = gateway.saveSingleHabitConfiguration(
                widgetId,
                "active",
                WidgetSizeClass.MEDIUM,
                100L,
                null,
            ) as WidgetConfigurationSaveResult.Applied
            var completedRollbacks = 0
            val newBindingResult = WidgetConfigurationSaveFinalizer(
                gateway = gateway,
                ownsWidget = { true },
                refresh = { WidgetProviderRefreshResult.TERMINAL },
                onRollbackCompleted = { completedRollbacks++ },
            ).finish(
                widgetId,
                expectedHabitId = "active",
                expectedSizeClass = WidgetSizeClass.SMALL,
                originalBinding = null,
                appliedEpoch = created.bindingEpoch,
            )
            assertEquals(WidgetConfigurationFinalizeResult.ERROR, newBindingResult)
            assertEquals(1, completedRollbacks)
            assertTrue(
                (gateway.readBindings() as WidgetBindingsResult.Success)
                    .bindings.none { it.platformWidgetId == widgetId },
            )

            gateway.upsertBinding(
                widgetId,
                WidgetKind.SINGLE_HABIT,
                "active",
                WidgetSizeClass.SMALL,
                200L,
            )
            val originalSnapshot = (
                gateway.readSingleHabitConfiguration(widgetId) as WidgetConfigurationResult.Success
                ).snapshot
            val original = WidgetConfigurationOriginalBinding(
                habitId = checkNotNull(originalSnapshot.selectedHabitId),
                sizeClass = checkNotNull(originalSnapshot.selectedSizeClass),
                epoch = checkNotNull(originalSnapshot.bindingEpoch),
            )
            val replacement = gateway.saveSingleHabitConfiguration(
                widgetId,
                "future",
                WidgetSizeClass.LARGE,
                300L,
                original.epoch,
            ) as WidgetConfigurationSaveResult.Applied

            val editResult = WidgetConfigurationSaveFinalizer(
                gateway = gateway,
                ownsWidget = { true },
                refresh = { throw IllegalStateException("injected refresh failure") },
            ).finish(
                widgetId,
                expectedHabitId = "future",
                expectedSizeClass = WidgetSizeClass.LARGE,
                originalBinding = original,
                appliedEpoch = replacement.bindingEpoch,
            )

            assertEquals(WidgetConfigurationFinalizeResult.ERROR, editResult)
            val restored = (gateway.readBindings() as WidgetBindingsResult.Success)
                .bindings.single { it.platformWidgetId == widgetId }
            assertEquals("active", restored.habitId)
            assertEquals(WidgetSizeClass.SMALL, restored.sizeClass)
            assertTrue(restored.updatedAtUtc > 300L)

            val restoredEpoch = restored.updatedAtUtc
            val secondReplacement = gateway.saveSingleHabitConfiguration(
                widgetId,
                "future",
                WidgetSizeClass.LARGE,
                restoredEpoch + 1L,
                restoredEpoch,
            ) as WidgetConfigurationSaveResult.Applied
            val concurrentResult = WidgetConfigurationSaveFinalizer(
                gateway = gateway,
                ownsWidget = { true },
                refresh = {
                    gateway.saveSingleHabitConfiguration(
                        widgetId,
                        "future",
                        WidgetSizeClass.MEDIUM,
                        restoredEpoch + 2L,
                        secondReplacement.bindingEpoch,
                    ) as WidgetConfigurationSaveResult.Applied
                    WidgetProviderRefreshResult.TERMINAL
                },
            ).finish(
                widgetId,
                expectedHabitId = "future",
                expectedSizeClass = WidgetSizeClass.LARGE,
                originalBinding = WidgetConfigurationOriginalBinding(
                    habitId = "active",
                    sizeClass = WidgetSizeClass.SMALL,
                    epoch = restoredEpoch,
                ),
                appliedEpoch = secondReplacement.bindingEpoch,
            )
            assertEquals(WidgetConfigurationFinalizeResult.ERROR, concurrentResult)
            val concurrent = (gateway.readBindings() as WidgetBindingsResult.Success)
                .bindings.single { it.platformWidgetId == widgetId }
            assertEquals("future", concurrent.habitId)
            assertEquals(WidgetSizeClass.MEDIUM, concurrent.sizeClass)
            assertTrue(concurrent.updatedAtUtc > secondReplacement.bindingEpoch)

            val successRaceResult = WidgetConfigurationSaveFinalizer(
                gateway = gateway,
                ownsWidget = { true },
                refresh = {
                    gateway.saveSingleHabitConfiguration(
                        widgetId,
                        "active",
                        WidgetSizeClass.SMALL,
                        concurrent.updatedAtUtc + 1L,
                        concurrent.updatedAtUtc,
                    ) as WidgetConfigurationSaveResult.Applied
                    WidgetProviderRefreshResult.SUCCESS
                },
            ).finish(
                widgetId,
                expectedHabitId = "future",
                expectedSizeClass = WidgetSizeClass.MEDIUM,
                originalBinding = WidgetConfigurationOriginalBinding(
                    habitId = "future",
                    sizeClass = WidgetSizeClass.MEDIUM,
                    epoch = concurrent.updatedAtUtc,
                ),
                appliedEpoch = concurrent.updatedAtUtc,
            )
            assertEquals(WidgetConfigurationFinalizeResult.STALE, successRaceResult)
            val successRace = (gateway.readBindings() as WidgetBindingsResult.Success)
                .bindings.single { it.platformWidgetId == widgetId }
            assertEquals("active", successRace.habitId)
            assertEquals(WidgetSizeClass.SMALL, successRace.sizeClass)
            assertTrue(successRace.updatedAtUtc > concurrent.updatedAtUtc)

            val scheduledDebts = mutableListOf<WidgetConfigurationRollbackDebt>()
            val failingRollbackGateway = WidgetDatabaseGateway(targetContext) { operation, _ ->
                if (operation == "rollback_delete_widget_binding") {
                    throw IllegalStateException("injected rollback failure")
                }
            }
            val rollbackFailure = WidgetConfigurationSaveFinalizer(
                gateway = failingRollbackGateway,
                ownsWidget = { true },
                refresh = { WidgetProviderRefreshResult.TERMINAL },
                scheduleRollback = {
                    scheduledDebts += it
                    throw IllegalStateException("injected scheduler failure after capture")
                },
            ).finish(
                widgetId,
                expectedHabitId = "active",
                expectedSizeClass = WidgetSizeClass.SMALL,
                originalBinding = null,
                appliedEpoch = successRace.updatedAtUtc,
            )
            assertEquals(
                WidgetConfigurationFinalizeResult.CLEANUP_PENDING,
                rollbackFailure,
            )
            assertEquals(successRace.updatedAtUtc, scheduledDebts.single().expectedAppliedEpoch)
        }
    }

    fun testPersistentRollbackDebtBlocksCancelAndBackUntilResolved() {
        installConfigurationFixture()
        withBoundSingleWidget { _, widgetId ->
            val debt = WidgetConfigurationRollbackDebt(
                platformWidgetId = widgetId,
                expectedAppliedEpoch = 501L,
                originalBinding = null,
                requestedNowUtc = 502L,
            )
            val scheduled = mutableListOf<WidgetConfigurationRollbackDebt>()
            val scheduler = WidgetConfigurationRollbackRetryScheduler(
                targetContext,
                scheduleAlarmOverride = { scheduled += it },
            )
            assertTrue(scheduler.persistAndSchedule(debt))
            assertEquals(listOf(debt), scheduled)
            assertTrue(WidgetConfigurationRollbackRetryScheduler(targetContext).isPending(widgetId))

            val activity = startConfigureActivity(widgetId)
            awaitText(
                activity,
                R.id.dailygram_widget_configure_status,
                "正在恢复上次配置，请稍候",
            )
            click(activity.findViewById(R.id.dailygram_widget_configure_cancel))
            assertFalse(activity.isFinishing)
            instrumentation.runOnMainSync { activity.onBackPressed() }
            assertFalse(activity.isFinishing)

            assertTrue(scheduler.complete(debt))
            awaitText(activity, R.id.dailygram_widget_configure_status, "选择一个习惯")
            click(activity.findViewById(R.id.dailygram_widget_configure_cancel))
            awaitFinishing(activity)
        }
    }

    fun testRollbackDebtUsesClosedIdentityAndCappedBackoffWithoutDroppingDebt() {
        val scheduled = mutableListOf<WidgetConfigurationRollbackDebt>()
        val scheduler = WidgetConfigurationRollbackRetryScheduler(
            targetContext,
            scheduleAlarmOverride = { scheduled += it },
        )
        val oldDebt = WidgetConfigurationRollbackDebt(
            platformWidgetId = 91,
            expectedAppliedEpoch = 601L,
            originalBinding = WidgetConfigurationOriginalBinding(
                "active",
                WidgetSizeClass.SMALL,
                500L,
            ),
            requestedNowUtc = 602L,
        )
        assertTrue(scheduler.persistAndSchedule(oldDebt))
        val oldDelivery = scheduler.intentFor(oldDebt)
        repeat(10) {
            val current = checkNotNull(scheduler.pendingDebt(oldDebt.platformWidgetId))
            assertTrue(scheduler.prearmNext(current))
        }
        assertEquals(
            WidgetConfigurationRollbackRetryScheduler.MAX_BACKOFF_INDEX,
            scheduler.pendingDebt(oldDebt.platformWidgetId)?.attempt,
        )
        assertEquals(1_800_000L, WidgetConfigurationRollbackRetryScheduler.RETRY_DELAYS_MILLIS.last())
        assertTrue(scheduler.isPending(oldDebt.platformWidgetId))

        val newDebt = oldDebt.copy(
            expectedAppliedEpoch = 701L,
            requestedNowUtc = 702L,
            attempt = 0,
        )
        assertTrue(scheduler.persistAndSchedule(newDebt))
        assertNull(scheduler.parse(oldDelivery))
        assertFalse(scheduler.complete(oldDebt))
        assertEquals(newDebt.digest, scheduler.pendingDebt(newDebt.platformWidgetId)?.digest)
        assertNull(WidgetConfigurationRollbackDebtStore(targetContext).advance(oldDebt))
        assertEquals(newDebt.digest, scheduler.pendingDebt(newDebt.platformWidgetId)?.digest)

        val malformed = Intent(scheduler.intentFor(newDebt)).putExtra("route", "/private")
        assertNull(scheduler.parse(malformed))
        assertTrue(scheduler.complete(newDebt))
        assertFalse(scheduler.isPending(newDebt.platformWidgetId))

        assertTrue(scheduler.persistAndSchedule(newDebt))
        targetContext.getSharedPreferences(
            WidgetConfigurationRollbackDebtStore.PREFERENCES_NAME,
            android.content.Context.MODE_PRIVATE,
        ).edit().putInt("${newDebt.platformWidgetId}:version", 2).commit()
        assertNull(scheduler.pendingDebt(newDebt.platformWidgetId))
        clearRollbackDebts()
        assertTrue(scheduler.persistAndSchedule(newDebt))
        targetContext.getSharedPreferences(
            WidgetConfigurationRollbackDebtStore.PREFERENCES_NAME,
            android.content.Context.MODE_PRIVATE,
        ).edit().putString("${newDebt.platformWidgetId}:digest", "0".repeat(64)).commit()
        assertNull(scheduler.pendingDebt(newDebt.platformWidgetId))
        clearRollbackDebts()
    }

    fun testRollbackRetryPrearmsBeforeWorkAndClearsOnlyResolvedDebt() {
        val debt = WidgetConfigurationRollbackDebt(
            platformWidgetId = 92,
            expectedAppliedEpoch = 801L,
            originalBinding = null,
            requestedNowUtc = 802L,
        )
        val failedEvents = mutableListOf<String>()
        WidgetConfigurationRollbackRetryReceiver.dispatch(
            debt = debt,
            execute = { it.run() },
            prearm = {
                failedEvents += "prearm"
                true
            },
            rollback = {
                failedEvents += "rollback"
                throw IllegalStateException("busy")
            },
            complete = { failedEvents += "complete" },
            refresh = { failedEvents += "refresh" },
            finish = { failedEvents += "finish" },
        )
        assertEquals(listOf("prearm", "rollback", "finish"), failedEvents)

        listOf<(WidgetConfigurationRollbackDebt) -> Boolean>(
            { false },
            { throw IllegalStateException("alarm unavailable") },
        ).forEach { unavailablePrearm ->
            var rollbackCalls = 0
            var finishes = 0
            WidgetConfigurationRollbackRetryReceiver.dispatch(
                debt = debt,
                execute = { it.run() },
                prearm = unavailablePrearm,
                rollback = {
                    rollbackCalls++
                    WidgetConfigurationRollbackResult.Stale
                },
                complete = { error("unarmed debt must not complete") },
                refresh = { error("unarmed debt must not refresh") },
                finish = { finishes++ },
            )
            assertEquals(0, rollbackCalls)
            assertEquals(1, finishes)
        }

        val resolvedEvents = mutableListOf<String>()
        WidgetConfigurationRollbackRetryReceiver.dispatch(
            debt = debt,
            execute = { it.run() },
            prearm = {
                resolvedEvents += "prearm"
                true
            },
            rollback = {
                resolvedEvents += "rollback"
                WidgetConfigurationRollbackResult.Stale
            },
            complete = { resolvedEvents += "complete" },
            refresh = { resolvedEvents += "refresh" },
            finish = { resolvedEvents += "finish" },
        )
        assertEquals(
            listOf("prearm", "rollback", "complete", "refresh", "finish"),
            resolvedEvents,
        )
    }

    fun testMissingFutureAndCorruptDatabaseRenderClosedNonSavingStates() {
        val cases = listOf(
            null to "请先打开 DailyGram",
            "future_schema.sqlite" to "打开应用完成升级",
            "corrupt" to "暂时无法读取",
        )
        cases.forEach { (fixture, expected) ->
            deleteDatabaseAndSidecars()
            when (fixture) {
                null -> Unit
                "corrupt" -> {
                    databaseFile.parentFile?.mkdirs()
                    databaseFile.writeBytes("corrupt-widget-config".toByteArray())
                }
                else -> installFixture(fixture)
            }
            withBoundSingleWidget { _, widgetId ->
                val before = databaseFile.takeIf(File::isFile)?.readBytes()
                val activity = startConfigureActivity(widgetId)
                awaitText(activity, R.id.dailygram_widget_configure_status, expected)
                assertFalse(activity.findViewById<Button>(R.id.dailygram_widget_configure_save).isEnabled)
                click(activity.findViewById(R.id.dailygram_widget_configure_cancel))
                awaitFinishing(activity)
                if (before != null) assertTrue(before.contentEquals(databaseFile.readBytes()))
            }
        }
    }

    fun testDatabaseBusyRendersClosedNonSavingStateInConfigureActivity() {
        installConfigurationFixture()
        SingleHabitWidgetConfigureActivity.configurationReaderOverrideForTests = {
            WidgetConfigurationResult.Unavailable(
                WidgetProjectionUnavailableReason.DATABASE_BUSY,
            )
        }
        try {
            withBoundSingleWidget { _, widgetId ->
                val activity = startConfigureActivity(widgetId)
                awaitText(
                    activity,
                    R.id.dailygram_widget_configure_status,
                    "数据库忙，请稍后重试",
                )
                assertTrue(radioButtons(activity).isEmpty())
                assertFalse(
                    activity.findViewById<Button>(R.id.dailygram_widget_configure_save).isEnabled,
                )
                click(activity.findViewById(R.id.dailygram_widget_configure_cancel))
                awaitFinishing(activity)
            }
        } finally {
            SingleHabitWidgetConfigureActivity.configurationReaderOverrideForTests = null
        }
    }

    fun testConfigureLayoutRemainsReadableAtTwoXFontNarrowWidthAndDarkTheme() {
        val configuration = Configuration(targetContext.resources.configuration).apply {
            fontScale = 2.0f
            screenWidthDp = 240
            uiMode = (uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or
                Configuration.UI_MODE_NIGHT_YES
        }
        val context = targetContext.createConfigurationContext(configuration)
        val root = LayoutInflater.from(context).inflate(
            R.layout.dailygram_widget_configure,
            null,
            false,
        )
        val habits = root.findViewById<RadioGroup>(R.id.dailygram_widget_configure_habits)
        listOf("每天阅读并记录一段很长很长的学习笔记", "晚间散步").forEach { name ->
            val row = LayoutInflater.from(context).inflate(
                R.layout.dailygram_widget_configure_row,
                habits,
                false,
            ) as RadioButton
            row.id = View.generateViewId()
            row.text = name
            row.contentDescription = context.getString(
                R.string.dailygram_widget_configure_habit_description,
                name,
            )
            habits.addView(row)
        }
        val width = 240.dp
        root.measure(
            View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED),
        )
        root.layout(0, 0, root.measuredWidth, root.measuredHeight)

        assertEquals(width, root.measuredWidth)
        val status = root.findViewById<TextView>(R.id.dailygram_widget_configure_status)
        assertFalse(status.text.isBlank())
        assertEquals(View.ACCESSIBILITY_LIVE_REGION_POLITE, status.accessibilityLiveRegion)
        (0 until habits.childCount).map { habits.getChildAt(it) as RadioButton }.forEach { row ->
            assertTrue(row.minimumHeight >= 56.dp)
            assertTrue(row.measuredWidth <= habits.measuredWidth)
            assertTrue(row.text.isNotBlank())
            assertTrue(row.contentDescription.toString().contains(row.text.toString()))
            assertTrue(row.isClickable)
        }
        listOf(
            root.findViewById<Button>(R.id.dailygram_widget_configure_cancel),
            root.findViewById<Button>(R.id.dailygram_widget_configure_save),
        ).forEach { button ->
            assertTrue(button.minimumHeight >= 48.dp)
            assertFalse(button.text.isBlank())
        }
        assertFalse(
            targetContext.getColor(R.color.dailygram_widget_background) ==
                context.getColor(R.color.dailygram_widget_background),
        )
    }

    private fun configureIntent(widgetId: Int) = Intent(
        AppWidgetManager.ACTION_APPWIDGET_CONFIGURE,
    ).apply {
        component = ComponentName(targetContext, SingleHabitWidgetConfigureActivity::class.java)
        putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId)
    }

    private fun startConfigureActivity(widgetId: Int): SingleHabitWidgetConfigureActivity =
        instrumentation.startActivitySync(configureIntent(widgetId).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            as SingleHabitWidgetConfigureActivity

    private fun awaitText(
        activity: Activity,
        id: Int,
        expected: String,
        timeoutMillis: Long = 5_000L,
    ) {
        val deadline = SystemClock.elapsedRealtime() + timeoutMillis
        while (SystemClock.elapsedRealtime() < deadline) {
            var actual = ""
            instrumentation.runOnMainSync {
                actual = activity.findViewById<TextView>(id).text.toString()
            }
            if (actual == expected) return
            SystemClock.sleep(20L)
        }
        assertEquals(expected, activity.findViewById<TextView>(id).text.toString())
    }

    private fun awaitFinishing(activity: Activity) {
        val deadline = SystemClock.elapsedRealtime() + 5_000L
        while (SystemClock.elapsedRealtime() < deadline && !activity.isFinishing) {
            SystemClock.sleep(20L)
        }
        assertTrue(activity.isFinishing)
    }

    private fun radioButtons(activity: Activity): List<RadioButton> {
        val root = activity.findViewById<ViewGroup>(R.id.dailygram_widget_configure_habits)
        return (0 until root.childCount).map { root.getChildAt(it) as RadioButton }
    }

    private fun click(view: View) {
        instrumentation.runOnMainSync { view.performClick() }
        instrumentation.waitForIdleSync()
    }

    private fun withBoundSingleWidget(block: (AppWidgetManager, Int) -> Unit) {
        val manager = AppWidgetManager.getInstance(targetContext)
        val host = AppWidgetHost(targetContext, 0xD620)
        instrumentation.withAppWidgetBindPermissionCompat {
            val widgetId = host.allocateAppWidgetId()
            try {
                assertTrue(
                    manager.bindAppWidgetIdIfAllowed(
                        widgetId,
                        ComponentName(targetContext, SingleHabitWidgetProvider::class.java),
                    ),
                )
                block(manager, widgetId)
            } finally {
                runCatching { host.deleteAppWidgetId(widgetId) }
                runCatching { host.deleteHost() }
            }
        }
    }

    private fun installConfigurationFixture() {
        installFixture("schema_v3.sqlite")
        SQLiteDatabase.openDatabase(databaseFile.path, null, SQLiteDatabase.OPEN_READWRITE).use {
            it.execSQL("DELETE FROM widget_bindings")
            it.execSQL("DELETE FROM habit_reminder_times")
            it.execSQL("DELETE FROM habit_reminder_configs")
            it.execSQL("DELETE FROM habit_pauses")
            it.execSQL("DELETE FROM habit_records")
            it.execSQL("DELETE FROM habit_schedule_versions")
            it.execSQL("DELETE FROM habits")
            insertHabit(it, "active", "当前习惯", 0, "active", "2026-01-01")
            insertHabit(it, "future", "未来习惯", 1, "active", "2099-12-31")
            insertHabit(it, "archived", "已归档习惯", 2, "archived", "2026-01-01")
        }
    }

    private fun insertHabit(
        database: SQLiteDatabase,
        id: String,
        name: String,
        order: Int,
        status: String,
        startsOn: String,
    ) {
        database.execSQL(
            "INSERT INTO habits " +
                "(id,name,record_type,unit,target_value_milli,widget_step_milli,color_token," +
                "sort_order,status,starts_on,created_at_utc,updated_at_utc) " +
                "VALUES (?,?, 'boolean','次',1000,1000,'green',?,?,?,?,?)",
            arrayOf<Any?>(
                id,
                name,
                order,
                status,
                startsOn,
                1_786_406_400_000L,
                1_786_406_400_000L,
            ),
        )
    }

    private fun installFixture(name: String) {
        databaseFile.parentFile?.mkdirs()
        targetContext.assets.open(name).use { input ->
            databaseFile.outputStream().use(input::copyTo)
        }
    }

    private fun deleteDatabaseAndSidecars() {
        listOf(databaseFile, File(databaseFile.path + "-wal"), File(databaseFile.path + "-shm"))
            .forEach { it.delete() }
    }

    private fun clearBindingEpochs() {
        assertTrue(
            targetContext.getSharedPreferences(
                WidgetBindingEpochStore.PREFERENCES_NAME,
                android.content.Context.MODE_PRIVATE,
            ).edit().clear().commit(),
        )
    }

    private fun clearRollbackDebts() {
        targetContext.getSharedPreferences(
            WidgetConfigurationRollbackDebtStore.PREFERENCES_NAME,
            android.content.Context.MODE_PRIVATE,
        ).edit().clear().commit()
    }

    private val Int.dp: Int
        get() = (this * targetContext.resources.displayMetrics.density).toInt()
}
