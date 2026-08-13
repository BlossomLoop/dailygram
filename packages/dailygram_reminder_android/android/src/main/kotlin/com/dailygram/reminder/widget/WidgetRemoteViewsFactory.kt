package com.dailygram.reminder.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import com.dailygram.reminder.R
import java.math.BigDecimal
import java.math.RoundingMode
import java.util.UUID

internal enum class WidgetRenderStatus {
    LOADING,
    ERROR,
    UPGRADE,
    RECONFIGURE,
}

internal data class WidgetStatusRenderSpec(
    val message: String,
    val contentDescription: String,
)

internal data class WidgetActionRenderSpec(
    val recordAction: WidgetRecordAction,
    val operandMilli: Long,
    val label: String,
    val contentDescription: String,
)

internal data class WidgetRowRenderSpec(
    val habitId: String,
    val name: String,
    val valueText: String,
    val completed: Boolean,
    val contentDescription: String,
    val action: WidgetActionRenderSpec,
)

internal data class WidgetTodayRenderSpec(
    val completedText: String,
    val rows: List<WidgetRowRenderSpec>,
    val emptyText: String?,
    val overflowText: String?,
    val hasRecordAction: Boolean,
    val usesCollection: Boolean,
)

internal object WidgetRenderingPolicy {
    fun today(
        projection: WidgetTodayProjection,
        sizeClass: WidgetSizeClass,
    ): WidgetTodayRenderSpec {
        val limit = sizeClass.itemCapacity
        val rows = projection.items.take(limit).map(::row)
        val hiddenFromItems = (projection.items.size - rows.size).coerceAtLeast(0).toLong()
        val hidden = Math.addExact(projection.overflowCount, hiddenFromItems)
        return WidgetTodayRenderSpec(
            completedText = "${projection.completed} / ${projection.total}",
            rows = rows,
            emptyText = if (projection.total == 0L) "今天没有待记录习惯" else null,
            overflowText = if (limit > 0 && hidden > 0L) "还有 $hidden 项" else null,
            hasRecordAction = limit > 0 && rows.isNotEmpty(),
            usesCollection = sizeClass == WidgetSizeClass.LARGE,
        )
    }

    fun row(item: WidgetTodayItem): WidgetRowRenderSpec {
        val valueText = when (item.recordType) {
            WidgetRecordType.BOOLEAN -> if (item.isComplete) "已完成" else "未完成"
            WidgetRecordType.COUNT,
            WidgetRecordType.NUMBER -> {
                "${formatMilli(item.valueMilli)} / ${formatMilli(item.targetValueMilli)}"
            }
            WidgetRecordType.DURATION -> {
                "${formatMinutes(item.valueMilli)} / ${formatMinutes(item.targetValueMilli)} 分钟"
            }
        }
        val action = action(item)
        val completion = if (item.isComplete) "已完成" else "未完成"
        return WidgetRowRenderSpec(
            habitId = item.habitId,
            name = item.name,
            valueText = valueText,
            completed = item.isComplete,
            contentDescription = "${item.name}，$valueText，$completion",
            action = action,
        )
    }

    fun status(status: WidgetRenderStatus): WidgetStatusRenderSpec = when (status) {
        WidgetRenderStatus.LOADING -> WidgetStatusRenderSpec(
            message = "正在刷新",
            contentDescription = "DailyGram 小组件正在刷新",
        )
        WidgetRenderStatus.ERROR -> WidgetStatusRenderSpec(
            message = "暂时无法读取",
            contentDescription = "DailyGram 小组件暂时无法读取，稍后重试",
        )
        WidgetRenderStatus.UPGRADE -> WidgetStatusRenderSpec(
            message = "打开应用完成升级",
            contentDescription = "DailyGram 数据版本需要升级，请打开应用",
        )
        WidgetRenderStatus.RECONFIGURE -> WidgetStatusRenderSpec(
            message = "请重新配置",
            contentDescription = "DailyGram 单习惯小组件需要重新配置",
        )
    }

