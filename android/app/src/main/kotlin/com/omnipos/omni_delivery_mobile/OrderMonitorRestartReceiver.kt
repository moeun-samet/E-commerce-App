package com.omnipos.omni_delivery_mobile

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

class OrderMonitorRestartReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val appContext = context.applicationContext
        val monitorPrefs = appContext.getSharedPreferences("omni_monitor_prefs", Context.MODE_PRIVATE)
        if (!monitorPrefs.getBoolean("has_active_orders", false)) {
            OrderStatusMonitorService.cancelAlarmCheck(appContext)
            return
        }

        val pendingResult = goAsync()
        Thread {
            var hasActive = false
            try {
                hasActive = OrderStatusMonitorService.checkOrdersOnce(
                    appContext,
                    connectTimeoutMs = 4_500,
                    readTimeoutMs = 4_000
                )
            } catch (e: Exception) {
                Log.w("OmniOrderMonitor", "RestartReceiver poll failed: ${e.message}")
                hasActive = monitorPrefs.getBoolean("has_active_orders", false)
            } finally {
                try {
                    if (hasActive) {
                        OrderStatusMonitorService.scheduleAlarmCheck(appContext, 3_000L)
                    } else {
                        OrderStatusMonitorService.cancelAlarmCheck(appContext)
                    }
                } catch (e: Exception) {
                    Log.w("OmniOrderMonitor", "RestartReceiver alarm update failed: ${e.message}")
                } finally {
                    pendingResult.finish()
                }
            }
        }.apply {
            isDaemon = true
            start()
        }
    }
}
