package com.dailygram.reminder

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import com.dailygram.reminder.notification.AndroidReminderCapabilitySource
import com.dailygram.reminder.scheduler.AlarmCancelCode
import com.dailygram.reminder.scheduler.AlarmScheduleCode
import com.dailygram.reminder.scheduler.AlarmScheduleMode
import com.dailygram.reminder.scheduler.AndroidAlarmGateway
import com.dailygram.reminder.scheduler.DailygramAlarmScheduler
import com.dailygram.reminder.scheduler.ReminderScheduleArguments
import com.dailygram.reminder.widget.WidgetLaunchAsync
import com.dailygram.reminder.widget.WidgetLaunchMainThreadNotifier
import com.dailygram.reminder.widget.WidgetLaunchOwnershipValidator
import com.dailygram.reminder.widget.WidgetLaunchPluginBridge
import com.dailygram.reminder.widget.WidgetLaunchSavedState
import com.dailygram.reminder.widget.WidgetDiagnosticsStore
import com.dailygram.reminder.widget.WidgetRefreshCoordinator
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
    PluginRegistry.RequestPermissionsResultListener,
    ActivityPluginBinding.OnSaveInstanceStateListener {
    private var applicationContext: Context? = null
    private var channel: MethodChannel? = null
    private var widgetChannel: MethodChannel? = null
    private var widgetLaunchBridge: WidgetLaunchPluginBridge? = null
    private var activityBinding: ActivityPluginBinding? = null
    private var pendingInitialIntent: Intent? = null
    private val permissionRequests = ReminderPermissionRequestCoordinator()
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
        val context = binding.applicationContext
        widgetChannel = MethodChannel(binding.binaryMessenger, WIDGET_CHANNEL_NAME).also {
            it.setMethodCallHandler(::onWidgetMethodCall)
        }
        val ownershipValidator = WidgetLaunchOwnershipValidator(context)
        val widgetNotifier = WidgetLaunchMainThreadNotifier {
            widgetChannel?.invokeMethod(WIDGET_TARGET_AVAILABLE_METHOD, null)
        }
        widgetLaunchBridge = WidgetLaunchPluginBridge(
            expectedPackageName = context.packageName,
            neutralizeActivityIntent = ::neutralizeActivityIntent,
            notifyTargetAvailable = widgetNotifier::notifyTargetAvailable,
            execute = WidgetLaunchAsync.executor::execute,
            validateOwnership = ownershipValidator::validate,
        )
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        detachFromActivity()
        channel?.setMethodCallHandler(null)
        widgetChannel?.setMethodCallHandler(null)
        channel = null
        widgetChannel = null
        widgetLaunchBridge = null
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
            "settingsSnapshot" -> withNoArguments(call, result) {
                readSettingsSnapshot(context, result)
            }
            "requestNotificationPermission" -> withNoArguments(call, result) {
                requestNotificationPermission(context, result)
            }
            "openAppNotificationSettings" -> withNoArguments(call, result) {
                openSettings(
                    ReminderSettingsIntents.appNotifications(context.packageName),
                    result,
                )
            }
            "openChannelSettings" -> withNoArguments(call, result) {
                openSettings(
                    ReminderSettingsIntents.reminderChannel(context.packageName),
                    result,
                )
            }
            "openExactAlarmSettings" -> withNoArguments(call, result) {
                openSettings(
                    ReminderSettingsIntents.exactAlarms(context.packageName),
                    result,
                )
            }
            "openBatterySettings" -> withNoArguments(call, result) {
                openSettings(ReminderSettingsIntents.batteryOptimization(), result)
            }
            "scheduleTestReminder" -> withNoArguments(call, result) {
                scheduleTestReminder(context, result)
            }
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

    private fun onWidgetMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val context = applicationContext
        if (context == null) {
            result.error("plugin_detached", "Widget plugin is detached.", null)
            return
        }
        when (call.method) {
            "takeWidgetLaunchTarget" -> withNoWidgetArguments(call, result) {
                result.success(widgetLaunchBridge?.takeForDart())
            }
            "readWidgetDiagnostics" -> withNoWidgetArguments(call, result) {
                result.success(WidgetDiagnosticsStore(context).read().toClosedMap())
            }
            "refreshWidgets" -> withNoWidgetArguments(call, result) {
                WidgetRefreshCoordinator.request(
                    context,
                    complete = {
                        Handler(Looper.getMainLooper()).post { result.success(null) }
                    },
                )
            }
            else -> result.notImplemented()
        }
    }

    private fun withNoWidgetArguments(
        call: MethodCall,
        result: MethodChannel.Result,
        action: () -> Unit,
    ) {
        if (!ReminderSettingsMethodArguments.accepts(call.arguments)) {
            result.error(
                "invalid_widget_arguments",
                "Widget methods accept no arguments.",
                null,
            )
            return
        }
        action()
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

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != NOTIFICATION_PERMISSION_REQUEST_CODE) return false
        if (!permissionRequests.hasPending) return false
        val context = applicationContext
        if (context == null) {
            permissionRequests.detach()
            return true
        }
        val granted = permissions.singleOrNull() == Manifest.permission.POST_NOTIFICATIONS &&
            grantResults.singleOrNull() == PackageManager.PERMISSION_GRANTED
        permissionRequests.complete(permissionStatus(context, granted))
        return true
    }

    override fun onSaveInstanceState(bundle: Bundle) {
        NotificationLaunchSavedState.write(
            bundle,
            notificationLaunchDelivery.fingerprintSnapshot(),
        )
        widgetLaunchBridge?.let { bridge ->
            WidgetLaunchSavedState.write(bundle, bridge.fingerprintSnapshot())
        }
    }

    override fun onRestoreInstanceState(bundle: Bundle?) {
        notificationLaunchDelivery.restoreFingerprints(
            NotificationLaunchSavedState.read(bundle),
        )
        widgetLaunchBridge?.restoreFingerprints(WidgetLaunchSavedState.read(bundle))
        pendingInitialIntent?.let(::receiveLaunchIntent)
        pendingInitialIntent = null
    }

    private fun attachToActivity(binding: ActivityPluginBinding) {
        detachFromActivity()
        activityBinding = binding
        binding.addOnNewIntentListener(this)
        binding.addRequestPermissionsResultListener(this)
        binding.addOnSaveStateListener(this)
        pendingInitialIntent = binding.activity.intent
    }

    private fun detachFromActivity() {
        activityBinding?.removeOnNewIntentListener(this)
        activityBinding?.removeRequestPermissionsResultListener(this)
        activityBinding?.removeOnSaveStateListener(this)
        permissionRequests.detach()
        activityBinding = null
        pendingInitialIntent = null
    }

    private fun receiveLaunchIntent(intent: Intent): Boolean = try {
        if (notificationLaunchDelivery.receive(
                NotificationLaunchIntentAdapter.candidate(intent),
            )
        ) {
            true
        } else {
            widgetLaunchBridge?.receive(intent) == true
        }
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

    private fun readSettingsSnapshot(context: Context, result: MethodChannel.Result) {
        try {
            val capabilities = scheduler(context).capabilities()
            result.success(
                mapOf(
                    "permissionStatus" to permissionStatus(context).code,
                    "appNotificationsEnabled" to capabilities.appNotificationsEnabled,
                    "channelEnabled" to capabilities.channelEnabled,
                    "exactSchedulingAvailable" to capabilities.exactSchedulingAvailable,
                ),
            )
        } catch (_: RuntimeException) {
            result.error(
                "settings_snapshot_failed",
                "Unable to read reminder settings.",
                null,
            )
        }
    }

    private fun requestNotificationPermission(
        context: Context,
        result: MethodChannel.Result,
    ) {
        val current = permissionStatus(context)
        if (current != ReminderNotificationPermissionStatus.DENIED ||
            Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU
        ) {
            result.success(mapOf("permissionStatus" to current.code))
            return
        }
        val activity = activityBinding?.activity
        if (activity == null) {
            result.error("activity_unavailable", "No activity is attached.", null)
            return
        }
        val started = permissionRequests.start(result) {
            activity.requestPermissions(
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                NOTIFICATION_PERMISSION_REQUEST_CODE,
            )
        }
        if (!started) return
        requestedPermissionPreferences(context)
            .edit()
            .putBoolean(REQUESTED_PERMISSION_KEY, true)
            .apply()
    }

    private fun permissionStatus(
        context: Context,
        grantedOverride: Boolean? = null,
    ): ReminderNotificationPermissionStatus {
        val granted = grantedOverride ?: (
            Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
                context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
            )
        val requestedBefore = requestedPermissionPreferences(context)
            .getBoolean(REQUESTED_PERMISSION_KEY, false)
        val shouldShowRationale = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            activityBinding?.activity?.shouldShowRequestPermissionRationale(
                Manifest.permission.POST_NOTIFICATIONS,
            ) ?: false
        } else {
            false
        }
        return ReminderNotificationPermissionResolver.resolve(
            sdkInt = Build.VERSION.SDK_INT,
            granted = granted,
            requestedBefore = requestedBefore,
            shouldShowRationale = shouldShowRationale,
        )
    }

    private fun requestedPermissionPreferences(context: Context) =
        context.getSharedPreferences(SETTINGS_PREFERENCES, Context.MODE_PRIVATE)

    private fun openSettings(
        spec: ReminderSettingsIntentSpec,
        result: MethodChannel.Result,
    ) {
        val activity = activityBinding?.activity
        if (activity == null) {
            result.error("activity_unavailable", "No activity is attached.", null)
            return
        }
        try {
            activity.startActivity(ReminderSettingsAndroidGateway.intentFor(activity, spec))
            result.success(null)
        } catch (_: RuntimeException) {
            result.error("settings_open_failed", "Unable to open system settings.", null)
        }
    }

    private fun scheduleTestReminder(context: Context, result: MethodChannel.Result) {
        val code = when (ReminderTestNotificationScheduler(context).schedule()) {
            ReminderTestNotificationScheduleCode.SCHEDULED -> "scheduled"
            ReminderTestNotificationScheduleCode.PERMISSION_BLOCKED -> "permissionBlocked"
            ReminderTestNotificationScheduleCode.APP_BLOCKED -> "appBlocked"
            ReminderTestNotificationScheduleCode.CHANNEL_BLOCKED -> "channelBlocked"
            ReminderTestNotificationScheduleCode.PLATFORM_FAILURE -> "platformFailure"
        }
        result.success(mapOf("code" to code))
    }

    private fun withNoArguments(
        call: MethodCall,
        result: MethodChannel.Result,
        operation: () -> Unit,
    ) {
        if (!ReminderSettingsMethodArguments.accepts(call.arguments)) {
            result.error(
                "invalid_settings_arguments",
                "Reminder settings methods accept no arguments.",
                null,
            )
            return
        }
        operation()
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
        const val WIDGET_CHANNEL_NAME = "com.dailygram.reminder/widgets"
        const val NOTIFICATION_TARGET_AVAILABLE_METHOD =
            "notificationLaunchTargetAvailable"
        const val WIDGET_TARGET_AVAILABLE_METHOD = "widgetLaunchTargetAvailable"
        const val CANARY_ACTION = "com.dailygram.reminder.CANARY"
        const val CANARY_URI_SCHEME = "dailygram"
        const val CANARY_URI_AUTHORITY = "reminder-canary"
        const val CAPACITY = 128
        const val CANARY_DELAY_MILLIS = 60_000L
        const val NOTIFICATION_PERMISSION_REQUEST_CODE = 0x44544750
        const val SETTINGS_PREFERENCES = "dailygram_reminder_settings"
        const val REQUESTED_PERMISSION_KEY = "notification_permission_requested"
    }
}