    private fun action(item: WidgetTodayItem): WidgetActionRenderSpec = when (item.recordType) {
        WidgetRecordType.BOOLEAN -> {
            val label = if (item.isComplete) "撤销" else "完成"
            val actionDescription = if (item.isComplete) "标记未完成" else "标记完成"
            WidgetActionRenderSpec(
                recordAction = WidgetRecordAction.TOGGLE,
                operandMilli = 1_000L,
                label = label,
                contentDescription = "记录 ${item.name}：$actionDescription",
            )
        }
        WidgetRecordType.COUNT -> WidgetActionRenderSpec(
            recordAction = WidgetRecordAction.INCREMENT,
            operandMilli = 1_000L,
            label = "+1",
            contentDescription = "记录 ${item.name}：增加 1 次",
        )
        WidgetRecordType.NUMBER -> {
            val amount = formatMilli(item.stepMilli)
            WidgetActionRenderSpec(
                recordAction = WidgetRecordAction.INCREMENT,
                operandMilli = item.stepMilli,
                label = "+$amount",
                contentDescription = "记录 ${item.name}：增加 $amount",
            )
        }
        WidgetRecordType.DURATION -> {
            val minutes = formatMinutes(item.stepMilli)
            WidgetActionRenderSpec(
                recordAction = WidgetRecordAction.INCREMENT,
                operandMilli = item.stepMilli,
                label = "+$minutes 分钟",
                contentDescription = "记录 ${item.name}：增加 $minutes 分钟",
            )
        }
    }

    private fun formatMilli(value: Long): String = BigDecimal.valueOf(value, 3)
        .stripTrailingZeros()
        .toPlainString()

    private fun formatMinutes(value: Long): String = BigDecimal.valueOf(value)
        .divide(BigDecimal.valueOf(60_000L), 3, RoundingMode.HALF_UP)
        .stripTrailingZeros()
        .toPlainString()
}

internal object WidgetRemoteViewsFactory {
    fun today(
        context: Context,
        platformWidgetId: Int,
        sizeClass: WidgetSizeClass,
        projection: WidgetTodayProjection,
        compact: Boolean = false,
        operationIdFactory: () -> String = { UUID.randomUUID().toString() },
        launchIdFactory: () -> String = { UUID.randomUUID().toString() },
    ): RemoteViews {
        require(platformWidgetId > 0)
        val spec = WidgetRenderingPolicy.today(projection, sizeClass)
        if (sizeClass == WidgetSizeClass.SMALL) {
            return RemoteViews(context.packageName, R.layout.dailygram_widget_today_small).apply {
                setTextViewText(R.id.dailygram_widget_count, spec.completedText)
                setContentDescription(
                    R.id.dailygram_widget_root,
                    "DailyGram 今日完成 ${spec.completedText}",
                )
                setOnClickPendingIntent(
                    R.id.dailygram_widget_root,
                    launchPendingIntent(
                        context,
                        WidgetLaunchIdentity(
                            context.packageName,
                            WidgetActionIdentity.TODAY_PROVIDER_CLASS_NAME,
                            platformWidgetId,
                            WidgetLaunchTarget.Today(),
                            launchIdFactory(),
                        ),
                    ),
                )
            }
        }
        return RemoteViews(context.packageName, R.layout.dailygram_widget_today_list).apply {
            setTextViewText(R.id.dailygram_widget_count, spec.completedText)
            setContentDescription(
                R.id.dailygram_widget_root,
                "DailyGram 今日完成 ${spec.completedText}",
            )
            setOnClickPendingIntent(
                R.id.dailygram_widget_root,
                launchPendingIntent(
                    context,
                    WidgetLaunchIdentity(
                        context.packageName,
                        WidgetActionIdentity.TODAY_PROVIDER_CLASS_NAME,
                        platformWidgetId,
                        WidgetLaunchTarget.Today(),
                        launchIdFactory(),
                    ),
                ),
            )
            setViewVisibility(
                R.id.dailygram_widget_overflow,
                if (spec.overflowText == null) View.GONE else View.VISIBLE,
            )
            spec.overflowText?.let {
                setTextViewText(R.id.dailygram_widget_overflow, it)
                setContentDescription(R.id.dailygram_widget_overflow, it)
            }
            setViewVisibility(
                R.id.dailygram_widget_message,
                if (spec.emptyText == null) View.GONE else View.VISIBLE,
            )
            spec.emptyText?.let {
                setTextViewText(R.id.dailygram_widget_message, it)
                setContentDescription(R.id.dailygram_widget_message, it)
            }
            if (sizeClass == WidgetSizeClass.LARGE) {
                setViewVisibility(R.id.dailygram_widget_rows, View.GONE)
                setViewVisibility(R.id.dailygram_widget_collection, View.VISIBLE)
                setRemoteAdapter(
                    R.id.dailygram_widget_collection,
                    collectionServiceIntent(context, platformWidgetId),
                )
                // Android exposes exactly one template per collection view. The mutable base is
                // intentionally data/extras-free; each row supplies the complete strict identity.
                setPendingIntentTemplate(
                    R.id.dailygram_widget_collection,
                    collectionTemplatePendingIntent(
                        context,
                        WidgetCollectionTemplateIdentity(platformWidgetId),
                    ),
                )
            } else {
                setViewVisibility(R.id.dailygram_widget_collection, View.GONE)
                setViewVisibility(R.id.dailygram_widget_rows, View.VISIBLE)
                removeAllViews(R.id.dailygram_widget_rows)
                spec.rows.forEach { row ->
                    addView(
                        R.id.dailygram_widget_rows,
                        row(
                            context = context,
                            providerClassName = WidgetActionIdentity.TODAY_PROVIDER_CLASS_NAME,
                            platformWidgetId = platformWidgetId,
                            businessDate = projection.businessDate,
                            spec = row,
                            collection = false,
                            operationId = operationIdFactory(),
                            compact = compact,
                        ),
                    )
                }
            }
        }
    }

