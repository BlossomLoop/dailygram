package com.dailygram.reminder.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.os.Bundle
import android.widget.RemoteViews
import com.dailygram.reminder.storage.ReminderDatabaseErrorCode
import com.dailygram.reminder.storage.ReminderDatabaseException
import java.time.ZoneId
import java.util.concurrent.SynchronousQueue
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit

class TodayWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val applicationContext = context.applicationContext
        val rollbackScheduler = WidgetConfigurationRollbackRetryScheduler(applicationContext)
        appWidgetIds.forEach(rollbackScheduler::ensureScheduled)
        requestRefresh(applicationContext)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        val applicationContext = context.applicationContext
        WidgetConfigurationRollbackRetryScheduler(applicationContext)
            .ensureScheduled(appWidgetId)
        requestRefresh(applicationContext)
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        requestRefresh(context.applicationContext)
    }

    override fun onDisabled(context: Context) {
        requestRefresh(context.applicationContext)
    }

    override fun onEnabled(context: Context) {
        requestRefresh(context.applicationContext)
    }

    private fun requestRefresh(context: Context) {
        val pendingResult = goAsync()
        WidgetRefreshCoordinator.request(context, finish = pendingResult::finish)
    }

    companion object {
        internal fun ownsWidgetId(
            context: Context,
            appWidgetManager: AppWidgetManager,
            platformWidgetId: Int,
        ): Boolean = platformWidgetId > 0 && platformWidgetId in appWidgetManager.getAppWidgetIds(
            ComponentName(context, TodayWidgetProvider::class.java),
        )
    }
}

internal object WidgetProviderAsync {
    val executor = ThreadPoolExecutor(
        2,
        2,
        0L,
        TimeUnit.MILLISECONDS,
        SynchronousQueue(),
        { task -> Thread(task, "dailygram-widget-provider").apply { isDaemon = true } },
        ThreadPoolExecutor.AbortPolicy(),
    )

    fun dispatch(
        execute: (Runnable) -> Unit,
        work: () -> Unit,
        rejected: () -> Unit,
        finish: () -> Unit,
    ) {
        try {
            execute {
                try {
                    work()
                } finally {
                    finish()
                }
            }
        } catch (_: RuntimeException) {
            try {
                rejected()
            } finally {
                finish()
            }
        }
    }
}

internal enum class WidgetProviderRefreshResult {
    SUCCESS,
    DATABASE_BUSY,
    TERMINAL,
}

internal enum class WidgetBindingReconcileResult {
    SUCCESS,
    DATABASE_BUSY,
    TERMINAL,
}

internal object WidgetProviderCoordinator {
    fun refresh(
        context: Context,
        appWidgetManager: AppWidgetManager,
        platformWidgetId: Int,
        expectedKind: WidgetKind,
        options: Bundle,
        gateway: WidgetDatabaseGateway,
        nowUtcMillis: Long = System.currentTimeMillis(),
        timezoneId: String = ZoneId.systemDefault().id,
        updateWidget: (Int, RemoteViews) -> Unit,
        notifyCollection: (Int) -> Unit,
        scheduleCleanup: (WidgetBindingDeleteIdentity, Int) -> Unit,
        isCleanupPending: (WidgetBindingDeleteIdentity) -> Boolean = { false },
    ): WidgetProviderRefreshResult {
        if (!owns(context, appWidgetManager, platformWidgetId, expectedKind)) {
            return WidgetProviderRefreshResult.TERMINAL
        }
        val bindingsResult = gateway.readBindings()
        if (bindingsResult is WidgetBindingsResult.Failure) {
            return renderReadFailure(
                context,
                appWidgetManager,
                platformWidgetId,
                expectedKind,
                bindingsResult.reason,
                updateWidget,
            )
        }
        bindingsResult as WidgetBindingsResult.Success
        val liveBindings = reconcileFromSnapshot(
            context,
            appWidgetManager,
            gateway,
            bindingsResult.bindings,
            scheduleCleanup,
        )
        if (!owns(context, appWidgetManager, platformWidgetId, expectedKind)) {
            return WidgetProviderRefreshResult.TERMINAL
        }

        val minWidth = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
        val minHeight = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0)
        val sizeClass = WidgetSizeClassifier.classify(minWidth, minHeight)
        var existing = liveBindings.singleOrNull { it.platformWidgetId == platformWidgetId }
        if (existing != null) {
            val identity = existing.deleteIdentity()
            if (isCleanupPending(identity)) {
                deleteBinding(gateway, identity, scheduleCleanup)
                existing = null
            }
        }
        if (expectedKind == WidgetKind.SINGLE_HABIT && existing == null) {
            updateIfOwned(
                context,
                appWidgetManager,
                platformWidgetId,
                expectedKind,
                WidgetRemoteViewsFactory.status(
                    context,
                    platformWidgetId,
                    WidgetKind.SINGLE_HABIT,
                    WidgetRenderStatus.RECONFIGURE,
                ),
                updateWidget,
            )
            return WidgetProviderRefreshResult.SUCCESS
        }

