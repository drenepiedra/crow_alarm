package com.crowalarm.crow_alarm

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/// Reprograma las alarmas tras reiniciar el móvil o cambiar la hora/zona.
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED -> AlarmNative.rescheduleAll(context)
        }
        com.crowalarm.crow_alarm.widgets.CrowWidgetData.updateAll(context)
    }
}
