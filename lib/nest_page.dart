import 'package:flutter/material.dart';

import 'crow/crow_view.dart';
import 'crow/crow_world.dart';
import 'store.dart';
import 'theme.dart';

/// El nido del cuervo: aquí se gastan los brillos ganados al despertar en
/// accesorios (la versión cuervo de la "granja" de Clucky).
class NestPage extends StatefulWidget {
  final AppStore store;
  const NestPage({super.key, required this.store});

  @override
  State<NestPage> createState() => _NestPageState();
}

class _NestPageState extends State<NestPage> {
  final _crowKey = GlobalKey<CrowWorldState>();

  Future<void> _onTap(CrowAccessory acc) async {
    final store = widget.store;
    final messenger = ScaffoldMessenger.of(context);
    final owned = store.ownedAccessories.contains(acc.id);
    if (!owned) {
      if (store.shinies < acc.price) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
              content: Text(
                  'Te faltan ${acc.price - store.shinies} brillos. Despierta a tiempo para ganar más.')));
        return;
      }
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('¿Comprar ${acc.name}?'),
          content: Text(
              'Cuesta ${acc.price} brillos. Te quedarán ${store.shinies - acc.price}.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Cancelar')),
            FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Comprar')),
          ],
        ),
      );
      if (ok != true) return;
    }
    final done = await store.buyOrEquip(acc.id, acc.price);
    if (!mounted || !done) return;
    if (acc.id != 'none') _crowKey.currentState?.celebrate();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final store = widget.store;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nido'),
        actions: [
          ListenableBuilder(
            listenable: store,
            builder: (_, __) => ShinyChip(value: store.shinies),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            CrowCard(
              padding: EdgeInsets.zero,
              child: SizedBox(
                height: 250,
                child: Stack(
                  children: [
                    const Positioned(
                      left: 0,
                      right: 0,
                      bottom: 6,
                      child: Center(child: _Nest()),
                    ),
                    Positioned.fill(
                      child: CrowWorld(
                        key: _crowKey,
                        accessory: store.accessory,
                        crowName: store.crowName,
                        showGlobe: false,
                        talk: false,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            CrowCard(
              child: Row(
                children: [
                  const Icon(Icons.auto_awesome, color: kAccentDark),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Ganas brillos al despertar: +1 por alarma, +1 por misión, '
                      '+1 si te levantas en menos de 1 min y +5 cada 7 días de racha.',
                      style: TextStyle(
                          fontSize: 13,
                          color: cs.onSurface.withValues(alpha: 0.7)),
                    ),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 20, 4, 10),
              child: Text('Accesorios',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            ),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.78,
              children: [
                for (final acc in kAccessories)
                  _AccessoryTile(
                    acc: acc,
                    owned: store.ownedAccessories.contains(acc.id),
                    equipped: store.accessory == acc.id,
                    onTap: () => _onTap(acc),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AccessoryTile extends StatelessWidget {
  final CrowAccessory acc;
  final bool owned;
  final bool equipped;
  final VoidCallback onTap;
  const _AccessoryTile({
    required this.acc,
    required this.owned,
    required this.equipped,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: equipped ? kAccent : cs.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            children: [
              Expanded(
                child: Opacity(
                  opacity: owned ? 1 : 0.45,
                  child: LayoutBuilder(
                    builder: (_, box) => ClipRect(
                      child: OverflowBox(
                        maxWidth: box.maxHeight * 1.5,
                        maxHeight: box.maxHeight * 1.5,
                        alignment: const Alignment(-0.9, -1.0),
                        // Vista previa: cuervo quieto con el accesorio.
                        child: CrowView(
                          pose: const CrowPose(),
                          size: box.maxHeight * 1.5,
                          accessory: acc.id,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Text(acc.name,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: equipped ? const Color(0xFF141414) : cs.onSurface)),
              const SizedBox(height: 2),
              if (equipped)
                const Text('Puesto',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF141414)))
              else if (owned)
                Text('Ponérselo',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface.withValues(alpha: 0.6)))
              else
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.lock_outline, size: 12),
                    const SizedBox(width: 2),
                    Text('${acc.price}',
                        style: const TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w900)),
                    const SizedBox(width: 2),
                    const Icon(Icons.auto_awesome,
                        size: 12, color: kAccentDark),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Nido sencillo dibujado a mano bajo el cuervo.
class _Nest extends StatelessWidget {
  const _Nest();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 190,
      height: 34,
      child: CustomPaint(painter: _NestPainter()),
    );
  }
}

class _NestPainter extends CustomPainter {
  const _NestPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.drawOval(r, Paint()..color = const Color(0xFF8B5E34));
    final twig = Paint()
      ..color = const Color(0xFF5E3B1C)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 9; i++) {
      final x = size.width * (0.08 + i * 0.105);
      canvas.drawLine(Offset(x, size.height * 0.25),
          Offset(x + 18, size.height * 0.75), twig);
    }
    canvas.drawOval(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xFF141414));
  }

  @override
  bool shouldRepaint(covariant _NestPainter oldDelegate) => false;
}
