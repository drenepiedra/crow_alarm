package com.crowalarm.crow_alarm.widgets

import android.appwidget.AppWidgetManager
import android.content.Context

enum class WidgetSize { SMALL, MEDIUM, LARGE }

/// Decide qué maquetación usar según el tamaño real del widget en la pantalla.
/// Los umbrales están en dp y cubren desde 2x1 hasta 4x4 o más.
object WidgetSizing {
    fun from(context: Context, manager: AppWidgetManager, widgetId: Int): WidgetSize {
        val options = manager.getAppWidgetOptions(widgetId)
        val width = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 250)
        val height = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 110)
        return from(width, height)
    }

    fun from(width: Int, height: Int): WidgetSize = when {
        width < 195 || height < 95 -> WidgetSize.SMALL
        width >= 240 && height >= 160 -> WidgetSize.LARGE
        else -> WidgetSize.MEDIUM
    }
}
