import 'dart:async';
import 'package:flutter/material.dart';
import 'alarms_page.dart';
import 'crow_ring.dart';
import 'permissions.dart';
import 'settings_page.dart';
import 'store.dart';

class HomePage extends StatefulWidget {
  final AppStore store;
  const HomePage({super.key, required this.store});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Timer _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      if (!await AlarmPermissions.canScheduleExactAlarms() && mounted) {
        messenger.showSnackBar(const SnackBar(
          content: Text(
              'Activa "Alarmas y recordatorios" para que suene a la hora exacta'),
          action: SnackBarAction(
            label: 'Activar',
            onPressed: AlarmPermissions.requestExactAlarms,
          ),
        ));
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  String _nextText() {
    final a = widget.store.nextAlarm;
    if (a == null) return 'Sin alarmas';
    final diff = a.nextTime().difference(_now);
    final h = diff.inHours;
    final m = diff.inMinutes % 60;
    final when = h > 0 ? 'en $h h $m min' : 'en ${m + 1} min';
    return '${fmtTime(a.hour, a.minute, widget.store.use24h)} · $when';
  }

  Widget _weekRow(ColorScheme cs) {
    final monday = _now.subtract(Duration(days: _now.weekday - 1));
    final streak = widget.store.streak;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (int i = 0; i < 7; i++)
              Builder(builder: (_) {
                final d = monday.add(Duration(days: i));
                final up = widget.store.wasUp(d);
                final today = d.day == _now.day && d.month == _now.month;
                return Container(
                  width: 38,
                  height: 38,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: up ? cs.onSurface : Colors.transparent,
                    border: Border.all(
                        color: cs.onSurface.withValues(alpha: today ? 1 : 0.2),
                        width: today ? 2 : 1.5),
                  ),
                  child: Text(dayLetters[i],
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: up
                              ? cs.surface
                              : cs.onSurface
                                  .withValues(alpha: today ? 1 : 0.4))),
                );
              }),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.local_fire_department_outlined,
                size: 20, color: cs.onSurface.withValues(alpha: 0.6)),
            const SizedBox(width: 4),
            Text(
                streak == 0
                    ? 'Despierta hoy para empezar tu racha'
                    : 'Racha: $streak ${streak == 1 ? 'día' : 'días'}',
                style: TextStyle(
                    fontSize: 14, color: cs.onSurface.withValues(alpha: 0.6))),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final time = fmtTime(_now.hour, _now.minute, widget.store.use24h);
        return Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.alarm, size: 28),
                        onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) =>
                                    AlarmsPage(store: widget.store))),
                      ),
                      IconButton(
                        icon: const Icon(Icons.settings_outlined, size: 28),
                        onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) =>
                                    SettingsPage(store: widget.store))),
                      ),
                    ],
                  ),
                ),
                const Spacer(flex: 2),
                FittedBox(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      time,
                      style: TextStyle(
                        fontSize: 120,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -4,
                        color: cs.onSurface,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(_nextText(),
                    style: TextStyle(
                        fontSize: 15,
                        color: cs.onSurface.withValues(alpha: 0.55))),
                const SizedBox(height: 28),
                _weekRow(cs),
                const Spacer(flex: 1),
                const Expanded(flex: 6, child: CrowRing()),
              ],
            ),
          ),
        );
      },
    );
  }
}
