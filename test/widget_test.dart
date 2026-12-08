import 'package:flutter_test/flutter_test.dart';

import 'package:crow_alarm/store.dart';

void main() {
  test('fmtTime formatea en 24h y 12h', () {
    expect(fmtTime(0, 5, true), '00:05');
    expect(fmtTime(13, 30, false), '1:30 PM');
  });
}
