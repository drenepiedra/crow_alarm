import 'package:flutter/material.dart';
import 'store.dart';

class StatsPage extends StatelessWidget {
  final AppStore store;
  const StatsPage({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Logros y estadísticas')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final achievements = store.achievements;
          final unlocked = achievements.where((a) => a.unlocked).length;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  _StatCard(
                    icon: Icons.local_fire_department,
                    value: '${store.streak}',
                    label: store.streak == 1 ? 'día actual' : 'días actuales',
                  ),
                  const SizedBox(width: 12),
                  _StatCard(
                    icon: Icons.military_tech,
                    value: '${store.bestStreak}',
                    label: 'mejor racha',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _StatCard(
                    icon: Icons.wb_sunny_outlined,
                    value: '${store.totalWakes}',
                    label: 'despertares',
                  ),
                  const SizedBox(width: 12),
                  _StatCard(
                    icon: Icons.ac_unit,
                    value: '${store.freezes}',
                    label: 'protecciones',
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Logros',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  Text('$unlocked/${achievements.length}',
                      style: TextStyle(
                          color: cs.onSurface.withValues(alpha: 0.5))),
                ],
              ),
              const SizedBox(height: 10),
              for (final a in achievements)
                Card(
                  elevation: 0,
                  color: a.unlocked
                      ? cs.onSurface.withValues(alpha: 0.06)
                      : Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                        color: cs.onSurface.withValues(
                            alpha: a.unlocked ? 0.4 : 0.12)),
                  ),
                  child: ListTile(
                    leading: Icon(
                      a.icon,
                      size: 30,
                      color: cs.onSurface.withValues(
                          alpha: a.unlocked ? 1 : 0.25),
                    ),
                    title: Text(a.title,
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: cs.onSurface.withValues(
                                alpha: a.unlocked ? 1 : 0.5))),
                    subtitle: Text(a.description),
                    trailing: Icon(
                      a.unlocked
                          ? Icons.check_circle
                          : Icons.lock_outline,
                      color: cs.onSurface.withValues(
                          alpha: a.unlocked ? 1 : 0.25),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(color: cs.onSurface.withValues(alpha: 0.2)),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 22),
            const SizedBox(height: 8),
            Text(value,
                style: const TextStyle(
                    fontSize: 32, fontWeight: FontWeight.w800)),
            Text(label,
                style: TextStyle(
                    fontSize: 12,
                    color: cs.onSurface.withValues(alpha: 0.55))),
          ],
        ),
      ),
    );
  }
}
