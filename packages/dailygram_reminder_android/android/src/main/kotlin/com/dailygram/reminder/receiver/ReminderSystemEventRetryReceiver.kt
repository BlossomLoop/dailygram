package com.dailygram.reminder.receiver

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class ReminderSystemEventRetryReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val event = parseIntent(intent) ?: return
        val pendingResult = goAsync()
        val applicationContext = context.applicationContext
        val retryScheduler = SystemEventRetryScheduler(applicationContext)
        ReminderSystemEventReceiver.dispatch(
            event = event,
            nowUtc = System.currentTimeMillis(),
            execute = ReminderSystemEventReceiver.executor::execute,
            process = {
                ReminderSystemEventReceiver.processProduction(
                    applicationContext,
                    retryScheduler,
                    event,
                )
            },
            retry = retryScheduler::schedule,
            finish = pendingResult::finish,
        )
    }

    companion object {
        internal fun parseIntent(intent: Intent): SystemEvent? {
            if (intent.action != SystemEventRetryScheduler.RETRY_ACTION ||
                intent.extras != null ||
                intent.component?.className != ReminderSystemEventRetryReceiver::class.java.name
            ) {
                return null
            }
            return SystemEvent.entries.singleOrNull { event ->
                intent.dataString == "${SystemEventRetryScheduler.RETRY_URI_PREFIX}/${event.code}"
            }
        }
    }
}
