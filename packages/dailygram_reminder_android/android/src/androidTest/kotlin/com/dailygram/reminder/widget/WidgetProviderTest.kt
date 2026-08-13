package com.dailygram.reminder.widget

import android.app.PendingIntent
import android.Manifest
import android.appwidget.AppWidgetHost
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.database.sqlite.SQLiteDatabaseLockedException
import android.os.Bundle
import android.os.Looper
import android.os.SystemClock
import android.content.res.Configuration
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.ListView
import android.widget.TextView
import android.test.InstrumentationTestCase
import com.dailygram.reminder.R
import com.dailygram.reminder.storage.DatabaseContract
import java.io.File
import java.time.Instant

@Suppress("DEPRECATION")
class WidgetProviderTest : InstrumentationTestCase() {
    private val targetContext get() = instrumentation.targetContext
    private val databaseFile get() = DatabaseContract.databaseFile(targetContext)

    override fun setUp() {
        super.setUp()
        awaitProviderIdle()
        clearBindingEpochs()
        deleteDatabaseAndSidecars()
    }

    override fun tearDown() {
        awaitProviderIdle()
        deleteDatabaseAndSidecars()
        clearBindingEpochs()
        super.tearDown()
    }

    fun testRealTodayRemoteViewsCoverSmallMediumLargeAndChineseAccessibility() {
        val projection = WidgetTodayProjection(
            businessDate = "2026-08-11",
            completed = 1L,
            total = 4L,
            items = listOf(
                item("boolean", "喝水", WidgetRecordType.BOOLEAN),
                item("count", "俯卧撑", WidgetRecordType.COUNT),
                item("number", "体重", WidgetRecordType.NUMBER, stepMilli = 250L),
                item("duration", "阅读", WidgetRecordType.DURATION, stepMilli = 300_000L),
            ),
            overflowCount = 0L,
        )

        val small = applyRemoteViews(
            WidgetRemoteViewsFactory.today(targetContext, 401, WidgetSizeClass.SMALL, projection),
        )
        assertEquals("1 / 4", small.text(R.id.dailygram_widget_count))
        assertNull(small.findViewById(R.id.dailygram_widget_action))
        assertTrue(small.contentDescription.toString().contains("今日完成 1 / 4"))
        assertTrue(small.hasOnClickListeners())

        val medium = applyRemoteViews(
            WidgetRemoteViewsFactory.today(targetContext, 402, WidgetSizeClass.MEDIUM, projection),
        )
        val rows = medium.findViewById<ViewGroup>(R.id.dailygram_widget_rows)
        assertEquals(3, rows.childCount)
        assertEquals("还有 1 项", medium.text(R.id.dailygram_widget_overflow))
        assertEquals("喝水", rows.getChildAt(0).text(R.id.dailygram_widget_habit_name))
        assertEquals("完成", rows.getChildAt(0).text(R.id.dailygram_widget_action))
        assertTrue(
            rows.getChildAt(0).findViewById<View>(R.id.dailygram_widget_action)
                .contentDescription.toString().contains("记录 喝水"),
        )
        assertTrue(medium.hasOnClickListeners())

        val large = applyRemoteViews(
            WidgetRemoteViewsFactory.today(targetContext, 403, WidgetSizeClass.LARGE, projection),
        )
        assertEquals(View.VISIBLE, large.findViewById<ListView>(R.id.dailygram_widget_collection).visibility)
        assertEquals(View.GONE, large.findViewById<View>(R.id.dailygram_widget_rows).visibility)
        val serviceIntent = WidgetRemoteViewsFactory.collectionServiceIntent(targetContext, 403)
        assertEquals(403, serviceIntent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, -1))
        assertEquals("dailygram://widget-collection/403", serviceIntent.dataString)
        assertTrue(large.hasOnClickListeners())
    }

    fun testRealSingleRemoteViewsExposeExactlyOneLegalActionAndClosedStatesHaveNone() {
        val projection = WidgetSingleHabitProjection(
            businessDate = "2026-08-11",
            habitId = "duration",
            name = "阅读",
            valueMilli = 1_800_000L,
            targetValueMilli = 3_600_000L,
            isComplete = false,
            weeklyCompletedDays = 2L,
            weeklyTargetDays = 5L,
            recordType = WidgetRecordType.DURATION,
            stepMilli = 300_000L,
            availability = WidgetSingleHabitAvailability.RECORDABLE,
        )
        val single = applyRemoteViews(
            WidgetRemoteViewsFactory.single(targetContext, 404, projection),
        )
        assertEquals("阅读", single.text(R.id.dailygram_widget_habit_name))
        assertEquals("30 / 60 分钟", single.text(R.id.dailygram_widget_value))
        assertEquals("本周 2 / 5 天", single.text(R.id.dailygram_widget_week))
        val action = single.findViewById<Button>(R.id.dailygram_widget_action)
        assertEquals("+5 分钟", action.text.toString())
        assertTrue(action.hasOnClickListeners())
        assertEquals(2, countViewsWithClickListeners(single))

        listOf(
            WidgetSingleHabitAvailability.PAUSED to "今天已暂停",
            WidgetSingleHabitAvailability.NOT_SCHEDULED to "今天不执行",
        ).forEach { (availability, reason) ->
            val inactive = applyRemoteViews(
                WidgetRemoteViewsFactory.single(
                    targetContext,
                    404,
                    projection.copy(availability = availability),
                ),
            )
            assertEquals(reason, inactive.text(R.id.dailygram_widget_action))
            assertEquals(View.VISIBLE, inactive.findViewById<View>(R.id.dailygram_widget_action).visibility)
            assertEquals(1, countViewsWithClickListeners(inactive))
        }

        WidgetRenderStatus.entries.forEach { status ->
            val unavailable = applyRemoteViews(
                WidgetRemoteViewsFactory.status(
                    targetContext,
                    404,
                    WidgetKind.SINGLE_HABIT,
                    status,
                ),
            )
            assertEquals(
                if (status == WidgetRenderStatus.RECONFIGURE) 1 else 0,
                countViewsWithClickListeners(unavailable),
            )
            assertFalse(unavailable.text(R.id.dailygram_widget_message).isBlank())
            val statusIcon = unavailable.findViewById<ImageView>(R.id.dailygram_widget_status_icon)
            assertEquals(View.VISIBLE, statusIcon.visibility)
            assertNotNull(statusIcon.drawable)
            assertFalse(statusIcon.contentDescription.toString().isBlank())
            assertFalse(unavailable.contentDescription.toString().isBlank())
        }
    }

    fun testNightColorsAndLargeFontCompactLayoutRemainReadable() {
        val night = Configuration(targetContext.resources.configuration).apply {
            uiMode = (uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or
                Configuration.UI_MODE_NIGHT_YES
            fontScale = 2.0f
        }
        val nightContext = targetContext.createConfigurationContext(night)
        assertFalse(
            targetContext.getColor(R.color.dailygram_widget_background) ==
                nightContext.getColor(R.color.dailygram_widget_background),
        )
        val projection = WidgetTodayProjection("2026-08-11", 0, 1, listOf(item("count", "很长的习惯名称用于验证大字体", WidgetRecordType.COUNT)), 0)
        val root = applyRemoteViews(
            WidgetRemoteViewsFactory.today(
                nightContext,
                405,
                WidgetSizeClass.MEDIUM,
                projection,
                compact = true,
            ),
            nightContext,
        )
        val row = root.findViewById<ViewGroup>(R.id.dailygram_widget_rows).getChildAt(0)
        assertEquals(1, row.findViewById<TextView>(R.id.dailygram_widget_habit_name).maxLines)
        assertTrue(row.findViewById<View>(R.id.dailygram_widget_action).minimumHeight >= 48.dp)
    }

    fun testOrdinaryAndCollectionPendingIntentTokensStayBoundedAcrossOneThousandRefreshes() {
        var ordinary: PendingIntent? = null
        repeat(1_000) { refresh ->
            val identity = WidgetActionIdentity(
                providerClassName = WidgetActionIdentity.TODAY_PROVIDER_CLASS_NAME,
                platformWidgetId = 406,
                habitId = "habit",
                businessDate = "2026-08-11",
                recordAction = WidgetRecordAction.INCREMENT,
                operandMilli = 1_000L,
                operationId = "refresh-$refresh",
            )
            val current = WidgetRemoteViewsFactory.recordPendingIntent(targetContext, identity)
            if (ordinary == null) ordinary = current else assertEquals(ordinary, current)
        }
        assertTrue(requireNotNull(ordinary).creatorPackage == targetContext.packageName)

        val templateIdentity = WidgetCollectionTemplateIdentity(406)
        val firstTemplate = WidgetRemoteViewsFactory.collectionTemplatePendingIntent(
            targetContext,
            templateIdentity,
        )
        repeat(1_000) {
            assertEquals(
                firstTemplate,
                WidgetRemoteViewsFactory.collectionTemplatePendingIntent(
                    targetContext,
                    templateIdentity,
                ),
            )
        }
        ordinary?.cancel()
        firstTemplate.cancel()
    }

    fun testCollectionFactoryReadsOncePerChangeKeepsOldSnapshotOnFailureAndUsesStableIds() {
        var reads = 0
        var nextResult: WidgetProjectionResult = WidgetProjectionResult.Today(
            WidgetTodayProjection(
                "2026-08-11",
                0,
                2,
                listOf(
                    item("Aa", "碰撞一", WidgetRecordType.COUNT),
                    item("BB", "碰撞二", WidgetRecordType.COUNT),
                ),
                0,
            ),
        )
        assertEquals("Aa".hashCode(), "BB".hashCode())
        val factory = TodayWidgetCollectionFactory(
            context = targetContext,
            platformWidgetId = 407,
            ownsWidget = { true },
            projectionReader = {
                reads++
                nextResult
            },
        )
        factory.onCreate()
        assertEquals(0, reads)
        assertEquals(0, factory.count)

        factory.onDataSetChanged()
        assertEquals(1, reads)
        assertEquals(2, factory.count)
        val ids = listOf(factory.getItemId(0), factory.getItemId(1))
        assertTrue(ids[0] != ids[1])
        repeat(10) {
            assertEquals(2, factory.count)
            assertEquals(ids[0], factory.getItemId(0))
            val row = applyRemoteViews(requireNotNull(factory.getViewAt(0)))
            assertEquals("碰撞一", row.text(R.id.dailygram_widget_habit_name))
        }
        assertEquals(1, reads)

        nextResult = WidgetProjectionResult.Unavailable(
            WidgetProjectionUnavailableReason.DATABASE_BUSY,
        )
        factory.onDataSetChanged()
        assertEquals(2, reads)
        assertEquals(2, factory.count)
        assertEquals(ids, listOf(factory.getItemId(0), factory.getItemId(1)))

        nextResult = WidgetProjectionResult.Today(
            WidgetTodayProjection(
                "2026-08-11",
                1,
                2,
                listOf(
                    item("Aa", "碰撞一", WidgetRecordType.COUNT).copy(
                        valueMilli = 1_000,
                        isComplete = true,
                    ),
                    item("BB", "碰撞二", WidgetRecordType.COUNT),
                ),
                0,
            ),
        )
        factory.onDataSetChanged()
        assertEquals(3, reads)
        assertEquals(ids, listOf(factory.getItemId(0), factory.getItemId(1)))
        assertTrue(factory.hasStableIds())

        var runtimeReads = 0
        val runtimeFailure = TodayWidgetCollectionFactory(
            context = targetContext,
            platformWidgetId = 407,
            ownsWidget = { true },
            projectionReader = {
                runtimeReads++
                if (runtimeReads == 1) nextResult else error("injected reader failure")
            },
        )
        runtimeFailure.onDataSetChanged()
        val retainedIds = listOf(runtimeFailure.getItemId(0), runtimeFailure.getItemId(1))
        runtimeFailure.onDataSetChanged()
        assertEquals(2, runtimeReads)
        assertEquals(2, runtimeFailure.count)
        assertEquals(retainedIds, listOf(runtimeFailure.getItemId(0), runtimeFailure.getItemId(1)))

        var deniedReads = 0
        val denied = TodayWidgetCollectionFactory(
            context = targetContext,
            platformWidgetId = 407,
            ownsWidget = { false },
            projectionReader = {
                deniedReads++
                nextResult
            },
        )
        denied.onDataSetChanged()
        assertEquals(0, deniedReads)
        assertEquals(0, denied.count)
    }

    fun testCollectionStableIdsResolveInjectedCollisionsAndRemainBoundedToCurrentSnapshot() {
        var items = listOf(
            item("alpha", "甲", WidgetRecordType.COUNT),
            item("beta", "乙", WidgetRecordType.COUNT),
        )
        val factory = TodayWidgetCollectionFactory(
            context = targetContext,
            platformWidgetId = 417,
            ownsWidget = { true },
            projectionReader = {
                WidgetProjectionResult.Today(
                    WidgetTodayProjection("2026-08-11", 0, items.size.toLong(), items, 0),
                )
            },
            itemIdHasher = { 7L },
        )

        factory.onDataSetChanged()
        val alphaId = factory.getItemId(0)
        val betaId = factory.getItemId(1)
        assertTrue(alphaId > 0)
        assertTrue(betaId > 0)
        assertTrue(alphaId != betaId)

        items = listOf(items[1], items[0])
        factory.onDataSetChanged()
        assertEquals(betaId, factory.getItemId(0))
        assertEquals(alphaId, factory.getItemId(1))

        items = listOf(items[0])
        factory.onDataSetChanged()
        assertEquals(betaId, factory.getItemId(0))

        items = listOf(
            items[0],
            item("charlie", "丙", WidgetRecordType.COUNT),
        )
        factory.onDataSetChanged()
        assertEquals(betaId, factory.getItemId(0))
        assertEquals(alphaId, factory.getItemId(1))
    }

    fun testCollectionRowFillInContainsOnlyCompleteOrdinaryIdentityDataAndExtras() {
        val identity = WidgetActionIdentity(
            providerClassName = WidgetActionIdentity.TODAY_PROVIDER_CLASS_NAME,
            platformWidgetId = 408,
            habitId = "habit /汉字",
            businessDate = "2026-08-11",
            recordAction = WidgetRecordAction.INCREMENT,
            operandMilli = 250L,
            operationId = "operation-1",
        )
        val fillIn = WidgetRemoteViewsFactory.collectionFillInIntent(identity)

        assertNull(fillIn.action)
        assertNull(fillIn.`package`)
        assertNull(fillIn.component)
        assertEquals(identity.dataUri, fillIn.dataString)
        assertEquals(WidgetActionIdentity.EXTRA_FIELDS, requireNotNull(fillIn.extras).keySet())
        assertEquals("habit /汉字", fillIn.getStringExtra(WidgetActionIdentity.EXTRA_HABIT_ID))
        assertEquals(250L, fillIn.getLongExtra(WidgetActionIdentity.EXTRA_OPERAND_MILLI, -1L))
        assertEquals("operation-1", fillIn.getStringExtra(WidgetActionIdentity.EXTRA_OPERATION_ID))
    }

    fun testManifestAndRealAppWidgetManagerKeepProviderOwnershipDisjoint() {
        val packageManager = targetContext.packageManager
        val todayComponent = ComponentName(targetContext, TodayWidgetProvider::class.java)
        val singleComponent = ComponentName(targetContext, SingleHabitWidgetProvider::class.java)
        val todayInfo = packageManager.getReceiverInfo(
            todayComponent,
            PackageManager.ComponentInfoFlags.of(PackageManager.GET_META_DATA.toLong()),
        )
        val singleInfo = packageManager.getReceiverInfo(
            singleComponent,
            PackageManager.ComponentInfoFlags.of(PackageManager.GET_META_DATA.toLong()),
        )
        assertTrue(todayInfo.exported)
        assertTrue(singleInfo.exported)
        assertEquals(
            R.xml.dailygram_today_widget_info,
            todayInfo.metaData.getInt(AppWidgetManager.META_DATA_APPWIDGET_PROVIDER),
        )
        assertEquals(
            R.xml.dailygram_single_habit_widget_info,
            singleInfo.metaData.getInt(AppWidgetManager.META_DATA_APPWIDGET_PROVIDER),
        )
        val serviceInfo = packageManager.getServiceInfo(
            ComponentName(targetContext, TodayWidgetRemoteViewsService::class.java),
            PackageManager.ComponentInfoFlags.of(0),
        )
        assertEquals(Manifest.permission.BIND_REMOTEVIEWS, serviceInfo.permission)
        assertFalse(serviceInfo.exported)
        val retryInfo = packageManager.getReceiverInfo(
            ComponentName(targetContext, WidgetBindingCleanupRetryReceiver::class.java),
            PackageManager.ComponentInfoFlags.of(0),
        )
        assertFalse(retryInfo.exported)
        val refreshRetryInfo = packageManager.getReceiverInfo(
            ComponentName(targetContext, WidgetRefreshRetryReceiver::class.java),
            PackageManager.ComponentInfoFlags.of(0),
        )
        assertFalse(refreshRetryInfo.exported)
        val reconcileRetryInfo = packageManager.getReceiverInfo(
            ComponentName(targetContext, WidgetBindingReconcileRetryReceiver::class.java),
            PackageManager.ComponentInfoFlags.of(0),
        )
        assertFalse(reconcileRetryInfo.exported)

        val manager = AppWidgetManager.getInstance(targetContext)
        val host = AppWidgetHost(targetContext, 0xD614)
        instrumentation.uiAutomation.adoptShellPermissionIdentity(Manifest.permission.BIND_APPWIDGET)
        val widgetId = host.allocateAppWidgetId()
        try {
            assertTrue(manager.bindAppWidgetIdIfAllowed(widgetId, todayComponent))
            assertTrue(widgetId in manager.getAppWidgetIds(todayComponent))
            assertFalse(widgetId in manager.getAppWidgetIds(singleComponent))
            assertTrue(TodayWidgetProvider.ownsWidgetId(targetContext, manager, widgetId))
            assertFalse(SingleHabitWidgetProvider.ownsWidgetId(targetContext, manager, widgetId))
        } finally {
            runCatching { host.deleteAppWidgetId(widgetId) }
            runCatching { host.deleteHost() }
            instrumentation.uiAutomation.dropShellPermissionIdentity()
        }
    }

    fun testCleanupRetryIdentityIsStrictAndBusyRetriesAreBounded() {
        val scheduler = WidgetBindingCleanupRetryScheduler(targetContext)
        val identity = WidgetBindingDeleteIdentity(
            409,
            WidgetKind.SINGLE_HABIT,
            NOW_UTC,
        )
        val intent = scheduler.intentFor(identity = identity, retryAttempt = 2)
        val newerIdentity = identity.copy(updatedAtUtc = NOW_UTC + 1)
        val newerIntent = scheduler.intentFor(identity = newerIdentity, retryAttempt = 1)
        assertFalse(intent.dataString == newerIntent.dataString)
        assertEquals(
            newerIdentity,
            requireNotNull(
                WidgetBindingCleanupRetryReceiver.parseIntent(targetContext, newerIntent),
            ).identity,
        )
        assertTrue(scheduler.schedule(identity, 1))
        assertTrue(scheduler.schedule(newerIdentity, 1))
        assertTrue(scheduler.isPending(identity))
        assertTrue(scheduler.isPending(newerIdentity))
        scheduler.cancel(identity)
        assertFalse(scheduler.isPending(identity))
        assertTrue(scheduler.isPending(newerIdentity))
        scheduler.cancel(newerIdentity)
        assertEquals(
            WidgetBindingCleanupRetryRequest(409, WidgetKind.SINGLE_HABIT, NOW_UTC, 2),
            WidgetBindingCleanupRetryReceiver.parseIntent(targetContext, intent),
        )
        val invalid = listOf(
            Intent(intent).setAction("unknown"),
            Intent(intent).setPackage("other.package"),
            Intent(intent).setComponent(ComponentName(targetContext, TodayWidgetProvider::class.java)),
            Intent(intent).setData(android.net.Uri.parse(intent.dataString + "/drift")),
            Intent(intent).putExtra("unknown", 1),
            Intent(intent).putExtra(WidgetBindingCleanupRetryScheduler.EXTRA_WIDGET_ID, 0),
            Intent(intent).putExtra(WidgetBindingCleanupRetryScheduler.EXTRA_EXPECTED_KIND, "unknown"),
            Intent(intent).putExtra(WidgetBindingCleanupRetryScheduler.EXTRA_EXPECTED_UPDATED_AT, -1L),
            Intent(intent).putExtra(WidgetBindingCleanupRetryScheduler.EXTRA_RETRY_ATTEMPT, 4),
        )
        invalid.forEachIndexed { index, candidate ->
            assertNull(
                "invalid cleanup identity $index",
                WidgetBindingCleanupRetryReceiver.parseIntent(targetContext, candidate),
            )
        }

        val scheduled = mutableListOf<Int>()
        var cancelled = 0
        var finished = 0
        WidgetBindingCleanupRetryReceiver.dispatch(
            request = WidgetBindingCleanupRetryRequest(
                409,
                WidgetKind.SINGLE_HABIT,
                NOW_UTC,
                2,
            ),
            execute = { it.run() },
            delete = { WidgetBindingCleanupDeleteResult.DATABASE_BUSY },
            schedule = { scheduledIdentity, attempt ->
                assertEquals(identity, scheduledIdentity)
                scheduled += attempt
                true
            },
            cancel = { cancelled++ },
            finish = { finished++ },
        )
        assertEquals(listOf(3), scheduled)
        assertEquals(0, cancelled)
        assertEquals(1, finished)

        WidgetBindingCleanupRetryReceiver.dispatch(
            request = WidgetBindingCleanupRetryRequest(
                409,
                WidgetKind.SINGLE_HABIT,
                NOW_UTC,
                3,
            ),
            execute = { it.run() },
            delete = { WidgetBindingCleanupDeleteResult.DATABASE_BUSY },
            schedule = { _, _ -> fail("attempt 4 must not be scheduled"); false },
            cancel = { cancelled++ },
            finish = { finished++ },
        )
        assertEquals(1, cancelled)
        assertEquals(2, finished)
    }

    fun testBusyDeleteThenSameProviderReuseCannotInheritOrLoseTheNewBinding() {
        installProviderFixture()
        withBoundWidget(SingleHabitWidgetProvider::class.java) { manager, widgetId ->
            val gateway = WidgetDatabaseGateway(targetContext)
            gateway.upsertBinding(
                widgetId,
                WidgetKind.SINGLE_HABIT,
                "fixture-habit",
                WidgetSizeClass.MEDIUM,
                NOW_UTC,
            )
            val oldIdentity = WidgetBindingDeleteIdentity(
                widgetId,
                WidgetKind.SINGLE_HABIT,
                (gateway.readBindings() as WidgetBindingsResult.Success)
                    .bindings.single().updatedAtUtc,
            )
            val scheduled = mutableListOf<WidgetBindingDeleteIdentity>()
            val busyGateway = WidgetDatabaseGateway(targetContext) { operation, _ ->
                if (operation == "delete_widget_binding") {
                    throw SQLiteDatabaseLockedException("injected cleanup busy")
                }
            }
            WidgetProviderCoordinator.deleteBinding(
                busyGateway,
                oldIdentity,
            ) { identity, attempt ->
                assertEquals(1, attempt)
                scheduled += identity
            }
            assertEquals(listOf(oldIdentity), scheduled)

            val renderedMessages = mutableListOf<String>()
            val reuseResult = WidgetProviderCoordinator.refresh(
                targetContext,
                manager,
                widgetId,
                WidgetKind.SINGLE_HABIT,
                mediumOptions(),
                gateway,
                NOW_UTC + 1,
                "UTC",
                updateWidget = { _, views ->
                    renderedMessages += applyRemoteViews(views)
                        .text(R.id.dailygram_widget_message)
                },
                notifyCollection = {},
                scheduleCleanup = { _, _ -> },
                isCleanupPending = { it == oldIdentity },
            )
            assertEquals(WidgetProviderRefreshResult.SUCCESS, reuseResult)
            assertEquals(listOf("请重新配置"), renderedMessages)
            val remainingAfterCleanup =
                (gateway.readBindings() as WidgetBindingsResult.Success).bindings
            assertTrue("remaining bindings: $remainingAfterCleanup", remainingAfterCleanup.isEmpty())

            gateway.upsertBinding(
                widgetId,
                WidgetKind.SINGLE_HABIT,
                "fixture-habit",
                WidgetSizeClass.MEDIUM,
                NOW_UTC + 2,
            )
            assertEquals(WidgetBindingMutationResult.NOT_FOUND, gateway.deleteBinding(oldIdentity))
            val current = (gateway.readBindings() as WidgetBindingsResult.Success).bindings.single()
            assertEquals(NOW_UTC + 3, current.updatedAtUtc)
        }
    }

    fun testParsedOldCleanupCannotDeleteOrCancelSameMillisecondRebuild() {
        installProviderFixture()
        withBoundWidget(SingleHabitWidgetProvider::class.java) { _, widgetId ->
            val gateway = WidgetDatabaseGateway(targetContext)
            gateway.upsertBinding(
                widgetId,
                WidgetKind.SINGLE_HABIT,
                "fixture-habit",
                WidgetSizeClass.MEDIUM,
                NOW_UTC,
            )
            val initial = (gateway.readBindings() as WidgetBindingsResult.Success).bindings.single()
            val identity = WidgetBindingDeleteIdentity(
                initial.platformWidgetId,
                initial.kind,
                initial.updatedAtUtc,
            )
            val scheduler = WidgetBindingCleanupRetryScheduler(targetContext)
            assertTrue(scheduler.schedule(identity, 1))
            val parsedRequest = requireNotNull(
                WidgetBindingCleanupRetryReceiver.parseIntent(
                    targetContext,
                    scheduler.intentFor(identity, 1),
                ),
            )
            var blockedDelivery: Runnable? = null
            var finished = 0
            WidgetBindingCleanupRetryReceiver.dispatch(
                request = parsedRequest,
                execute = { blockedDelivery = it },
                delete = {
                    assertEquals(
                        WidgetBindingMutationResult.NOT_FOUND,
                        gateway.deleteBinding(identity),
                    )
                    WidgetBindingCleanupDeleteResult.DELETED
                },
                schedule = { _, _ -> fail("terminal old delivery must not reschedule"); false },
                cancel = { scheduler.cancel(identity) },
                finish = { finished++ },
            )
            assertNotNull(blockedDelivery)
            assertEquals(WidgetBindingMutationResult.APPLIED, gateway.deleteBinding(identity))

            gateway.upsertBinding(
                widgetId,
                WidgetKind.SINGLE_HABIT,
                "fixture-habit",
                WidgetSizeClass.MEDIUM,
                NOW_UTC,
            )
            val rebuilt = (gateway.readBindings() as WidgetBindingsResult.Success).bindings.single()
            val rebuiltIdentity = WidgetBindingDeleteIdentity(
                rebuilt.platformWidgetId,
                rebuilt.kind,
                rebuilt.updatedAtUtc,
            )
            assertTrue(rebuilt.updatedAtUtc > identity.updatedAtUtc)
            assertTrue(scheduler.schedule(rebuiltIdentity, 1))
            assertTrue(scheduler.isPending(identity))
            assertTrue(scheduler.isPending(rebuiltIdentity))

            requireNotNull(blockedDelivery).run()
            assertFalse(scheduler.isPending(identity))
            assertTrue(scheduler.isPending(rebuiltIdentity))
            assertEquals(1, finished)
            assertEquals(
                rebuiltIdentity,
                (gateway.readBindings() as WidgetBindingsResult.Success).bindings.single().let {
                    WidgetBindingDeleteIdentity(it.platformWidgetId, it.kind, it.updatedAtUtc)
                },
            )
            scheduler.cancel(rebuiltIdentity)
        }
    }

    fun testReconcileRetryIsStrictBoundedAndReadBusyNeverSchedulesAnUnscopedDelete() {
        val scheduler = WidgetBindingReconcileRetryScheduler(targetContext)
        val intent = scheduler.intentFor(2)
        assertEquals(
            WidgetBindingReconcileRetryRequest(2),
            WidgetBindingReconcileRetryReceiver.parseIntent(targetContext, intent),
        )
        listOf(
            Intent(intent).setAction("unknown"),
            Intent(intent).setPackage("other.package"),
            Intent(intent).setComponent(ComponentName(targetContext, TodayWidgetProvider::class.java)),
            Intent(intent).setData(android.net.Uri.parse(intent.dataString + "/drift")),
            Intent(intent).putExtra("unknown", 1),
            Intent(intent).putExtra(WidgetBindingReconcileRetryScheduler.EXTRA_RETRY_ATTEMPT, 4),
        ).forEachIndexed { index, candidate ->
            assertNull(
                "invalid reconcile retry identity $index",
                WidgetBindingReconcileRetryReceiver.parseIntent(targetContext, candidate),
            )
        }

        val scheduled = mutableListOf<Int>()
        var cancelled = 0
        var finished = 0
        WidgetBindingReconcileRetryReceiver.dispatch(
            request = WidgetBindingReconcileRetryRequest(2),
            execute = { it.run() },
            reconcile = { WidgetBindingReconcileResult.DATABASE_BUSY },
            schedule = { attempt -> scheduled += attempt; true },
            cancel = { cancelled++ },
            finish = { finished++ },
        )
        assertEquals(listOf(3), scheduled)
        assertEquals(0, cancelled)
        assertEquals(1, finished)

        WidgetBindingReconcileRetryReceiver.dispatch(
            request = WidgetBindingReconcileRetryRequest(3),
            execute = { it.run() },
            reconcile = { WidgetBindingReconcileResult.DATABASE_BUSY },
            schedule = { fail("attempt 4 must not be scheduled"); false },
            cancel = { cancelled++ },
            finish = { finished++ },
        )
        assertEquals(1, cancelled)
        assertEquals(2, finished)

        installProviderFixture()
        val busyGateway = WidgetDatabaseGateway(targetContext) { operation, _ ->
            if (operation == "read_widget_bindings") {
                throw SQLiteDatabaseLockedException("injected reconcile busy")
            }
        }
        var unscopedDeletes = 0
        val result = WidgetProviderCoordinator.reconcile(
            targetContext,
            AppWidgetManager.getInstance(targetContext),
            busyGateway,
        ) { _, _ -> unscopedDeletes++ }
        assertEquals(WidgetBindingReconcileResult.DATABASE_BUSY, result)
        assertEquals(0, unscopedDeletes)
    }

    fun testCoordinatorUsesRealOwnershipAutoBindsTodayReconcilesStaleAndNotifiesLarge() {
        installProviderFixture()
        withBoundWidget(TodayWidgetProvider::class.java) { manager, widgetId ->
            val gateway = WidgetDatabaseGateway(targetContext)
            gateway.upsertBinding(
                9_999,
                WidgetKind.TODAY_LIST,
                null,
                WidgetSizeClass.SMALL,
                NOW_UTC,
            )
            val events = mutableListOf<String>()
            val options = Bundle().apply {
                putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 300)
                putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 220)
            }

            val result = WidgetProviderCoordinator.refresh(
                context = targetContext,
                appWidgetManager = manager,
                platformWidgetId = widgetId,
                expectedKind = WidgetKind.TODAY_LIST,
                options = options,
                gateway = gateway,
                nowUtcMillis = NOW_UTC,
                timezoneId = "UTC",
                updateWidget = { id, _ -> events += "update:$id" },
                notifyCollection = { id -> events += "notify:$id" },
                scheduleCleanup = { id, _ -> events += "cleanup:$id" },
            )

            val bindingsResult = gateway.readBindings()
            assertEquals(WidgetProviderRefreshResult.SUCCESS, result)
            assertTrue(bindingsResult.toString(), bindingsResult is WidgetBindingsResult.Success)
            val bindings = (bindingsResult as WidgetBindingsResult.Success).bindings
            assertEquals(
                WidgetBindingSnapshot(
                    widgetId,
                    WidgetKind.TODAY_LIST,
                    null,
                    WidgetSizeClass.LARGE,
                    bindings.single().updatedAtUtc,
                ),
                bindings.single(),
            )
            assertEquals(listOf("update:$widgetId", "notify:$widgetId"), events)
            assertFalse(bindings.any { it.platformWidgetId == 9_999 })
        }
    }

    fun testRealDeletionRemovesBindingAndCancelsPendingGlobalRefreshRetry() {
        installProviderFixture()
        var deletedWidgetId = 0
        withBoundWidget(TodayWidgetProvider::class.java) { _, widgetId ->
            deletedWidgetId = widgetId
            val bindings = (WidgetDatabaseGateway(targetContext).readBindings()
                as WidgetBindingsResult.Success).bindings
            assertTrue(bindings.any { it.platformWidgetId == widgetId })
            assertTrue(WidgetRefreshRetryScheduler(targetContext).schedule(1))
        }
        assertTrue(
            (WidgetDatabaseGateway(targetContext).readBindings() as WidgetBindingsResult.Success)
                .bindings.none { it.platformWidgetId == deletedWidgetId },
        )
        assertNull(
            PendingIntent.getBroadcast(
                targetContext,
                WidgetRefreshRetryScheduler.REQUEST_CODE,
                WidgetRefreshRetryScheduler(targetContext).intentFor(1),
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
            ),
        )
    }

    fun testCoordinatorSingleMissingReconfiguresAndCrossProviderBindingIsNeverRendered() {
        installProviderFixture()
        withBoundWidget(SingleHabitWidgetProvider::class.java) { manager, widgetId ->
            val gateway = WidgetDatabaseGateway(targetContext)
            val renderedMessages = mutableListOf<String>()
            val result = WidgetProviderCoordinator.refresh(
                context = targetContext,
                appWidgetManager = manager,
                platformWidgetId = widgetId,
                expectedKind = WidgetKind.SINGLE_HABIT,
                options = mediumOptions(),
                gateway = gateway,
                nowUtcMillis = NOW_UTC,
                timezoneId = "UTC",
                updateWidget = { _, views ->
                    renderedMessages += applyRemoteViews(views).text(R.id.dailygram_widget_message)
                },
                notifyCollection = { fail("single must not notify collection") },
                scheduleCleanup = { _, _ -> },
            )
            assertEquals(WidgetProviderRefreshResult.SUCCESS, result)
            assertEquals(listOf("请重新配置"), renderedMessages)
            assertTrue((gateway.readBindings() as WidgetBindingsResult.Success).bindings.isEmpty())
        }

        withBoundWidget(TodayWidgetProvider::class.java) { manager, widgetId ->
            val gateway = WidgetDatabaseGateway(targetContext)
            gateway.upsertBinding(
                widgetId,
                WidgetKind.SINGLE_HABIT,
                "fixture-habit",
                WidgetSizeClass.MEDIUM,
                NOW_UTC,
            )
            var updates = 0
            val result = WidgetProviderCoordinator.refresh(
                targetContext,
                manager,
                widgetId,
                WidgetKind.TODAY_LIST,
                mediumOptions(),
                gateway,
                NOW_UTC,
                "UTC",
                updateWidget = { _, _ -> updates++ },
                notifyCollection = {},
                scheduleCleanup = { _, _ -> },
            )
            val binding = (gateway.readBindings() as WidgetBindingsResult.Success).bindings.single()
            assertEquals(WidgetProviderRefreshResult.SUCCESS, result)
            assertEquals(WidgetKind.TODAY_LIST, binding.kind)
            assertNull(binding.habitId)
            assertEquals(1, updates)
        }
    }

    fun testCoordinatorBusyKeepsOldViewWhileFutureAndCorruptRenderClosedStatesWithoutWrites() {
        installProviderFixture()
        withBoundWidget(TodayWidgetProvider::class.java) { manager, widgetId ->
            val busyGateway = WidgetDatabaseGateway(targetContext) { operation, _ ->
                if (operation == "read_widget_bindings") {
                    throw SQLiteDatabaseLockedException("injected provider busy")
                }
            }
            var updates = 0
            val result = WidgetProviderCoordinator.refresh(
                targetContext,
                manager,
                widgetId,
                WidgetKind.TODAY_LIST,
                mediumOptions(),
                busyGateway,
                NOW_UTC,
                "UTC",
                updateWidget = { _, _ -> updates++ },
                notifyCollection = {},
                scheduleCleanup = { _, _ -> },
            )
            assertEquals(WidgetProviderRefreshResult.DATABASE_BUSY, result)
            assertEquals(0, updates)
        }

        listOf(
            "future_schema.sqlite" to "打开应用完成升级",
            "corrupt" to "暂时无法读取",
        ).forEach { (fixture, expectedMessage) ->
            deleteDatabaseAndSidecars()
            if (fixture == "corrupt") {
                databaseFile.parentFile?.mkdirs()
                databaseFile.writeBytes("corrupt-main-database".toByteArray())
            } else {
                installFixture(fixture)
            }
            withBoundWidget(TodayWidgetProvider::class.java) { manager, widgetId ->
                val before = databaseFile.readBytes()
                var rendered = ""
                WidgetProviderCoordinator.refresh(
                    targetContext,
                    manager,
                    widgetId,
                    WidgetKind.TODAY_LIST,
                    mediumOptions(),
                    WidgetDatabaseGateway(targetContext),
                    NOW_UTC,
                    "UTC",
                    updateWidget = { _, views ->
                        rendered = applyRemoteViews(views).text(R.id.dailygram_widget_message)
                    },
                    notifyCollection = {},
                    scheduleCleanup = { _, _ -> },
                )
                assertEquals(expectedMessage, rendered)
                assertTrue(before.contentEquals(databaseFile.readBytes()))
            }
        }
    }

    fun testAsyncDispatchRunsOffMainAndFinishesExactlyOnceOnSuccessAndRejection() {
        var ranOnMain = true
        var finishes = 0
        WidgetProviderAsync.dispatch(
            execute = { task -> Thread(task, "provider-test").apply { start(); join() } },
            work = { ranOnMain = Looper.myLooper() == Looper.getMainLooper() },
            rejected = { fail("success must not reject") },
            finish = { finishes++ },
        )
        assertFalse(ranOnMain)
        assertEquals(1, finishes)

        var rejections = 0
        WidgetProviderAsync.dispatch(
            execute = { throw java.util.concurrent.RejectedExecutionException("full") },
            work = { fail("rejected work must not run") },
            rejected = { rejections++ },
            finish = { finishes++ },
        )
        assertEquals(1, rejections)
        assertEquals(2, finishes)
    }

    private fun applyRemoteViews(
        remoteViews: android.widget.RemoteViews,
        context: android.content.Context = targetContext,
    ): View {
        var root: View? = null
        instrumentation.runOnMainSync {
            root = remoteViews.apply(context, FrameLayout(context))
        }
        return requireNotNull(root)
    }

    private fun View.text(id: Int): String = findViewById<TextView>(id).text.toString()

    private fun countViewsWithClickListeners(root: View): Int {
        var count = if (root.hasOnClickListeners()) 1 else 0
        if (root is ViewGroup) {
            for (index in 0 until root.childCount) {
                count += countViewsWithClickListeners(root.getChildAt(index))
            }
        }
        return count
    }

    private val Int.dp: Int
        get() = (this * targetContext.resources.displayMetrics.density).toInt()

    private fun item(
        id: String,
        name: String,
        type: WidgetRecordType,
        stepMilli: Long = 1_000L,
    ) = WidgetTodayItem(id, name, 0, if (type == WidgetRecordType.DURATION) 3_600_000 else 1_000, false, type, stepMilli)

    private fun mediumOptions() = Bundle().apply {
        putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 220)
        putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 120)
    }

    private fun installFixture(assetName: String) {
        databaseFile.parentFile?.mkdirs()
        targetContext.assets.open(assetName).use { input ->
            databaseFile.outputStream().use(input::copyTo)
        }
    }

    private fun installProviderFixture() {
        installFixture("schema_v3.sqlite")
        assertEquals(
            WidgetBindingMutationResult.APPLIED,
            WidgetDatabaseGateway(targetContext).deleteBinding(
                WidgetBindingDeleteIdentity(
                    1,
                    WidgetKind.SINGLE_HABIT,
                    1_767_225_600_000L,
                ),
            ),
        )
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

    private fun withBoundWidget(
        providerClass: Class<*>,
        block: (AppWidgetManager, Int) -> Unit,
    ) {
        val manager = AppWidgetManager.getInstance(targetContext)
        val host = AppWidgetHost(targetContext, 0xD615 + providerClass.name.hashCode())
        instrumentation.uiAutomation.adoptShellPermissionIdentity(Manifest.permission.BIND_APPWIDGET)
        val widgetId = host.allocateAppWidgetId()
        try {
            assertTrue(
                manager.bindAppWidgetIdIfAllowed(
                    widgetId,
                    ComponentName(targetContext.packageName, providerClass.name),
                ),
            )
            awaitProviderIdle()
            block(manager, widgetId)
        } finally {
            runCatching { host.deleteAppWidgetId(widgetId) }
            runCatching { host.deleteHost() }
            awaitProviderIdle()
            instrumentation.uiAutomation.dropShellPermissionIdentity()
        }
    }

    private fun awaitProviderIdle() {
        val deadline = SystemClock.elapsedRealtime() + 5_000L
        var idleSince = SystemClock.elapsedRealtime()
        while (SystemClock.elapsedRealtime() < deadline) {
            if (WidgetProviderAsync.executor.activeCount == 0 &&
                WidgetRefreshCoordinator.EXECUTOR.activeCount == 0
            ) {
                if (SystemClock.elapsedRealtime() - idleSince >= 200L) return
            } else {
                idleSince = SystemClock.elapsedRealtime()
            }
            SystemClock.sleep(10L)
        }
        assertEquals("provider executor did not become idle", 0, WidgetProviderAsync.executor.activeCount)
        assertEquals(
            "global refresh executor did not become idle",
            0,
            WidgetRefreshCoordinator.EXECUTOR.activeCount,
        )
    }

    private companion object {
        val NOW_UTC: Long = Instant.parse("2026-08-11T12:00:00Z").toEpochMilli()
    }
}
