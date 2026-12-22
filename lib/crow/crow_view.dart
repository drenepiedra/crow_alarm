import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Ojos "con humor" del cuervo. Se mantiene por compatibilidad; la pose real
/// usa valores continuos (lid, wide, happy) para poder mezclarlos.
enum CrowEye { open, closed, wide, happy }

/// Todos los valores de una pose. Los ángulos están en radianes y los
/// desplazamientos (dx, dy, lift) en unidades del SVG (lienzo de 600x600).
///
/// Todos son números, así que dos poses se pueden mezclar con [lerp] y las
/// transiciones entre animaciones nunca dan saltos.
@immutable
class CrowPose {
  final double bodyDx, bodyDy, bodyRot;

  /// Aplastar (>0) o estirar (<0) el cuerpo. 0.1 = 10 % más bajo y ancho.
  final double squash;
  final double legFRot, legBRot, legFLift, legBLift;

  /// 0 = patas estiradas, 1 = patas recogidas (volando o sentado).
  final double tuck;

  /// 0 = de pie, 1 = sentado (el cuerpo baja hasta el suelo).
  final double sit;
  final double wingRot;
  final double headRot, headDx, headDy;
  final double upperBeak, lowerBeak;

  /// 0..1 opacidad del interior del pico (boca abierta).
  final double mouth;

  /// 1 = ojo abierto, 0 = cerrado (párpado).
  final double lid;

  /// 0..1 cuánto se agranda el ojo (sorpresa).
  final double wide;

  /// 0..1 ojo "feliz" (arco hacia arriba).
  final double happy;

  /// -1..1 hacia dónde mira la pupila.
  final double lookX, lookY;

  const CrowPose({
    this.bodyDx = 0,
    this.bodyDy = 0,
    this.bodyRot = 0,
    this.squash = 0,
    this.legFRot = 0,
    this.legBRot = 0,
    this.legFLift = 0,
    this.legBLift = 0,
    this.tuck = 0,
    this.sit = 0,
    this.wingRot = 0,
    this.headRot = 0,
    this.headDx = 0,
    this.headDy = 0,
    this.upperBeak = 0,
    this.lowerBeak = 0,
    this.mouth = 0,
    this.lid = 1,
    this.wide = 0,
    this.happy = 0,
    this.lookX = 0,
    this.lookY = 0,
  });

  static double _l(double a, double b, double t) => a + (b - a) * t;

  static CrowPose lerp(CrowPose a, CrowPose b, double t) {
    if (t <= 0) return a;
    if (t >= 1) return b;
    return CrowPose(
      bodyDx: _l(a.bodyDx, b.bodyDx, t),
      bodyDy: _l(a.bodyDy, b.bodyDy, t),
      bodyRot: _l(a.bodyRot, b.bodyRot, t),
      squash: _l(a.squash, b.squash, t),
      legFRot: _l(a.legFRot, b.legFRot, t),
      legBRot: _l(a.legBRot, b.legBRot, t),
      legFLift: _l(a.legFLift, b.legFLift, t),
      legBLift: _l(a.legBLift, b.legBLift, t),
      tuck: _l(a.tuck, b.tuck, t),
      sit: _l(a.sit, b.sit, t),
      wingRot: _l(a.wingRot, b.wingRot, t),
      headRot: _l(a.headRot, b.headRot, t),
      headDx: _l(a.headDx, b.headDx, t),
      headDy: _l(a.headDy, b.headDy, t),
      upperBeak: _l(a.upperBeak, b.upperBeak, t),
      lowerBeak: _l(a.lowerBeak, b.lowerBeak, t),
      mouth: _l(a.mouth, b.mouth, t),
      lid: _l(a.lid, b.lid, t),
      wide: _l(a.wide, b.wide, t),
      happy: _l(a.happy, b.happy, t),
      lookX: _l(a.lookX, b.lookX, t),
      lookY: _l(a.lookY, b.lookY, t),
    );
  }

