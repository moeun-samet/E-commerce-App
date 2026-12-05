package com.omnipos.omni_delivery_mobile

import android.media.AudioAttributes
import android.media.AudioManager
import android.media.RingtoneManager
import android.media.ToneGenerator
import android.os.Build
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
                        val soundType = call.argument<String>("soundType") ?: "chime"
                        val volumeFraction = (call.argument<Double>("volume") ?: 0.85).coerceIn(0.0, 1.0)
                        val toneVolume = (volumeFraction * 100).toInt().coerceIn(0, 100)

                        if (toneVolume == 0) {
                            result.success(true)
                            return@setMethodCallHandler
                        }

                        if (soundType == "ringtone") {
                            val notificationUri =
                                RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                                    ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                            if (notificationUri != null) {
                                val ringtone = RingtoneManager.getRingtone(applicationContext, notificationUri)
                                ringtone?.audioAttributes = AudioAttributes.Builder()
                                    .setUsage(AudioAttributes.USAGE_MEDIA)
                                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                                    .build()
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                                    ringtone?.volume = volumeFraction.toFloat()
                                }
                                ringtone?.play()
                            }
                        } else {
                            val (toneId, durationMs) = when (soundType) {
                                "bell" -> Pair(ToneGenerator.TONE_PROP_ACK, 380)
                                "alert" -> Pair(ToneGenerator.TONE_SUP_CONFIRM, 520)
                                else -> Pair(ToneGenerator.TONE_PROP_BEEP2, 420)
                            }
                            val toneGen = ToneGenerator(AudioManager.STREAM_MUSIC, toneVolume)
                            toneGen.startTone(toneId, durationMs)
                            Handler(Looper.getMainLooper()).postDelayed({
                                try {
                                    toneGen.release()
                                } catch (_: Exception) {}
                            }, durationMs.toLong() + 200L)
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
