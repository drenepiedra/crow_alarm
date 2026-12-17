import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Ojos disponibles (assets/crow/eye_*.svg)
enum CrowEye { open, closed, wide, happy }

/// Todos los valores de una pose. Los ángulos están en radianes y los
/// desplazamientos (dx, dy, lift) en unidades del SVG (lienzo de 600x600).
class CrowPose {
  final double bodyDx, bodyDy, bodyRot;
  final double legFRot, legBRot, legFLift, legBLift;
  final double wingRot;
  final double headRot, headDx, headDy;
  final double upperBeak, lowerBeak, mouth; // mouth: 0..1 (opacidad)
  final CrowEye eye;

  const CrowPose({
    this.bodyDx = 0,
    this.bodyDy = 0,
    this.bodyRot = 0,
    this.legFRot = 0,
    this.legBRot = 0,
    this.legFLift = 0,
    this.legBLift = 0,
    this.wingRot = 0,
    this.headRot = 0,
    this.headDx = 0,
    this.headDy = 0,
    this.upperBeak = 0,
    this.lowerBeak = 0,
    this.mouth = 0,
    this.eye = CrowEye.open,
  });
}

/// Dibuja el cuervo apilando las piezas SVG y aplicando la pose.
/// Todas las piezas comparten el mismo lienzo 600x600, así que encajan solas.
class CrowView extends StatelessWidget {
  final CrowPose pose;
  final double size;
  final String accessory;
  const CrowView({
    super.key,
    required this.pose,
    required this.size,
    this.accessory = 'none',
  });

  // Puntos de giro (en coordenadas del SVG 600x600)
  static const _hipBack = Offset(350, 420);
  static const _hipFront = Offset(285, 420);
  static const _shoulder = Offset(255, 265);
  static const _neck = Offset(255, 262);
  static const _lowerBeakPivot = Offset(135, 245);
  static const _upperBeakPivot = Offset(135, 215);

  Alignment _al(Offset p) => Alignment(p.dx / 300 - 1, p.dy / 300 - 1);

  @override
  Widget build(BuildContext context) {
    final k = size / 600;

    Widget layer(String name,
        {double rot = 0,
        Offset? pivot,
        double dx = 0,
        double dy = 0,
        double opacity = 1}) {
      Widget w = SvgPicture.asset('assets/crow/$name.svg',
          width: size, height: size);
      if (rot != 0 && pivot != null) {
        w = Transform.rotate(angle: rot, alignment: _al(pivot), child: w);
      }
      if (dx != 0 || dy != 0) {
        w = Transform.translate(offset: Offset(dx, dy) * k, child: w);
      }
      if (opacity < 1) w = Opacity(opacity: opacity.clamp(0.0, 1.0), child: w);
      return w;
    }

    final eyeName = switch (pose.eye) {
      CrowEye.open => 'eye_open',
      CrowEye.closed => 'eye_closed',
      CrowEye.wide => 'eye_wide',
      CrowEye.happy => 'eye_happy',
    };

    final head = Transform.translate(
      offset: Offset(pose.headDx, pose.headDy) * k,
      child: Transform.rotate(
        angle: pose.headRot,
        alignment: _al(_neck),
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(children: [
            layer('head'),
            if (pose.mouth > 0) layer('mouth', opacity: pose.mouth),
            layer('beak_lower', rot: pose.lowerBeak, pivot: _lowerBeakPivot),
            layer('beak_upper', rot: pose.upperBeak, pivot: _upperBeakPivot),
            layer(eyeName),
            if (accessory == 'hat' ||
                accessory == 'glasses' ||
                accessory == 'crown')
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _HeadAccessoryPainter(accessory),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );

    return SizedBox(
      width: size,
      height: size,
      child: Transform.translate(
        offset: Offset(pose.bodyDx, pose.bodyDy) * k,
        child: Transform.rotate(
          angle: pose.bodyRot,
          alignment: const Alignment(0, 0.8),
          child: Stack(children: [
            layer('leg_back',
                rot: pose.legBRot, pivot: _hipBack, dy: -pose.legBLift),
            layer('body'),
            layer('leg_front',
                rot: pose.legFRot, pivot: _hipFront, dy: -pose.legFLift),
            layer('wing', rot: pose.wingRot, pivot: _shoulder),
            if (accessory == 'scarf' || accessory == 'bowtie')
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _BodyAccessoryPainter(accessory),
                  ),
                ),
              ),
            head,
          ]),
        ),
      ),
    );
  }
}

