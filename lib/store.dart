import 'dart:convert';
import 'dart:math' as math;
import 'package:alarm/alarm.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const int kTestAlarmId = 999999;
const String kDefaultSound = 'assets/crow.wav';

const Map<String, String> soundNames = {
  'assets/crow.wav': 'Cuervo',
  'assets/alarm.wav': 'Clásico',
  'assets/chime.wav': 'Suave',
};

String resolveSound(String? path) =>
    (path != null && soundNames.containsKey(path)) ? path : kDefaultSound;

class CrowAlarm {
  int id;
  int hour;
  int minute;
  Set<int> days; // 1 = lunes ... 7 = domingo. Vacío = una sola vez
  bool enabled;
  String label;
  String mission; // none | math | shake
  String? sound; // null = usar el sonido por defecto

  CrowAlarm({
    required this.id,
    required this.hour,
    required this.minute,
    Set<int>? days,
    this.enabled = true,
    this.label = '',
    this.mission = 'none',
    this.sound,
  }) : days = days ?? {};

  DateTime nextTime() {
    final now = DateTime.now();
    for (int i = 0; i < 8; i++) {
      final d = DateTime(now.year, now.month, now.day + i, hour, minute);
      if (d.isAfter(now) && (days.isEmpty || days.contains(d.weekday))) {
        return d;
      }
    }
    return DateTime(now.year, now.month, now.day + 1, hour, minute);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'hour': hour,
        'minute': minute,
        'days': days.toList(),
        'enabled': enabled,
        'label': label,
        'mission': mission,
        'sound': sound,
      };

  factory CrowAlarm.fromJson(Map<String, dynamic> j) => CrowAlarm(
        id: j['id'],
        hour: j['hour'],
        minute: j['minute'],
        days: (j['days'] as List).cast<int>().toSet(),
        enabled: j['enabled'],
        label: j['label'] ?? '',
        mission: j['mission'] ?? 'none',
        sound: j['sound'] as String?,
      );
}

