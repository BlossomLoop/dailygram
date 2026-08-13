package com.dailygram.reminder.widget

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri

internal object WidgetLaunchIntentAdapter {
    fun intentFor(context: Context, identity: WidgetLaunchIdentity): Intent =
        Intent(identity.actionName).apply {
            setPackage(identity.packageName)
            component = ComponentName(identity.packageName, identity.activityClassName)
            data = Uri.parse(identity.dataUri)
            flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            identity.extraValues.forEach { (key, value) ->
                when (value) {
                    is Int -> putExtra(key, value)
                    is String -> putExtra(key, value)
                    else -> error("Unsupported widget launch identity field.")
                }
            }
        }

    fun candidate(intent: Intent): WidgetLaunchCandidate {
        val extras = intent.extras
        return WidgetLaunchCandidate(
            action = intent.action,
            packageName = intent.`package`,
            componentClassName = intent.component?.className,
            uriScheme = intent.data?.scheme,
            uriAuthority = intent.data?.authority,
            uriPathSegments = intent.data?.pathSegments.orEmpty(),
            extras = extras?.keySet()?.associateWith { key -> extras.get(key) }.orEmpty(),
            categories = intent.categories.orEmpty(),
            hasClipData = intent.clipData != null,
            hasSelector = intent.selector != null,
            intentType = intent.type,
        )
    }
}

internal class WidgetLaunchOwnershipValidator(
    context: Context,
    private val appWidgetManager: AppWidgetManager = AppWidgetManager.getInstance(context),
    private val gateway: WidgetDatabaseGateway = WidgetDatabaseGateway(context),
) {
    private val applicationContext = context.applicationContext

    fun validate(ownership: WidgetLaunchOwnership): Boolean {
        val expectedKind = when (ownership.providerClassName) {
            WidgetActionIdentity.TODAY_PROVIDER_CLASS_NAME -> {
                if (ownership.habitId != null || !TodayWidgetProvider.ownsWidgetId(
                        applicationContext,
                        appWidgetManager,
                        ownership.platformWidgetId,
                    )
                ) {
                    return false
                }
                WidgetKind.TODAY_LIST
            }
            WidgetActionIdentity.SINGLE_PROVIDER_CLASS_NAME -> {
                if (ownership.habitId.isNullOrBlank() || !SingleHabitWidgetProvider.ownsWidgetId(
                        applicationContext,
                        appWidgetManager,
                        ownership.platformWidgetId,
                    )
                ) {
                    return false
                }
                WidgetKind.SINGLE_HABIT
            }
            else -> return false
        }
        val bindings = gateway.readBindings() as? WidgetBindingsResult.Success ?: return false
        val binding = bindings.bindings.singleOrNull {
            it.platformWidgetId == ownership.platformWidgetId
        } ?: return false
        return binding.kind == expectedKind && binding.habitId == ownership.habitId
    }
}
