package com.crowalarm.crow_alarm

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/// Utilidades nativas compartidas entre el arranque, los botones de la
/// notificación y el resto del código. Leen los mismos datos que Flutter en
/// `FlutterSharedPreferences`, así todo funciona aunque la app esté cerrada.
object AlarmNative {
    const val PREFS = "FlutterSharedPreferences"
    const val ALARMS_KEY = "flutter.alarms"
    const val SOUND_KEY = "flutter.sound"
    const val VIBRATE_KEY = "flutter.vibrate"
    const val SNOOZE_KEY = "flutter.snoozeMinutes"
    const val AUTO_SILENCE_KEY = "flutter.autoSilenceMinutes"
    const val FADE_KEY = "flutter.fadeSeconds"
    const val VIBRATION_KEY = "flutter.vibrationPattern"
    const val UP_DAYS_KEY = "flutter.upDays"
    const val TOTAL_WAKES_KEY = "flutter.totalWakes"
    const val BEST_STREAK_KEY = "flutter.bestStreak"
    const val FREEZES_KEY = "flutter.freezes"
    const val NOTICE_KEY = "flutter.upcomingNotice"
    const val NOTICE_LEAD_KEY = "flutter.upcomingLeadMinutes"

    const val PLUGIN_KEY_PREFIX = "flutter.__alarm_id__"
    const val LIST_PREFIX = "VGhpcyBpcyB0aGUgcHJlZml4IGZvciBhIGxpc3Qu"
    const val JSON_LIST_PREFIX = "$LIST_PREFIX!"
    const val DEFAULT_SOUND = "assets/crow.wav"
    const val ALARM_RECEIVER_CLASS = "com.gdelataillade.alarm.alarm.AlarmReceiver"
    const val ALARM_SERVICE_CLASS = "com.gdelataillade.alarm.alarm.AlarmService"
    const val ACTION_RECEIVER_CLASS = "com.crowalarm.crow_alarm.AlarmActionReceiver"

    const val ACTION_STOP = "com.crowalarm.crow_alarm.STOP"
    const val ACTION_SNOOZE = "com.crowalarm.crow_alarm.SNOOZE"
    const val ACTION_AUTO_SNOOZE = "com.crowalarm.crow_alarm.AUTO_SNOOZE"

    fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun intPref(p: SharedPreferences, key: String, def: Int): Int = when (val v = p.all[key]) {
        is Int -> v
        is Long -> v.toInt()
        else -> def
    }

    fun boolPref(p: SharedPreferences, key: String, def: Boolean): Boolean =
        p.all[key] as? Boolean ?: def

    fun readAlarms(p: SharedPreferences): JSONArray = try {
        JSONArray(p.getString(ALARMS_KEY, "[]") ?: "[]")
    } catch (_: Exception) {
        JSONArray()
    }

    fun soundFor(alarm: JSONObject, p: SharedPreferences): String {
        val own = if (alarm.isNull("sound")) "" else alarm.optString("sound", "")
        if (own.isNotEmpty()) return own
        return p.getString(SOUND_KEY, DEFAULT_SOUND)?.takeIf { it.isNotEmpty() }
            ?: DEFAULT_SOUND
    }

    fun nextTriggerMillis(
        alarm: JSONObject,
        savedPluginJson: String?,
        now: Long = System.currentTimeMillis()
    ): Long? {
        val days = mutableSetOf<Int>()
        alarm.optJSONArray("days")?.let { arr ->
            for (i in 0 until arr.length()) days.add(arr.optInt(i))
        }
        val skipUntil = alarm.optLong("skipUntil", 0L)

        if (days.isEmpty()) {
            val saved = savedPluginJson?.let {
                try {
                    JSONObject(it).optLong("dateTime", 0L)
                } catch (_: Exception) {
                    0L
                }
            } ?: 0L
            val millis = saved / 1000L
            if (skipUntil > 0L && millis <= skipUntil) return null
            return if (millis > now) millis else null
        }

        val hour = alarm.optInt("hour", 0)
        val minute = alarm.optInt("minute", 0)
        val cal = Calendar.getInstance()
        var regular: Long? = null
        for (offset in 0..14) {
            cal.timeInMillis = now
            cal.add(Calendar.DAY_OF_YEAR, offset)
            cal.set(Calendar.HOUR_OF_DAY, hour)
            cal.set(Calendar.MINUTE, minute)
            cal.set(Calendar.SECOND, 0)
            cal.set(Calendar.MILLISECOND, 0)
            val weekday = cal.get(Calendar.DAY_OF_WEEK)
            val appDay = if (weekday == Calendar.SUNDAY) 7 else weekday - 1
            val millis = cal.timeInMillis
            if (millis > now && millis > skipUntil && appDay in days) {
                regular = millis
                break
            }
        }
        if (regular == null) return null

        // Un pospuesto activo manda, aunque sea antes de la hora habitual.
        val savedMillis = savedPluginJson?.let {
            try {
                JSONObject(it).optLong("dateTime", 0L) / 1000L
            } catch (_: Exception) {
                0L
            }
        } ?: 0L
        if (savedMillis > now && savedMillis > skipUntil && savedMillis < regular) {
            return savedMillis
        }
        return regular
    }

