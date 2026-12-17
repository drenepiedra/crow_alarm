package com.gdelataillade.alarm.alarm

import com.gdelataillade.alarm.services.AudioService
import com.gdelataillade.alarm.services.VibrationService
import com.gdelataillade.alarm.services.VolumeService

import android.app.AlarmManager
import android.app.Service
import android.app.PendingIntent
import android.app.ForegroundServiceStartNotAllowedException
import android.content.Intent
import android.content.Context
import android.content.pm.ServiceInfo
import android.os.IBinder
import android.os.PowerManager
import android.os.Build
import io.flutter.Log
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.embedding.engine.FlutterEngine

class AlarmService : Service() {
    private var audioService: AudioService? = null
    private var vibrationService: VibrationService? = null
    private var volumeService: VolumeService? = null
    private var showSystemUI: Boolean = true
    private val autoSilencePis = mutableMapOf<Int, PendingIntent>()

    companion object {
        @JvmStatic
        var ringingAlarmIds: List<Int> = listOf()
    }

    override fun onCreate() {
        super.onCreate()

        audioService = AudioService(this)
        vibrationService = VibrationService(this)
        volumeService = VolumeService(this)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent == null) {
            stopSelf()
            return START_NOT_STICKY
        }

        val action = intent.action
        val id = intent.getIntExtra("id", 0)
        if (action == "STOP_ALARM" && id != 0) {
            stopAlarm(id)
            return START_NOT_STICKY
        }

        val assetAudioPath = intent.getStringExtra("assetAudioPath") ?: return START_NOT_STICKY // Fallback if null
        val loopAudio = intent.getBooleanExtra("loopAudio", true)
        val vibrate = intent.getBooleanExtra("vibrate", true)
        val volume = intent.getDoubleExtra("volume", -1.0)
        val fadeDuration = intent.getDoubleExtra("fadeDuration", 0.0)
        val notificationTitle = intent.getStringExtra("notificationTitle") ?: "Default Title" // Default if null
        val notificationBody = intent.getStringExtra("notificationBody") ?: "Default Body" // Default if null
        val fullScreenIntent = intent.getBooleanExtra("fullScreenIntent", true)

        // Handling notification
        val notificationHandler = NotificationHandler(this)
        val appIntent = applicationContext.packageManager.getLaunchIntentForPackage(applicationContext.packageName)
        val pendingIntent = PendingIntent.getActivity(this, id, appIntent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val notification = notificationHandler.buildNotification(
            notificationTitle,
            notificationBody,
            fullScreenIntent,
            pendingIntent,
            id
        )

        // Starting foreground service safely
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                startForeground(id, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
            } else {
                startForeground(id, notification)
            }
        } catch (e: ForegroundServiceStartNotAllowedException) {
            Log.e("AlarmService", "Foreground service start not allowed", e)
            return START_NOT_STICKY // Return if cannot start foreground service
        } catch (e: SecurityException) {
            Log.e("AlarmService", "Security exception in starting foreground service", e)
            return START_NOT_STICKY // Return on security exception
        }

        AlarmPlugin.eventSink?.success(mapOf("id" to id))

        if (volume >= 0.0 && volume <= 1.0) {
            volumeService?.setVolume(volume, showSystemUI)
        }

        volumeService?.requestAudioFocus()

        audioService?.setOnAudioCompleteListener {
            if (!loopAudio!!) {
                vibrationService?.stopVibrating()
                volumeService?.restorePreviousVolume(showSystemUI)
                volumeService?.abandonAudioFocus()
            }
        }

        audioService?.playAudio(id, assetAudioPath!!, loopAudio!!, fadeDuration!!)

        ringingAlarmIds = audioService?.getPlayingMediaPlayersIds()!!

        if (vibrate!!) {
            val pattern = when (flutterString("flutter.vibrationPattern", "normal")) {
                "suave" -> longArrayOf(0, 250, 750)
                "fuerte" -> longArrayOf(0, 900, 250)
                else -> longArrayOf(0, 500, 500)
            }
            vibrationService?.startVibrating(pattern, 1)
        }

        scheduleAutoSilence(id)

        // Wake up the device
        val autoMinutes = flutterInt("flutter.autoSilenceMinutes", 10).coerceAtLeast(1)
        val wakeLock = (getSystemService(Context.POWER_SERVICE) as PowerManager)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "app:AlarmWakelockTag")
        wakeLock.acquire((autoMinutes + 2) * 60 * 1000L)

        return START_STICKY
    }

    private fun scheduleAutoSilence(id: Int) {
        autoSilencePis.remove(id)?.let { old ->
            try {
                (getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(old)
            } catch (_: Exception) {
            }
        }
        val minutes = flutterInt("flutter.autoSilenceMinutes", 10).coerceIn(1, 60)
        val intent = Intent().setClassName(
            this,
            "com.crowalarm.crow_alarm.AlarmActionReceiver"
        ).apply {
            action = "com.crowalarm.crow_alarm.AUTO_SNOOZE"
            putExtra("id", id)
        }
        val pi = PendingIntent.getBroadcast(
            this,
            id + 600000,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val manager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val at = System.currentTimeMillis() + minutes * 60_000L
        try {
            manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
        } catch (_: SecurityException) {
            manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
        }
        autoSilencePis[id] = pi
    }

    private fun flutterInt(key: String, def: Int): Int {
        val p = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        return when (val v = p.all[key]) {
            is Int -> v
            is Long -> v.toInt()
            else -> def
        }
    }

    private fun flutterString(key: String, def: String): String {
        val p = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        return p.all[key] as? String ?: def
    }

    fun stopAlarm(id: Int) {
        try {
            autoSilencePis.remove(id)?.let { pi ->
                try {
                    (getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(pi)
                } catch (_: Exception) {
                }
            }
            val playingIds = audioService?.getPlayingMediaPlayersIds() ?: listOf()
            ringingAlarmIds = playingIds

            // Safely call methods on 'volumeService' and 'audioService'
            volumeService?.restorePreviousVolume(showSystemUI)
            volumeService?.abandonAudioFocus()

            audioService?.stopAudio(id)

            // Check if media player is empty safely
            if (audioService?.isMediaPlayerEmpty() == true) {
                vibrationService?.stopVibrating()
                stopSelf()
            }

            stopForeground(true)
        } catch (e: IllegalStateException) {
            Log.e("AlarmService", "Illegal State: ${e.message}", e)
        } catch (e: Exception) {
            Log.e("AlarmService", "Error in stopping alarm: ${e.message}", e)
        }
    }

    override fun onDestroy() {
        ringingAlarmIds = listOf()
        val manager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        autoSilencePis.values.forEach { pi ->
            try {
                manager.cancel(pi)
            } catch (_: Exception) {
            }
        }
        autoSilencePis.clear()

        audioService?.cleanUp()
        vibrationService?.stopVibrating()
        volumeService?.restorePreviousVolume(showSystemUI)
        volumeService?.abandonAudioFocus()

        stopForeground(true)

        // Call the superclass method
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? {
        return null
    }
}
