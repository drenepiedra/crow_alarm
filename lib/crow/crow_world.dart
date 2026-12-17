import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'crow_view.dart';
import 'speech_bubble.dart';

/// Escena completa: globo terráqueo girando + cuervo caminando encima.
///  - Toque sobre el cuervo  -> reacciona (salta, se asombra, ladea la cabeza...)
///  - Parpadea solo cada pocos segundos
///  - Cada ~11 s "piensa" algo en un globo de texto
///  - alarm: true -> grita, sacude el cuerpo, aletea y el mundo gira más rápido
class CrowWorld extends StatefulWidget {
  final bool alarm;
  final String accessory;
  final String crowName;
  const CrowWorld({
    super.key,
    this.alarm = false,
    this.accessory = 'none',
    this.crowName = 'Cuervo',
  });

  @override
  State<CrowWorld> createState() => _CrowWorldState();
}

class _CrowWorldState extends State<CrowWorld>
    with SingleTickerProviderStateMixin {
  /// Fotogramas por segundo del "dibujo". 12 = animación "a doses" estilo dibujo a mano.
  static const double fps = 12;
  static const double globeSecondsPerTurn = 70;

  static const idleLines = [
    'Caminar en círculos es cardio.',
    '¿Será que esa roca brilla?',
    'Hoy huele a semillas.',
    'Yo no madrugo, yo vigilo.',
    'Los cuervos nunca olvidan una cara.',
    'Llevo 3 vueltas y ningún destino.',
    '¿Y si el mundo es un cacahuate?',
    'Cra... digo, buenos días.',
    '5 minutos más? Mi mundo gira igual.',
  ];
  static const pokeLines = [
    '¡Eh! ¡Cuidado con las plumas!',
    '¡Cra!',
    '¿Me traes semillas?',
    'Tócame otra vez y lo apunto.',
    'Estoy trabajando, ¿no ves?',
    '¡Qué cosquillas!',
  ];
  static const alarmLines = [
    '¡CRAAA!',
    '¡DESPIERTA!',
    '¡YA ES HORA!',
    '¡LEVANTA ESAS PLUMAS!',
    '¡CRÁ CRÁ CRÁ!',
  ];

  final _rng = math.Random();
  late final Ticker _ticker;
  final _step = ValueNotifier<int>(0);
  final _bubble = ValueNotifier<String?>(null);

  double _t = 0; // tiempo "dibujado" (segundos)
  int _lastStep = 0;
  double _globeAngle = 0;

  double _blinkUntil = -1;
  double _pokeStart = -10;
  int _pokeKind = 0;

  Timer? _blinkTimer, _thoughtTimer, _hideTimer, _alarmTimer, _fidgetTimer;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
    _scheduleBlink();
    _thoughtTimer = Timer.periodic(const Duration(seconds: 11), (_) {
      if (!widget.alarm && _bubble.value == null) _say(_idleLine());
    });
    _fidgetTimer = Timer.periodic(const Duration(seconds: 9), (_) {
      if (!widget.alarm && _rng.nextInt(3) == 0) {
        _pokeStart = _t;
        _pokeKind = 3 + _rng.nextInt(2);
      }
    });
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && !widget.alarm) _say(_idleLine());
    });
    _syncAlarm();
  }

  String _idleLine() {
    final name = widget.crowName.trim().isEmpty ? 'Cuervo' : widget.crowName;
    final named = [
      'Soy $name y ya estoy despierto.',
      '$name no madruga: vigila el amanecer.',
      'Otra vuelta al mundo, dice $name.',
      '$name recomienda semillas y sueño.',
    ];
    return _rng.nextInt(4) == 0 ? _pick(named) : _pick(idleLines);
  }

  @override
  void didUpdateWidget(covariant CrowWorld old) {
    super.didUpdateWidget(old);
    if (old.alarm != widget.alarm) _syncAlarm();
  }

  void _syncAlarm() {
    _alarmTimer?.cancel();
    if (widget.alarm) {
      _say(alarmLines.first, ms: 1500);
      _alarmTimer = Timer.periodic(const Duration(milliseconds: 1600), (_) {
        _say(_pick(alarmLines), ms: 1500);
      });
    } else {
      _hideTimer?.cancel();
      _bubble.value = null;
    }
  }

  String _pick(List<String> l) => l[_rng.nextInt(l.length)];

  void _say(String text, {int ms = 3800}) {
    _bubble.value = text;
    _hideTimer?.cancel();
    _hideTimer = Timer(Duration(milliseconds: ms), () => _bubble.value = null);
  }

  void _scheduleBlink() {
    _blinkTimer = Timer(Duration(milliseconds: 2200 + _rng.nextInt(3200)), () {
      _blinkUntil = _t + 0.17;
      // a veces parpadea dos veces seguidas
      if (_rng.nextInt(4) == 0) {
        Timer(const Duration(milliseconds: 330), () => _blinkUntil = _t + 0.17);
      }
      if (mounted) _scheduleBlink();
    });
  }

  void _poke() {
    HapticFeedback.lightImpact();
    _pokeStart = _t;
    _pokeKind = _rng.nextInt(5);
    if (!widget.alarm) _say(_pick(pokeLines), ms: 2600);
  }

  void _onTick(Duration elapsed) {
    final s = (elapsed.inMicroseconds / 1e6 * fps).floor();
    if (s == _lastStep) return;
    final dt = (s - _lastStep) / fps;
    _lastStep = s;
    final omega = 2 * math.pi / globeSecondsPerTurn * (widget.alarm ? 3.0 : 1.0);
    _globeAngle += omega * dt;
    _t = s / fps;
    _step.value = s;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _blinkTimer?.cancel();
    _thoughtTimer?.cancel();
    _fidgetTimer?.cancel();
    _hideTimer?.cancel();
    _alarmTimer?.cancel();
    _step.dispose();
    _bubble.dispose();
    super.dispose();
  }

  // --------------------------------------------------------------- POSE
  CrowPose _pose() {
    final t = _t;
    final period = widget.alarm ? 0.5 : 0.9;
    final ph = t * 2 * math.pi / period;

    double legF = math.sin(ph) * 0.38;
    double legB = math.sin(ph + math.pi) * 0.38;
    double liftF = math.max(0.0, math.cos(ph)) * 14;
    double liftB = math.max(0.0, math.cos(ph + math.pi)) * 14;
    double bodyDx = 0, bodyDy = math.sin(ph * 2) * 4, bodyRot = 0;
    double headDx = math.sin(ph) * 7, headDy = 0, headRot = math.sin(ph * 2) * 0.03;
    double wing = math.sin(ph * 2 + 1) * 0.02;
    double upper = 0, lower = 0, mouth = 0;
    var eye = CrowEye.open;

    if (t < _blinkUntil) eye = CrowEye.closed;

    // ---- reacción al toque
    final pt = t - _pokeStart;
    if (pt >= 0 && pt < 1.2) {
      switch (_pokeKind) {
        case 0: // salto + ¡Cra!
          final u = (pt / 0.5).clamp(0.0, 1.0);
          bodyDy -= math.sin(math.pi * u) * 60;
          final o = math.sin(math.pi * (pt / 0.6).clamp(0.0, 1.0));
          lower = -0.5 * o;
          upper = 0.15 * o;
          mouth = o;
          wing = -0.7 * o;
          if (pt < 0.7) eye = CrowEye.wide;
          break;
        case 1: // curioso: ladea la cabeza
          headRot += 0.28 * math.sin(math.pi * (pt / 1.2));
          eye = pt < 0.35 ? CrowEye.wide : (pt > 0.7 && pt < 0.85 ? CrowEye.closed : CrowEye.open);
          break;
        case 2: // contento: saltitos + ojos felices
          if (pt < 0.9) {
            eye = CrowEye.happy;
            bodyDy -= math.sin(pt * math.pi * 3).abs() * 18;
            wing = -0.5 * math.sin(pt * math.pi * 3).abs();
          }
          break;
        case 3: // baila aleteando
          final dance = math.sin(pt * math.pi * 6);
          bodyDy -= dance.abs() * 12;
          bodyRot = dance * 0.06;
          wing = -(0.35 + 0.55 * dance.abs());
          headRot = dance * 0.12;
          eye = CrowEye.happy;
          break;
        case 4: // sacude la cabeza
          headRot += math.sin(pt * math.pi * 8) * 0.2;
          headDx += math.sin(pt * math.pi * 8) * 8;
          if (pt < 0.5) {
            eye = CrowEye.wide;
          } else {
            eye = CrowEye.open;
          }
          break;
      }
    }

    // ---- alarma: gritando
    if (widget.alarm) {
      final open = 0.5 + 0.5 * math.sin(t * 2 * math.pi * 2.4);
      lower = -0.55 * open;
      upper = 0.2 * open;
      mouth = open;
      eye = CrowEye.wide;
      headRot = -0.18;
      headDy = -6;
      wing = -(0.4 + 0.5 * math.sin(t * 2 * math.pi * 3).abs());
      bodyDx = (_lastStep.isEven ? 1 : -1) * 5.0;
      bodyRot = (_lastStep % 3 == 0) ? 0.02 : -0.02;
    }

    return CrowPose(
      bodyDx: bodyDx,
      bodyDy: bodyDy,
      bodyRot: bodyRot,
      legFRot: legF,
      legBRot: legB,
      legFLift: liftF,
      legBLift: liftB,
      wingRot: wing,
      headRot: headRot,
      headDx: headDx,
      headDy: headDy,
      upperBeak: upper,
      lowerBeak: lower,
      mouth: mouth,
      eye: eye,
    );
  }

  /// Ruido barato y determinista para el "temblor" de las líneas (boil).
  double _n(int i, int s) =>
      ((math.sin(i * 12.9898 + s * 78.233) * 43758.5453) % 1.0) - 0.5;

  // --------------------------------------------------------------- BUILD
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    const invert = ColorFilter.matrix(<double>[
      -1, 0, 0, 0, 255, //
      0, -1, 0, 0, 255,
      0, 0, -1, 0, 255,
      0, 0, 0, 1, 0,
    ]);

    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth, h = box.maxHeight;
      final c = math.min(w * 0.5, h * 0.42); // tamaño del cuervo
      final topY = h * 0.62; // línea del suelo (cima del mundo)
      final d = w * 1.6; // diámetro del mundo
      // El círculo del SVG no empieza exactamente en el borde de su lienzo
      // (deja ~2.2% arriba), así que calculamos dónde cae de verdad la cima
      // del mundo y apoyamos ahí las patas del cuervo (sin flotar).
      final globeTop = (topY - 0.02 * d) + (22.1 / 1000) * d;
      // Centro real del círculo dibujado dentro del SVG (viewBox 1000x1000).
      // Se usa para girar el mundo sobre su propio centro y para recortarlo:
      // así los continentes nunca se salen del círculo ni tapan el borde.
      const globeCx = 0.49875;
      const globeCy = 0.50145;
      const globeAlignment = Alignment(globeCx * 2 - 1, globeCy * 2 - 1);
      final crowTop = globeTop - c * 0.93;
      final headX = (w - c) / 2 + c * 0.33;
      final headTop = crowTop + c * 0.19;
      // Mantener el globo de texto dentro de la escena. El mínimo de 8 px
      // deja aire respecto a los días de la racha (que quedan justo arriba).
      const estimatedBubbleHeight = 88.0;
      final bubbleTop =
          math.max(8.0, headTop - estimatedBubbleHeight - 8.0);

      final scene = AnimatedBuilder(
        animation: _step,
        builder: (_, __) {
          final boil = _lastStep ~/ 2; // el temblor cambia a 6 fps
          return Stack(clipBehavior: Clip.hardEdge, children: [
            Positioned(
              left: (w - d) / 2,
              top: topY - 0.02 * d,
              width: d,
              height: d,
              child: Stack(children: [
                ClipPath(
                  clipper: const _GlobeClipper(),
                  child: Transform.rotate(
                    angle: _globeAngle + _n(7, boil) * 0.004,
                    alignment: globeAlignment,
                    child: SvgPicture.asset('assets/world/globe.svg'),
                  ),
                ),
                // Borde del mundo dibujado por encima de los continentes.
                // Sin esto, al girar, una masa de tierra podía tapar el
                // contorno del círculo y parecía que el cuervo flotaba.
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _GlobeBorderPainter(
                        color: Colors.black,
                        scale: d,
                      ),
                    ),
                  ),
                ),
              ]),
            ),
            Positioned(
              left: (w - c) / 2,
              top: crowTop,
              width: c,
              height: c,
              child: Semantics(
                button: true,
                label:
                    'Cuervo ${widget.crowName}. Toca para interactuar con él.',
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _poke,
                  child: Transform.translate(
                    offset: Offset(_n(1, boil), _n(2, boil)) * 2.2,
                    child: Transform.rotate(
                      angle: _n(3, boil) * 0.014,
                      child: CrowView(
                        pose: _pose(),
                        size: c,
                        accessory: widget.accessory,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ]);
        },
      );

      final bubbleLeft = math.max(8.0, headX - 28);
      return Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
            child: dark
                ? ColorFiltered(colorFilter: invert, child: scene)
                : scene),
        // Globo de texto (fuera del filtro de inversión)
        Positioned(
          left: bubbleLeft,
          top: bubbleTop,
          child: ValueListenableBuilder<String?>(
            valueListenable: _bubble,
            builder: (_, text, __) => text == null
                ? const SizedBox.shrink()
                : ConstrainedBox(
                    constraints: BoxConstraints(
                        maxWidth:
                            math.max(120.0, w - bubbleLeft - 12)),
                    child: SpeechBubble(text: text, loud: widget.alarm),
                  ),
          ),
        ),
      ]);
    });
  }
}

/// Recorta el SVG exactamente al círculo del mundo (incluido su trazo).
/// El círculo del SVG está centrado en (498.75, 501.45) de un viewBox 1000
/// y tiene un radio de ~481, con un trazo de 9.
class _GlobeClipper extends CustomClipper<Path> {
  const _GlobeClipper();

  @override
  Path getClip(Size size) {
    final center = Offset(size.width * 0.49875, size.height * 0.50145);
    final radius = size.width * 0.48545;
    return Path()..addOval(Rect.fromCircle(center: center, radius: radius));
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// Contorno del mundo por encima de los continentes. Se dibuja en negro para
/// que, con el filtro de inversión del modo oscuro, quede blanco.
class _GlobeBorderPainter extends CustomPainter {
  final Color color;
  final double scale;
  const _GlobeBorderPainter({required this.color, required this.scale});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.49875, size.height * 0.50145);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * (9.0 / 1000)
      ..color = color;
    canvas.drawCircle(center, size.width * 0.48095, paint);
  }

  @override
  bool shouldRepaint(covariant _GlobeBorderPainter old) =>
      old.color != color || old.scale != scale;
}
