import 'package:flutter/services.dart';

/// Grabación de sonidos propios de la alarma.
class SoundRecorderBridge {
  static const _channel = MethodChannel('crow_alarm/sound');

  static Future<bool> requestPermission() async {
    try {
      return await _channel.invokeMethod<bool>('requestAudio') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> start() async {
    try {
      return await _channel.invokeMethod<String>('startRecording');
    } catch (_) {
      return null;
    }
  }

  static Future<String?> stop() async {
    try {
      return await _channel.invokeMethod<String>('stopRecording');
    } catch (_) {
      return null;
    }
  }

  static Future<bool> delete(String path) async {
    try {
      return await _channel
              .invokeMethod<bool>('deleteAudio', {'path': path}) ??
          false;
    } catch (_) {
      return false;
    }
  }
}

/// Exportar/importar la copia de seguridad mediante el selector del sistema.
class BackupBridge {
  static const _channel = MethodChannel('crow_alarm/backup');

  static Future<bool> exportJson(String json) async {
    try {
      return await _channel.invokeMethod<bool>('export', {'json': json}) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> importJson() async {
    try {
      return await _channel.invokeMethod<String>('import');
    } catch (_) {
      return null;
    }
  }
}

/// Abre la cámara para la misión de foto.
class PhotoBridge {
  static const _channel = MethodChannel('crow_alarm/photo');

  static Future<bool> takePhoto() async {
    try {
      return await _channel.invokeMethod<bool>('takePhoto') ?? false;
    } catch (_) {
      return false;
    }
  }
}
