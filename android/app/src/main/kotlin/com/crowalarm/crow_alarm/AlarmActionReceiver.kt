package com.crowalarm.crow_alarm

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.crowalarm.crow_alarm.widgets.CrowWidgetData
import com.gdelataillade.alarm.alarm.AlarmService

/// Recibe los botones "Posponer"/"Detener" de la notificación y el aviso de
/// silencio automático. Si la app está viva, delega en Flutter; si no, hace
/// todo de forma nativa con los datos guardados.
class AlarmActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra("id", 0)
        if (id == 0) return
        val action = intent.action ?: return
        if (action == AlarmNative.ACTION_AUTO_SNOOZE &&
            id !in AlarmService.ringingAlarmIds
        ) {
            return
        }

        if (MainActivity.eventsReady && MainActivity.nativeActionSink != null) {
            val dartAction = when (action) {
                AlarmNative.ACTION_STOP -> "stop"
                else -> "snooze"
            }
            MainActivity.nativeActionSink?.invoke(dartAction, id)
            return
        }

        when (action) {
            AlarmNative.ACTION_STOP -> AlarmNative.stopAlarm(context, id, true)
            AlarmNative.ACTION_SNOOZE,
            AlarmNative.ACTION_AUTO_SNOOZE -> AlarmNative.snoozeAlarm(context, id)
        }
        CrowWidgetData.updateAll(context)
    }
}