    fun single(
        context: Context,
        platformWidgetId: Int,
        projection: WidgetSingleHabitProjection,
        operationIdFactory: () -> String = { UUID.randomUUID().toString() },
        launchIdFactory: () -> String = { UUID.randomUUID().toString() },
    ): RemoteViews {
        require(platformWidgetId > 0)
        val item = WidgetTodayItem(
            habitId = projection.habitId,
            name = projection.name,
            valueMilli = projection.valueMilli,
            targetValueMilli = projection.targetValueMilli,
            isComplete = projection.isComplete,
            recordType = projection.recordType,
            stepMilli = projection.stepMilli,
        )
        val spec = WidgetRenderingPolicy.row(item)
        val identity = actionIdentity(
            providerClassName = WidgetActionIdentity.SINGLE_PROVIDER_CLASS_NAME,
            platformWidgetId = platformWidgetId,
            businessDate = projection.businessDate,
            row = spec,
            operationId = operationIdFactory(),
        )
        return RemoteViews(context.packageName, R.layout.dailygram_widget_single_habit).apply {
            setTextViewText(R.id.dailygram_widget_habit_name, spec.name)
            setTextViewText(R.id.dailygram_widget_value, spec.valueText)
            setTextViewText(
                R.id.dailygram_widget_week,
                "本周 ${projection.weeklyCompletedDays} / ${projection.weeklyTargetDays} 天",
            )
            setContentDescription(R.id.dailygram_widget_root, spec.contentDescription)
            setOnClickPendingIntent(
                R.id.dailygram_widget_root,
                launchPendingIntent(
                    context,
                    WidgetLaunchIdentity(
                        context.packageName,
                        WidgetActionIdentity.SINGLE_PROVIDER_CLASS_NAME,
                        platformWidgetId,
                        WidgetLaunchTarget.Habit(projection.habitId),
                        launchIdFactory(),
                    ),
                ),
            )
            if (projection.availability == WidgetSingleHabitAvailability.RECORDABLE) {
                setTextViewText(R.id.dailygram_widget_action, spec.action.label)
                setContentDescription(R.id.dailygram_widget_action, spec.action.contentDescription)
                setOnClickPendingIntent(
                    R.id.dailygram_widget_action,
                    recordPendingIntent(context, identity),
                )
            } else {
                val unavailableText = when (projection.availability) {
                    WidgetSingleHabitAvailability.PAUSED -> "今天已暂停"
                    WidgetSingleHabitAvailability.NOT_SCHEDULED -> "今天不执行"
                    WidgetSingleHabitAvailability.RECORDABLE -> error("Unreachable availability.")
                }
                setTextViewText(R.id.dailygram_widget_action, unavailableText)
                setContentDescription(R.id.dailygram_widget_action, unavailableText)
                setOnClickPendingIntent(R.id.dailygram_widget_action, null)
            }
        }
    }