class AppStore extends ChangeNotifier {
  List<CrowAlarm> alarms = [];
  bool use24h = true;
  bool dark = false;
  bool vibrate = true;
  String defaultSound = kDefaultSound;
  Set<String> upDays = {};
  late SharedPreferences _p;

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    use24h = _p.getBool('use24h') ?? true;
    dark = _p.getBool('dark') ?? false;
    vibrate = _p.getBool('vibrate') ?? true;
    defaultSound = resolveSound(_p.getString('sound'));
    upDays = (_p.getStringList('upDays') ?? []).toSet();
    final raw = _p.getString('alarms');
    if (raw != null) {
      alarms = (jsonDecode(raw) as List)
          .map((e) => CrowAlarm.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    notifyListeners();
  }

  Future<void> _save() async {
    await _p.setString(
        'alarms', jsonEncode(alarms.map((a) => a.toJson()).toList()));
    await _p.setBool('use24h', use24h);
    await _p.setBool('dark', dark);
    await _p.setBool('vibrate', vibrate);
    await _p.setString('sound', defaultSound);
    await _p.setStringList('upDays', upDays.toList());
    notifyListeners();
  }

  Future<void> setSettings(
      {bool? h24, bool? isDark, bool? vib, String? sound}) async {
    final soundChanged = sound != null && resolveSound(sound) != defaultSound;
    use24h = h24 ?? use24h;
    dark = isDark ?? dark;
    vibrate = vib ?? vibrate;
    if (sound != null) defaultSound = resolveSound(sound);
    await _save();
    if (soundChanged) {
      // Las alarmas que usan el sonido por defecto se reprograman.
      for (final a in alarms.where((a) => a.enabled && a.sound == null)) {
        await _schedule(a);
      }
    }
  }

  Future<void> _schedule(CrowAlarm a, {DateTime? at}) async {
    await Alarm.set(
      alarmSettings: AlarmSettings(
        id: a.id,
        dateTime: at ?? a.nextTime(),
        assetAudioPath: resolveSound(a.sound ?? defaultSound),
        loopAudio: true,
        vibrate: vibrate,
        fadeDuration: 3.0,
        notificationTitle: a.label.isEmpty ? 'Despertador' : a.label,
        notificationBody: 'El cuervo te despierta 🐦‍⬛',
        enableNotificationOnKill: true,
      ),
    );
  }

  /// Vuelve a programar las alarmas activas que se perdieron (por ejemplo,
  /// si el móvil estaba apagado a la hora del aviso o tras reiniciar la app).
  Future<void> restoreSchedules() async {
    for (final a in alarms.where((a) => a.enabled)) {
      final saved = Alarm.getAlarm(a.id);
      final stillScheduled =
          saved != null && saved.dateTime.isAfter(DateTime.now());
      if (stillScheduled) continue;
      if (await Alarm.isRinging(a.id)) continue;
      await _schedule(a);
    }
  }

  Future<void> upsert(CrowAlarm a) async {
    final i = alarms.indexWhere((x) => x.id == a.id);
    if (i >= 0) {
      alarms[i] = a;
    } else {
      alarms.add(a);
    }
    alarms.sort(
        (x, y) => (x.hour * 60 + x.minute).compareTo(y.hour * 60 + y.minute));
    if (a.enabled) {
      await _schedule(a);
    } else {
      await Alarm.stop(a.id);
    }
    await _save();
  }

  Future<void> toggle(CrowAlarm a, bool value) async {
    a.enabled = value;
    if (value) {
      await _schedule(a);
    } else {
      await Alarm.stop(a.id);
    }
    await _save();
  }

  Future<void> remove(CrowAlarm a) async {
    alarms.removeWhere((x) => x.id == a.id);
    await Alarm.stop(a.id);
    await _save();
  }

  int newId() {
    final r = math.Random();
    int id;
    do {
      id = 1 + r.nextInt(900000);
    } while (id == kTestAlarmId || alarms.any((x) => x.id == id));
    return id;
  }

  /// Se llama cuando el usuario detiene una alarma que estaba sonando.
  Future<void> onStopped(int id) async {
    await Alarm.stop(id);
    final i = alarms.indexWhere((x) => x.id == id);
    if (i < 0) {
      await _save();
      return;
    }
    if (id != kTestAlarmId) upDays.add(_key(DateTime.now()));
    final a = alarms[i];
    if (a.days.isEmpty) {
      a.enabled = false;
    } else {
      await _schedule(a);
    }
    await _save();
  }

  Future<void> snooze(int id, {int minutes = 5}) async {
    await Alarm.stop(id);
    final a = alarms.where((x) => x.id == id).firstOrNull ??
        CrowAlarm(id: id, hour: 0, minute: 0);
    await _schedule(a, at: DateTime.now().add(Duration(minutes: minutes)));
  }

  Future<void> testIn10s() async {
    await _schedule(
        CrowAlarm(id: kTestAlarmId, hour: 0, minute: 0, label: 'Prueba'),
        at: DateTime.now().add(const Duration(seconds: 10)));
  }

  // ---- Racha ----
  static String _key(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  bool wasUp(DateTime d) => upDays.contains(_key(d));
  int get streak {
    var d = DateTime.now();
    if (!wasUp(d)) d = d.subtract(const Duration(days: 1));
    int n = 0;
    while (wasUp(d)) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  CrowAlarm? get nextAlarm {
    final on = alarms.where((a) => a.enabled).toList();
    if (on.isEmpty) return null;
    on.sort((a, b) => a.nextTime().compareTo(b.nextTime()));
    return on.first;
  }
}

String fmtTime(int h, int m, bool use24h) {
  final mm = m.toString().padLeft(2, '0');
  if (use24h) return '${h.toString().padLeft(2, '0')}:$mm';
  final hh = h % 12 == 0 ? 12 : h % 12;
  return '$hh:$mm ${h < 12 ? 'AM' : 'PM'}';
}

const missionNames = {
  'none': 'Sin misión',
  'math': 'Mates',
  'shake': 'Sacudir'
};
const dayLetters = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
