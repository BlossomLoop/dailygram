package com.dailygram.reminder

import io.flutter.plugin.common.MethodChannel

internal class ReminderPermissionRequestCoordinator {
    private var pendingResult: MethodChannel.Result? = null

    val hasPending: Boolean
        get() = pendingResult != null

    fun start(
        result: MethodChannel.Result,
        request: () -> Unit,
    ): Boolean {
        if (pendingResult != null) {
            result.error(
                "permission_request_busy",
                "A permission request is active.",
                null,
            )
            return false
        }
        pendingResult = result
        return try {
            request()
            true
        } catch (_: RuntimeException) {
            pendingResult = null
            result.error(
                "permission_request_failed",
                "Unable to request notification permission.",
                null,
            )
            false
        }
    }

    fun complete(status: ReminderNotificationPermissionStatus): Boolean {
        val result = pendingResult ?: return false
        pendingResult = null
        result.success(mapOf("permissionStatus" to status.code))
        return true
    }

    fun detach() {
        val result = pendingResult ?: return
        pendingResult = null
        result.error(
            "activity_detached",
            "Notification permission request was interrupted.",
            null,
        )
    }
}