  CrowPose copyWith({
    double? bodyDx,
    double? bodyDy,
    double? bodyRot,
    double? squash,
    double? legFRot,
    double? legBRot,
    double? legFLift,
    double? legBLift,
    double? tuck,
    double? sit,
    double? wingRot,
    double? headRot,
    double? headDx,
    double? headDy,
    double? upperBeak,
    double? lowerBeak,
    double? mouth,
    double? lid,
    double? wide,
    double? happy,
    double? lookX,
    double? lookY,
  }) =>
      CrowPose(
        bodyDx: bodyDx ?? this.bodyDx,
        bodyDy: bodyDy ?? this.bodyDy,
        bodyRot: bodyRot ?? this.bodyRot,
        squash: squash ?? this.squash,
        legFRot: legFRot ?? this.legFRot,
        legBRot: legBRot ?? this.legBRot,
        legFLift: legFLift ?? this.legFLift,
        legBLift: legBLift ?? this.legBLift,
        tuck: tuck ?? this.tuck,
        sit: sit ?? this.sit,
        wingRot: wingRot ?? this.wingRot,
        headRot: headRot ?? this.headRot,
        headDx: headDx ?? this.headDx,
        headDy: headDy ?? this.headDy,
        upperBeak: upperBeak ?? this.upperBeak,
        lowerBeak: lowerBeak ?? this.lowerBeak,
        mouth: mouth ?? this.mouth,
        lid: lid ?? this.lid,
        wide: wide ?? this.wide,
        happy: happy ?? this.happy,
        lookX: lookX ?? this.lookX,
        lookY: lookY ?? this.lookY,
      );
}

// ------------------------------------------------------------------ ACCESORIOS

/// Dónde se dibuja cada accesorio.
enum AccessorySlot { head, neckUnder, neckOver }

class CrowAccessory {
  final String id;
  final String name;
  final AccessorySlot slot;

  /// Precio en brillos para desbloquearlo en el nido (0 = gratis).
  final int price;
  final IconData icon;
  const CrowAccessory(this.id, this.name, this.slot, this.price, this.icon);
}

/// Catálogo de accesorios. Cada uno es un SVG en assets/crow/acc/ dibujado en
/// el mismo lienzo 600x600 que el cuervo, así que encajan sin ajustes.
const List<CrowAccessory> kAccessories = [
  CrowAccessory('none', 'Ninguno', AccessorySlot.head, 0, Icons.block),
  CrowAccessory('bowtie', 'Pajarita', AccessorySlot.neckOver, 0,
      Icons.checkroom_outlined),
  CrowAccessory(
      'cap', 'Gorra', AccessorySlot.head, 0, Icons.sports_baseball_outlined),
  CrowAccessory(
      'flower', 'Flor', AccessorySlot.head, 5, Icons.local_florist_outlined),
  CrowAccessory(
      'glasses', 'Gafas', AccessorySlot.head, 8, Icons.visibility_outlined),
  CrowAccessory('scarf', 'Bufanda', AccessorySlot.neckUnder, 10,
      Icons.ac_unit_outlined),
  CrowAccessory(
      'beanie', 'Gorro de lana', AccessorySlot.head, 12, Icons.cloud_outlined),
  CrowAccessory('headphones', 'Auriculares', AccessorySlot.head, 15,
      Icons.headphones_outlined),
  CrowAccessory('sunglasses', 'Gafas de sol', AccessorySlot.head, 18,
      Icons.wb_sunny_outlined),
  CrowAccessory(
      'party', 'Gorro de fiesta', AccessorySlot.head, 20, Icons.celebration),
  CrowAccessory(
      'hat', 'Sombrero de copa', AccessorySlot.head, 25, Icons.theater_comedy),
  CrowAccessory(
      'crown', 'Corona', AccessorySlot.head, 40, Icons.workspace_premium),
];