    fun status(
        context: Context,
        platformWidgetId: Int,
        kind: WidgetKind,
        status: WidgetRenderStatus,
    ): RemoteViews {
        require(platformWidgetId > 0)
        val spec = WidgetRenderingPolicy.status(status)
        return RemoteViews(context.packageName, R.layout.dailygram_widget_unavailable).apply {
            setImageViewResource(
                R.id.dailygram_widget_status_icon,
                when (status) {
                    WidgetRenderStatus.LOADING -> android.R.drawable.ic_popup_sync
                    WidgetRenderStatus.ERROR -> android.R.drawable.stat_notify_error
                    WidgetRenderStatus.UPGRADE -> android.R.drawable.stat_sys_download_done
                    WidgetRenderStatus.RECONFIGURE -> android.R.drawable.ic_menu_edit
                },
            )
            setTextViewText(
                R.id.dailygram_widget_title,
                context.getString(
                    if (kind == WidgetKind.TODAY_LIST) {
                        R.string.dailygram_widget_today_title
                    } else {
                        R.string.dailygram_widget_single_title
                    },
                ),
            )
            setTextViewText(R.id.dailygram_widget_message, spec.message)
            setContentDescription(R.id.dailygram_widget_root, spec.contentDescription)
            setContentDescription(R.id.dailygram_widget_status_icon, spec.contentDescription)
            setContentDescription(R.id.dailygram_widget_message, spec.contentDescription)
            if (kind == WidgetKind.SINGLE_HABIT && status == WidgetRenderStatus.RECONFIGURE) {
                setOnClickPendingIntent(
                    R.id.dailygram_widget_root,
                    configurePendingIntent(context, platformWidgetId),
                )
            }
        }
    }

    fun collectionRow(
        context: Context,
        platformWidgetId: Int,
        businessDate: String,
        item: WidgetTodayItem,
        operationId: String = UUID.randomUUID().toString(),
    ): RemoteViews = row(
        context = context,
        providerClassName = WidgetActionIdentity.TODAY_PROVIDER_CLASS_NAME,
        platformWidgetId = platformWidgetId,
        businessDate = businessDate,
        spec = WidgetRenderingPolicy.row(item),
        collection = true,
        operationId = operationId,
        compact = false,
    )

