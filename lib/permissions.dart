import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Pide los permisos nativos que Android necesita para que la alarma suene
/// a tiempo y se muestre sobre la pantalla de bloqueo.
class AlarmPermissions {
  static const _channel = MethodChannel('crow_alarm/permissions');

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<void> requestNotifications() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('requestNotifications');
    } catch (_) {}
  }

  static Future<bool> areNotificationsEnabled() async {
    if (!_isAndroid) return true;
    try {
      return await _channel.invokeMethod<bool>('areNotificationsEnabled') ??
          true;
    } catch (_) {
      return true;
    }
  }

  static Future<bool> canScheduleExactAlarms() async {
    if (!_isAndroid) return true;
    try {
      return await _channel.invokeMethod<bool>('canScheduleExactAlarms') ??
          true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> openNotificationSettings() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('openNotificationSettings');
    } catch (_) {}
  }

  static Future<void> requestExactAlarms() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('requestExactAlarms');
    } catch (_) {}
  }

  static Future<bool> canUseFullScreenIntent() async {
    if (!_isAndroid) return true;
    try {
      return await _channel.invokeMethod<bool>('canUseFullScreenIntent') ??
          true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> requestFullScreenIntent() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('requestFullScreenIntent');
    } catch (_) {}
  }
}
