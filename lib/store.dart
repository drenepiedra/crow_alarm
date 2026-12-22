import 'dart:convert';
import 'dart:math' as math;
import 'package:alarm/alarm.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'widgets_bridge.dart';

const int kTestAlarmId = 999999;

/// Ids reservados para las comprobaciones de la "patrulla del cuervo".
const int kPatrolBase = 990000;
const int kMaxMissions = 3;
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
  /// Misiones encadenadas para apagarla (máximo [kMaxMissions]).
  /// Vacía = sin misión. Valores: math | shake | phrase | memory | steps |
  /// photo | tilt | colors
  List<String> missions;
  String? sound; // null = usar el sonido por defecto
  DateTime? skipUntil; // salta la próxima ocurrencia hasta esta fecha

  /// Fecha concreta (solo día) para una alarma de una sola vez. Solo se usa
  /// si [days] está vacío. null = la próxima vez que llegue esa hora.
  DateTime? date;

  /// Modo extra fuerte: pone el volumen al máximo al sonar.
  bool loud;

  /// Patrulla del cuervo: comprobaciones extra (0, 1 o 2) cada 10 minutos
  /// después de apagarla, para asegurarse de que no vuelves a la cama.
  int patrol;

  CrowAlarm({
    required this.id,
    required this.hour,
    required this.minute,
    Set<int>? days,
    this.enabled = true,
    this.label = '',
    List<String>? missions,
    String? mission,
    this.sound,
    this.skipUntil,
    DateTime? date,
    this.loud = false,
    this.patrol = 0,
  })  : days = days ?? {},
        date = date == null ? null : DateTime(date.year, date.month, date.day),
        missions = _cleanMissions(
            missions ?? (mission == null ? const [] : [mission]));

  static List<String> _cleanMissions(List<String> raw) => raw
      .where((m) => m != 'none' && missionNames.containsKey(m))
      .take(kMaxMissions)
      .toList();

  /// Primera misión (compatibilidad con versiones anteriores).
  String get mission => missions.isEmpty ? 'none' : missions.first;
  set mission(String m) => missions = _cleanMissions([m]);

  /// La fecha concreta con la hora de la alarma, si la hay.
  DateTime? get dateTime {
    final d = date;
    if (d == null || days.isNotEmpty) return null;
    return DateTime(d.year, d.month, d.day, hour, minute);
  }

  /// true si tiene una fecha concreta que todavía no ha llegado.
  bool get hasFutureDate => dateTime?.isAfter(DateTime.now()) ?? false;

  DateTime _nextRaw(DateTime from) {
    final fixed = dateTime;
    if (fixed != null && fixed.isAfter(from)) return fixed;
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
        'missions': missions,
        'sound': sound,
        'skipUntil': skipUntil?.millisecondsSinceEpoch,
        'date': date == null
            ? null
            : '${date!.year}-${date!.month}-${date!.day}',
        'loud': loud,
        'patrol': patrol,
      };

  factory CrowAlarm.fromJson(Map<String, dynamic> j) => CrowAlarm(
        id: j['id'],
        hour: j['hour'],
        minute: j['minute'],
        days: (j['days'] as List).cast<int>().toSet(),
        enabled: j['enabled'],
        label: j['label'] ?? '',
        missions: j['missions'] is List
            ? (j['missions'] as List).map((e) => e.toString()).toList()
            : [(j['mission'] ?? 'none').toString()],
        sound: j['sound'] as String?,
        skipUntil: j['skipUntil'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(j['skipUntil'] as int),
        date: _parseDate(j['date']),
        loud: j['loud'] as bool? ?? false,
        patrol: (j['patrol'] as int? ?? 0).clamp(0, 2).toInt(),
      );

  CrowAlarm copy() => CrowAlarm.fromJson(toJson());

  static DateTime? _parseDate(Object? v) {
    if (v is! String) return null;
    final parts = v.split('-').map(int.tryParse).toList();
    if (parts.length != 3 || parts.any((x) => x == null)) return null;
    return DateTime(parts[0]!, parts[1]!, parts[2]!);
  }
}

const monthShort = [
  'ene', 'feb', 'mar', 'abr', 'may', 'jun',
  'jul', 'ago', 'sep', 'oct', 'nov', 'dic'
];
const monthLong = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio',
  'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'
];
const weekdayShort = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];

/// "15 ene" (y el año si no es el actual). Con [weekday]: "jue 15 ene".
String fmtDate(DateTime d, {bool weekday = false}) {
  final now = DateTime.now();
  final y = d.year == now.year ? '' : ' ${d.year}';
  final w = weekday ? '${weekdayShort[d.weekday - 1]} ' : '';
  return '$w${d.day} ${monthShort[d.month - 1]}$y';
}

