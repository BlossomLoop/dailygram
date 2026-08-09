package com.dailygram.reminder

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.SystemClock
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone

class DailygramReminderPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private var applicationContext: Context? = null
    private var channel: MethodChannel? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        applicationContext = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, CHANNEL_NAME).also {
            it.setMethodCallHandler(this)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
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
        const val CANARY_ACTION = "com.dailygram.reminder.CANARY"
        const val CANARY_URI_SCHEME = "dailygram"
        const val CANARY_URI_AUTHORITY = "reminder-canary"
        const val CAPACITY = 128
        const val CANARY_DELAY_MILLIS = 60_000L
    }
}
