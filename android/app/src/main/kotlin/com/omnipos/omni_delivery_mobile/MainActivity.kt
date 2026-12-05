package com.omnipos.omni_delivery_mobile

import android.media.RingtoneManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "omni_delivery/sound")
            .setMethodCallHandler { call, result ->
                if (call.method == "playDeliveredSound") {
                    try {
                        val notificationUri =
                            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                        val ringtone = RingtoneManager.getRingtone(applicationContext, notificationUri)
                        ringtone?.play()
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("SOUND_ERROR", e.message, null)
                    }
                } else {
                    result.notImplemented()
                }
            }
    }
}
