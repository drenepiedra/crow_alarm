import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'crow_ring.dart';

/// Devuelve true (Navigator.pop) cuando la misión se completa.
class MissionPage extends StatelessWidget {
  final String mission;
  const MissionPage({super.key, required this.mission});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: mission == 'shake'
              ? ShakeMission(onDone: () => Navigator.pop(context, true))
              : MathMission(onDone: () => Navigator.pop(context, true)),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ Mates
class MathMission extends StatefulWidget {
  final VoidCallback onDone;
  const MathMission({super.key, required this.onDone});

  @override
  State<MathMission> createState() => _MathMissionState();
}

class _MathMissionState extends State<MathMission> {
  final _r = math.Random();
  static const total = 3;
  int _done = 0;
  String _input = '';
  bool _wrong = false;
  late String _text;
  late int _answer;

  @override
  void initState() {
    super.initState();
    _next();
  }

  void _next() {
    switch (_r.nextInt(3)) {
      case 0:
        final a = _r.nextInt(40) + 12, b = _r.nextInt(40) + 11;
        _text = '$a + $b';
        _answer = a + b;
        break;
      case 1:
        final b = _r.nextInt(8) + 2, ans = _r.nextInt(12) + 3;
        _text = '${b * ans} ÷ $b';
        _answer = ans;
        break;
      default:
        final a = _r.nextInt(9) + 3, b = _r.nextInt(9) + 3;
        _text = '$a × $b';
        _answer = a * b;
    }
    _input = '';
    _wrong = false;
  }

  void _press(String k) {
    setState(() {
      _wrong = false;
      if (k == '⌫') {
        if (_input.isNotEmpty) _input = _input.substring(0, _input.length - 1);
      } else if (k == '✓') {
        if (int.tryParse(_input) == _answer) {
          _done++;
          if (_done >= total) {
            widget.onDone();
            return;
          }
          _next();
        } else {
          _wrong = true;
          _input = '';
        }
      } else if (_input.length < 4) {
        _input += k;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '⌫', '0', '✓'];
    return Column(
      children: [
        const SizedBox(height: 24),
        Text('Misión: mates  ${_done + 1}/$total',
            style: TextStyle(
                color: cs.onSurface.withValues(alpha: 0.6), fontSize: 16)),
        const Spacer(),
        Text('$_text = ?',
            style: const TextStyle(fontSize: 64, fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
        Container(
          width: 220,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
              border:
                  Border(bottom: BorderSide(color: cs.onSurface, width: 3))),
          child: Text(_input.isEmpty ? ' ' : _input,
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontSize: 48, fontWeight: FontWeight.w700)),
        ),
        SizedBox(
            height: 28,
            child: _wrong
                ? Text('Casi. Intenta otra vez',
                    style:
                        TextStyle(color: cs.onSurface.withValues(alpha: 0.6)))
                : null),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 3,
            childAspectRatio: 1.7,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            children: [
              for (final k in keys)
                k == '✓'
                    ? FilledButton(
                        onPressed: () => _press(k),
                        style: FilledButton.styleFrom(
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18))),
                        child: const Text('✓', style: TextStyle(fontSize: 28)))
                    : OutlinedButton(
                        onPressed: () => _press(k),
                        style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18))),
                        child: Text(k, style: const TextStyle(fontSize: 28))),
            ],
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

// ---------------------------------------------------------- Sacudir
class ShakeMission extends StatefulWidget {
  final VoidCallback onDone;
  const ShakeMission({super.key, required this.onDone});

  @override
  State<ShakeMission> createState() => _ShakeMissionState();
}

class _ShakeMissionState extends State<ShakeMission> {
  static const target = 25;
  int _count = 0;
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    _sub = accelerometerEventStream().listen((e) {
      final g = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
      final now = DateTime.now();
      if (g > 22 && now.difference(_last).inMilliseconds > 250) {
        _last = now;
        setState(() => _count++);
        if (_count >= target) {
          _sub?.cancel();
          widget.onDone();
        }
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        const SizedBox(height: 24),
        Text('Misión: sacude el teléfono',
            style: TextStyle(
                color: cs.onSurface.withValues(alpha: 0.6), fontSize: 16)),
        const Spacer(),
        Text('$_count/$target',
            style: const TextStyle(fontSize: 110, fontWeight: FontWeight.w800)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
                value: _count / target,
                minHeight: 14,
                color: cs.onSurface,
                backgroundColor: cs.onSurface.withValues(alpha: 0.12)),
          ),
        ),
        const Spacer(),
        const Expanded(flex: 3, child: CrowRing(speed: 4)),
      ],
    );
  }
}
