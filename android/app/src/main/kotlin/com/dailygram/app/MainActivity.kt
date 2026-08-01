package com.dailygram.app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    private var deviceTimeChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        deviceTimeChannel =
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, DEVICE_TIME_CHANNEL).apply {
                setMethodCallHandler { call, result ->
                    if (call.method != CURRENT_METHOD) {
                        result.notImplemented()
                        return@setMethodCallHandler
                    }

                    val timeZone = TimeZone.getDefault()
                    result.success(
                        mapOf(
                            "timezoneId" to timeZone.id,
                            "utcOffsetMinutes" to
                                timeZone.getOffset(System.currentTimeMillis()) / MILLIS_PER_MINUTE,
                        ),
                    )
                }
            }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        deviceTimeChannel?.setMethodCallHandler(null)
        deviceTimeChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private companion object {
        const val DEVICE_TIME_CHANNEL = "com.dailygram.app/device_time"
        const val CURRENT_METHOD = "current"
        const val MILLIS_PER_MINUTE = 60_000
    }
}
