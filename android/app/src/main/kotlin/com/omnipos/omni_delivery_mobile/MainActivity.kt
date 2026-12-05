package com.omnipos.omni_delivery_mobile

import android.media.AudioAttributes
import android.media.AudioManager
import android.media.RingtoneManager
import android.media.ToneGenerator
import android.os.Handler
import android.os.Looper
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
                        // Play crisp media-stream chime (audible even if notification volume is low)
                        val toneGen = ToneGenerator(AudioManager.STREAM_MUSIC, 100)
                        toneGen.startTone(ToneGenerator.TONE_PROP_BEEP2, 420)
                        Handler(Looper.getMainLooper()).postDelayed({
                            try {
                                toneGen.release()
                            } catch (_: Exception) {}
                        }, 600)

                        // Also play system notification ringtone if available
                        val notificationUri =
                            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                        if (notificationUri != null) {
                            val ringtone = RingtoneManager.getRingtone(applicationContext, notificationUri)
                            ringtone?.audioAttributes = AudioAttributes.Builder()
                                .setUsage(AudioAttributes.USAGE_NOTIFICATION_EVENT)
                                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                                .build()
                            ringtone?.play()
                        }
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
