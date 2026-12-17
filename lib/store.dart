import 'dart:convert';
import 'dart:math' as math;
import 'package:alarm/alarm.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'widgets_bridge.dart';

const int kTestAlarmId = 999999;
const String kDefaultSound = 'assets/crow.wav';

const Map<String, String> soundNames = {
  'assets/crow.wav': 'Cuervo',
  'assets/alarm.wav': 'Clásico',
  'assets/chime.wav': 'Suave',
};

String resolveSound(String? path, [Map<String, String>? custom]) {
  if (path == null) return kDefaultSound;
  if (soundNames.containsKey(path)) return path;
  if (custom != null && custom.containsKey(path)) return path;
  if (path.startsWith('/')) return path;
  return kDefaultSound;
}

class CrowAlarm {
  int id;
  int hour;
  int minute;
  Set<int> days; // 1 = lunes ... 7 = domingo. Vacío = una sola vez
  bool enabled;
  String label;
  String mission; // none | math | shake | phrase | memory | steps | photo
  String? sound; // null = usar el sonido por defecto
  DateTime? skipUntil; // salta la próxima ocurrencia hasta esta fecha

  CrowAlarm({
    required this.id,
    required this.hour,
    required this.minute,
    Set<int>? days,
    this.enabled = true,
    this.label = '',
    this.mission = 'none',
    this.sound,
    this.skipUntil,
  }) : days = days ?? {};

  DateTime _nextRaw(DateTime from) {
    for (int i = 0; i < 8; i++) {
      final d = DateTime(from.year, from.month, from.day + i, hour, minute);
      if (d.isAfter(from) && (days.isEmpty || days.contains(d.weekday))) {
        return d;
      }
    }
    return DateTime(from.year, from.month, from.day + 1, hour, minute);
  }

  DateTime nextTime() {
    var d = _nextRaw(DateTime.now());
    final skip = skipUntil;
    if (skip != null) {
      var guard = 0;
      while (!d.isAfter(skip) && guard++ < 15) {
        d = _nextRaw(d.add(const Duration(minutes: 1)));
      }
    }
    return d;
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
        'skipUntil': skipUntil?.millisecondsSinceEpoch,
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
        skipUntil: j['skipUntil'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(j['skipUntil'] as int),
      );
}

class Achievement {
  final String title;
  final String description;
  final IconData icon;
  final bool unlocked;
  const Achievement(this.title, this.description, this.icon, this.unlocked);
}

class AppStore extends ChangeNotifier {
  List<CrowAlarm> alarms = [];
  bool use24h = true;
  bool dark = false;
  bool vibrate = true;
  int snoozeMinutes = 10;
  int autoSilenceMinutes = 10;
  int fadeSeconds = 5;
  String vibrationPattern = 'normal';
  bool upcomingNotice = true;
  int upcomingLeadMinutes = 30;
  bool streakProtection = true;
  int freezes = 2;
  String freezesWeek = '';
  int totalWakes = 0;
  int bestStreak = 0;
  String crowName = 'Cuervo';
  String accessory = 'none';
  String defaultSound = kDefaultSound;
  Map<String, String> customSounds = {};
  Set<String> upDays = {};
  bool _maintenanceDirty = false;
  bool _ready = false;
  late SharedPreferences _p;

  Map<String, String> get soundOptions => {...soundNames, ...customSounds};

  String resolveAlarmSound(String? path) =>
      resolveSound(path, customSounds);