    fun collectionServiceIntent(context: Context, platformWidgetId: Int): Intent {
        require(platformWidgetId > 0)
        return Intent().apply {
            setPackage(context.packageName)
            setClassName(context.packageName, TODAY_REMOTE_VIEWS_SERVICE_CLASS_NAME)
            data = Uri.parse("dailygram://widget-collection/$platformWidgetId")
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, platformWidgetId)
        }
    }

    fun recordPendingIntent(
        context: Context,
        identity: WidgetActionIdentity,
    ): PendingIntent = PendingIntent.getBroadcast(
        context,
        identity.requestCode,
        recordIntent(context, identity),
        identity.pendingIntentFlags,
    )

    fun launchPendingIntent(
        context: Context,
        identity: WidgetLaunchIdentity,
    ): PendingIntent = PendingIntent.getActivity(
        context,
        identity.requestCode,
        WidgetLaunchIntentAdapter.intentFor(context, identity),
        identity.pendingIntentFlags,
    )

    fun configurePendingIntent(context: Context, platformWidgetId: Int): PendingIntent {
        require(platformWidgetId > 0)
        val intent = Intent(AppWidgetManager.ACTION_APPWIDGET_CONFIGURE).apply {
            setPackage(context.packageName)
            component = ComponentName(context, SingleHabitWidgetConfigureActivity::class.java)
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, platformWidgetId)
        }
        return PendingIntent.getActivity(
            context,
            stableRequestCode("dailygram://widget-configure/$platformWidgetId"),
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    fun collectionTemplatePendingIntent(
        context: Context,
        identity: WidgetCollectionTemplateIdentity,
    ): PendingIntent {
        val intent = Intent(identity.actionName).apply {
            setPackage(context.packageName)
            component = ComponentName(context.packageName, identity.receiverClassName)
        }
        check(intent.data == null && intent.extras == null)
        return PendingIntent.getBroadcast(
            context,
            identity.requestCode,
            intent,
            identity.pendingIntentFlags,
        )
    }

    fun collectionFillInIntent(identity: WidgetActionIdentity): Intent = Intent().apply {
        data = Uri.parse(identity.dataUri)
        identity.extraValues.forEach { (key, value) ->
            when (value) {
                is String -> putExtra(key, value)
                is Int -> putExtra(key, value)
                is Long -> putExtra(key, value)
                else -> error("Unsupported widget action identity value.")
            }
        }
    }

    private fun row(
        context: Context,
        providerClassName: String,
        platformWidgetId: Int,
        businessDate: String,
        spec: WidgetRowRenderSpec,
        collection: Boolean,
        operationId: String,
        compact: Boolean,
    ): RemoteViews {
        val identity = actionIdentity(
            providerClassName = providerClassName,
            platformWidgetId = platformWidgetId,
            businessDate = businessDate,
            row = spec,
            operationId = operationId,
        )
        return RemoteViews(context.packageName, R.layout.dailygram_widget_today_row).apply {
            setTextViewText(R.id.dailygram_widget_habit_name, spec.name)
            setTextViewText(R.id.dailygram_widget_value, spec.valueText)
            setTextViewText(R.id.dailygram_widget_action, spec.action.label)
            setContentDescription(R.id.dailygram_widget_row_root, spec.contentDescription)
            setContentDescription(R.id.dailygram_widget_action, spec.action.contentDescription)
            if (compact) {
                setInt(R.id.dailygram_widget_habit_name, "setMaxLines", 1)
                setInt(R.id.dailygram_widget_value, "setMaxLines", 1)
            }
            if (collection) {
                setOnClickFillInIntent(
                    R.id.dailygram_widget_action,
                    collectionFillInIntent(identity),
                )
            } else {
                setOnClickPendingIntent(
                    R.id.dailygram_widget_action,
                    recordPendingIntent(context, identity),
                )
            }
        }
    }

    private fun actionIdentity(
        providerClassName: String,
        platformWidgetId: Int,
        businessDate: String,
        row: WidgetRowRenderSpec,
        operationId: String,
    ) = WidgetActionIdentity(
        providerClassName = providerClassName,
        platformWidgetId = platformWidgetId,
        habitId = row.habitId,
        businessDate = businessDate,
        recordAction = row.action.recordAction,
        operandMilli = row.action.operandMilli,
        operationId = operationId,
    )

    private fun recordIntent(context: Context, identity: WidgetActionIdentity): Intent =
        Intent(identity.actionName).apply {
            setPackage(context.packageName)
            component = ComponentName(context.packageName, identity.receiverClassName)
            data = Uri.parse(identity.dataUri)
            identity.extraValues.forEach { (key, value) ->
                when (value) {
                    is String -> putExtra(key, value)
                    is Int -> putExtra(key, value)
                    is Long -> putExtra(key, value)
                    else -> error("Unsupported widget action identity value.")
                }
            }
        }

    private const val TODAY_REMOTE_VIEWS_SERVICE_CLASS_NAME =
        "com.dailygram.reminder.widget.TodayWidgetRemoteViewsService"
}
