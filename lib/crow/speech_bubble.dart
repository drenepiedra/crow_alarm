import 'package:flutter/material.dart';

/// Globo de pensamiento con borde "a mano" (doble trazo) que aparece con rebote.
class SpeechBubble extends StatelessWidget {
  final String text;
  final bool loud; // true = grito (más grande y en negrita)
  const SpeechBubble({super.key, required this.text, this.loud = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return TweenAnimationBuilder<double>(
      key: ValueKey(text),
      tween: Tween(begin: 0.5, end: 1),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutBack,
      builder: (_, v, child) => Opacity(
        opacity: v.clamp(0.0, 1.0),
        child: Transform.scale(
            scale: v, alignment: Alignment.bottomLeft, child: child),
      ),
      child: CustomPaint(
        painter: _BubblePainter(fill: cs.surface, stroke: cs.onSurface),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 10 + _BubblePainter.tail),
          child: Text(
            text,
            style: TextStyle(
              // Opcional: añade la fuente "Caveat" (ver PASOS.md). Si no está, usa la normal.
              fontFamily: 'Caveat',
              fontSize: loud ? 28 : 21,
              fontWeight: loud ? FontWeight.w900 : FontWeight.w600,
              color: cs.onSurface,
              height: 1.1,
            ),
          ),
        ),
      ),
    );
  }
}

class _BubblePainter extends CustomPainter {
  static const double tail = 14;
  final Color fill, stroke;
  _BubblePainter({required this.fill, required this.stroke});

  @override
  void paint(Canvas canvas, Size size) {
    final body = RRect.fromRectAndRadius(
        Rect.fromLTWH(2, 2, size.width - 4, size.height - tail - 4),
        const Radius.circular(18));
    final tailPath = Path()
      ..moveTo(22, size.height - tail - 3)
      ..lineTo(26, size.height - 2)
      ..lineTo(44, size.height - tail - 3)
      ..close();
    final shape = Path.combine(
        PathOperation.union, Path()..addRRect(body), tailPath);

    canvas.drawPath(shape, Paint()..color = fill);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeJoin = StrokeJoin.round
      ..color = stroke;
    canvas.drawPath(shape, line);
    // segundo trazo ligeramente desplazado = efecto dibujado a mano
    canvas.save();
    canvas.translate(1.4, 1.0);
    canvas.drawPath(
        shape, line..color = stroke.withValues(alpha: 0.45)..strokeWidth = 1.6);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BubblePainter old) =>
      old.fill != fill || old.stroke != stroke;
}