const _ink = Color(0xFF141414);
const _paper = Color(0xFFFFFFFF);

Paint _fillPaint() => Paint()..color = _ink;
Paint _linePaint(double width) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeJoin = StrokeJoin.round
  ..color = _paper;

class _HeadAccessoryPainter extends CustomPainter {
  final String accessory;
  const _HeadAccessoryPainter(this.accessory);

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 600;
    final fill = _fillPaint();
    final line = _linePaint(3 * k);

    switch (accessory) {
      case 'hat':
        final brim = RRect.fromRectAndRadius(
          Rect.fromLTWH(160 * k, 116 * k, 130 * k, 15 * k),
          Radius.circular(7 * k),
        );
        final crown = RRect.fromRectAndRadius(
          Rect.fromLTWH(200 * k, 54 * k, 58 * k, 66 * k),
          Radius.circular(5 * k),
        );
        canvas.drawRRect(crown, fill);
        canvas.drawRRect(crown, line);
        canvas.drawRRect(brim, fill);
        canvas.drawRRect(brim, line);
        break;
      case 'glasses':
        canvas.drawCircle(Offset(190 * k, 200 * k), 31 * k, line);
        canvas.drawLine(
          Offset(219 * k, 198 * k),
          Offset(253 * k, 194 * k),
          line,
        );
        canvas.drawLine(
          Offset(253 * k, 194 * k),
          Offset(278 * k, 182 * k),
          line,
        );
        break;
      case 'crown':
        final path = Path()
          ..moveTo(166 * k, 128 * k)
          ..lineTo(180 * k, 72 * k)
          ..lineTo(205 * k, 108 * k)
          ..lineTo(226 * k, 58 * k)
          ..lineTo(248 * k, 108 * k)
          ..lineTo(274 * k, 74 * k)
          ..lineTo(286 * k, 128 * k)
          ..close();
        canvas.drawPath(path, fill);
        canvas.drawPath(path, line);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _HeadAccessoryPainter old) =>
      old.accessory != accessory;
}

class _BodyAccessoryPainter extends CustomPainter {
  final String accessory;
  const _BodyAccessoryPainter(this.accessory);

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 600;
    final fill = _fillPaint();
    final line = _linePaint(3.5 * k);

    if (accessory == 'scarf') {
      final band = RRect.fromRectAndRadius(
        Rect.fromLTWH(180 * k, 286 * k, 125 * k, 30 * k),
        Radius.circular(14 * k),
      );
      canvas.drawRRect(band, fill);
      canvas.drawRRect(band, line);
      final tail = Path()
        ..moveTo(292 * k, 306 * k)
        ..lineTo(320 * k, 360 * k)
        ..lineTo(296 * k, 362 * k)
        ..lineTo(276 * k, 312 * k)
        ..close();
      canvas.drawPath(tail, fill);
      canvas.drawPath(tail, line);
    } else if (accessory == 'bowtie') {
      final left = Path()
        ..moveTo(255 * k, 312 * k)
        ..lineTo(218 * k, 288 * k)
        ..lineTo(218 * k, 336 * k)
        ..close();
      final right = Path()
        ..moveTo(255 * k, 312 * k)
        ..lineTo(292 * k, 288 * k)
        ..lineTo(292 * k, 336 * k)
        ..close();
      canvas.drawPath(left, fill);
      canvas.drawPath(left, line);
      canvas.drawPath(right, fill);
      canvas.drawPath(right, line);
      canvas.drawCircle(Offset(255 * k, 312 * k), 7 * k, line);
    }
  }

  @override
  bool shouldRepaint(covariant _BodyAccessoryPainter old) =>
      old.accessory != accessory;
}
