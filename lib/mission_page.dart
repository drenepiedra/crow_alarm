import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'crow/crow_world.dart';
import 'native_extras.dart';
import 'theme.dart';

/// Devuelve true (Navigator.pop) cuando la misión se completa.
class MissionPage extends StatelessWidget {
  final String mission;
  final int difficulty;
  final String accessory;
  final String crowName;

  /// Posición de esta misión dentro de la cadena (1..total).
  final int step;
  final int total;
  const MissionPage({
    super.key,
    required this.mission,
    this.difficulty = 0,
    this.accessory = 'none',
    this.crowName = 'Cuervo',
    this.step = 1,
    this.total = 1,
  });

  @override
  Widget build(BuildContext context) {
    void done() => Navigator.pop(context, true);
    Widget body;
    switch (mission) {
      case 'shake':
        body = ShakeMission(
            onDone: done, difficulty: difficulty, accessory: accessory, crowName: crowName);
        break;
      case 'phrase':
        body = PhraseMission(onDone: done, difficulty: difficulty);
        break;
      case 'memory':
        body = MemoryMission(onDone: done, difficulty: difficulty);
        break;
      case 'steps':
        body = StepsMission(onDone: done, difficulty: difficulty);
        break;
      case 'photo':
        body = PhotoMission(onDone: done);
        break;
      case 'tilt':
        body = TiltMission(onDone: done, difficulty: difficulty);
        break;
      case 'colors':
        body = ColorsMission(onDone: done, difficulty: difficulty);
        break;
      default:
        body = MathMission(onDone: done, difficulty: difficulty);
    }
    final cs = Theme.of(context).colorScheme;
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              if (total > 1)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                  child: Row(
                    children: [
                      Text('Misión $step de $total',
                          style: const TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 14)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: (step - 1) / total,
                            minHeight: 8,
                            color: kAccent,
                            backgroundColor:
                                cs.onSurface.withValues(alpha: 0.1),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ Mates
class MathMission extends StatefulWidget {
  final VoidCallback onDone;
  final int difficulty;
  const MathMission({super.key, required this.onDone, this.difficulty = 0});

  @override
  State<MathMission> createState() => _MathMissionState();
}

class _MathMissionState extends State<MathMission> {
  final _r = math.Random();
  late final int total = (2 + widget.difficulty ~/ 7).clamp(2, 5).toInt();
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
    final d = widget.difficulty;
    switch (_r.nextInt(3)) {
      case 0:
        final a = _r.nextInt(30 + d * 2) + 12;
        final b = _r.nextInt(30 + d * 2) + 11;
        _text = '$a + $b';
        _answer = a + b;
        break;
      case 1:
        final b = _r.nextInt(8) + 2;
        final ans = _r.nextInt(12 + d ~/ 2) + 3;
        _text = '${b * ans} ÷ $b';
        _answer = ans;
        break;
      default:
        final a = _r.nextInt(9 + d ~/ 3) + 3;
        final b = _r.nextInt(9 + d ~/ 3) + 3;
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
        const SizedBox(height: 18),
        Text('Misión: mates  ${_done + 1}/$total',
            style: TextStyle(
                color: cs.onSurface.withValues(alpha: 0.6), fontSize: 16)),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              children: [
                const SizedBox(height: 24),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('$_text = ?',
                      style: const TextStyle(
                          fontSize: 64, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(height: 16),
                Container(
                  width: 220,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                      border: Border(
                          bottom:
                              BorderSide(color: cs.onSurface, width: 3))),
                  child: Text(_input.isEmpty ? ' ' : _input,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 48, fontWeight: FontWeight.w700)),
                ),
                SizedBox(
                    height: 26,
                    child: _wrong
                        ? Text('Casi. Intenta otra vez',
                            style: TextStyle(
                                color:
                                    cs.onSurface.withValues(alpha: 0.6)))
                        : null),
                const SizedBox(height: 8),
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 3,
                  childAspectRatio: 1.8,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  children: [
                    for (final k in keys)
                      k == '✓'
                          ? FilledButton(
                              onPressed: () => _press(k),
                              style: FilledButton.styleFrom(
                                  shape: RoundedRectangleBorder(
                                      borderRadius:
                                          BorderRadius.circular(18))),
                              child: const Text('✓',
                                  style: TextStyle(fontSize: 26)))
                          : OutlinedButton(
                              onPressed: () => _press(k),
                              style: OutlinedButton.styleFrom(
                                  shape: RoundedRectangleBorder(
                                      borderRadius:
                                          BorderRadius.circular(18))),
                              child: Text(k,
                                  style: const TextStyle(fontSize: 26))),
                  ],
                ),
                const SizedBox(height: 18),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------- Sacudir
class ShakeMission extends StatefulWidget {
  final VoidCallback onDone;
  final int difficulty;
  final String accessory;
  final String crowName;
  const ShakeMission({
    super.key,
    required this.onDone,
    this.difficulty = 0,
    this.accessory = 'none',
    this.crowName = 'Cuervo',
  });

  @override
  State<ShakeMission> createState() => _ShakeMissionState();
}

class _ShakeMissionState extends State<ShakeMission> {
  late final int target = (15 + widget.difficulty * 2).clamp(15, 60).toInt();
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
        Expanded(
          flex: 3,
          child: CrowWorld(
              alarm: true, accessory: widget.accessory, crowName: widget.crowName),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ Frase
class PhraseMission extends StatefulWidget {
  final VoidCallback onDone;
  final int difficulty;
  const PhraseMission({super.key, required this.onDone, this.difficulty = 0});

  @override
  State<PhraseMission> createState() => _PhraseMissionState();
}

class _PhraseMissionState extends State<PhraseMission> {
  static const _short = [
    'El cuervo madruga más que yo',
    'Café primero, mundo después',
    'Arriba, las plumas no se rinden',
    'Hoy gana la alarma',
    'Un paso más y listo',
  ];
  static const _long = [
    'El cuervo madruga más que yo y aun así me gana la carrera',
    'No hay café que arregle esto, pero lo intentamos con ganas',
    'Las plumas se erizan cuando suena la alarma del amanecer',
    'Hoy es un buen día para despertar temprano y conquistar el mundo',
    'Madrugar es difícil, pero rendirse no es una opción para este cuervo',
  ];
  final _r = math.Random();
  final _controller = TextEditingController();
  late final String _target;
  bool _wrong = false;

  @override
  void initState() {
    super.initState();
    final list = widget.difficulty >= 7 ? _long : _short;
    _target = list[_r.nextInt(list.length)];
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _check() {
    final typed = _controller.text.trim().toLowerCase();
    if (typed == _target.toLowerCase()) {
      widget.onDone();
    } else {
      setState(() => _wrong = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 18),
          Text('Misión: escribe la frase',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: cs.onSurface.withValues(alpha: 0.6), fontSize: 16)),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
                border: Border.all(color: cs.onSurface, width: 2),
                borderRadius: BorderRadius.circular(18)),
            child: Text(_target,
                style: const TextStyle(
                    fontSize: 22, fontWeight: FontWeight.w700, height: 1.3)),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'Escríbela exactamente igual',
              errorText: _wrong ? 'No coincide. Revísala y vuelve a intentar.' : null,
              border: const OutlineInputBorder(),
            ),
            onChanged: (_) {
              if (_wrong) setState(() => _wrong = false);
            },
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _check,
            style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16)),
            child: const Text('Comprobar'),
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------- Memoria
class MemoryMission extends StatefulWidget {
  final VoidCallback onDone;
  final int difficulty;
  const MemoryMission({super.key, required this.onDone, this.difficulty = 0});

  @override
  State<MemoryMission> createState() => _MemoryMissionState();
}

class _MemoryMissionState extends State<MemoryMission> {
  static const _icons = [
    Icons.star_rounded,
    Icons.nightlight_round,
    Icons.cloud_rounded,
    Icons.bolt_rounded,
  ];
  static const _colors = [
    Color(0xFFFF8FB1),
    Color(0xFF4C8DFF),
    Color(0xFF3DBE7A),
    Color(0xFFFFB020),
  ];
  final _r = math.Random();
  late final int _length = (3 + widget.difficulty ~/ 7).clamp(3, 7).toInt();
  late List<int> _sequence;
  final List<int> _input = [];
  bool _showing = true;
  int _revealIndex = -1;
  bool _wrong = false;
  int _run = 0;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _sequence = List.generate(_length, (_) => _r.nextInt(_icons.length));
    _reveal();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> _reveal() async {
    setState(() {
      _showing = true;
      _input.clear();
      _wrong = false;
      _revealIndex = -1;
    });
    await Future.delayed(const Duration(milliseconds: 500));
    for (var i = 0; i < _sequence.length; i++) {
      if (_disposed || !mounted) return;
      setState(() => _revealIndex = i);
      await Future.delayed(const Duration(milliseconds: 520));
      if (_disposed || !mounted) return;
      setState(() => _revealIndex = -1);
      await Future.delayed(const Duration(milliseconds: 220));
    }
    if (!mounted) return;
    setState(() => _showing = false);
  }

  void _tap(int value) {
    if (_showing) return;
    setState(() {
      _wrong = false;
      _input.add(value);
    });
    final idx = _input.length - 1;
    if (_sequence[idx] != value) {
      setState(() => _wrong = true);
      _run++;
      Future.delayed(const Duration(milliseconds: 900), () {
        if (mounted) _reveal();
      });
      return;
    }
    if (_input.length == _sequence.length) {
      widget.onDone();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          const SizedBox(height: 18),
          Text('Misión: repite la secuencia',
              style: TextStyle(
                  color: cs.onSurface.withValues(alpha: 0.6), fontSize: 16)),
          const SizedBox(height: 24),
          Text(_showing ? 'Observa...' : 'Ahora tú',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < _sequence.length; i++)
                Container(
                  width: 34,
                  height: 34,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _revealIndex == i && _showing
                        ? _colors[_sequence[i]]
                        : cs.onSurface.withValues(alpha: 0.12),
                  ),
                ),
            ],
          ),
          SizedBox(
            height: 36,
            child: _wrong
                ? Center(
                    child: Text('Secuencia incorrecta. Otra vez.',
                        style: TextStyle(
                            color: cs.onSurface.withValues(alpha: 0.6))))
                : null,
          ),
          Expanded(
            child: GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              children: [
                for (var i = 0; i < _icons.length; i++)
                  FilledButton(
                    onPressed: _showing ? null : () => _tap(i),
                    style: FilledButton.styleFrom(
                      backgroundColor: _colors[i],
                      // Mientras se muestra la secuencia, se ilumina el botón.
                      disabledBackgroundColor: _revealIndex >= 0 &&
                              _sequence[_revealIndex] == i
                          ? _colors[i]
                          : _colors[i].withValues(alpha: 0.3),
                      foregroundColor: const Color(0xFF141414),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20)),
                    ),
                    child: Icon(_icons[i], size: 38),
                  ),
              ],
            ),
          ),
          Text('Intentos: $_run',
              style: TextStyle(
                  fontSize: 12,
                  color: cs.onSurface.withValues(alpha: 0.45))),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------- Pasos
class StepsMission extends StatefulWidget {
  final VoidCallback onDone;
  final int difficulty;
  const StepsMission({super.key, required this.onDone, this.difficulty = 0});

  @override
  State<StepsMission> createState() => _StepsMissionState();
}

class _StepsMissionState extends State<StepsMission> {
  late final int target = (10 + widget.difficulty ~/ 3).clamp(10, 40).toInt();
  int _count = 0;
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    _sub = accelerometerEventStream().listen((e) {
      final g = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
      final now = DateTime.now();
      if (g > 12.5 && now.difference(_last).inMilliseconds > 300) {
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
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          const SizedBox(height: 18),
          Text('Misión: camina con el móvil',
              style: TextStyle(
                  color: cs.onSurface.withValues(alpha: 0.6), fontSize: 16)),
          const Spacer(),
          Text('$_count/$target',
              style: const TextStyle(fontSize: 110, fontWeight: FontWeight.w800)),
          Text('Da pasos con el teléfono en la mano',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: cs.onSurface.withValues(alpha: 0.55),
                  fontSize: 14)),
          const SizedBox(height: 20),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
                value: _count / target,
                minHeight: 14,
                color: cs.onSurface,
                backgroundColor: cs.onSurface.withValues(alpha: 0.12)),
          ),
          const Spacer(),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ Foto
class PhotoMission extends StatefulWidget {
  final VoidCallback onDone;
  const PhotoMission({super.key, required this.onDone});

  @override
  State<PhotoMission> createState() => _PhotoMissionState();
}

class _PhotoMissionState extends State<PhotoMission> {
  bool _taking = false;
  bool _failed = false;

  Future<void> _take() async {
    setState(() {
      _taking = true;
      _failed = false;
    });
    final ok = await PhotoBridge.takePhoto();
    if (!mounted) return;
    setState(() => _taking = false);
    if (ok) {
      widget.onDone();
    } else {
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          const SizedBox(height: 18),
          Text('Misión: hazte una foto',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: cs.onSurface.withValues(alpha: 0.6), fontSize: 16)),
          const Spacer(),
          Icon(Icons.photo_camera_outlined,
              size: 96, color: cs.onSurface.withValues(alpha: 0.8)),
          const SizedBox(height: 18),
          Text('Abre la cámara y captura una foto para apagar la alarma',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 17, color: cs.onSurface.withValues(alpha: 0.65))),
          if (_failed)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text('No se tomó ninguna foto. Inténtalo otra vez.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cs.onSurface.withValues(alpha: 0.6))),
            ),
          const Spacer(),
          FilledButton.icon(
            onPressed: _taking ? null : _take,
            style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56)),
            icon: _taking
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.camera_alt_outlined),
            label: Text(_taking ? 'Abriendo cámara...' : 'Abrir cámara'),
          ),
        ],
      ),
    );
  }
}




