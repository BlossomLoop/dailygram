package com.dailygram.reminder

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.SystemClock
import com.dailygram.reminder.notification.AndroidReminderCapabilitySource
import com.dailygram.reminder.scheduler.AlarmCancelCode
import com.dailygram.reminder.scheduler.AlarmScheduleCode
import com.dailygram.reminder.scheduler.AlarmScheduleMode
import com.dailygram.reminder.scheduler.AndroidAlarmGateway
import com.dailygram.reminder.scheduler.DailygramAlarmScheduler
import com.dailygram.reminder.scheduler.ReminderScheduleArguments
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import java.util.TimeZone

class DailygramReminderPlugin :
    FlutterPlugin,
    MethodChannel.MethodCallHandler,
    ActivityAware,
    PluginRegistry.NewIntentListener,
    ActivityPluginBinding.OnSaveInstanceStateListener {
    private var applicationContext: Context? = null
    private var channel: MethodChannel? = null
    private var activityBinding: ActivityPluginBinding? = null
    private var pendingInitialIntent: Intent? = null
    private val notificationLaunchDelivery = NotificationLaunchDelivery(
        neutralizeActivityIntent = ::neutralizeActivityIntent,
        notifyTargetAvailable = {
            channel?.invokeMethod(NOTIFICATION_TARGET_AVAILABLE_METHOD, null)
        },
    )

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        applicationContext = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, CHANNEL_NAME).also {
            it.setMethodCallHandler(this)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        detachFromActivity()
        channel?.setMethodCallHandler(null)
        channel = null
        applicationContext = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val context = applicationContext
        if (context == null) {
            result.error("plugin_detached", "Reminder plugin is detached.", null)
            return
        }
        when (call.method) {
            "probe" -> result.success(mapOf("timezoneId" to TimeZone.getDefault().id))
            "capacity" -> result.success(CAPACITY)
            "takeNotificationLaunchTarget" ->
                result.success(notificationLaunchDelivery.takeForDart())
            "capabilities" -> readCapabilities(context, result)
            "schedule" -> schedule(context, call, result)
            "cancel" -> cancel(context, call, result)
            "scheduleCanary" -> withGeneration(call, result) { generation ->
                val alarmManager = context.getSystemService(AlarmManager::class.java)
                alarmManager.setAndAllowWhileIdle(
                    AlarmManager.ELAPSED_REALTIME_WAKEUP,
                    SystemClock.elapsedRealtime() + CANARY_DELAY_MILLIS,
                    canaryIntent(context, generation),
                )
            }
            "cancelCanary" -> withGeneration(call, result) { generation ->
                val alarmManager = context.getSystemService(AlarmManager::class.java)
                val pendingIntent = canaryIntent(context, generation)
                alarmManager.cancel(pendingIntent)
                pendingIntent.cancel()
            }
            else -> result.notImplemented()
        }
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        attachToActivity(binding)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        detachFromActivity()
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        attachToActivity(binding)
    }

    override fun onDetachedFromActivity() {
        detachFromActivity()
    }

    override fun onNewIntent(intent: Intent): Boolean = receiveLaunchIntent(intent)

    override fun onSaveInstanceState(bundle: Bundle) {
        NotificationLaunchSavedState.write(
            bundle,
            notificationLaunchDelivery.fingerprintSnapshot(),
        )
    }

    override fun onRestoreInstanceState(bundle: Bundle?) {
        notificationLaunchDelivery.restoreFingerprints(
            NotificationLaunchSavedState.read(bundle),
        )
        pendingInitialIntent?.let(::receiveLaunchIntent)
        pendingInitialIntent = null
    }

    private fun attachToActivity(binding: ActivityPluginBinding) {
        detachFromActivity()
        activityBinding = binding
        binding.addOnNewIntentListener(this)
        binding.addOnSaveStateListener(this)
        pendingInitialIntent = binding.activity.intent
    }

    private fun detachFromActivity() {
        activityBinding?.removeOnNewIntentListener(this)
        activityBinding?.removeOnSaveStateListener(this)
        activityBinding = null
        pendingInitialIntent = null
    }

    private fun receiveLaunchIntent(intent: Intent): Boolean =
        try {
            notificationLaunchDelivery.receive(
                NotificationLaunchIntentAdapter.candidate(intent),
            )
        } catch (_: RuntimeException) {
            false
        }

    private fun neutralizeActivityIntent() {
        val activity = activityBinding?.activity ?: return
        activity.intent = Intent(Intent.ACTION_MAIN).setClass(
            activity,
            activity.javaClass,
        )
    }

    private fun readCapabilities(context: Context, result: MethodChannel.Result) {
        try {
            val capabilities = scheduler(context).capabilities()
            result.success(
                mapOf(
                    "runtimePermissionGranted" to capabilities.runtimePermissionGranted,
                    "appNotificationsEnabled" to capabilities.appNotificationsEnabled,
                    "channelEnabled" to capabilities.channelEnabled,
                    "exactSchedulingAvailable" to capabilities.exactSchedulingAvailable,
                ),
            )
        } catch (error: RuntimeException) {
            result.error("capabilities_failed", error.message, null)
        }
    }

    private fun schedule(
        context: Context,
        call: MethodCall,
        result: MethodChannel.Result,
    ) {
        val request = ReminderScheduleArguments.parseSchedule(call.arguments)
        if (request == null) {
            result.error(
                "invalid_schedule_arguments",
                "Schedule arguments do not match the closed reminder contract.",
                null,
            )
            return
        }
        val outcome = scheduler(context).schedule(request)
        val code = when (outcome.code) {
            AlarmScheduleCode.SCHEDULED -> "scheduled"
            AlarmScheduleCode.ALREADY_EXISTS -> "alreadyExists"
            AlarmScheduleCode.PERMISSION_BLOCKED -> "permissionBlocked"
            AlarmScheduleCode.CHANNEL_BLOCKED -> "channelBlocked"
            AlarmScheduleCode.PAYLOAD_REJECTED -> "payloadRejected"
            AlarmScheduleCode.PLATFORM_FAILURE -> "platformFailure"
        }
        val actualMode = when (outcome.actualMode) {
            AlarmScheduleMode.ORDINARY -> "ordinary"
            AlarmScheduleMode.EXACT -> "exact"
            null -> null
        }
        result.success(
            if (actualMode == null) {
                mapOf("code" to code)
            } else {
                mapOf("code" to code, "actualMode" to actualMode)
            },
        )
    }

    private fun cancel(
        context: Context,
        call: MethodCall,
        result: MethodChannel.Result,
    ) {
        val identity = ReminderScheduleArguments.parseCancel(call.arguments)
        if (identity == null) {
            result.error(
                "invalid_cancel_arguments",
                "Cancel arguments do not match the closed reminder contract.",
                null,
            )
            return
        }
        val code = when (scheduler(context).cancel(identity.stableId, identity.revision)) {
            AlarmCancelCode.CANCELLED -> "cancelled"
            AlarmCancelCode.NOT_FOUND -> "notFound"
            AlarmCancelCode.PLATFORM_FAILURE -> "platformFailure"
        }
        result.success(mapOf("code" to code))
    }

    private fun scheduler(context: Context) = DailygramAlarmScheduler(
        gateway = AndroidAlarmGateway(context),
        capabilitySource = { AndroidReminderCapabilitySource(context).read() },
    )

    private fun withGeneration(
        call: MethodCall,
        result: MethodChannel.Result,
        operation: (Long) -> Unit,
    ) {
        try {
            ReminderGenerationArguments.dispatch(
                arguments = call.arguments,
                onInvalid = {
                    result.error(
                        "invalid_generation",
                        "Arguments must contain exactly one non-negative Int64 generation.",
                        null,
                    )
                },
                operation = { generation ->
                    operation(generation)
                    result.success(null)
                },
            )
        } catch (error: RuntimeException) {
            result.error("canary_failed", error.message, null)
        }
    }

    private fun canaryIntent(context: Context, generation: Long): PendingIntent {
        val data =
            Uri.Builder()
                .scheme(CANARY_URI_SCHEME)
                .authority(CANARY_URI_AUTHORITY)
                .appendPath(generation.toString())
                .build()
        val intent = Intent(CANARY_ACTION, data).setPackage(context.packageName)
        return PendingIntent.getBroadcast(
            context,
            generation.hashCode(),
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private companion object {
        const val CHANNEL_NAME = "com.dailygram.reminder/methods"
        const val NOTIFICATION_TARGET_AVAILABLE_METHOD =
            "notificationLaunchTargetAvailable"
        const val CANARY_ACTION = "com.dailygram.reminder.CANARY"
        const val CANARY_URI_SCHEME = "dailygram"
        const val CANARY_URI_AUTHORITY = "reminder-canary"
        const val CAPACITY = 128
        const val CANARY_DELAY_MILLIS = 60_000L
    }
}
