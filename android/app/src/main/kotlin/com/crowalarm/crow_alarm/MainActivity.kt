package com.crowalarm.crow_alarm

import android.Manifest
import android.app.AlarmManager
import android.app.AlertDialog
import android.app.NotificationManager
import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaRecorder
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.provider.Settings
import android.view.KeyEvent
import com.crowalarm.crow_alarm.widgets.CrowWidgetData
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class MainActivity : FlutterActivity() {
    private val channelName = "crow_alarm/permissions"
    private val widgetChannelName = "crow_alarm/widgets"
    private val ringChannelName = "crow_alarm/ring"
    private val eventsChannelName = "crow_alarm/events"
    private val soundChannelName = "crow_alarm/sound"
    private val backupChannelName = "crow_alarm/backup"
    private val photoChannelName = "crow_alarm/photo"
    private val debugChannelName = "crow_alarm/debug"

    private var ringChannel: MethodChannel? = null
    private var eventsChannel: MethodChannel? = null
    private var ringActive = false
    private var uiDisplayed = false
    private var logUri: Uri? = null
    private val logLock = Any()

    private var recorder: MediaRecorder? = null
    private var recordingPath: String? = null
    private var pendingAudioResult: MethodChannel.Result? = null

    private var pendingBackupResult: MethodChannel.Result? = null
    private var pendingExportJson: String? = null
    private var pendingPhotoResult: MethodChannel.Result? = null

    companion object {
        @Volatile
        var eventsReady = false

        @JvmStatic
        var nativeActionSink: ((String, Int) -> Unit)? = null
    }

    private fun log(msg: String) {
        synchronized(logLock) {
            try {
                val stamp = SimpleDateFormat("HH:mm:ss.SSS", Locale.US).format(Date())
                val line = "$stamp $msg\n"
                val file = File(getExternalFilesDir(null), "crow_startup.log")
                file.appendText(line)
                val all = file.readText()
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    var uri = logUri
                    if (uri == null) {
                        try {
                            contentResolver.query(
                                MediaStore.Downloads.EXTERNAL_CONTENT_URI,
                                arrayOf(MediaStore.MediaColumns._ID),
                                "${MediaStore.MediaColumns.DISPLAY_NAME} = ?",
                                arrayOf("crow_alarm_log.txt"),
                                null
                            )?.use { cursor ->
                                if (cursor.moveToFirst()) {
                                    uri = ContentUris.withAppendedId(
                                        MediaStore.Downloads.EXTERNAL_CONTENT_URI,
                                        cursor.getLong(0)
                                    )
                                }
                            }
                        } catch (_: Throwable) {
                        }
                        if (uri == null) {
                            val values = ContentValues().apply {
                                put(MediaStore.MediaColumns.DISPLAY_NAME, "crow_alarm_log.txt")
                                put(MediaStore.MediaColumns.MIME_TYPE, "text/plain")
                                put(
                                    MediaStore.MediaColumns.RELATIVE_PATH,
                                    android.os.Environment.DIRECTORY_DOWNLOADS
                                )
                            }
                            uri = contentResolver.insert(
                                MediaStore.Downloads.EXTERNAL_CONTENT_URI,
                                values
                            )
                        }
                        logUri = uri
                    }
                    val target = uri
                    if (target != null) {
                        contentResolver.openOutputStream(target, "wt")?.use { out ->
                            out.write(all.toByteArray())
                        }
                    }
                }
            } catch (_: Throwable) {
            }
        }
    }

    private fun errorDialog(message: String) {
        try {
            AlertDialog.Builder(this)
                .setTitle("Error al iniciar Crow Alarm")
                .setMessage(message.take(1800))
                .setPositiveButton("OK", null)
                .show()
        } catch (_: Throwable) {
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        log("onCreate start")
        try {
            AlarmNative.repairPrefs(applicationContext)
            log("repairPrefs ok")
        } catch (t: Throwable) {
            log("repairPrefs error: $t")
        }
        try {
            super.onCreate(savedInstanceState)
            log("onCreate after super")
        } catch (t: Throwable) {
            log("onCreate super error: $t")
            throw t
        }
        Handler(Looper.getMainLooper()).postDelayed({
            if (!uiDisplayed && !isFinishing && !isDestroyed) {
                log("Flutter UI not displayed after 8s")
                val file = File(getExternalFilesDir(null), "crow_startup.log")
                val text = try { file.readText() } catch (_: Throwable) { "sin log" }
                errorDialog(text)
            }
        }, 8000)
    }

    override fun onFlutterUiDisplayed() {
        uiDisplayed = true
        log("onFlutterUiDisplayed")
        super.onFlutterUiDisplayed()
    }

    override fun onResume() {
        super.onResume()
        log("onResume")
    }

    override fun onKeyDown(keyCode: Int, event: KeyEvent?): Boolean {
        if (ringActive && (
                keyCode == KeyEvent.KEYCODE_VOLUME_UP ||
                    keyCode == KeyEvent.KEYCODE_VOLUME_DOWN ||
                    keyCode == KeyEvent.KEYCODE_VOLUME_MUTE
                )
        ) {
            ringChannel?.invokeMethod("snoozeFromVolume", null)
            return true
        }
        return super.onKeyDown(keyCode, event)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        log("configureFlutterEngine start")
        super.configureFlutterEngine(flutterEngine)
        log("configureFlutterEngine super ok")
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, debugChannelName)
            .setMethodCallHandler { call, result ->
                if (call.method == "log") {
                    log("DART: " + (call.argument<String>("msg") ?: ""))
                    result.success(true)
                } else {
                    result.notImplemented()
                }
            }

        eventsChannel = MethodChannel(messenger, eventsChannelName)
        eventsChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "ready" -> {
                    eventsReady = true
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }
        nativeActionSink = { action, id ->
            eventsChannel?.invokeMethod(
                "alarmAction",
                mapOf("action" to action, "id" to id)
            )
        }

        ringChannel = MethodChannel(messenger, ringChannelName)
        ringChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "setActive" -> {
                    ringActive = call.argument<Boolean>("active") ?: false
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, widgetChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "update" -> {
                        val prefs = getSharedPreferences(CrowWidgetData.PREFS, MODE_PRIVATE)
                        prefs.edit()
                            .putBoolean("dark", call.argument<Boolean>("dark") ?: false)
                            .putBoolean("use24h", call.argument<Boolean>("use24h") ?: true)
                            .putInt("streak", call.argument<Int>("streak") ?: 0)
                            .putString("week", call.argument<String>("week") ?: "0000000")
                            .putInt("today", call.argument<Int>("today") ?: 0)
                            .putBoolean(
                                "hasAlarm",
                                call.argument<Boolean>("hasAlarm") ?: false
                            )
                            .putString(
                                "nextTime",
                                call.argument<String>("nextTime") ?: ""
                            )
                            .putString(
                                "nextLabel",
                                call.argument<String>("nextLabel") ?: ""
                            )
                            .putLong(
                                "nextEpoch",
                                call.argument<Long>("nextEpoch") ?: 0L
                            )
                            .apply()
                        AlarmNative.refreshWidgetData(this)
                        result.success(true)
                    }

                    else -> result.notImplemented()
                }
            }

        MethodChannel(messenger, soundChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestAudio" -> requestAudioPermission(result)
                    "startRecording" -> startRecording(result)
                    "stopRecording" -> stopRecording(result)
                    "deleteAudio" -> {
                        val path = call.argument<String>("path")
                        result.success(deleteRecording(path))
                    }

                    else -> result.notImplemented()
                }
            }

        MethodChannel(messenger, backupChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "export" -> {
                        val json = call.argument<String>("json") ?: ""
                        exportBackup(json, result)
                    }

                    "import" -> importBackup(result)
                    else -> result.notImplemented()
                }
            }

        MethodChannel(messenger, photoChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "takePhoto" -> takePhoto(result)
                    else -> result.notImplemented()
                }
            }

        MethodChannel(messenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "areNotificationsEnabled" -> {
                        val manager =
                            getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                        result.success(manager.areNotificationsEnabled())
                    }

                    "requestNotifications" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                            PackageManager.PERMISSION_GRANTED
                        ) {
                            requestPermissions(
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                1001
                            )
                        }
                        result.success(true)
                    }

                    "openNotificationSettings" -> {
                        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                        } else {
                            Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.parse("package:$packageName")
                            )
                        }
                        try {
                            startActivity(intent)
                        } catch (_: Exception) {
                        }
                        result.success(true)
                    }

                    "canScheduleExactAlarms" -> {
                        val allowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            (getSystemService(Context.ALARM_SERVICE) as AlarmManager)
                                .canScheduleExactAlarms()
                        } else {
                            true
                        }
                        result.success(allowed)
                    }

                    "requestExactAlarms" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            val manager =
                                getSystemService(Context.ALARM_SERVICE) as AlarmManager
                            if (!manager.canScheduleExactAlarms()) {
                                try {
                                    startActivity(
                                        Intent(
                                            Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                                            Uri.parse("package:$packageName")
                                        )
                                    )
                                } catch (_: Exception) {
                                    try {
                                        startActivity(
                                            Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM)
                                        )
                                    } catch (_: Exception) {
                                    }
                                }
                            }
                        }
                        result.success(true)
                    }

                    "canUseFullScreenIntent" -> {
                        val allowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                            (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                                .canUseFullScreenIntent()
                        } else {
                            true
                        }
                        result.success(allowed)
                    }

                    "requestFullScreenIntent" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                            val manager =
                                getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                            if (!manager.canUseFullScreenIntent()) {
                                try {
                                    startActivity(
                                        Intent(
                                            Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT,
                                            Uri.parse("package:$packageName")
                                        )
                                    )
                                } catch (_: Exception) {
                                }
                            }
                        }
                        result.success(true)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    // ----------------------------------------------------------- micrófono
    private fun requestAudioPermission(result: MethodChannel.Result) {
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            result.success(true)
            return
        }
        pendingAudioResult = result
        requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 1002)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 1002) {
            val granted = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
            pendingAudioResult?.success(granted)
            pendingAudioResult = null
        }
    }

    private fun startRecording(result: MethodChannel.Result) {
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            result.error("NO_PERMISSION", "Falta el permiso de micrófono", null)
            return
        }
        try {
            stopRecordingInternal()
            val dir = File(filesDir, "recordings").apply { mkdirs() }
            val stamp = SimpleDateFormat("yyyyMMdd_HHmmss", Locale.US).format(Date())
            val file = File(dir, "cuervo_$stamp.m4a")
            val rec = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                MediaRecorder(this)
            } else {
                @Suppress("DEPRECATION")
                MediaRecorder()
            }
            rec.setAudioSource(MediaRecorder.AudioSource.MIC)
            rec.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            rec.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            rec.setAudioEncodingBitRate(128000)
            rec.setAudioSamplingRate(44100)
            rec.setOutputFile(file.absolutePath)
            rec.prepare()
            rec.start()
            recorder = rec
            recordingPath = file.absolutePath
            result.success(file.absolutePath)
        } catch (e: Exception) {
            stopRecordingInternal()
            result.error("RECORD_ERROR", e.message, null)
        }
    }

    private fun stopRecording(result: MethodChannel.Result) {
        val path = recordingPath
        val ok = stopRecordingInternal()
        result.success(if (ok) path else null)
    }

    private fun stopRecordingInternal(): Boolean {
        val rec = recorder
        recorder = null
        val path = recordingPath
        recordingPath = null
        return try {
            rec?.stop()
            rec?.release()
            true
        } catch (_: Exception) {
            try {
                rec?.release()
            } catch (_: Exception) {
            }
            path?.let { File(it).delete() }
            false
        }
    }

    private fun deleteRecording(path: String?): Boolean {
        if (path == null) return false
        val root = File(filesDir, "recordings").absolutePath
        if (!path.startsWith(root)) return false
        return File(path).delete()
    }

    // ------------------------------------------------------ copia de seguridad
    private fun exportBackup(json: String, result: MethodChannel.Result) {
        pendingBackupResult = result
        pendingExportJson = json
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "application/json"
            putExtra(Intent.EXTRA_TITLE, "crow_alarm_backup.json")
        }
        try {
            startActivityForResult(intent, 2001)
        } catch (e: Exception) {
            pendingBackupResult = null
            result.error("EXPORT_ERROR", e.message, null)
        }
    }

    private fun importBackup(result: MethodChannel.Result) {
        pendingBackupResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
        }
        try {
            startActivityForResult(intent, 2002)
        } catch (e: Exception) {
            pendingBackupResult = null
            result.error("IMPORT_ERROR", e.message, null)
        }
    }

    private fun takePhoto(result: MethodChannel.Result) {
        pendingPhotoResult = result
        val intent = Intent(android.provider.MediaStore.ACTION_IMAGE_CAPTURE)
        try {
            startActivityForResult(intent, 2003)
        } catch (e: Exception) {
            pendingPhotoResult = null
            result.error("CAMERA_ERROR", e.message, null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            2001 -> {
                val json = pendingExportJson
                pendingExportJson = null
                val ok = resultCode == RESULT_OK && data?.data != null && json != null
                if (ok) {
                    try {
                        contentResolver.openOutputStream(data!!.data!!)?.use { out ->
                            out.write(json.toByteArray(Charsets.UTF_8))
                        }
                    } catch (_: Exception) {
                    }
                }
                pendingBackupResult?.success(ok)
                pendingBackupResult = null
            }

            2002 -> {
                val text = if (resultCode == RESULT_OK && data?.data != null) {
                    try {
                        contentResolver.openInputStream(data!!.data!!)?.use {
                            it.readBytes().toString(Charsets.UTF_8)
                        }
                    } catch (_: Exception) {
                        null
                    }
                } else null
                pendingBackupResult?.success(text)
                pendingBackupResult = null
            }

            2003 -> {
                pendingPhotoResult?.success(resultCode == RESULT_OK)
                pendingPhotoResult = null
            }
        }
    }

    override fun onDestroy() {
        ringActive = false
        eventsReady = false
        nativeActionSink = null
        ringChannel = null
        eventsChannel = null
        if (recorder != null) stopRecordingInternal()
        super.onDestroy()
    }
}
