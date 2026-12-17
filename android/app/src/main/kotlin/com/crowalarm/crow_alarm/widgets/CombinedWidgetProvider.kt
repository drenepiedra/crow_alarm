package com.crowalarm.crow_alarm.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.widget.RemoteViews
import com.crowalarm.crow_alarm.MainActivity
import com.crowalarm.crow_alarm.R
import java.util.Calendar

class CombinedWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) {
            appWidgetManager.updateAppWidget(id, build(context))
        }
    }

    private fun build(context: Context): RemoteViews {
        val data = CrowWidgetData(context)
        val dark = data.dark
        val views = RemoteViews(context.packageName, R.layout.widget_combined)

        views.setInt(
            R.id.widget_root,
            "setBackgroundResource",
            if (dark) R.drawable.widget_bg_dark else R.drawable.widget_bg_light
        )

        val fg = if (dark) Color.WHITE else Color.BLACK
        views.setTextColor(R.id.widget_title, CrowWidgetData.dim(fg, 150))
        views.setTextColor(R.id.widget_time, fg)
        views.setTextColor(R.id.widget_label, CrowWidgetData.dim(fg, 190))
        views.setTextColor(R.id.widget_remaining, CrowWidgetData.dim(fg, 130))
        views.setTextColor(R.id.widget_streak, fg)
        views.setTextColor(R.id.widget_days, CrowWidgetData.dim(fg, 180))
        views.setImageViewResource(
            R.id.widget_flame,
            if (dark) R.drawable.ic_flame_white else R.drawable.ic_flame
        )

        if (data.hasAlarm) {
            views.setTextViewText(R.id.widget_time, data.nextTime)
            views.setTextViewText(
                R.id.widget_label,
                data.nextLabel.ifEmpty { "Despertador" }
            )
            views.setTextViewText(R.id.widget_remaining, data.remainingText())
        } else {
            views.setTextViewText(R.id.widget_time, "--:--")
            views.setTextViewText(R.id.widget_label, "Sin alarmas")
            views.setTextViewText(R.id.widget_remaining, "Toca para programar una")
        }
        views.setTextViewText(R.id.widget_streak, data.streak.toString())
        views.setTextViewText(
            R.id.widget_days,
            if (data.streak == 1) "día" else "días"
        )

        val week = data.week.padEnd(7, '0')
        val today = (Calendar.getInstance().get(Calendar.DAY_OF_WEEK) + 5) % 7
        val days = intArrayOf(
            R.id.widget_d0,
            R.id.widget_d1,
            R.id.widget_d2,
            R.id.widget_d3,
            R.id.widget_d4,
            R.id.widget_d5,
            R.id.widget_d6
        )
        val letters = "LMXJVSD"
        for (i in days.indices) {
            val up = week.getOrElse(i) { '0' } == '1'
            val isToday = i == today
            val background = when {
                up -> if (dark) R.drawable.day_on_dark else R.drawable.day_on_light
                isToday -> if (dark) R.drawable.day_today_dark else R.drawable.day_today_light
                else -> if (dark) R.drawable.day_off_dark else R.drawable.day_off_light
            }
            views.setInt(days[i], "setBackgroundResource", background)
            views.setTextViewText(days[i], letters[i].toString())
            views.setTextColor(
                days[i],
                if (up) (if (dark) Color.BLACK else Color.WHITE)
                else CrowWidgetData.dim(fg, if (isToday) 255 else 140)
            )
        }

        views.setOnClickPendingIntent(R.id.widget_root, openApp(context))
        return views
    }

    private fun openApp(context: Context): PendingIntent {
        val intent = (context.packageManager
            .getLaunchIntentForPackage(context.packageName)
            ?: Intent(context, MainActivity::class.java)).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        return PendingIntent.getActivity(
            context,
            12,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }
}