CrowAccessory accessoryById(String id) => kAccessories.firstWhere(
      (a) => a.id == id,
      orElse: () => kAccessories.first,
    );

// ----------------------------------------------------------------- ARTE (SVG)

/// Las piezas SVG ya decodificadas a [ui.Picture]. Se cargan una sola vez por
/// tema (claro/oscuro) y luego se pintan directamente en el lienzo, sin
/// reconstruir widgets en cada fotograma.
class CrowArt {
  static const _parts = [
    'body',
    'head',
    'wing',
    'leg_front',
    'leg_back',
    'beak_upper',
    'beak_lower',
    'mouth',
  ];
  static const _accParts = [
    'hat',
    'cap',
    'beanie',
    'party',
    'crown',
    'flower',
    'glasses',
    'sunglasses',
    'headphones',
    'scarf',
    'scarf_tail',
    'bowtie',
  ];

  static final Map<bool, Future<CrowArt>> _cache = {};
  static final Map<bool, CrowArt> _ready = {};

  final Map<String, ui.Picture> parts;
  final Map<String, ui.Picture> acc;
  final ui.Picture? globe;
  final bool dark;

  CrowArt._(this.parts, this.acc, this.globe, this.dark);

  /// Devuelve el arte si ya está cargado (para pintar sin esperar).
  static CrowArt? peek(bool dark) => _ready[dark];

  static Future<CrowArt> load(bool dark) =>
      _cache[dark] ??= _load(dark).then((a) => _ready[dark] = a);

  /// Colores del modo oscuro: la tinta pasa a clara y el papel a negro. Así no
  /// hace falta invertir la escena entera con un filtro (muy caro de pintar).
  static String _recolor(String svg) => svg
      .replaceAll('#141414', '@INK@')
      .replaceAll('#ffffff', '#000000')
      .replaceAll('#fff"', '#000000"')
      .replaceAll('@INK@', '#ececec');

  static Future<ui.Picture?> _pic(String asset, bool dark) async {
    try {
      var s = await rootBundle.loadString(asset);
      if (dark) s = _recolor(s);
      final info = await vg.loadPicture(SvgStringLoader(s), null);
      return info.picture;
    } catch (e) {
      debugPrint('CrowArt: no se pudo cargar $asset: $e');
      return null;
    }
  }

  static Future<CrowArt> _load(bool dark) async {
    final parts = <String, ui.Picture>{};
    final acc = <String, ui.Picture>{};
    for (final p in _parts) {
      final pic = await _pic('assets/crow/$p.svg', dark);
      if (pic != null) parts[p] = pic;
    }
    for (final p in _accParts) {
      final pic = await _pic('assets/crow/acc/$p.svg', dark);
      if (pic != null) acc[p] = pic;
    }
    final globe = await _pic('assets/world/globe.svg', dark);
    return CrowArt._(parts, acc, globe, dark);
  }
}

// ------------------------------------------------------------------- PINTOR

/// Dibuja el cuervo completo en un único [CustomPainter].
class CrowPainter extends CustomPainter {
  final CrowArt art;
  final CrowPose pose;
  final String accessory;

  /// Segundos de animación (para que la bufanda ondee, etc.).
  final double time;
  final Color ink;
  final Color paper;

  CrowPainter({
    required this.art,
    required this.pose,
    required this.accessory,
    required this.time,
    required this.ink,
    required this.paper,
  });

  // Puntos de giro (en coordenadas del SVG 600x600)
  static const _hipBack = Offset(350, 420);
  static const _hipFront = Offset(285, 420);
  static const _shoulder = Offset(255, 265);
  static const _neck = Offset(255, 262);
  static const _lowerBeakPivot = Offset(135, 245);
  static const _upperBeakPivot = Offset(135, 215);
  static const _bodyPivot = Offset(300, 480);
  static const _squashPivot = Offset(300, 440);
  static const _scarfPivot = Offset(290, 312);