// ---------------------------------------------------------- Inclinar
/// Inclina el móvil para llevar la bola hasta el hoyo y mantenerla dentro.
class TiltMission extends StatefulWidget {
  final VoidCallback onDone;
  final int difficulty;
  const TiltMission({super.key, required this.onDone, this.difficulty = 0});

  @override
  State<TiltMission> createState() => _TiltMissionState();
}

class _TiltMissionState extends State<TiltMission>
    with SingleTickerProviderStateMixin {
  late final int _rounds = (2 + widget.difficulty ~/ 10).clamp(2, 4).toInt();
  final _r = math.Random();
  late final Ticker _ticker;
  StreamSubscription? _sub;
  double _ax = 0, _ay = 0; // aceleración del sensor
  Offset _pos = const Offset(0.5, 0.5); // 0..1
  Offset _vel = Offset.zero;
  Offset _hole = const Offset(0.5, 0.2);
  double _inside = 0; // segundos dentro del hoyo
  int _done = 0;
  Duration _last = Duration.zero;
  bool _finished = false;

  static const _holeR = 0.085;
  static const _ballR = 0.045;
  static const _holdSecs = 1.0;
  static const _aspect = 0.75; // ancho / alto del tablero

  @override
  void initState() {
    super.initState();
    _newHole();
    _sub = accelerometerEventStream().listen((e) {
      _ax = e.x;
      _ay = e.y;
    });
    _ticker = createTicker(_tick)..start();
  }

  void _newHole() {
    Offset h;
    do {
      h = Offset(0.15 + _r.nextDouble() * 0.7, 0.15 + _r.nextDouble() * 0.7);
    } while ((h - _pos).distance < 0.35);
    _hole = h;
    _inside = 0;
  }

  void _tick(Duration elapsed) {
    var dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (dt <= 0 || _finished) return;
    if (dt > 0.05) dt = 0.05;
    // Inclinar a la derecha da x negativa en Android.
    final acc = Offset(-_ax, _ay) * 0.22;
    _vel = (_vel + acc * dt) * math.pow(0.35, dt).toDouble();
    var p = _pos + _vel * dt;
    var vx = _vel.dx, vy = _vel.dy;
    // El tablero mide 0.75 de ancho por 1 de alto; los radios se dibujan
    // en proporción al ancho, así que en Y ocupan 0.75 de su valor.
    const rx = _ballR, ry = _ballR * _aspect;
    if (p.dx < rx) {
      p = Offset(rx, p.dy);
      vx = -vx * 0.4;
    } else if (p.dx > 1 - rx) {
      p = Offset(1 - rx, p.dy);
      vx = -vx * 0.4;
    }
    if (p.dy < ry) {
      p = Offset(p.dx, ry);
      vy = -vy * 0.4;
    } else if (p.dy > 1 - ry) {
      p = Offset(p.dx, 1 - ry);
      vy = -vy * 0.4;
    }
    _vel = Offset(vx, vy);
    _pos = p;
    // Distancia medida en unidades del ancho (como se dibuja).
    final diff = Offset(_pos.dx - _hole.dx, (_pos.dy - _hole.dy) / _aspect);
    if (diff.distance < _holeR - _ballR * 0.3) {
      _inside += dt;
      if (_inside >= _holdSecs) {
        HapticFeedback.mediumImpact();
        _done++;
        if (_done >= _rounds) {
          _finished = true;
          _sub?.cancel();
          widget.onDone();
          return;
        }
        _newHole();
      }
    } else {
      _inside = math.max(0.0, _inside - dt * 2);
    }
    setState(() {});
  }

  @override
  void dispose() {
    _ticker.dispose();
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const SizedBox(height: 8),
          Text('Misión: lleva la bola al hoyo  ${_done + 1}/$_rounds',
              style: TextStyle(
                  color: cs.onSurface.withValues(alpha: 0.6), fontSize: 16)),
          const SizedBox(height: 6),
          const Text('Inclina el móvil y mantenla dentro 1 segundo',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: _aspect,
                child: Container(
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                        color: cs.onSurface.withValues(alpha: 0.15), width: 2),
                  ),
                  child: LayoutBuilder(builder: (context, box) {
                    final w = box.maxWidth, h = box.maxHeight;
                    final unit = math.min(w, h);
                    final holeR = _holeR * unit;
                    final ballR = _ballR * unit;
                    final progress = (_inside / _holdSecs).clamp(0.0, 1.0);
                    return Stack(children: [
                      Positioned(
                        left: _hole.dx * w - holeR,
                        top: _hole.dy * h - holeR,
                        width: holeR * 2,
                        height: holeR * 2,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: cs.onSurface.withValues(alpha: 0.85),
                              ),
                            ),
                            CircularProgressIndicator(
                              value: progress,
                              strokeWidth: 5,
                              color: kAccent,
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        left: _pos.dx * w - ballR,
                        top: _pos.dy * h - ballR,
                        width: ballR * 2,
                        height: ballR * 2,
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: kAccent,
                            boxShadow: [
                              BoxShadow(
                                  blurRadius: 6,
                                  offset: Offset(0, 3),
                                  color: Color(0x55000000)),
                            ],
                          ),
                        ),
                      ),
                    ]);
                  }),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------- Colores
