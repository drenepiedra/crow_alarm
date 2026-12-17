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

class AlarmWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) updateWidget(context, appWidgetManager, id)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: android.os.Bundle
    ) {
        updateWidget(context, appWidgetManager, appWidgetId)
    }

    private fun updateWidget(
        context: Context,
        manager: AppWidgetManager,
        widgetId: Int
    ) {
        val size = WidgetSizing.from(context, manager, widgetId)
        val layout = when (size) {
            WidgetSize.SMALL -> R.layout.widget_alarm_small
            WidgetSize.LARGE -> R.layout.widget_alarm_large
            WidgetSize.MEDIUM -> R.layout.widget_alarm
        }
        manager.updateAppWidget(widgetId, build(context, layout))
    }

    private fun build(context: Context, layout: Int): RemoteViews {
        val data = CrowWidgetData(context)
        val dark = data.dark
        val views = RemoteViews(context.packageName, layout)

        views.setInt(
            R.id.widget_root,
            "setBackgroundResource",
            if (dark) R.drawable.widget_bg_dark else R.drawable.widget_bg_light
        )

        val fg = if (dark) Color.WHITE else Color.BLACK
        views.setTextColor(R.id.widget_title, CrowWidgetData.dim(fg, 150))
        views.setTextColor(R.id.widget_time, fg)
        views.setTextColor(R.id.widget_label, CrowWidgetData.dim(fg, 180))
        views.setTextColor(R.id.widget_remaining, CrowWidgetData.dim(fg, 130))
        views.setImageViewResource(
            R.id.widget_alarm_icon,
            if (dark) R.drawable.ic_alarm_white else R.drawable.ic_alarm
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
            10,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }
}
