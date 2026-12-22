import 'package:flutter_test/flutter_test.dart';

import 'package:crow_alarm/store.dart';

void main() {
  test('fmtTime formatea en 24h y 12h', () {
    expect(fmtTime(0, 5, true), '00:05');
    expect(fmtTime(13, 30, false), '1:30 PM');
  });

  test('resolveSound acepta sonidos propios y rutas absolutas', () {
    const custom = {'/data/user/0/app/files/recordings/a.m4a': 'Mía'};
    expect(resolveSound(null), kDefaultSound);
    expect(resolveSound('assets/chime.wav'), 'assets/chime.wav');
    expect(resolveSound('/data/user/0/app/files/recordings/a.m4a', custom),
        '/data/user/0/app/files/recordings/a.m4a');
    expect(resolveSound('desconocido.wav'), kDefaultSound);
  });

  test('skipUntil salta la próxima ocurrencia', () {
    final alarm = CrowAlarm(
      id: 1,
      hour: 7,
      minute: 0,
      days: {1, 2, 3, 4, 5, 6, 7},
    );
    final next = alarm.nextTime();
    alarm.skipUntil = next.add(const Duration(seconds: 1));
    expect(alarm.nextTime().isAfter(alarm.skipUntil!), isTrue);
    expect(alarm.nextTime().difference(next).inDays, greaterThan(0));
  });

  test('misiones: compatibilidad con el formato antiguo', () {
    final old = CrowAlarm.fromJson({
      'id': 5,
      'hour': 6,
      'minute': 30,
      'days': [1, 2],
      'enabled': true,
      'mission': 'shake',
    });
    expect(old.missions, ['shake']);
    expect(old.loud, isFalse);
    expect(old.patrol, 0);

    final none = CrowAlarm.fromJson({
      'id': 6,
      'hour': 6,
      'minute': 30,
      'days': [],
      'enabled': true,
      'mission': 'none',
    });
    expect(none.missions, isEmpty);
    expect(none.mission, 'none');
  });

  test('misiones: máximo 3 y sin valores desconocidos', () {
    final a = CrowAlarm(
      id: 7,
      hour: 7,
      minute: 0,
      missions: ['math', 'xyz', 'tilt', 'colors', 'memory'],
      loud: true,
      patrol: 2,
    );
    expect(a.missions, ['math', 'tilt', 'colors']);
    final back = CrowAlarm.fromJson(a.toJson());
    expect(back.missions, a.missions);
    expect(back.loud, isTrue);
    expect(back.patrol, 2);
  });

  test('fmtDuration', () {
    expect(fmtDuration(20), '20 min');
    expect(fmtDuration(480), '8 h');
    expect(fmtDuration(450), '7 h 30 min');
  });

  test('alarma en fecha concreta', () {
    final now = DateTime.now();
    final target = DateTime(now.year, now.month, now.day + 20);
    final a = CrowAlarm(id: 9, hour: 6, minute: 30, date: target);
    expect(a.hasFutureDate, isTrue);
    expect(a.nextTime(), DateTime(target.year, target.month, target.day, 6, 30));
    final back = CrowAlarm.fromJson(a.toJson());
    expect(back.date, DateTime(target.year, target.month, target.day));

    // Fecha pasada: se comporta como una alarma normal de una vez.
    final old = CrowAlarm(
        id: 10, hour: 6, minute: 30,
        date: DateTime(now.year, now.month, now.day - 3));
    expect(old.hasFutureDate, isFalse);
    expect(old.nextTime().isAfter(now), isTrue);

    // Con días de la semana, la fecha se ignora.
    final weekly = CrowAlarm(id: 11, hour: 6, minute: 30, days: {1}, date: target);
    expect(weekly.dateTime, isNull);
  });
}
