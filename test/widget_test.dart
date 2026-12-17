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
}
