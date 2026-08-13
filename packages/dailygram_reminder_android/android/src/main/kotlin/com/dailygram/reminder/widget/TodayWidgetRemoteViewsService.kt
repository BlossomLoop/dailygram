package com.dailygram.reminder.widget

import android.appwidget.AppWidgetManager
import android.content.Intent
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import com.dailygram.reminder.R
import java.nio.charset.StandardCharsets
import java.security.MessageDigest
import java.util.concurrent.atomic.AtomicReference

class TodayWidgetRemoteViewsService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory {
        val platformWidgetId = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, -1)
        val valid = platformWidgetId > 0 &&
            intent.dataString == "dailygram://widget-collection/$platformWidgetId"
        return TodayWidgetCollectionFactory(
            context = applicationContext,
            platformWidgetId = platformWidgetId.coerceAtLeast(1),
            projectionReader = if (valid) {
                {
                    WidgetTodayProjectionCache.getOrLoad(applicationContext, platformWidgetId)
                }
            } else {
                { WidgetProjectionResult.NeedsConfiguration }
            },
        )
    }
}

internal class TodayWidgetCollectionFactory(
    context: android.content.Context,
    private val platformWidgetId: Int,
    private val ownsWidget: () -> Boolean = {
        TodayWidgetProvider.ownsWidgetId(
            context.applicationContext,
            AppWidgetManager.getInstance(context.applicationContext),
            platformWidgetId,
        )
    },
    private val projectionReader: () -> WidgetProjectionResult = {
        WidgetTodayProjectionCache.getOrLoad(context.applicationContext, platformWidgetId)
    },
    private val itemIdHasher: (String) -> Long = ::stableCollectionItemId,
) : RemoteViewsService.RemoteViewsFactory {
    private val applicationContext = context.applicationContext
    private val snapshot = AtomicReference(CollectionSnapshot.EMPTY)

    init {
        require(platformWidgetId > 0)
    }

    override fun onCreate() = Unit

    override fun onDataSetChanged() {
        if (!runCatching(ownsWidget).getOrDefault(false)) {
            snapshot.set(CollectionSnapshot.EMPTY)
            return
        }
        val result = runCatching(projectionReader).getOrNull() ?: return
        when (result) {
            is WidgetProjectionResult.Today -> {
                val items = result.projection.items
                    .take(WidgetSizeClass.LARGE.itemCapacity)
                    .toList()
                val previous = snapshot.get()
                snapshot.set(
                    CollectionSnapshot(
                        businessDate = result.projection.businessDate,
                        items = items,
                        itemIds = resolveCollectionItemIds(
                            items.map { it.habitId },
                            previous.itemIds,
                            itemIdHasher,
                        ),
                    ),
                )
            }
            WidgetProjectionResult.NeedsConfiguration,
            is WidgetProjectionResult.SingleHabit -> snapshot.set(CollectionSnapshot.EMPTY)
            is WidgetProjectionResult.Unavailable -> Unit
        }
    }

    override fun onDestroy() {
        snapshot.set(CollectionSnapshot.EMPTY)
    }

    override fun getCount(): Int = snapshot.get().items.size

    override fun getViewAt(position: Int): RemoteViews? {
        val current = snapshot.get()
        val item = current.items.getOrNull(position) ?: return null
        return WidgetRemoteViewsFactory.collectionRow(
            context = applicationContext,
            platformWidgetId = platformWidgetId,
            businessDate = current.businessDate,
            item = item,
        )
    }

    override fun getLoadingView(): RemoteViews =
        RemoteViews(applicationContext.packageName, R.layout.dailygram_widget_today_row).apply {
            setTextViewText(R.id.dailygram_widget_habit_name, "正在刷新")
            setTextViewText(R.id.dailygram_widget_value, "")
            setViewVisibility(R.id.dailygram_widget_action, android.view.View.GONE)
            setContentDescription(R.id.dailygram_widget_row_root, "DailyGram 列表正在刷新")
        }

    override fun getViewTypeCount(): Int = 1

    override fun getItemId(position: Int): Long {
        val current = snapshot.get()
        return current.items.getOrNull(position)?.habitId
            ?.let { current.itemIds[it] }
            ?: 0L
    }

    override fun hasStableIds(): Boolean = true

    private data class CollectionSnapshot(
        val businessDate: String,
        val items: List<WidgetTodayItem>,
        val itemIds: Map<String, Long>,
    ) {
        companion object {
            val EMPTY = CollectionSnapshot("1970-01-01", emptyList(), emptyMap())
        }
    }
}

private fun resolveCollectionItemIds(
    identities: List<String>,
    previous: Map<String, Long>,
    hasher: (String) -> Long,
): Map<String, Long> {
    val currentIdentities = identities.toSet()
    val resolved = previous.filterKeys { it in currentIdentities }.toMutableMap()
    val used = resolved.values.toMutableSet()
    identities.distinct().filterNot(resolved::containsKey).sorted().forEach { identity ->
        var candidate = normalizeCollectionItemId(hasher(identity))
        while (!used.add(candidate)) {
            candidate = if (candidate == Long.MAX_VALUE) 1L else candidate + 1L
        }
        resolved[identity] = candidate
    }
    return resolved.toMap()
}

private fun normalizeCollectionItemId(value: Long): Long {
    val positive = value and Long.MAX_VALUE
    return if (positive == 0L) 1L else positive
}

internal fun stableCollectionItemId(habitId: String): Long {
    require(habitId.isNotBlank())
    val digest = MessageDigest.getInstance("SHA-256")
        .digest(habitId.toByteArray(StandardCharsets.UTF_8))
    var value = 0L
    for (index in 0 until Long.SIZE_BYTES) {
        value = (value shl 8) or (digest[index].toLong() and 0xffL)
    }
    return normalizeCollectionItemId(value)
}