  void _rotateAround(Canvas c, Offset p, double a) {
    if (a == 0) return;
    c.translate(p.dx, p.dy);
    c.rotate(a);
    c.translate(-p.dx, -p.dy);
  }

  void _draw(Canvas c, String name) {
    final p = art.parts[name];
    if (p != null) c.drawPicture(p);
  }

  void _drawAcc(Canvas c, String name) {
    final p = art.acc[name];
    if (p != null) c.drawPicture(p);
  }

  void _leg(Canvas c, String name, Offset hip, double rot, double lift) {
    c.save();
    // Al sentarse, el cuerpo baja y las patas suben lo mismo: los pies
    // se quedan en el suelo.
    c.translate(0, -lift - pose.sit * 105);
    if (pose.tuck > 0) {
      // Patas recogidas: más cortas y pegadas al cuerpo.
      c.translate(hip.dx, hip.dy);
      c.scale(1, 1 - pose.tuck * 0.45);
      c.translate(-hip.dx, -hip.dy);
    }
    _rotateAround(c, hip, rot * (1 - pose.tuck));
    _draw(c, name);
    c.restore();
  }

  void _eye(Canvas c) {
    // Ojo abierto (elipse) que se agranda con "wide" y se cierra con "lid".
    const center = Offset(190.5, 200);
    final rx = 30 + 10 * pose.wide;
    final ry = 35 + 9 * pose.wide;
    final lid = pose.lid.clamp(0.0, 1.0);
    final happy = pose.happy.clamp(0.0, 1.0);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = paper;

    final openWeight = (lid * (1 - happy)).clamp(0.0, 1.0);
    if (lid > 0.18 && happy < 0.5) {
      // Elipse: el párpado la aplasta hacia una línea.
      final h = ry * 2 * math.max(lid, 0.12);
      final rect = Rect.fromCenter(
          center: Offset(center.dx, center.dy + (1 - lid) * 8),
          width: rx * 2,
          height: h);
      c.drawOval(rect, stroke..strokeWidth = 10);
      // Pupila
      if (lid > 0.45) {
        final pr = 5.5 + 2.5 * pose.wide;
        final base = Offset(center.dx - 8 + 8 * pose.wide,
            center.dy - 10 + 14 * pose.wide);
        final look = Offset(pose.lookX.clamp(-1.0, 1.0) * rx * 0.45,
            pose.lookY.clamp(-1.0, 1.0) * ry * 0.4 * lid);
        c.drawCircle(
            base + look,
            pr,
            Paint()
              ..color = paper.withValues(alpha: openWeight.clamp(0.0, 1.0)));
      }
    } else if (happy >= 0.5) {
      // Ojo feliz (arco hacia arriba, como ^)
      final path = Path()
        ..moveTo(160, 214)
        ..quadraticBezierTo(192, 176, 226, 208);
      c.drawPath(path, stroke..strokeWidth = 9);
    } else {
      // Ojo cerrado (arco hacia abajo)
      final path = Path()
        ..moveTo(158, 206)
        ..quadraticBezierTo(190, 230, 224, 204);
      c.drawPath(path, stroke..strokeWidth = 9);
    }
  }