        try {
            when (expectedKind) {
                WidgetKind.TODAY_LIST -> if (existing == null ||
                    existing.kind != WidgetKind.TODAY_LIST || existing.sizeClass != sizeClass
                ) {
                    if (!owns(context, appWidgetManager, platformWidgetId, expectedKind)) {
                        return WidgetProviderRefreshResult.TERMINAL
                    }
                    gateway.upsertBinding(
                        platformWidgetId,
                        WidgetKind.TODAY_LIST,
                        null,
                        sizeClass,
                        nowUtcMillis,
                    )
                }
                WidgetKind.SINGLE_HABIT -> {
                    if (existing?.kind != WidgetKind.SINGLE_HABIT) {
                        return WidgetProviderRefreshResult.TERMINAL
                    }
                    if (existing.sizeClass != sizeClass) {
                        if (!owns(context, appWidgetManager, platformWidgetId, expectedKind)) {
                            return WidgetProviderRefreshResult.TERMINAL
                        }
                        gateway.upsertBinding(
                            platformWidgetId,
                            WidgetKind.SINGLE_HABIT,
                            existing.habitId,
                            sizeClass,
                            nowUtcMillis,
                        )
                    }
                }
            }
        } catch (error: ReminderDatabaseException) {
            return renderReadFailure(
                context,
                appWidgetManager,
                platformWidgetId,
                expectedKind,
                error.toWidgetReason(),
                updateWidget,
            )
        } catch (_: RuntimeException) {
            return renderReadFailure(
                context,
                appWidgetManager,
                platformWidgetId,
                expectedKind,
                WidgetProjectionUnavailableReason.ERROR,
                updateWidget,
            )
        }