/// Toca el color con el que está PINTADA la palabra (no lo que dice).
class ColorsMission extends StatefulWidget {
  final VoidCallback onDone;
  final int difficulty;
  const ColorsMission({super.key, required this.onDone, this.difficulty = 0});

  @override
  State<ColorsMission> createState() => _ColorsMissionState();
}

class _ColorsMissionState extends State<ColorsMission> {
  static const _names = ['ROJO', 'AZUL', 'VERDE', 'AMARILLO'];
  static const _colors = [kRed, kBlue, kGreen, kAccent];
  late final int _target = (5 + widget.difficulty ~/ 5).clamp(5, 10).toInt();
  final _r = math.Random();
  int _ok = 0;
  int _word = 0, _ink = 1;
  bool _wrong = false;

  @override
  void initState() {
    super.initState();
    _next();
  }

  void _next() {
    _word = _r.nextInt(4);
    do {
      _ink = _r.nextInt(4);
    } while (_ink == _word);
  }

  void _tap(int i) {
    setState(() {
      if (i == _ink) {
        _ok++;
        _wrong = false;
        HapticFeedback.selectionClick();
        if (_ok >= _target) {
          widget.onDone();
          return;
        }
      } else {
        _wrong = true;
        _ok = math.max(0, _ok - 1);
        HapticFeedback.heavyImpact();
      }
      _next();
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const SizedBox(height: 8),
          Text('Misión: colores  $_ok/$_target',
              style: TextStyle(
                  color: cs.onSurface.withValues(alpha: 0.6), fontSize: 16)),
          const SizedBox(height: 6),
          const Text('Toca el color en que está pintada la palabra',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const Spacer(),
          FittedBox(
            child: Text(_names[_word],
                style: TextStyle(
                    fontSize: 72,
                    fontWeight: FontWeight.w900,
                    color: _colors[_ink])),
          ),
          SizedBox(
            height: 30,
            child: _wrong
                ? Text('¡Ese no! Fíjate en el color, no en la palabra.',
                    style:
                        TextStyle(color: cs.onSurface.withValues(alpha: 0.6)))
                : null,
          ),
          const Spacer(),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 14,
            crossAxisSpacing: 14,
            childAspectRatio: 1.6,
            children: [
              for (var i = 0; i < 4; i++)
                Material(
                  color: _colors[i],
                  borderRadius: BorderRadius.circular(22),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: () => _tap(i),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: _ok / _target,
              minHeight: 12,
              color: kAccent,
              backgroundColor: cs.onSurface.withValues(alpha: 0.1),
            ),
          ),
        ],
      ),
    );
  }
}