  String soundLabel(String? path) =>
      soundOptions[resolveAlarmSound(path)] ??
      soundOptions[kDefaultSound] ??
      'Cuervo';

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    _ready = true;
    use24h = _p.getBool('use24h') ?? true;
    dark = _p.getBool('dark') ?? false;
    vibrate = _p.getBool('vibrate') ?? true;
    snoozeMinutes = _p.getInt('snoozeMinutes') ?? 10;
    autoSilenceMinutes = _p.getInt('autoSilenceMinutes') ?? 10;
    fadeSeconds = _p.getInt('fadeSeconds') ?? 5;
    vibrationPattern = _p.getString('vibrationPattern') ?? 'normal';
    upcomingNotice = _p.getBool('upcomingNotice') ?? true;
    upcomingLeadMinutes = _p.getInt('upcomingLeadMinutes') ?? 30;
    streakProtection = _p.getBool('streakProtection') ?? true;
    freezes = _p.getInt('freezes') ?? 2;
    freezesWeek = _p.getString('freezesWeek') ?? '';
    totalWakes = _p.getInt('totalWakes') ?? 0;
    bestStreak = _p.getInt('bestStreak') ?? 0;
    crowName = _p.getString('crowName') ?? 'Cuervo';
    accessory = _p.getString('accessory') ?? 'none';
    final rawCustom = _p.getString('customSounds');
    if (rawCustom != null) {
      try {
        customSounds = (jsonDecode(rawCustom) as Map<String, dynamic>)
            .map((k, v) => MapEntry(k, v as String));
      } catch (_) {
        customSounds = {};
      }
    }
    defaultSound = resolveSound(_p.getString('sound'), customSounds);
    try {
      upDays = (_p.getStringList('upDays') ?? []).toSet();
    } catch (_) {
      upDays = {};
    }
    final raw = _p.getString('alarms');
    if (raw != null) {
      try {
        alarms = (jsonDecode(raw) as List)
            .map((e) => CrowAlarm.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {
        alarms = [];
      }
    }
    _resetFreezesIfNeeded();
    _applyFreezeIfNeeded();
    if (streak > bestStreak) {
      bestStreak = streak;
      _maintenanceDirty = true;
    }
    notifyListeners();
  }

  Future<void> _save() async {
    if (!_ready) return;
    await _p.setString(
        'alarms', jsonEncode(alarms.map((a) => a.toJson()).toList()));
    await _p.setBool('use24h', use24h);
    await _p.setBool('dark', dark);
    await _p.setBool('vibrate', vibrate);
    await _p.setInt('snoozeMinutes', snoozeMinutes);
    await _p.setInt('autoSilenceMinutes', autoSilenceMinutes);
    await _p.setInt('fadeSeconds', fadeSeconds);
    await _p.setString('vibrationPattern', vibrationPattern);
    await _p.setBool('upcomingNotice', upcomingNotice);
    await _p.setInt('upcomingLeadMinutes', upcomingLeadMinutes);
    await _p.setBool('streakProtection', streakProtection);
    await _p.setInt('freezes', freezes);
    await _p.setString('freezesWeek', freezesWeek);
    await _p.setInt('totalWakes', totalWakes);
    await _p.setInt('bestStreak', bestStreak);
    await _p.setString('crowName', crowName);
    await _p.setString('accessory', accessory);
    await _p.setString('customSounds', jsonEncode(customSounds));
    await _p.setString('sound', defaultSound);
    await _p.setStringList('upDays', upDays.toList());
    notifyListeners();
    await pushWidgets();
  }

  /// Envía a los widgets nativos el estado actual (racha y próxima alarma).
  Future<void> pushWidgets() async {
    final next = nextAlarm;
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    final week = List.generate(
        7,
        (i) =>
            wasUp(DateTime(monday.year, monday.month, monday.day + i))
                ? '1'
                : '0').join();
    final nextAt = next == null ? null : effectiveNextTime(next);
    await AlarmWidgets.push({
      'dark': dark,
      'use24h': use24h,
      'streak': streak,
      'week': week,
      'today': now.weekday - 1,
      'hasAlarm': next != null,
      'nextTime': nextAt == null
          ? ''
          : fmtTime(nextAt.hour, nextAt.minute, use24h),
      'nextLabel':
          next == null ? '' : (next.label.isEmpty ? 'Despertador' : next.label),
      'nextEpoch': nextAt?.millisecondsSinceEpoch ?? 0,
      'upcomingNotice': upcomingNotice,
      'upcomingLeadMinutes': upcomingLeadMinutes,
    });
  }

  /// Devuelve el id de una alarma que esté sonando en este momento, si hay.
  Future<int?> firstRingingId() async {
    for (final s in Alarm.getAlarms()) {
      if (await Alarm.isRinging(s.id)) return s.id;
    }
    return null;
  }

  Future<void> setSettings({
    bool? h24,
    bool? isDark,
    bool? vib,
    String? sound,
    int? snooze,
    int? autoSilence,
    int? fade,
    String? vibration,
    bool? upcoming,
    int? upcomingLead,
    bool? protection,
    String? name,
    String? acc,
  }) async {
    final soundChanged = sound != null && resolveSound(sound, customSounds) != defaultSound;
    final wasVibrating = vibrate;
    final oldFade = fadeSeconds;
    use24h = h24 ?? use24h;
    dark = isDark ?? dark;
    vibrate = vib ?? vibrate;
    snoozeMinutes = snooze ?? snoozeMinutes;
    autoSilenceMinutes = autoSilence ?? autoSilenceMinutes;
    fadeSeconds = fade ?? fadeSeconds;
    vibrationPattern = vibration ?? vibrationPattern;
    upcomingNotice = upcoming ?? upcomingNotice;
    upcomingLeadMinutes = upcomingLead ?? upcomingLeadMinutes;
    streakProtection = protection ?? streakProtection;
    crowName = name?.trim().isNotEmpty == true ? name!.trim() : crowName;
    accessory = acc ?? accessory;
    if (sound != null) defaultSound = resolveSound(sound, customSounds);
    await _save();
    if (soundChanged || vibrate != wasVibrating || fadeSeconds != oldFade) {
      // Estas opciones viajan dentro de cada alarma programada.
      for (final a in alarms.where((a) => a.enabled)) {
        await _schedule(a);
      }
    }
  }

  Future<void> addCustomSound(String path, String label) async {
    customSounds[path] = label;
    defaultSound = path;
    await _save();
    for (final a in alarms.where((a) => a.enabled && a.sound == null)) {
      await _schedule(a);
    }
  }

  Future<void> removeCustomSound(String path) async {
    customSounds.remove(path);
    if (defaultSound == path) defaultSound = kDefaultSound;
    for (final a in alarms) {
      if (a.sound == path) a.sound = null;
    }
    await _save();
    for (final a in alarms.where((a) => a.enabled)) {
      await _schedule(a);
    }
  }

  /// El plugin cancela cualquier alarma que coincida al segundo con otra.
  /// Si dos alarmas suenan a la misma hora, desplazamos 1 s la segunda para
  /// que convivan (como en el despertador del sistema).
  DateTime _freeSecond(DateTime t, int selfId) {
    var candidate = t;
    final saved = Alarm.getAlarms();
    for (var i = 0; i < 60; i++) {
      final sec = candidate.millisecondsSinceEpoch ~/ 1000;
      final clash = saved.any((s) =>
          s.id != selfId && s.dateTime.millisecondsSinceEpoch ~/ 1000 == sec);
      if (!clash) break;
      candidate = candidate.add(const Duration(seconds: 1));
    }
    return candidate;
  }

  Future<void> _schedule(CrowAlarm a, {DateTime? at}) async {
    await Alarm.set(
      alarmSettings: AlarmSettings(
        id: a.id,
        dateTime: _freeSecond(at ?? a.nextTime(), a.id),
        assetAudioPath: resolveAlarmSound(a.sound ?? defaultSound),
        loopAudio: true,
        vibrate: vibrate,
        fadeDuration: fadeSeconds.toDouble(),
        notificationTitle: a.label.isEmpty ? 'Despertador' : a.label,
        notificationBody: 'El cuervo te despierta 🐦‍⬛',
        enableNotificationOnKill: true,
        androidFullScreenIntent: true,
      ),
    );
  }

  /// Vuelve a programar las alarmas activas que se perdieron (por ejemplo,
  /// si el móvil estaba apagado a la hora del aviso o tras reiniciar la app).
  Future<void> restoreSchedules() async {
    var changed = false;
    for (final a in alarms.where((a) => a.enabled)) {
      final saved = Alarm.getAlarm(a.id);
      final stillScheduled =
          saved != null && saved.dateTime.isAfter(DateTime.now());
      if (stillScheduled) continue;
      if (await Alarm.isRinging(a.id)) continue;
      // Una alarma de una sola vez que ya pasó no debe sonar mañana.
      if (a.days.isEmpty && saved != null) {
        a.enabled = false;
        changed = true;
        await Alarm.stop(a.id);
        continue;
      }
      await _schedule(a);
    }
    if (changed) await _save();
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

  /// Salta solo la próxima vez que sonaría la alarma.
  Future<void> skipNext(CrowAlarm a) async {
    if (a.days.isEmpty) {
      a.enabled = false;
      await Alarm.stop(a.id);
    } else {
      final skipped = a.nextTime();
      a.skipUntil = skipped.add(const Duration(seconds: 1));
      await _schedule(a);
    }
    await _save();
    notifyListeners();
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
    if (id != kTestAlarmId) {
      upDays.add(_key(DateTime.now()));
      totalWakes++;
    }
    final a = alarms[i];
    a.skipUntil = null;
    if (a.days.isEmpty) {
      a.enabled = false;
    } else {
      await _schedule(a);
    }
    if (streak > bestStreak) bestStreak = streak;
    await _save();
  }

  /// Parada forzada desde la notificación (sin misión).
  Future<void> forceStop(int id) => onStopped(id);

  Future<void> snooze(int id, {int? minutes}) async {
    await Alarm.stop(id);
    final a = alarms.where((x) => x.id == id).firstOrNull ??
        CrowAlarm(id: id, hour: 0, minute: 0);
    await _schedule(
        a, at: DateTime.now().add(Duration(minutes: minutes ?? snoozeMinutes)));
    await _save();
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
    if (!wasUp(d)) d = DateTime(d.year, d.month, d.day - 1);
    int n = 0;
    while (wasUp(d)) {
      n++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }

  String _weekStamp(DateTime d) {
    final first = DateTime(d.year, 1, 1);
    final week = ((d.difference(first).inDays + first.weekday - 1) ~/ 7) + 1;
    return '${d.year}-$week';
  }

  bool _resetFreezesIfNeeded() {
    final stamp = _weekStamp(DateTime.now());
    if (freezesWeek != stamp && freezes < 2) {
      freezes = 2;
      freezesWeek = stamp;
      _maintenanceDirty = true;
      return true;
    }
    if (freezesWeek.isEmpty) {
      freezesWeek = stamp;
      _maintenanceDirty = true;
      return true;
    }
    return false;
  }

  /// Protección de racha: si se olvidó un solo día, gasta una congelación.
  bool _applyFreezeIfNeeded() {
    if (!streakProtection || freezes <= 0) return false;
    final today = DateTime.now();
    if (wasUp(today)) return false;
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    if (wasUp(yesterday)) return false;
    final before = DateTime(yesterday.year, yesterday.month, yesterday.day - 1);
    if (!wasUp(before)) return false;
    upDays.add(_key(yesterday));
    freezes--;
    _maintenanceDirty = true;
    return true;
  }

  Future<void> refreshDaily() async {
    _resetFreezesIfNeeded();
    _applyFreezeIfNeeded();
    final now = DateTime.now();
    for (final a in alarms) {
      if (a.skipUntil != null && !a.skipUntil!.isAfter(now)) {
        a.skipUntil = null;
        _maintenanceDirty = true;
      }
    }
    if (streak > bestStreak) {
      bestStreak = streak;
      _maintenanceDirty = true;
    }
    if (_maintenanceDirty) {
      _maintenanceDirty = false;
      await _save();
    } else {
      await pushWidgets();
    }
  }

  List<Achievement> get achievements {
    final s = streak;
    final b = math.max(bestStreak, s);
    return [
      Achievement('Primer despertar', 'Detén tu primera alarma',
          Icons.wb_sunny_outlined, totalWakes >= 1),
      Achievement('Racha de 3', '3 días seguidos', Icons.local_fire_department,
          b >= 3),
      Achievement('Racha de 7', 'Una semana completa', Icons.whatshot_outlined,
          b >= 7),
      Achievement('Racha de 14', 'Dos semanas seguidas', Icons.bolt_outlined,
          b >= 14),
      Achievement('Racha de 30', 'Un mes de madrugadas', Icons.military_tech,
          b >= 30),
      Achievement('Racha de 50', 'Casi imparable', Icons.emoji_events_outlined,
          b >= 50),
      Achievement('Racha de 100', 'Leyenda del amanecer', Icons.workspace_premium,
          b >= 100),
      Achievement('Constancia', 'Despierta 50 veces', Icons.repeat,
          totalWakes >= 50),
      Achievement('Veterano', 'Despierta 100 veces', Icons.shield_outlined,
          totalWakes >= 100),
    ];
  }

  /// Momento real del próximo aviso: si hay un pospuesto activo, manda sobre
  /// la hora habitual de la alarma.
  DateTime effectiveNextTime(CrowAlarm a) {
    final regular = a.nextTime();
    final saved = Alarm.getAlarm(a.id);
    if (saved != null &&
        saved.dateTime.isAfter(DateTime.now()) &&
        saved.dateTime.isBefore(regular) &&
        (a.skipUntil == null || saved.dateTime.isAfter(a.skipUntil!))) {
      return saved.dateTime;
    }
    return regular;
  }

  CrowAlarm? get nextAlarm {
    final on = alarms.where((a) => a.enabled).toList();
    if (on.isEmpty) return null;
    on.sort((a, b) =>
        effectiveNextTime(a).compareTo(effectiveNextTime(b)));
    return on.first;
  }

  // ---- Copia de seguridad ----
  String exportData() => jsonEncode({
        'version': 1,
        'alarms': alarms.map((a) => a.toJson()).toList(),
        'settings': {
          'use24h': use24h,
          'dark': dark,
          'vibrate': vibrate,
          'snoozeMinutes': snoozeMinutes,
          'autoSilenceMinutes': autoSilenceMinutes,
          'fadeSeconds': fadeSeconds,
          'vibrationPattern': vibrationPattern,
          'upcomingNotice': upcomingNotice,
          'upcomingLeadMinutes': upcomingLeadMinutes,
          'streakProtection': streakProtection,
          'defaultSound': defaultSound,
          'crowName': crowName,
          'accessory': accessory,
          'customSounds': customSounds,
        },
        'progress': {
          'upDays': upDays.toList(),
          'totalWakes': totalWakes,
          'bestStreak': bestStreak,
          'freezes': freezes,
          'freezesWeek': freezesWeek,
        },
      });

  Future<bool> importData(String raw) async {
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final newAlarms = (data['alarms'] as List)
          .map((e) => CrowAlarm.fromJson(e as Map<String, dynamic>))
          .toList();
      final s = (data['settings'] as Map<String, dynamic>?) ?? {};
      final p = (data['progress'] as Map<String, dynamic>?) ?? {};
      for (final a in alarms) {
        await Alarm.stop(a.id);
      }
      alarms = newAlarms;
      use24h = s['use24h'] as bool? ?? use24h;
      dark = s['dark'] as bool? ?? dark;
      vibrate = s['vibrate'] as bool? ?? vibrate;
      snoozeMinutes = s['snoozeMinutes'] as int? ?? snoozeMinutes;
      autoSilenceMinutes = s['autoSilenceMinutes'] as int? ?? autoSilenceMinutes;
      fadeSeconds = s['fadeSeconds'] as int? ?? fadeSeconds;
      vibrationPattern = s['vibrationPattern'] as String? ?? vibrationPattern;
      upcomingNotice = s['upcomingNotice'] as bool? ?? upcomingNotice;
      upcomingLeadMinutes =
          s['upcomingLeadMinutes'] as int? ?? upcomingLeadMinutes;
      streakProtection = s['streakProtection'] as bool? ?? streakProtection;
      crowName = s['crowName'] as String? ?? crowName;
      accessory = s['accessory'] as String? ?? accessory;
      customSounds = ((s['customSounds'] as Map?) ?? {})
          .map((k, v) => MapEntry(k.toString(), v.toString()));
      defaultSound =
          resolveSound(s['defaultSound'] as String?, customSounds);
      upDays = ((p['upDays'] as List?) ?? []).cast<String>().toSet();
      totalWakes = p['totalWakes'] as int? ?? totalWakes;
      bestStreak = p['bestStreak'] as int? ?? bestStreak;
      freezes = p['freezes'] as int? ?? freezes;
      freezesWeek = p['freezesWeek'] as String? ?? freezesWeek;
      for (final a in alarms.where((a) => a.enabled)) {
        await _schedule(a);
      }
      if (streak > bestStreak) bestStreak = streak;
      await _save();
      return true;
    } catch (_) {
      return false;
    }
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
  'shake': 'Sacudir',
  'phrase': 'Frase',
  'memory': 'Memoria',
  'steps': 'Pasos',
  'photo': 'Foto',
};

const accessoryNames = {
  'none': 'Ninguno',
  'hat': 'Sombrero',
  'glasses': 'Gafas',
  'scarf': 'Bufanda',
  'crown': 'Corona',
  'bowtie': 'Corbata',
};

const vibrationNames = {
  'suave': 'Suave',
  'normal': 'Normal',
  'fuerte': 'Fuerte',
};

const dayLetters = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