    fun scheduleAlarm(
        context: Context,
        id: Int,
        triggerAt: Long,
        sound: String,
        vibrate: Boolean,
        fadeSeconds: Int,
        title: String,
        body: String
    ) {
        val intent = Intent().setClassName(context, ALARM_RECEIVER_CLASS).apply {
            putExtra("id", id)
            putExtra("assetAudioPath", sound)
            putExtra("loopAudio", true)
            putExtra("vibrate", vibrate)
            putExtra("fadeDuration", fadeSeconds.toDouble())
            putExtra("notificationTitle", title)
            putExtra("notificationBody", body)
            putExtra("fullScreenIntent", true)
        }
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        try {
            manager.setExactAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                triggerAt,
                pendingIntent
            )
        } catch (_: SecurityException) {
            manager.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                triggerAt,
                pendingIntent
            )
        }
    }

    fun pluginAlarmJson(
        id: Int,
        triggerAt: Long,
        sound: String,
        vibrate: Boolean,
        fadeSeconds: Int,
        title: String,
        body: String
    ): String = JSONObject().apply {
        put("id", id)
        put("dateTime", triggerAt * 1000L)
        put("assetAudioPath", sound)
        put("loopAudio", true)
        put("vibrate", vibrate)
        put("volume", JSONObject.NULL)
        put("fadeDuration", fadeSeconds.toDouble())
        put("notificationTitle", title)
        put("notificationBody", body)
        put("enableNotificationOnKill", true)
        put("androidFullScreenIntent", true)
    }.toString()

    fun rescheduleAll(context: Context) {
        val p = prefs(context)
        val editor = p.edit()
        val vibrate = boolPref(p, VIBRATE_KEY, true)
        val fade = intPref(p, FADE_KEY, 5)
        val alarms = readAlarms(p)
        val valid = mutableSetOf<Int>()

        for (i in 0 until alarms.length()) {
            val alarm = alarms.optJSONObject(i) ?: continue
            val id = alarm.optInt("id", 0)
            if (id == 0) continue
            val pluginKey = "$PLUGIN_KEY_PREFIX$id"
            if (!alarm.optBoolean("enabled", true)) {
                editor.remove(pluginKey)
                continue
            }
            val triggerAt = nextTriggerMillis(alarm, p.getString(pluginKey, null))
            if (triggerAt == null) {
                editor.remove(pluginKey)
                continue
            }
            val label = alarm.optString("label", "")
            val title = label.ifEmpty { "Despertador" }
            val body = "El cuervo te despierta"
            val sound = soundFor(alarm, p)
            scheduleAlarm(context, id, triggerAt, sound, vibrate, fade, title, body)
            editor.putString(
                pluginKey,
                pluginAlarmJson(id, triggerAt, sound, vibrate, fade, title, body)
            )
            valid.add(id)
        }

        for (key in p.all.keys) {
            if (key.startsWith(PLUGIN_KEY_PREFIX)) {
                val id = key.removePrefix(PLUGIN_KEY_PREFIX).toIntOrNull()
                if (id == null || id !in valid) editor.remove(key)
            }
        }
        editor.apply()
        refreshWidgetData(context)
    }

    fun stopService(context: Context, id: Int) {
        val stopIntent = Intent().setClassName(context, ALARM_SERVICE_CLASS).apply {
            action = "STOP_ALARM"
            putExtra("id", id)
        }
        try {
            context.startService(stopIntent)
        } catch (_: Exception) {
            try {
                context.stopService(stopIntent)
            } catch (_: Exception) {
            }
        }
    }

    fun stopAlarm(context: Context, id: Int, countWake: Boolean) {
        stopService(context, id)
        val p = prefs(context)
        val editor = p.edit()
        val alarms = readAlarms(p)
        var found: JSONObject? = null
        for (i in 0 until alarms.length()) {
            val alarm = alarms.optJSONObject(i) ?: continue
            if (alarm.optInt("id", 0) == id) {
                found = alarm
                break
            }
        }

        if (found != null) {
            val days = found.optJSONArray("days")
            if (days == null || days.length() == 0) {
                found.put("enabled", false)
                editor.remove("$PLUGIN_KEY_PREFIX$id")
            } else {
                found.put("skipUntil", 0L)
                val triggerAt = nextTriggerMillis(found, p.getString("$PLUGIN_KEY_PREFIX$id", null))
                if (triggerAt != null) {
                    val label = found.optString("label", "")
                    val title = label.ifEmpty { "Despertador" }
                    val body = "El cuervo te despierta"
                    val sound = soundFor(found, p)
                    val vibrate = boolPref(p, VIBRATE_KEY, true)
                    val fade = intPref(p, FADE_KEY, 5)
                    scheduleAlarm(context, id, triggerAt, sound, vibrate, fade, title, body)
                    editor.putString(
                        "$PLUGIN_KEY_PREFIX$id",
                        pluginAlarmJson(id, triggerAt, sound, vibrate, fade, title, body)
                    )
                } else {
                    editor.remove("$PLUGIN_KEY_PREFIX$id")
                }
            }
            editor.putString(ALARMS_KEY, alarms.toString())
        } else {
            editor.remove("$PLUGIN_KEY_PREFIX$id")
        }

        if (countWake) recordWake(context, editor)
        editor.apply()
        refreshWidgetData(context)
    }

    fun snoozeAlarm(context: Context, id: Int, minutes: Int? = null) {
        stopService(context, id)
        val p = prefs(context)
        val editor = p.edit()
        val mins = minutes ?: intPref(p, SNOOZE_KEY, 10)
        val triggerAt = System.currentTimeMillis() + mins.coerceAtLeast(1) * 60_000L
        val savedKey = "$PLUGIN_KEY_PREFIX$id"
        val savedJson = p.getString(savedKey, null)

        val base = if (savedJson != null) {
            try {
                JSONObject(savedJson)
            } catch (_: Exception) {
                null
            }
        } else null

        val alarms = readAlarms(p)
        var appAlarm: JSONObject? = null
        for (i in 0 until alarms.length()) {
            val a = alarms.optJSONObject(i) ?: continue
            if (a.optInt("id", 0) == id) {
                appAlarm = a
                break
            }
        }
        val sound = base?.optString("assetAudioPath", "")
            ?.takeIf { it.isNotEmpty() }
            ?: (appAlarm?.let { soundFor(it, p) } ?: DEFAULT_SOUND)
        val title = base?.optString("notificationTitle", "")
            ?.takeIf { it.isNotEmpty() }
            ?: appAlarm?.optString("label", "")?.ifEmpty { "Despertador" }
            ?: "Despertador"
        val body = base?.optString("notificationBody", "")
            ?.takeIf { it.isNotEmpty() } ?: "El cuervo te despierta"
        val vibrate = base?.optBoolean("vibrate", boolPref(p, VIBRATE_KEY, true))
            ?: boolPref(p, VIBRATE_KEY, true)
        val fade = base?.optDouble("fadeDuration", intPref(p, FADE_KEY, 5).toDouble())
            ?.toInt() ?: intPref(p, FADE_KEY, 5)

        scheduleAlarm(context, id, triggerAt, sound, vibrate, fade, title, body)
        editor.putString(
            savedKey,
            pluginAlarmJson(id, triggerAt, sound, vibrate, fade, title, body)
        )
        editor.apply()
        refreshWidgetData(context)
    }

    fun recordWake(context: Context, editor: SharedPreferences.Editor? = null) {
        val p = prefs(context)
        val e = editor ?: p.edit()
        val days = readUpDays(p)
        val today = isoDate(Calendar.getInstance())
        days.add(today)
        e.putString(UP_DAYS_KEY, encodeStringList(days.toList()))
        e.putInt(TOTAL_WAKES_KEY, intPref(p, TOTAL_WAKES_KEY, 0) + 1)
        val best = intPref(p, BEST_STREAK_KEY, 0)
        val current = streak(days, Calendar.getInstance())
        if (current > best) e.putInt(BEST_STREAK_KEY, current)
        if (editor == null) e.apply()
    }

    /// Decodifica una lista en el formato de plataforma de shared_preferences
    /// (prefijo + lista Java serializada en Base64). Devuelve null si no es
    /// válida.
    private fun decodePlatformList(payload: String): MutableSet<String>? {
        return try {
            val bytes = android.util.Base64.decode(payload, android.util.Base64.DEFAULT)
            java.io.ObjectInputStream(java.io.ByteArrayInputStream(bytes)).use { ois ->
                val list = ois.readObject() as? List<*>
                val set = mutableSetOf<String>()
                list?.forEach { if (it is String) set.add(it) }
                set
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun parseJsonListOrNull(json: String): MutableSet<String>? {
        return try {
            val arr = JSONArray(json)
            val set = mutableSetOf<String>()
            for (i in 0 until arr.length()) set.add(arr.optString(i))
            set
        } catch (_: Exception) {
            null
        }
    }

    private fun parseJsonList(json: String): MutableSet<String> =
        parseJsonListOrNull(json) ?: mutableSetOf()

    /// Lee `upDays` aceptando el formato de plataforma, el formato JSON con
    /// prefijo `!` que llegó a guardar una versión nativa anterior y el JSON
    /// antiguo con el prefijo corto.
    fun decodeStringList(raw: String): MutableSet<String> {
        if (raw.startsWith(JSON_LIST_PREFIX)) {
            val payload = raw.substring(JSON_LIST_PREFIX.length)
            parseJsonListOrNull(payload)?.let { return it }
            decodePlatformList(payload)?.let { return it }
            return mutableSetOf()
        }
        if (raw.startsWith(LIST_PREFIX)) {
            val payload = raw.substring(LIST_PREFIX.length)
            decodePlatformList(payload)?.let { return it }
            return parseJsonList(payload)
        }
        return parseJsonList(raw)
    }

    fun readUpDays(p: SharedPreferences): MutableSet<String> {
        val raw = p.getString(UP_DAYS_KEY, null) ?: return mutableSetOf()
        return decodeStringList(raw)
    }

    /// Escribe `upDays` con el mismo formato que usa shared_preferences en
    /// Android (prefijo de lista de plataforma + lista Java serializada en
    /// Base64), para que Flutter la lea como List<String>.
    fun encodeStringList(values: List<String>): String {
        val baos = java.io.ByteArrayOutputStream()
        java.io.ObjectOutputStream(baos).use { oos ->
            oos.writeObject(java.util.ArrayList(values))
        }
        val encoded = android.util.Base64.encodeToString(
            baos.toByteArray(),
            android.util.Base64.DEFAULT
        )
        return LIST_PREFIX + encoded
    }

    /// Repara valores de `upDays` que no estén en el formato de plataforma y
    /// que hacen que Flutter falle al leerlos, dejando la pantalla en negro.
    fun repairPrefs(context: Context) {
        val p = prefs(context)
        val raw = p.getString(UP_DAYS_KEY, null) ?: return
        val platformPrefix = raw.startsWith(LIST_PREFIX) && !raw.startsWith(JSON_LIST_PREFIX)
        val validPlatform = platformPrefix &&
            decodePlatformList(raw.substring(LIST_PREFIX.length)) != null
        if (validPlatform) return
        val days = decodeStringList(raw)
        p.edit().putString(UP_DAYS_KEY, encodeStringList(days.toList())).commit()
    }

    fun streak(days: Set<String>, cal: Calendar): Int {
        val c = cal.clone() as Calendar
        if (isoDate(c) !in days) c.add(Calendar.DAY_OF_YEAR, -1)
        var n = 0
        while (isoDate(c) in days) {
            n++
            c.add(Calendar.DAY_OF_YEAR, -1)
        }
        return n
    }

    fun isoDate(cal: Calendar): String = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(cal.time)

    private fun formatTime(hour: Int, minute: Int, use24h: Boolean): String {
        val mm = minute.toString().padStart(2, '0')
        if (use24h) return hour.toString().padStart(2, '0') + ":" + mm
        val h = if (hour % 12 == 0) 12 else hour % 12
        return "$h:$mm ${if (hour < 12) "AM" else "PM"}"
    }

    fun refreshWidgetData(context: Context) {
        val p = prefs(context)
        val alarms = readAlarms(p)
        var bestTime: Long? = null
        var bestHour = 0
        var bestMinute = 0
        var bestLabel = ""
        for (i in 0 until alarms.length()) {
            val a = alarms.optJSONObject(i) ?: continue
            if (!a.optBoolean("enabled", true)) continue
            val id = a.optInt("id", 0)
            val t = nextTriggerMillis(a, p.getString("$PLUGIN_KEY_PREFIX$id", null)) ?: continue
            if (bestTime == null || t < bestTime) {
                bestTime = t
                bestHour = a.optInt("hour", 0)
                bestMinute = a.optInt("minute", 0)
                bestLabel = a.optString("label", "")
            }
        }
        val use24h = boolPref(p, "flutter.use24h", true)
        val dark = boolPref(p, "flutter.dark", false)
        val days = readUpDays(p)
        val cal = Calendar.getInstance()
        if (bestTime != null) {
            val c = Calendar.getInstance()
            c.timeInMillis = bestTime
            bestHour = c.get(Calendar.HOUR_OF_DAY)
            bestMinute = c.get(Calendar.MINUTE)
        }
        val today = (cal.get(Calendar.DAY_OF_WEEK) + 5) % 7
        val weekCal = cal.clone() as Calendar
        weekCal.add(Calendar.DAY_OF_YEAR, -(today))
        val week = StringBuilder()
        for (i in 0..6) {
            week.append(if (isoDate(weekCal) in days) '1' else '0')
            weekCal.add(Calendar.DAY_OF_YEAR, 1)
        }
        val wp = context.getSharedPreferences("crow_widget_data", Context.MODE_PRIVATE)
        wp.edit()
            .putBoolean("dark", dark)
            .putBoolean("use24h", use24h)
            .putInt("streak", streak(days, cal))
            .putString("week", week.toString())
            .putInt("today", today)
            .putBoolean("hasAlarm", bestTime != null)
            .putString(
                "nextTime",
                if (bestTime == null) "" else formatTime(bestHour, bestMinute, use24h)
            )
            .putString(
                "nextLabel",
                bestLabel.ifEmpty { "Despertador" }
            )
            .putLong("nextEpoch", bestTime ?: 0L)
            .apply()
        com.crowalarm.crow_alarm.widgets.CrowWidgetData.updateAll(context)
        scheduleUpcomingNotice(context, bestTime, bestHour, bestMinute, bestLabel, use24h)
    }

    fun scheduleUpcomingNotice(
        context: Context,
        epoch: Long?,
        hour: Int,
        minute: Int,
        label: String,
        use24h: Boolean
    ) {
        val p = prefs(context)
        val enabled = boolPref(p, NOTICE_KEY, true)
        val lead = intPref(p, NOTICE_LEAD_KEY, 30)
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val now = System.currentTimeMillis()
        val showIntent = Intent().setClassName(
            context,
            "com.crowalarm.crow_alarm.UpcomingNoticeReceiver"
        )
        val showPi = PendingIntent.getBroadcast(
            context,
            9001,
            showIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        manager.cancel(showPi)
        if (!enabled || epoch == null || epoch <= now) return

        val at = maxOf(now + 1000L, epoch - lead.coerceAtLeast(1) * 60_000L)
        val minutesLeft = ((epoch - at) / 60_000L).toInt().coerceAtLeast(1)
        val showWithText = Intent().setClassName(
            context,
            "com.crowalarm.crow_alarm.UpcomingNoticeReceiver"
        ).apply {
            putExtra("title", "Próxima alarma en $minutesLeft min")
            putExtra(
                "body",
                formatTime(hour, minute, use24h) + " · " + label.ifEmpty { "Despertador" }
            )
        }
        val finalPi = PendingIntent.getBroadcast(
            context,
            9001,
            showWithText,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        try {
            manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, finalPi)
        } catch (_: SecurityException) {
            manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, finalPi)
        }
    }
}
