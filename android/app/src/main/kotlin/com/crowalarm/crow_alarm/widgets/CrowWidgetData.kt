package com.crowalarm.crow_alarm.widgets

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Color

/// Datos que Flutter vuelca para que los widgets los pinten sin depender
/// de que la app esté abierta.
class CrowWidgetData(context: Context) {
    private val p: SharedPreferences =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    val dark: Boolean get() = p.getBoolean(KEY_DARK, false)
    val use24h: Boolean get() = p.getBoolean(KEY_USE24H, true)
    val streak: Int get() = p.getInt(KEY_STREAK, 0)
    val week: String get() = p.getString(KEY_WEEK, "0000000") ?: "0000000"
    val today: Int get() = p.getInt(KEY_TODAY, 0)
    val hasAlarm: Boolean get() = p.getBoolean(KEY_HAS_ALARM, false)
    val nextTime: String get() = p.getString(KEY_NEXT_TIME, "") ?: ""
    val nextLabel: String get() = p.getString(KEY_NEXT_LABEL, "") ?: ""
    val nextEpoch: Long get() = p.getLong(KEY_NEXT_EPOCH, 0L)

    fun remainingText(): String {
        if (!hasAlarm || nextEpoch <= 0L) return "Sin alarmas"
        val diff = nextEpoch - System.currentTimeMillis()
        if (diff <= 0L) return "Ahora"
        val totalMinutes = diff / 60000L
        val hours = totalMinutes / 60
        val minutes = totalMinutes % 60
        return if (hours > 0) "en $hours h $minutes min" else "en ${minutes + 1} min"
    }

    companion object {
        const val PREFS = "crow_widget_data"

        private const val KEY_DARK = "dark"
        private const val KEY_USE24H = "use24h"
        private const val KEY_STREAK = "streak"
        private const val KEY_WEEK = "week"
        private const val KEY_TODAY = "today"
        private const val KEY_HAS_ALARM = "hasAlarm"
        private const val KEY_NEXT_TIME = "nextTime"
        private const val KEY_NEXT_LABEL = "nextLabel"
        private const val KEY_NEXT_EPOCH = "nextEpoch"

        fun dim(color: Int, alpha: Int): Int = Color.argb(
            alpha.coerceIn(0, 255),
            Color.red(color),
            Color.green(color),
            Color.blue(color)
        )

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            for (provider in listOf(
                AlarmWidgetProvider::class.java,
                StreakWidgetProvider::class.java,
                CombinedWidgetProvider::class.java
            )) {
                val ids = manager.getAppWidgetIds(
                    ComponentName(context, provider)
                )
                if (ids.isEmpty()) continue
                val intent = Intent(context, provider).apply {
                    action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                    putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
                }
                context.sendBroadcast(intent)
            }
        }
    }
}