class Achievement {
  final String title;
  final String description;
  final IconData icon;
  final bool unlocked;
  const Achievement(this.title, this.description, this.icon, this.unlocked);
}

/// Un despertar registrado (para estadísticas e informe semanal).
class WakeEntry {
  final DateTime at;

  /// Segundos que sonó la alarma hasta que la apagaste.
  final int seconds;
  final int missions;
  const WakeEntry(this.at, this.seconds, this.missions);

  Map<String, dynamic> toJson() =>
      {'at': at.millisecondsSinceEpoch, 's': seconds, 'm': missions};

  static WakeEntry? fromJson(dynamic j) {
    try {
      final m = j as Map<String, dynamic>;
      return WakeEntry(DateTime.fromMillisecondsSinceEpoch(m['at'] as int),
          m['s'] as int? ?? 0, m['m'] as int? ?? 0);
    } catch (_) {
      return null;
    }
  }
}

/// Resultado de apagar una alarma (para la pantalla de celebración).
class WakeResult {
  final int shinies;
  final int streak;
  final bool streakBonus;
  const WakeResult(this.shinies, this.streak, this.streakBonus);
}

/// Informe semanal del cuervo.
class WeeklyReport {
  final int wakes;
  final int daysUp;
  final int missions;
  /// Media de segundos en apagar; null si no hay ninguna duración medida.
  final int? avgSeconds;
  final String grade;
  final String comment;
  const WeeklyReport(this.wakes, this.daysUp, this.missions, this.avgSeconds,
      this.grade, this.comment);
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

  // ---- Nuevo: onboarding, nido y estadísticas
  bool onboarded = false;
  int shinies = 0;
  Set<String> ownedAccessories = {'none', 'bowtie', 'cap'};
  List<WakeEntry> wakeLog = [];
  String obstacle = '';

