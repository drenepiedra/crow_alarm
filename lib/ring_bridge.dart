import 'package:flutter/services.dart';

/// Canal con la parte nativa para dos cosas:
///  - avisar de que la pantalla de alarma está abierta,
///  - recibir el aviso de que se pulsó un botón de volumen (posponer).
class RingBridge {
  static const channel = MethodChannel('crow_alarm/ring');

  static Future<void> setActive(bool active) async {
    try {
      await channel.invokeMethod('setActive', {'active': active});
    } catch (_) {}
  }
}
