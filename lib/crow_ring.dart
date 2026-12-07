import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Anillo que gira lentamente con un cuervo caminando encima, siempre en la cima.
class CrowRing extends StatefulWidget {
  final double speed; // 1 = normal
  const CrowRing({super.key, this.speed = 1});

  @override
  State<CrowRing> createState() => _CrowRingState();
}

class _CrowRingState extends State<CrowRing>
    with SingleTickerProviderStateMixin {
  static const int _cycles = 18; // pasos por vuelta completa
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
        vsync: this,
        duration: Duration(milliseconds: (18000 / widget.speed).round()))
      ..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => CustomPaint(
        size: Size.infinite,
        painter: _RingPainter(
          t: _c.value,
          cycles: _cycles,
          fg: cs.onSurface,
          bg: cs.surface,
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double t;
  final int cycles;
  final Color fg;
  final Color bg;
  _RingPainter(
      {required this.t,
      required this.cycles,
      required this.fg,
      required this.bg});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final outerR = w * 0.72;
    final thickness = w * 0.24;
    final topY = size.height * 0.34; // donde pisa el cuervo
    final center = Offset(w / 2, topY + outerR);

    // Anillo
    final ringPaint = Paint()
      ..color = fg
      ..style = PaintingStyle.stroke
      ..strokeWidth = thickness;
    canvas.drawCircle(center, outerR - thickness / 2, ringPaint);

    // Marcas (guijarros) para que se note el giro: clockwise => cima va a la derecha
    final angle = t * 2 * math.pi;
    final markPaint = Paint()..color = bg;
    const n = 36;
    for (int i = 0; i < n; i++) {
      final a = angle + i * 2 * math.pi / n - math.pi / 2;
      final r = outerR - thickness * (i.isEven ? 0.22 : 0.5);
      final p = center + Offset(math.cos(a), math.sin(a)) * r;
      canvas.drawCircle(p, i % 3 == 0 ? w * 0.011 : w * 0.006, markPaint);
    }

    // Cuervo en la cima, mirando a la izquierda
    final s = w * 0.30;
    canvas.save();
    canvas.translate(w / 2, topY + 2);
    _drawCrow(canvas, s, t * cycles * 2 * math.pi);
    canvas.restore();
  }

  void _drawCrow(Canvas canvas, double s, double phase) {
    final fill = Paint()..color = fg;
    Offset o(double x, double y) => Offset(x * s, y * s);

    final bob = math.sin(phase * 2) * s * 0.012;
    canvas.translate(0, bob);

    // Patas (cortas y robustas) con dedos
    final legP = Paint()
      ..color = fg
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.042
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final off in [0.0, math.pi]) {
      final sw = math.sin(phase + off);
      final lift = math.max(0.0, math.cos(phase + off)) * 0.07;
      final hip = o(0.0, -0.27);
      final foot = o(0.02 + sw * 0.12, -lift);
      final leg = Path()
        ..moveTo(hip.dx, hip.dy)
        ..lineTo(foot.dx, foot.dy)
        ..lineTo(foot.dx - 0.085 * s, foot.dy)
        ..moveTo(foot.dx, foot.dy)
        ..lineTo(foot.dx - 0.05 * s, foot.dy - 0.012 * s)
        ..moveTo(foot.dx, foot.dy)
        ..lineTo(foot.dx + 0.04 * s, foot.dy);
      canvas.drawPath(leg, legP);
    }

    // Cola en cuña
    canvas.drawPath(
        Path()
          ..moveTo(o(0.22, -0.52).dx, o(0.22, -0.52).dy)
          ..lineTo(o(0.68, -0.37).dx, o(0.68, -0.37).dy)
          ..lineTo(o(0.63, -0.28).dx, o(0.63, -0.28).dy)
          ..lineTo(o(0.18, -0.33).dx, o(0.18, -0.33).dy)
          ..close(),
        fill);

    // Cuerpo robusto, inclinado hacia delante
    canvas.save();
    canvas.translate(0, -0.40 * s);
    canvas.rotate(-0.12);
    canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 0.68 * s, height: 0.37 * s),
        fill);
    canvas.restore();

    // Cuello grueso + cabeza grande
    canvas.drawLine(
        o(-0.17, -0.46),
        o(-0.30, -0.60),
        Paint()
          ..color = fg
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.21
          ..strokeCap = StrokeCap.round);
    final head = o(-0.31, -0.62);
    canvas.drawCircle(head, 0.115 * s, fill);

    // Pico fuerte y ligeramente curvo
    final beak = Path()
      ..moveTo(o(-0.37, -0.685).dx, o(-0.37, -0.685).dy)
      ..quadraticBezierTo(o(-0.53, -0.70).dx, o(-0.53, -0.70).dy,
          o(-0.66, -0.595).dx, o(-0.66, -0.595).dy)
      ..lineTo(o(-0.52, -0.585).dx, o(-0.52, -0.585).dy)
      ..lineTo(o(-0.38, -0.555).dx, o(-0.38, -0.555).dy)
      ..close();
    canvas.drawPath(beak, fill);

    // Ojo
    canvas.drawCircle(o(-0.345, -0.65), 0.019 * s, Paint()..color = bg);

    // Ala plegada con plumas
    final wingP = Paint()
      ..color = bg
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.013
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
        Path()
          ..moveTo(o(-0.15, -0.51).dx, o(-0.15, -0.51).dy)
          ..quadraticBezierTo(o(0.08, -0.27).dx, o(0.08, -0.27).dy,
              o(0.50, -0.34).dx, o(0.50, -0.34).dy),
        wingP);
    canvas.drawPath(
        Path()
          ..moveTo(o(-0.02, -0.40).dx, o(-0.02, -0.40).dy)
          ..quadraticBezierTo(o(0.16, -0.31).dx, o(0.16, -0.31).dy,
              o(0.38, -0.35).dx, o(0.38, -0.35).dy),
        wingP);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.t != t || old.fg != fg || old.bg != bg;
}