  /// alarmId de la patrulla -> {src: id original, left: comprobaciones}
  Map<int, Map<String, int>> patrols = {};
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
    shinies = _p.getInt('shinies') ?? 0;
    obstacle = _p.getString('obstacle') ?? '';
    final owned = _p.getStringList('ownedAccessories');
    if (owned != null) ownedAccessories = {...ownedAccessories, ...owned};
    // Quien ya tenía un accesorio puesto lo conserva.
    ownedAccessories.add(accessory);
    try {
      final rawLog = _p.getString('wakeLog');
      if (rawLog != null) {
        wakeLog = (jsonDecode(rawLog) as List)
            .map(WakeEntry.fromJson)
            .whereType<WakeEntry>()
            .toList();
      }
    } catch (_) {
      wakeLog = [];
    }
    try {
      final rawPatrols = _p.getString('patrols');
      if (rawPatrols != null) {
        patrols = (jsonDecode(rawPatrols) as Map<String, dynamic>).map(
            (k, v) => MapEntry(
                int.parse(k),
                (v as Map<String, dynamic>)
                    .map((k2, v2) => MapEntry(k2, v2 as int))));
      }
    } catch (_) {
      patrols = {};
    }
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
    // Quien ya usaba la app (tiene alarmas o despertares) no ve el onboarding.
    onboarded = _p.getBool('onboarded') ??
        (alarms.isNotEmpty || totalWakes > 0);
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
    await _p.setBool('onboarded', onboarded);
    await _p.setInt('shinies', shinies);
    await _p.setString('obstacle', obstacle);
    await _p.setStringList('ownedAccessories', ownedAccessories.toList());
    await _p.setString(
        'wakeLog', jsonEncode(wakeLog.map((e) => e.toJson()).toList()));
    await _p.setString(
        'patrols',
        jsonEncode(
            patrols.map((k, v) => MapEntry(k.toString(), v))));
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
    // Una alarma con fecha concreta que ya pasó no se reprograma sola.
    if (at == null && a.date != null && a.days.isEmpty && !a.hasFutureDate) {
      await Alarm.stop(a.id);
      return;
    }
    await Alarm.set(
      alarmSettings: AlarmSettings(
        id: a.id,
        dateTime: _freeSecond(at ?? a.nextTime(), a.id),
        assetAudioPath: resolveAlarmSound(a.sound ?? defaultSound),
        loopAudio: true,
        vibrate: vibrate,
        fadeDuration: fadeSeconds.toDouble(),
        volume: a.loud ? 1.0 : null,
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
      if (a.days.isEmpty &&
          (saved != null || (a.date != null && !a.hasFutureDate))) {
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
    // Si la fecha concreta ya pasó, vuelve a ser una alarma normal de una vez.
    if (value && a.date != null && !a.hasFutureDate) a.date = null;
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
    // Cancela también las comprobaciones de patrulla de esta alarma.
    final pending = patrols.entries
        .where((e) => e.value['src'] == a.id)
        .map((e) => e.key)
        .toList();
    for (final pid in pending) {
      patrols.remove(pid);
      await Alarm.stop(pid);
    }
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

  bool isPatrol(int id) => id >= kPatrolBase && id < kTestAlarmId;

  /// Se llama cuando el usuario detiene una alarma que estaba sonando.
  /// [seconds]: cuánto tiempo sonó; [missionsDone]: misiones superadas.
  Future<WakeResult?> onStopped(int id,
      {int? seconds, int missionsDone = 0}) async {
    await Alarm.stop(id);

    // Comprobación de la patrulla: si quedan más, programa la siguiente.
    if (isPatrol(id)) {
      final p = patrols.remove(id);
      final left = (p?['left'] ?? 0) - 1;
      if (p != null && left > 0) {
        await _schedulePatrol(p['src'] ?? 0, left);
      }
      await _save();
      return null;
    }

    final i = alarms.indexWhere((x) => x.id == id);
    if (i < 0) {
      await _save();
      return null;
    }
    WakeResult? result;
    final a = alarms[i];
    if (id != kTestAlarmId) {
      final now = DateTime.now();
      final firstToday = !wasUp(now);
      upDays.add(_key(now));
      totalWakes++;
      // -1 = duración desconocida (apagada desde la notificación).
      wakeLog.add(WakeEntry(now, seconds ?? -1, missionsDone));
      if (wakeLog.length > 400) {
        wakeLog = wakeLog.sublist(wakeLog.length - 400);
      }
      // Brillos: 1 por despertar, +1 por misión, +1 si fue rápido (< 1 min)
      // y +5 cada 7 días de racha.
      var earned = 1 + missionsDone;
      if ((seconds ?? 999) < 60) earned++;
      final s = streak;
      final bonus = firstToday && s > 0 && s % 7 == 0;
      if (bonus) earned += 5;
      shinies += earned;
      result = WakeResult(earned, s, bonus);
      if (a.patrol > 0) await _schedulePatrol(a.id, a.patrol);
    }
    a.skipUntil = null;
    if (a.days.isEmpty) {
      a.enabled = false;
    } else {
      await _schedule(a);
    }
    if (streak > bestStreak) bestStreak = streak;
    await _save();
    return result;
  }

  Future<void> _schedulePatrol(int srcId, int left) async {
    var pid = kPatrolBase;
    while (patrols.containsKey(pid) && pid < kTestAlarmId - 1) {
      pid++;
    }
    patrols[pid] = {'src': srcId, 'left': left};
    final src = alarms.where((x) => x.id == srcId).firstOrNull;
    await Alarm.set(
      alarmSettings: AlarmSettings(
        id: pid,
        dateTime: _freeSecond(
            DateTime.now().add(const Duration(minutes: 10)), pid),
        assetAudioPath: 'assets/chime.wav',
        loopAudio: true,
        vibrate: vibrate,
        fadeDuration: 3,
        volume: src?.loud == true ? 1.0 : null,
        notificationTitle: 'Patrulla del cuervo',
        notificationBody: '¿Sigues despierto? Toca para demostrarlo 🐦‍⬛',
        enableNotificationOnKill: true,
        androidFullScreenIntent: true,
      ),
    );
  }

  /// Crea una alarma de una sola vez para dormir [minutes] minutos.
  Future<CrowAlarm> sleepFor(int minutes, {List<String>? missions}) async {
    final exact = DateTime.now().add(Duration(minutes: minutes));
    // Redondea al minuto siguiente para no sonar antes de lo pedido.
    final at = DateTime(
            exact.year, exact.month, exact.day, exact.hour, exact.minute)
        .add(Duration(
            minutes: exact.second > 0 || exact.millisecond > 0 ? 1 : 0));
    final a = CrowAlarm(
      id: newId(),
      hour: at.hour,
      minute: at.minute,
      label: 'Dormir ${fmtDuration(minutes)}',
      missions: missions ?? ['math'],
    );
    await upsert(a);
    return a;
  }

  // ---- Onboarding y nido
  Future<void> finishOnboarding({String? name, String? obstacleText}) async {
    onboarded = true;
    if (name != null && name.trim().isNotEmpty) crowName = name.trim();
    if (obstacleText != null) obstacle = obstacleText;
    await _save();
  }

  /// Compra (si hace falta) y se pone un accesorio. Devuelve false si no
  /// hay brillos suficientes.
  Future<bool> buyOrEquip(String id, int price) async {
    if (!ownedAccessories.contains(id)) {
      if (shinies < price) return false;
      shinies -= price;
      ownedAccessories.add(id);
    }
    accessory = id;
    await _save();
    return true;
  }

  // ---- Estadísticas
  List<WakeEntry> wakesBetween(DateTime from, DateTime to) => wakeLog
      .where((e) => !e.at.isBefore(from) && e.at.isBefore(to))
      .toList();

  /// Media de segundos hasta apagar la alarma en un día (null si no hay).
  int? secondsOn(DateTime day) {
    final start = DateTime(day.year, day.month, day.day);
    final list = wakesBetween(start, start.add(const Duration(days: 1)))
        .where((e) => e.seconds >= 0)
        .toList();
    if (list.isEmpty) return null;
    return list.map((e) => e.seconds).reduce((a, b) => a + b) ~/ list.length;
  }

  int missionsOn(DateTime day) {
    final start = DateTime(day.year, day.month, day.day);
    return wakesBetween(start, start.add(const Duration(days: 1)))
        .fold(0, (a, e) => a + e.missions);
  }

  int get totalMissions => wakeLog.fold(0, (a, e) => a + e.missions);

  WeeklyReport weeklyReport() {
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    final list = wakesBetween(monday, monday.add(const Duration(days: 7)));
    var daysUp = 0;
    for (var i = 0; i < 7; i++) {
      final d = DateTime(monday.year, monday.month, monday.day + i);
      if (d.isAfter(now)) break;
      if (wasUp(d)) daysUp++;
    }
    final elapsedDays = now.weekday; // lunes = 1
    final timed = list.where((e) => e.seconds >= 0).toList();
    final avg = timed.isEmpty
        ? 0
        : timed.map((e) => e.seconds).reduce((a, b) => a + b) ~/ timed.length;
    final missions = list.fold(0, (a, e) => a + e.missions);
    final ratio = daysUp / elapsedDays;
    var score = ratio * 80;
    if (timed.isNotEmpty) {
      if (avg < 60) {
        score += 20;
      } else if (avg < 180) {
        score += 10;
      }
    }
    final String grade;
    final String comment;
    if (list.isEmpty) {
      grade = '–';
      comment = 'Aún no hay despertares esta semana. ¡Mañana empezamos!';
    } else if (score >= 90) {
      grade = 'A';
      comment = 'Madrugador de élite. Estoy orgulloso de ti.';
    } else if (score >= 70) {
      grade = 'B';
      comment = 'Muy bien. Un par de mañanas más y eres leyenda.';
    } else if (score >= 50) {
      grade = 'C';
      comment = 'Vamos bien, pero la almohada aún gana algunos días.';
    } else if (score >= 30) {
      grade = 'D';
      comment = 'Hay que espabilar. Prueba a encadenar más misiones.';
    } else {
      grade = 'E';
      comment = 'Semana dura. Mañana te despierto con más fuerza.';
    }
    return WeeklyReport(list.length, daysUp, missions,
        timed.isEmpty ? null : avg, grade, comment);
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
          'shinies': shinies,
          'ownedAccessories': ownedAccessories.toList(),
          'wakeLog': wakeLog.map((e) => e.toJson()).toList(),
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
      for (final pid in patrols.keys) {
        await Alarm.stop(pid);
      }
      patrols = {};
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
      shinies = p['shinies'] as int? ?? shinies;
      final owned = p['ownedAccessories'];
      if (owned is List) {
        ownedAccessories = {
          ...ownedAccessories,
          ...owned.map((e) => e.toString())
        };
      }
      final log = p['wakeLog'];
      // Una copia antigua sin historial deja el historial vacío, para que
      // cuadre con los días y contadores importados.
      wakeLog = log is List
          ? log.map(WakeEntry.fromJson).whereType<WakeEntry>().toList()
          : [];
      ownedAccessories.add(accessory);
      onboarded = true;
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

String fmtDuration(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '$m min';
  if (m == 0) return '$h h';
  return '$h h $m min';
}

const missionNames = {
  'none': 'Sin misión',
  'math': 'Mates',
  'shake': 'Sacudir',
  'phrase': 'Frase',
  'memory': 'Memoria',
  'steps': 'Pasos',
  'photo': 'Foto',
  'tilt': 'Inclinar',
  'colors': 'Colores',
};

const missionDescriptions = {
  'math': 'Resuelve operaciones',
  'shake': 'Sacude el móvil',
  'phrase': 'Escribe una frase',
  'memory': 'Repite la secuencia',
  'steps': 'Camina con el móvil',
  'photo': 'Hazte una foto',
  'tilt': 'Lleva la bola a la meta',
  'colors': 'Toca el color correcto',
};

const missionIcons = {
  'none': Icons.alarm_off_outlined,
  'math': Icons.calculate_outlined,
  'shake': Icons.vibration,
  'phrase': Icons.keyboard_outlined,
  'memory': Icons.grid_view_rounded,
  'steps': Icons.directions_walk,
  'photo': Icons.photo_camera_outlined,
  'tilt': Icons.screen_rotation,
  'colors': Icons.palette_outlined,
};

const vibrationNames = {
  'suave': 'Suave',
  'normal': 'Normal',
  'fuerte': 'Fuerte',
};

const dayLetters = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
