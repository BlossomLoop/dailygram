package com.dailygram.reminder.work

import android.content.Context
import dev.fluttercommunity.workmanager.WorkManagerWrapper
import dev.fluttercommunity.workmanager.pigeon.BackoffPolicy
import dev.fluttercommunity.workmanager.pigeon.BackoffPolicyConfig
import dev.fluttercommunity.workmanager.pigeon.ExistingWorkPolicy
import dev.fluttercommunity.workmanager.pigeon.OneOffTaskRequest

class ReminderWorkEnqueuer internal constructor(
    private val submit: (OneOffTaskRequest) -> Unit,
) {
    constructor(context: Context) : this(
        submit = { request: OneOffTaskRequest ->
            WorkManagerWrapper(context.applicationContext).enqueueOneOffTask(request)
        },
    )

    fun enqueue(generation: Long) {
        require(generation >= 0) { "generation" }
        submit(
            OneOffTaskRequest(
                uniqueName = UNIQUE_WORK_NAME,
                taskName = TASK_NAME,
                inputData = mapOf(GENERATION_INPUT_KEY to generation),
                initialDelaySeconds = INITIAL_DELAY_SECONDS,
                backoffPolicy = BackoffPolicyConfig(
                    backoffPolicy = BackoffPolicy.EXPONENTIAL,
                    backoffDelayMillis = BACKOFF_DELAY_MILLIS,
                ),
                existingWorkPolicy = ExistingWorkPolicy.UPDATE,
            ),
        )
    }

    companion object {
        const val UNIQUE_WORK_NAME = "dailygram-reminder-reconcile"
        const val TASK_NAME = "dailygram.reminder.reconcile.v1"
        const val GENERATION_INPUT_KEY = "generation"
        const val BACKOFF_DELAY_MILLIS = 30_000L
        const val INITIAL_DELAY_SECONDS = 1L
    }
}