        if (!owns(context, appWidgetManager, platformWidgetId, expectedKind)) {
            return WidgetProviderRefreshResult.TERMINAL
        }
        return when (val result = gateway.readProjection(platformWidgetId, nowUtcMillis, timezoneId)) {
            is WidgetProjectionResult.Today -> {
                if (expectedKind != WidgetKind.TODAY_LIST) {
                    return WidgetProviderRefreshResult.TERMINAL
                }
                val views = WidgetRemoteViewsFactory.today(
                    context,
                    platformWidgetId,
                    sizeClass,
                    result.projection,
                    compact = WidgetSizeClassifier.isCompact(
                        context.resources.configuration.fontScale,
                        minHeight,
                    ),
                )
                if (!owns(context, appWidgetManager, platformWidgetId, expectedKind)) {
                    return WidgetProviderRefreshResult.TERMINAL
                }
                updateWidget(platformWidgetId, views)
                if (sizeClass == WidgetSizeClass.LARGE) notifyCollection(platformWidgetId)
                WidgetProviderRefreshResult.SUCCESS
            }
            is WidgetProjectionResult.SingleHabit -> {
                if (expectedKind != WidgetKind.SINGLE_HABIT) {
                    return WidgetProviderRefreshResult.TERMINAL
                }
                updateIfOwned(
                    context,
                    appWidgetManager,
                    platformWidgetId,
                    expectedKind,
                    WidgetRemoteViewsFactory.single(context, platformWidgetId, result.projection),
                    updateWidget,
                )
                WidgetProviderRefreshResult.SUCCESS
            }
            WidgetProjectionResult.NeedsConfiguration -> {
                val status = if (expectedKind == WidgetKind.SINGLE_HABIT) {
                    WidgetRenderStatus.RECONFIGURE
                } else {
                    WidgetRenderStatus.ERROR
                }
                updateIfOwned(
                    context,
                    appWidgetManager,
                    platformWidgetId,
                    expectedKind,
                    WidgetRemoteViewsFactory.status(
                        context,
                        platformWidgetId,
                        expectedKind,
                        status,
                    ),
                    updateWidget,
                )
                WidgetProviderRefreshResult.SUCCESS
            }
            is WidgetProjectionResult.Unavailable -> renderReadFailure(
                context,
                appWidgetManager,
                platformWidgetId,
                expectedKind,
                result.reason,
                updateWidget,
            )
        }
    }

    fun reconcile(
        context: Context,
        appWidgetManager: AppWidgetManager,
        gateway: WidgetDatabaseGateway,
        scheduleCleanup: (WidgetBindingDeleteIdentity, Int) -> Unit,
    ): WidgetBindingReconcileResult = when (val result = gateway.readBindings()) {
        is WidgetBindingsResult.Success -> {
            reconcileFromSnapshot(
                context,
                appWidgetManager,
                gateway,
                result.bindings,
                scheduleCleanup,
            )
            WidgetBindingReconcileResult.SUCCESS
        }
        is WidgetBindingsResult.Failure -> if (
            result.reason == WidgetProjectionUnavailableReason.DATABASE_BUSY
        ) {
            WidgetBindingReconcileResult.DATABASE_BUSY
        } else {
            WidgetBindingReconcileResult.TERMINAL
        }
    }

    fun deleteBinding(
        gateway: WidgetDatabaseGateway,
        identity: WidgetBindingDeleteIdentity,
        scheduleCleanup: (WidgetBindingDeleteIdentity, Int) -> Unit,
    ) {
        try {
            gateway.deleteBinding(identity)
        } catch (error: ReminderDatabaseException) {
            if (error.code == ReminderDatabaseErrorCode.DATABASE_BUSY) {
                scheduleCleanup(identity, 1)
            }
        } catch (_: RuntimeException) {
            Unit
        }
    }

    fun deleteBindingIfUnowned(
        context: Context,
        appWidgetManager: AppWidgetManager,
        gateway: WidgetDatabaseGateway,
        platformWidgetId: Int,
        expectedKind: WidgetKind,
        scheduleCleanup: (WidgetBindingDeleteIdentity, Int) -> Unit,
    ): WidgetBindingReconcileResult {
        if (platformWidgetId <= 0 || owns(
                context,
                appWidgetManager,
                platformWidgetId,
                expectedKind,
            )
        ) {
            return WidgetBindingReconcileResult.SUCCESS
        }
        val result = gateway.readBindings()
        if (result is WidgetBindingsResult.Failure) {
            return if (result.reason == WidgetProjectionUnavailableReason.DATABASE_BUSY) {
                WidgetBindingReconcileResult.DATABASE_BUSY
            } else {
                WidgetBindingReconcileResult.TERMINAL
            }
        }
        result as WidgetBindingsResult.Success
        val binding = result.bindings.singleOrNull {
            it.platformWidgetId == platformWidgetId && it.kind == expectedKind
        } ?: return WidgetBindingReconcileResult.SUCCESS
        if (owns(context, appWidgetManager, platformWidgetId, expectedKind)) {
            return WidgetBindingReconcileResult.SUCCESS
        }
        deleteBinding(gateway, binding.deleteIdentity(), scheduleCleanup)
        return WidgetBindingReconcileResult.SUCCESS
    }

    private fun reconcileFromSnapshot(
        context: Context,
        appWidgetManager: AppWidgetManager,
        gateway: WidgetDatabaseGateway,
        bindings: List<WidgetBindingSnapshot>,
        scheduleCleanup: (WidgetBindingDeleteIdentity, Int) -> Unit,
    ): List<WidgetBindingSnapshot> {
        val todayIds = appWidgetManager.getAppWidgetIds(
            ComponentName(context, TodayWidgetProvider::class.java),
        ).toSet()
        val singleIds = appWidgetManager.getAppWidgetIds(
            ComponentName(context, SingleHabitWidgetProvider::class.java),
        ).toSet()
        val retained = ArrayList<WidgetBindingSnapshot>(bindings.size)
        bindings.forEach { binding ->
            val valid = when (binding.kind) {
                WidgetKind.TODAY_LIST -> binding.platformWidgetId in todayIds &&
                    binding.platformWidgetId !in singleIds
                WidgetKind.SINGLE_HABIT -> binding.platformWidgetId in singleIds &&
                    binding.platformWidgetId !in todayIds
            }
            if (valid) {
                retained += binding
            } else {
                deleteBinding(gateway, binding.deleteIdentity(), scheduleCleanup)
            }
        }
        return retained.toList()
    }

    private fun WidgetBindingSnapshot.deleteIdentity() = WidgetBindingDeleteIdentity(
        platformWidgetId,
        kind,
        updatedAtUtc,
    )

    private fun renderReadFailure(
        context: Context,
        appWidgetManager: AppWidgetManager,
        platformWidgetId: Int,
        kind: WidgetKind,
        reason: WidgetProjectionUnavailableReason,
        updateWidget: (Int, RemoteViews) -> Unit,
    ): WidgetProviderRefreshResult {
        if (reason == WidgetProjectionUnavailableReason.DATABASE_BUSY) {
            return WidgetProviderRefreshResult.DATABASE_BUSY
        }
        val status = if (reason == WidgetProjectionUnavailableReason.UPGRADE_REQUIRED) {
            WidgetRenderStatus.UPGRADE
        } else {
            WidgetRenderStatus.ERROR
        }
        updateIfOwned(
            context,
            appWidgetManager,
            platformWidgetId,
            kind,
            WidgetRemoteViewsFactory.status(context, platformWidgetId, kind, status),
            updateWidget,
        )
        return WidgetProviderRefreshResult.TERMINAL
    }

    private fun updateIfOwned(
        context: Context,
        appWidgetManager: AppWidgetManager,
        platformWidgetId: Int,
        kind: WidgetKind,
        views: RemoteViews,
        updateWidget: (Int, RemoteViews) -> Unit,
    ) {
        if (owns(context, appWidgetManager, platformWidgetId, kind)) {
            updateWidget(platformWidgetId, views)
        }
    }

    private fun owns(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        kind: WidgetKind,
    ): Boolean = when (kind) {
        WidgetKind.TODAY_LIST -> TodayWidgetProvider.ownsWidgetId(context, manager, id)
        WidgetKind.SINGLE_HABIT -> SingleHabitWidgetProvider.ownsWidgetId(context, manager, id)
    }
}
