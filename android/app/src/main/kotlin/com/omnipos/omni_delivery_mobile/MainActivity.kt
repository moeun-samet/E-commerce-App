package com.omnipos.omni_delivery_mobile

import android.Manifest
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.Ringtone
import android.media.RingtoneManager
import android.media.ToneGenerator
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.View
import android.view.ViewGroup
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private var activeRingtone: Ringtone? = null
    private var activeToneGenerator: ToneGenerator? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var stopRingtoneRunnable: Runnable? = null
    private var stopToneRunnable: Runnable? = null
    private var nativeSplashOverlay: View? = null
    private var removeSplashRunnable: Runnable? = null

    private fun removeNativeSplashOverlay(immediate: Boolean = false) {
        removeSplashRunnable?.let { mainHandler.removeCallbacks(it) }
        removeSplashRunnable = null
        val overlay = nativeSplashOverlay ?: return
        nativeSplashOverlay = null
        if (immediate) {
            (overlay.parent as? ViewGroup)?.removeView(overlay)
            return
        }
        overlay.animate()
            .alpha(0f)
            .setDuration(180L)
            .withEndAction {
                (overlay.parent as? ViewGroup)?.removeView(overlay)
            }
            .start()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            splashScreen.setOnExitAnimationListener { splashView ->
                splashView.remove()
            }
        }
        val content = findViewById<ViewGroup>(android.R.id.content)
        val overlay = View(this).apply {
            setBackgroundResource(R.drawable.launch_background)
            isClickable = false
            isFocusable = false
            elevation = 100f
        }
        content.addView(
            overlay,
            ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT
            )
        )
        nativeSplashOverlay = overlay
        val fallback = Runnable { removeNativeSplashOverlay(immediate = true) }
        removeSplashRunnable = fallback
        mainHandler.postDelayed(fallback, 5_000L)
    }

    override fun onFlutterUiDisplayed() {
        super.onFlutterUiDisplayed()
        removeNativeSplashOverlay(immediate = false)
    }

    private fun stopActiveRingtone() {
        stopRingtoneRunnable?.let { mainHandler.removeCallbacks(it) }
        stopRingtoneRunnable = null
        try {
            activeRingtone?.stop()
        } catch (_: Exception) {}
        activeRingtone = null
    }

    private fun stopActiveToneGenerator() {
        stopToneRunnable?.let { mainHandler.removeCallbacks(it) }
        stopToneRunnable = null
        try {
            activeToneGenerator?.stopTone()
        } catch (_: Exception) {}
        try {
            activeToneGenerator?.release()
        } catch (_: Exception) {}
        activeToneGenerator = null
    }

    private fun getAlertPolicyMap(): Map<String, Boolean> {
        val notifManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager

        val notifEnabled = Build.VERSION.SDK_INT < Build.VERSION_CODES.N || notifManager.areNotificationsEnabled()

        var channelEnabled = true
        var channelAudible = true
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = notifManager.getNotificationChannel(OrderStatusMonitorService.ALERT_CHANNEL_ID)
            if (channel != null) {
                channelEnabled = channel.importance != NotificationManager.IMPORTANCE_NONE
                channelAudible = channel.importance >= NotificationManager.IMPORTANCE_DEFAULT && channel.sound != null
            }
        }

        var dndBlockingSound = false
        var dndTotalSilence = false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            when (notifManager.currentInterruptionFilter) {
                NotificationManager.INTERRUPTION_FILTER_NONE -> {
                    dndBlockingSound = true
                    dndTotalSilence = true
                }
                NotificationManager.INTERRUPTION_FILTER_ALARMS,
                NotificationManager.INTERRUPTION_FILTER_PRIORITY -> {
                    dndBlockingSound = true
                }
            }
        }

        val ringerMode = audioManager.ringerMode
        val streamVolume = audioManager.getStreamVolume(AudioManager.STREAM_NOTIFICATION)
        val streamMuted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            audioManager.isStreamMute(AudioManager.STREAM_NOTIFICATION)
        } else {
            false
        }

        val canPlaySound = notifEnabled &&
            channelEnabled &&
            channelAudible &&
            !dndBlockingSound &&
            ringerMode == AudioManager.RINGER_MODE_NORMAL &&
            streamVolume > 0 &&
            !streamMuted

        val canHaptic = notifEnabled &&
            channelEnabled &&
            !dndTotalSilence &&
            (ringerMode == AudioManager.RINGER_MODE_NORMAL || ringerMode == AudioManager.RINGER_MODE_VIBRATE)

        return mapOf(
            "canPlaySound" to canPlaySound,
            "canHaptic" to canHaptic
        )
    }

    private fun isAppBellAndRingerActive(): Boolean {
        return getAlertPolicyMap()["canPlaySound"] == true
    }

    override fun onDestroy() {
        removeNativeSplashOverlay(immediate = true)
        stopActiveRingtone()
        stopActiveToneGenerator()
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        OrderStatusMonitorService.ensureChannels(applicationContext)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1001)
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "omni_delivery/sound")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "playDeliveredSound" -> {
                        try {
                            if (!isAppBellAndRingerActive()) {
                                result.success(false)
                                return@setMethodCallHandler
                            }

                            val soundType = call.argument<String>("soundType") ?: "chime"
                            val rawVolume = call.argument<Number>("volume")?.toDouble() ?: 0.85
                            if (rawVolume.isNaN()) {
                                result.success(false)
                                return@setMethodCallHandler
                            }
                            val volumeFraction = rawVolume.coerceIn(0.0, 1.0)
                            val toneVolume = (volumeFraction * 100).toInt().coerceIn(0, 100)

                            if (toneVolume == 0) {
                                result.success(true)
                                return@setMethodCallHandler
                            }

                            if (soundType == "ringtone") {
                                stopActiveToneGenerator()
                                stopActiveRingtone()
                                val notificationUri =
                                    RingtoneManager.getActualDefaultRingtoneUri(applicationContext, RingtoneManager.TYPE_NOTIFICATION)
                                        ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                                        ?: RingtoneManager.getActualDefaultRingtoneUri(applicationContext, RingtoneManager.TYPE_ALARM)
                                        ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                                if (notificationUri != null) {
                                    val ringtone = RingtoneManager.getRingtone(applicationContext, notificationUri)
                                    ringtone?.audioAttributes = AudioAttributes.Builder()
                                        .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                                        .build()
                                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                                        ringtone?.volume = volumeFraction.toFloat()
                                    }
                                    activeRingtone = ringtone
                                    ringtone?.play()
                                    val stopRunnable = Runnable { stopActiveRingtone() }
                                    stopRingtoneRunnable = stopRunnable
                                    mainHandler.postDelayed(stopRunnable, 2_500L)
                                }
                            } else {
                                stopActiveRingtone()
                                stopActiveToneGenerator()
                                val (toneId, durationMs) = when (soundType) {
                                    "bell" -> Pair(ToneGenerator.TONE_PROP_ACK, 380)
                                    "alert" -> Pair(ToneGenerator.TONE_SUP_CONFIRM, 520)
                                    else -> Pair(ToneGenerator.TONE_PROP_BEEP2, 420)
                                }
                                val toneGen = ToneGenerator(AudioManager.STREAM_NOTIFICATION, toneVolume)
                                activeToneGenerator = toneGen
                                toneGen.startTone(toneId, durationMs)
                                val stopRunnable = Runnable { stopActiveToneGenerator() }
                                stopToneRunnable = stopRunnable
                                mainHandler.postDelayed(stopRunnable, durationMs.toLong() + 200L)
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("SOUND_ERROR", e.message, null)
                        }
                    }

                    "getAlertPolicy" -> {
                        try {
                            result.success(getAlertPolicyMap())
                        } catch (e: Exception) {
                            result.error("POLICY_ERROR", e.message, null)
                        }
                    }

                    "showDeliveredNotification" -> {
                        try {
                            val orderId = call.argument<Int>("orderId") ?: 0
                            val rawOrderNumber = call.argument<String>("orderNumber")?.trim()
                            val orderNumber = if (!rawOrderNumber.isNullOrEmpty()) rawOrderNumber else "#$orderId"
                            if (orderId > 0) {
                                OrderStatusMonitorService.markDeliveredNotified(applicationContext, orderId)
                            }
                            OrderStatusMonitorService.showOrderNotification(
                                applicationContext,
                                orderId,
                                "ការដឹកជញ្ជូនបានដល់គោលដៅហើយ!",
                                "ការកុម្ម៉ង់ $orderNumber ត្រូវបានដឹកជញ្ជូនជោគជ័យ។",
                                OrderStatusMonitorService.DELIVERED_NOTIFICATION_OFFSET + orderId
                            )
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("NOTIF_ERROR", e.message, null)
                        }
                    }

                    "syncOrderMonitor" -> {
                        try {
                            val hasActiveOrders = call.argument<Boolean>("hasActiveOrders") ?: false
                            val resetState = call.argument<Boolean>("resetState") ?: false
                            OrderStatusMonitorService.syncMonitorPrefs(
                                applicationContext,
                                hasActiveOrders,
                                resetState
                            )
                            val serviceIntent = Intent(applicationContext, OrderStatusMonitorService::class.java)
                            if (!resetState && hasActiveOrders) {
                                if (!OrderStatusMonitorService.isServiceRunning.get()) {
                                    OrderStatusMonitorService.scheduleAlarmCheck(applicationContext, 6_000L)
                                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                        applicationContext.startForegroundService(serviceIntent)
                                    } else {
                                        applicationContext.startService(serviceIntent)
                                    }
                                }
                            } else {
                                OrderStatusMonitorService.cancelAlarmCheck(applicationContext)
                                applicationContext.stopService(serviceIntent)
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("MONITOR_ERROR", e.message, null)
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }
}
