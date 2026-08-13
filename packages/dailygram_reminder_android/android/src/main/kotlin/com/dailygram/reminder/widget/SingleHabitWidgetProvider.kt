package com.dailygram.reminder.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.os.Bundle

class SingleHabitWidgetProvider : AppWidgetProvider() {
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
            ComponentName(context, SingleHabitWidgetProvider::class.java),
        )
    }
}