  void _head(Canvas c) {
    c.save();
    c.translate(pose.headDx, pose.headDy);
    _rotateAround(c, _neck, pose.headRot);

    _draw(c, 'head');
    if (pose.mouth > 0.02) {
      final a = pose.mouth.clamp(0.0, 1.0);
      if (a >= 0.99) {
        _draw(c, 'mouth');
      } else {
        c.saveLayer(const Rect.fromLTWH(40, 215, 110, 95),
            Paint()..color = Color.fromRGBO(0, 0, 0, a));
        _draw(c, 'mouth');
        c.restore();
      }
    }
    c.save();
    _rotateAround(c, _lowerBeakPivot, pose.lowerBeak);
    _draw(c, 'beak_lower');
    c.restore();
    c.save();
    _rotateAround(c, _upperBeakPivot, pose.upperBeak);
    _draw(c, 'beak_upper');
    c.restore();
    _eye(c);

    final acc = accessoryById(accessory);
    if (acc.id != 'none' && acc.slot == AccessorySlot.head) {
      _drawAcc(c, acc.id);
    }
    c.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 600;
    canvas.save();
    canvas.scale(k);

    // Cuerpo completo
    canvas.translate(pose.bodyDx, pose.bodyDy + pose.sit * 105);
    _rotateAround(canvas, _bodyPivot, pose.bodyRot);

    final acc = accessoryById(accessory);

    // Pata trasera (detrás del cuerpo)
    _leg(canvas, 'leg_back', _hipBack, pose.legBRot, pose.legBLift);
    // Con las patas recogidas, la delantera también va detrás.
    if (pose.tuck > 0.5) {
      _leg(canvas, 'leg_front', _hipFront, pose.legFRot, pose.legFLift);
    }

    // Aplastar/estirar desde la cadera
    canvas.save();
    final s = pose.squash.clamp(-0.3, 0.3);
    canvas.translate(_squashPivot.dx, _squashPivot.dy);
    canvas.scale(1 + s * 0.6, 1 - s);
    canvas.translate(-_squashPivot.dx, -_squashPivot.dy);

    if (acc.id == 'scarf') {
      // La cola de la bufanda ondea con el tiempo, detrás del cuerpo.
      canvas.save();
      final wave = math.sin(time * 5.2) * 0.12 + math.sin(time * 8.3) * 0.05;
      _rotateAround(canvas, _scarfPivot, wave + pose.bodyRot * -2);
      _drawAcc(canvas, 'scarf_tail');
      canvas.restore();
    }

    _draw(canvas, 'body');
    canvas.restore(); // fin squash para patas

    if (pose.tuck <= 0.5) {
      _leg(canvas, 'leg_front', _hipFront, pose.legFRot, pose.legFLift);
    }

    canvas.save();
    canvas.translate(_squashPivot.dx, _squashPivot.dy);
    canvas.scale(1 + s * 0.6, 1 - s);
    canvas.translate(-_squashPivot.dx, -_squashPivot.dy);

    canvas.save();
    _rotateAround(canvas, _shoulder, pose.wingRot);
    _draw(canvas, 'wing');
    canvas.restore();

    if (acc.id == 'scarf') _drawAcc(canvas, 'scarf');

    _head(canvas);

    if (acc.slot == AccessorySlot.neckOver && acc.id != 'none') {
      _drawAcc(canvas, acc.id);
    }
    canvas.restore(); // squash

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CrowPainter old) =>
      old.pose != pose ||
      old.art != art ||
      old.accessory != accessory ||
      old.time != time ||
      old.ink != ink ||
      old.paper != paper;
}

/// Cuervo estático o animado desde fuera. Carga el arte la primera vez.
class CrowView extends StatefulWidget {
  final CrowPose pose;
  final double size;
  final String accessory;
  final double time;
  const CrowView({
    super.key,
    required this.pose,
    required this.size,
    this.accessory = 'none',
    this.time = 0,
  });

  @override
  State<CrowView> createState() => _CrowViewState();
}

class _CrowViewState extends State<CrowView> {
  CrowArt? _art;
  bool? _dark;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (dark != _dark) {
      _dark = dark;
      _art = CrowArt.peek(dark);
      if (_art == null) {
        CrowArt.load(dark).then((a) {
          if (mounted && _dark == dark) setState(() => _art = a);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final art = _art;
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: art == null
          ? null
          : CustomPaint(
              painter: CrowPainter(
                art: art,
                pose: widget.pose,
                accessory: widget.accessory,
                time: widget.time,
                ink: cs.onSurface,
                paper: cs.surface,
              ),
            ),
    );
  }
}
