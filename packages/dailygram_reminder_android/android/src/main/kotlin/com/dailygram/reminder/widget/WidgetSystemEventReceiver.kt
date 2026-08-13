package com.dailygram.reminder.widget

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

internal enum class WidgetSystemEvent(val action: String) {
    BOOT(Intent.ACTION_BOOT_COMPLETED),
    PACKAGE_REPLACED(Intent.ACTION_MY_PACKAGE_REPLACED),
    TIME_CHANGED(Intent.ACTION_TIME_CHANGED),
    TIMEZONE_CHANGED(Intent.ACTION_TIMEZONE_CHANGED),
}

class WidgetSystemEventReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (parseIntent(intent) == null) return
        val pendingResult = goAsync()
        WidgetRefreshCoordinator.request(context, finish = pendingResult::finish)
    }

    companion object {
        private const val TIME_PREFERENCE_EXTRA =
            "android.intent.extra.TIME_PREF_24_HOUR_FORMAT"
        private const val SYSTEM_USER_HANDLE_EXTRA = "android.intent.extra.user_handle"

        internal fun parseIntent(intent: Intent): WidgetSystemEvent? {
            val event = WidgetSystemEvent.entries.singleOrNull { it.action == intent.action }
                ?: return null
            if (intent.data != null || intent.categories != null || intent.type != null ||
                intent.selector != null || intent.clipData != null
            ) return null
            val extras = intent.extras
            val keys = extras?.keySet().orEmpty()
            return when (event) {
                WidgetSystemEvent.BOOT,
                WidgetSystemEvent.PACKAGE_REPLACED -> event.takeIf {
                    keys.isEmpty() || keys == setOf(SYSTEM_USER_HANDLE_EXTRA) &&
                        (extras?.getInt(SYSTEM_USER_HANDLE_EXTRA, -1) ?: -1) >= 0
                }
                WidgetSystemEvent.TIME_CHANGED -> event.takeIf {
                    keys.isEmpty() || keys == setOf(TIME_PREFERENCE_EXTRA) &&
                        (extras?.getInt(TIME_PREFERENCE_EXTRA, -1) ?: -1) >= 0
                }
                WidgetSystemEvent.TIMEZONE_CHANGED -> event.takeIf {
                    keys == setOf(Intent.EXTRA_TIMEZONE) &&
                        !intent.getStringExtra(Intent.EXTRA_TIMEZONE).isNullOrBlank()
                }
            }
        }
    }
}
