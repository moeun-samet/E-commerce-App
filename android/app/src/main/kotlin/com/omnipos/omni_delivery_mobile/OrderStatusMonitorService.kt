package com.omnipos.omni_delivery_mobile

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import android.os.IBinder
import android.os.SystemClock
import android.util.Log
import org.json.JSONArray
import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong

class OrderStatusMonitorService : Service() {

    companion object {
        private const val TAG = "OmniOrderMonitor"
        const val TRACKING_CHANNEL_ID = "omni_tracking_silent"
        const val ALERT_CHANNEL_ID = "omni_delivery_alerts_v3"
        const val TRACKING_NOTIFICATION_ID = 9001
        const val OUT_NOTIFICATION_OFFSET = 10_000
        const val DELIVERED_NOTIFICATION_OFFSET = 20_000
        private const val ALARM_REQUEST_CODE = 9002
        private const val DEFAULT_BASE_URL = "https://e-commerce-backend-153p.onrender.com/api/v1"
        private const val FLUTTER_PREFS = "FlutterSharedPreferences"
        private const val MONITOR_PREFS = "omni_monitor_prefs"
        private const val KEY_SEEDED = "seeded_known_statuses"
        private const val KEY_HAS_ACTIVE = "has_active_orders"
        private const val KEY_NOTIFIED_DELIVERED = "notified_delivered_ids"
        private const val KEY_NOTIFIED_OUT = "notified_out_ids"
        private const val POLL_INTERVAL_MS = 2_000L
        private const val POLL_DEBOUNCE_MS = 1_200L

        val isServiceRunning = AtomicBoolean(false)
        private val workerGeneration = AtomicLong(0L)
        private val monitorLock = Any()
        private val pollLock = Any()
        private var lastPollCompletedAtMs: Long = 0L
        private var resetGeneration: Long = 0L

        fun scheduleAlarmCheck(context: Context, delayMs: Long = 4_000L) {
            val restartIntent = Intent(context, OrderMonitorRestartReceiver::class.java)
            val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            val pendingIntent = PendingIntent.getBroadcast(
                context,
                ALARM_REQUEST_CODE,
                restartIntent,
                pendingFlags
            )
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val triggerAt = SystemClock.elapsedRealtime() + delayMs
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarmManager.setAndAllowWhileIdle(
                        AlarmManager.ELAPSED_REALTIME_WAKEUP,
                        triggerAt,
                        pendingIntent
                    )
                } else {
                    alarmManager.set(
                        AlarmManager.ELAPSED_REALTIME_WAKEUP,
                        triggerAt,
                        pendingIntent
                    )
                }
            } catch (e: Exception) {
                Log.w(TAG, "scheduleAlarmCheck failed: ${e.message}")
            }
        }

        fun cancelAlarmCheck(context: Context) {
            try {
                val restartIntent = Intent(context, OrderMonitorRestartReceiver::class.java)
                val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
                } else {
                    PendingIntent.FLAG_NO_CREATE
                }
                val existing = PendingIntent.getBroadcast(
                    context,
                    ALARM_REQUEST_CODE,
                    restartIntent,
                    pendingFlags
                )
                if (existing != null) {
                    val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
                    alarmManager.cancel(existing)
                    existing.cancel()
                }
            } catch (e: Exception) {
                Log.w(TAG, "cancelAlarmCheck failed: ${e.message}")
            }
        }

        fun syncMonitorPrefs(context: Context, hasActiveOrders: Boolean, resetState: Boolean) {
            synchronized(monitorLock) {
                val monitorPrefs = context.getSharedPreferences(MONITOR_PREFS, Context.MODE_PRIVATE)
                if (resetState) {
                    resetGeneration++
                    lastPollCompletedAtMs = 0L
                    monitorPrefs.edit().clear().commit()
                    cancelAlarmCheck(context)
                } else {
                    monitorPrefs.edit()
                        .putBoolean(KEY_HAS_ACTIVE, hasActiveOrders)
                        .commit()
                    if (!hasActiveOrders) {
                        cancelAlarmCheck(context)
                    }
                }
            }
        }

        fun markDeliveredNotified(context: Context, orderId: Int) {
            if (orderId <= 0) return
            synchronized(monitorLock) {
                val monitorPrefs = context.getSharedPreferences(MONITOR_PREFS, Context.MODE_PRIVATE)
                val deliveredSet = (monitorPrefs.getStringSet(KEY_NOTIFIED_DELIVERED, emptySet()) ?: emptySet()).toMutableSet()
                deliveredSet.add(orderId.toString())
                monitorPrefs.edit()
                    .putStringSet(KEY_NOTIFIED_DELIVERED, HashSet(deliveredSet))
                    .commit()
            }
        }

        fun ensureChannels(context: Context) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

            if (manager.getNotificationChannel(TRACKING_CHANNEL_ID) == null) {
                val silentChannel = NotificationChannel(
                    TRACKING_CHANNEL_ID,
                    "Order Tracking Status",
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = "Keeps active order delivery alerts running in background"
                    setSound(null, null)
                    enableVibration(false)
                }
                manager.createNotificationChannel(silentChannel)
            }

            if (manager.getNotificationChannel(ALERT_CHANNEL_ID) == null) {
                val soundUri =
                    RingtoneManager.getActualDefaultRingtoneUri(context, RingtoneManager.TYPE_NOTIFICATION)
                        ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                        ?: RingtoneManager.getActualDefaultRingtoneUri(context, RingtoneManager.TYPE_ALARM)
                        ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                val audioAttrs = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
                val alertChannel = NotificationChannel(
                    ALERT_CHANNEL_ID,
                    "Delivery Arrival Alerts",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Plays sound when your delivery arrives or is delivered"
                    if (soundUri != null) {
                        setSound(soundUri, audioAttrs)
                    }
                    enableVibration(true)
                    vibrationPattern = longArrayOf(0, 300, 150, 350)
                }
                manager.createNotificationChannel(alertChannel)
            }
        }

        fun showOrderNotification(
            context: Context,
            orderId: Int,
            title: String,
            body: String,
            notificationId: Int = OUT_NOTIFICATION_OFFSET + orderId
        ) {
            ensureChannels(context)
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N && !manager.areNotificationsEnabled()) {
                Log.d(TAG, "Notifications disabled by user for app; skipping notify")
                return
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val channel = manager.getNotificationChannel(ALERT_CHANNEL_ID)
                if (channel != null && channel.importance == NotificationManager.IMPORTANCE_NONE) {
                    Log.d(TAG, "Alert channel $ALERT_CHANNEL_ID disabled (IMPORTANCE_NONE); skipping notify")
                    return
                }
            }

            val launchIntent = context.packageManager.getLaunchIntentForPackage(context.packageName)?.apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            val pendingIntent = if (launchIntent != null) {
                PendingIntent.getActivity(context, notificationId, launchIntent, pendingFlags)
            } else {
                null
            }

            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, ALERT_CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
                    .setPriority(Notification.PRIORITY_HIGH)
                    .setSound(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION))
            }

            builder.setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText(body)
                .setAutoCancel(true)
                .setOnlyAlertOnce(false)
            if (pendingIntent != null) {
                builder.setContentIntent(pendingIntent)
            }

            Log.d(TAG, "Showing notification orderId=$orderId notifId=$notificationId title=$title")
            manager.notify(notificationId, builder.build())
        }

        fun checkOrdersOnce(
            context: Context,
            connectTimeoutMs: Int = 8_000,
            readTimeoutMs: Int = 8_000
        ): Boolean {
            synchronized(pollLock) {
                val flutterPrefs = context.getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE)
                val generationBeforePoll: Long
                val token: String?
                synchronized(monitorLock) {
                    generationBeforePoll = resetGeneration
                    token = flutterPrefs.getString("flutter.omni_auth_token", null)?.trim()
                    if (token.isNullOrEmpty()) {
                        Log.d(TAG, "No auth token found, stopping monitor")
                        context.getSharedPreferences(MONITOR_PREFS, Context.MODE_PRIVATE)
                            .edit()
                            .putBoolean(KEY_HAS_ACTIVE, false)
                            .commit()
                        cancelAlarmCheck(context)
                        return false
                    }
                    val monitorPrefs = context.getSharedPreferences(MONITOR_PREFS, Context.MODE_PRIVATE)
                    val nowMs = SystemClock.elapsedRealtime()
                    if (lastPollCompletedAtMs > 0L && (nowMs - lastPollCompletedAtMs) < POLL_DEBOUNCE_MS) {
                        val cachedActive = monitorPrefs.getBoolean(KEY_HAS_ACTIVE, false)
                        Log.d(TAG, "Debounced poll (${nowMs - lastPollCompletedAtMs}ms since last), cached hasActive=$cachedActive")
                        return cachedActive
                    }
                }

                val rawUrl = flutterPrefs.getString("flutter.omni_server_url", null)?.trim()
                val baseUrl = if (!rawUrl.isNullOrEmpty()) rawUrl.trimEnd('/') else DEFAULT_BASE_URL

                var conn: HttpURLConnection? = null
                val body: String = try {
                    fun openPollConn(path: String): HttpURLConnection {
                        return (URL("$baseUrl$path").openConnection() as HttpURLConnection).apply {
                            requestMethod = "GET"
                            connectTimeout = connectTimeoutMs
                            readTimeout = readTimeoutMs
                            setRequestProperty("Accept", "application/json")
                            setRequestProperty("Authorization", "Bearer $token")
                        }
                    }

                    conn = openPollConn("/orders/my-orders/status-summary")
                    var statusCode = conn.responseCode
                    if (statusCode == 404) {
                        conn.disconnect()
                        conn = openPollConn("/orders/my-orders")
                        statusCode = conn.responseCode
                    }
                    if (statusCode == 401 || statusCode == 403) {
                        Log.w(TAG, "Auth rejected ($statusCode), stopping monitor")
                        synchronized(monitorLock) {
                            val monitorPrefs = context.getSharedPreferences(MONITOR_PREFS, Context.MODE_PRIVATE)
                            if (generationBeforePoll != resetGeneration) {
                                Log.d(TAG, "Monitor reset during in-flight $statusCode poll; preserving new session state")
                                return monitorPrefs.getBoolean(KEY_HAS_ACTIVE, false)
                            }
                            monitorPrefs.edit()
                                .putBoolean(KEY_HAS_ACTIVE, false)
                                .commit()
                            cancelAlarmCheck(context)
                        }
                        return false
                    }
                    if (statusCode !in 200..299) {
                        Log.w(TAG, "Poll HTTP $statusCode")
                        return synchronized(monitorLock) {
                            val prefs = context.getSharedPreferences(MONITOR_PREFS, Context.MODE_PRIVATE)
                            if (prefs.contains(KEY_HAS_ACTIVE)) prefs.getBoolean(KEY_HAS_ACTIVE, true) else true
                        }
                    }

                    BufferedReader(InputStreamReader(conn.inputStream)).use { it.readText() }
                } catch (e: Exception) {
                    Log.w(TAG, "Poll network/read error: ${e.message}")
                    return synchronized(monitorLock) {
                        val prefs = context.getSharedPreferences(MONITOR_PREFS, Context.MODE_PRIVATE)
                        if (prefs.contains(KEY_HAS_ACTIVE)) prefs.getBoolean(KEY_HAS_ACTIVE, true) else true
                    }
                } finally {
                    try {
                        conn?.disconnect()
                    } catch (_: Exception) {}
                }

                val orders: JSONArray = try {
                    JSONArray(body)
                } catch (e: Exception) {
                    Log.w(TAG, "Poll JSON parse error: ${e.message}")
                    return synchronized(monitorLock) {
                        val prefs = context.getSharedPreferences(MONITOR_PREFS, Context.MODE_PRIVATE)
                        if (prefs.contains(KEY_HAS_ACTIVE)) prefs.getBoolean(KEY_HAS_ACTIVE, true) else true
                    }
                }

                synchronized(monitorLock) {
                    if (generationBeforePoll != resetGeneration) {
                        Log.d(TAG, "Monitor reset during in-flight poll; discarding stale response")
                        return false
                    }

                    val monitorPrefs = context.getSharedPreferences(MONITOR_PREFS, Context.MODE_PRIVATE)
                    val seeded = monitorPrefs.getBoolean(KEY_SEEDED, false)
                    val notifiedDelivered = (monitorPrefs.getStringSet(KEY_NOTIFIED_DELIVERED, emptySet()) ?: emptySet()).toMutableSet()
                    val notifiedOut = (monitorPrefs.getStringSet(KEY_NOTIFIED_OUT, emptySet()) ?: emptySet()).toMutableSet()

                    var hasActiveOrder = false
                    try {
                        for (i in 0 until orders.length()) {
                            val obj = orders.optJSONObject(i) ?: continue
                            val orderId = obj.optInt("id", -1)
                            if (orderId <= 0) continue
                            val rawOrderNum = if (obj.isNull("order_number")) {
                                ""
                            } else {
                                obj.optString("order_number", "").trim()
                            }
                            val orderNum = if (rawOrderNum.isNotEmpty()) rawOrderNum else "#$orderId"
                            val status = obj.optString("status", "").uppercase()
                            val idKey = orderId.toString()

                            if (status == "PENDING" || status == "CONFIRMED" || status == "PREPARING" || status == "OUT_FOR_DELIVERY") {
                                hasActiveOrder = true
                            }

                            if (!seeded) {
                                if (status == "DELIVERED") notifiedDelivered.add(idKey)
                                if (status == "OUT_FOR_DELIVERY") notifiedOut.add(idKey)
                                continue
                            }

                            if (status == "OUT_FOR_DELIVERY" && notifiedOut.add(idKey)) {
                                showOrderNotification(
                                    context,
                                    orderId,
                                    "អ្នកដឹកកំពុងធ្វើដំណើរ!",
                                    "ការកុម្ម៉ង់ $orderNum កំពុងដឹកជញ្ជូនមករកអ្នក។",
                                    OUT_NOTIFICATION_OFFSET + orderId
                                )
                            } else if (status == "DELIVERED" && notifiedDelivered.add(idKey)) {
                                showOrderNotification(
                                    context,
                                    orderId,
                                    "ការដឹកជញ្ជូនបានដល់គោលដៅហើយ!",
                                    "ការកុម្ម៉ង់ $orderNum ត្រូវបានដឹកជញ្ជូនជោគជ័យ។",
                                    DELIVERED_NOTIFICATION_OFFSET + orderId
                                )
                            }
                        }
                    } catch (e: Exception) {
                        Log.w(TAG, "Poll item parse error: ${e.message}")
                        return if (monitorPrefs.contains(KEY_HAS_ACTIVE)) {
                            monitorPrefs.getBoolean(KEY_HAS_ACTIVE, true)
                        } else {
                            true
                        }
                    }

                    monitorPrefs.edit()
                        .putBoolean(KEY_SEEDED, true)
                        .putBoolean(KEY_HAS_ACTIVE, hasActiveOrder)
                        .putStringSet(KEY_NOTIFIED_DELIVERED, HashSet(notifiedDelivered))
                        .putStringSet(KEY_NOTIFIED_OUT, HashSet(notifiedOut))
                        .commit()
                    lastPollCompletedAtMs = SystemClock.elapsedRealtime()
                    if (!hasActiveOrder) {
                        cancelAlarmCheck(context)
                    }

                    Log.d(TAG, "Checked ${orders.length()} orders, hasActive=$hasActiveOrder")
                    return hasActiveOrder
                }
            }
        }
    }

    private val running = AtomicBoolean(false)
    private var workerThread: Thread? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        ensureChannels(this)
        startForegroundCompat()
        isServiceRunning.set(true)

        if (running.compareAndSet(false, true)) {
            val myGen = workerGeneration.incrementAndGet()
            workerThread = Thread {
                pollLoop(myGen)
            }.apply {
                isDaemon = true
                start()
            }
        }
        return START_STICKY
    }

    override fun onDestroy() {
        workerGeneration.incrementAndGet()
        running.set(false)
        isServiceRunning.set(false)
        workerThread?.interrupt()
        workerThread = null
        super.onDestroy()
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        val monitorPrefs = getSharedPreferences(MONITOR_PREFS, Context.MODE_PRIVATE)
        if (monitorPrefs.getBoolean(KEY_HAS_ACTIVE, false)) {
            Log.d(TAG, "Task removed while order active -> scheduling background alarm checks")
            scheduleAlarmCheck(applicationContext, 1_500L)
        }
        super.onTaskRemoved(rootIntent)
    }

    private fun startForegroundCompat() {
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
        val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val pendingIntent = if (launchIntent != null) {
            PendingIntent.getActivity(this, TRACKING_NOTIFICATION_ID, launchIntent, pendingFlags)
        } else {
            null
        }

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, TRACKING_CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this).setPriority(Notification.PRIORITY_LOW)
        }

        builder.setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Multi Shop Delivery")
            .setContentText("កំពុងតាមដានការដឹកជញ្ជូនរបស់អ្នក...")
            .setOngoing(true)
        if (pendingIntent != null) {
            builder.setContentIntent(pendingIntent)
        }

        val notification = builder.build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                TRACKING_NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
            )
        } else {
            startForeground(TRACKING_NOTIFICATION_ID, notification)
        }
    }

    private fun pollLoop(myGen: Long) {
        while (running.get() && workerGeneration.get() == myGen && !Thread.currentThread().isInterrupted) {
            try {
                val shouldContinue = checkOrdersOnce(this)
                if (!shouldContinue) {
                    if (workerGeneration.get() == myGen) {
                        stopSelf()
                    }
                    break
                }
                Thread.sleep(POLL_INTERVAL_MS)
            } catch (_: InterruptedException) {
                break
            } catch (e: Exception) {
                Log.w(TAG, "pollLoop error: ${e.message}")
                try {
                    Thread.sleep(POLL_INTERVAL_MS)
                } catch (_: InterruptedException) {
                    break
                }
            }
        }
        if (workerGeneration.get() == myGen) {
            running.set(false)
            isServiceRunning.set(false)
        }
    }
}
