import 'package:flutter/services.dart';

/// Puente con los widgets nativos de Android. Solo envía datos planos:
/// quién pinta los widgets es el código nativo (RemoteViews).
class AlarmWidgets {
  static const _channel = MethodChannel('crow_alarm/widgets');

  static Future<void> push(Map<String, dynamic> data) async {
    try {
      await _channel.invokeMethod('update', data);
    } catch (_) {
      // En escritorio o si el canal no está disponible, se ignora.
    }
  }
}
