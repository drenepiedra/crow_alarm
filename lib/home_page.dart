import 'dart:async';
import 'package:flutter/material.dart';
import 'alarms_page.dart';
import 'crow/crow_world.dart';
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
      if (!mounted) return;
      final now = DateTime.now();
      final dayChanged =
          now.day != _now.day || now.month != _now.month || now.year != _now.year;
      setState(() => _now = now);
      if (dayChanged) widget.store.refreshDaily();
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
    final at = widget.store.effectiveNextTime(a);
    final diff = at.difference(_now);
    final h = diff.inHours;
    final m = diff.inMinutes % 60;
    final when = h > 0 ? 'en $h h $m min' : 'en ${m + 1} min';
    return '${fmtTime(at.hour, at.minute, widget.store.use24h)} · $when';
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            tooltip: 'Alarmas',
            icon: const Icon(Icons.alarm, size: 28),
            onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => AlarmsPage(store: widget.store))),
          ),
          IconButton(
            tooltip: 'Ajustes',
            icon: const Icon(Icons.settings_outlined, size: 28),
            onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => SettingsPage(store: widget.store))),
          ),
        ],
      ),
    );
  }

  Widget _clockBlock(ColorScheme cs, {double fontSize = 112}) {
    final time = fmtTime(_now.hour, _now.minute, widget.store.use24h);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          label: 'Hora actual $time',
          child: FittedBox(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                time,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -4,
                  color: cs.onSurface,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(_nextText(),
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 14,
                color: cs.onSurface.withValues(alpha: 0.55))),
        const SizedBox(height: 12),
        _weekRow(cs),
      ],
    );
  }

  Widget _weekRow(ColorScheme cs) {
    final monday = DateTime(_now.year, _now.month, _now.day - (_now.weekday - 1));
    final streak = widget.store.streak;
    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (int i = 0; i < 7; i++)
              Builder(builder: (_) {
                final d = DateTime(monday.year, monday.month, monday.day + i);
                final up = widget.store.wasUp(d);
                final today = d.day == _now.day && d.month == _now.month;
                return Semantics(
                  label:
                      '${dayLetters[i]} ${up ? 'despierto' : 'sin despertar'}',
                  child: Container(
                    width: 38,
                    height: 38,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: up ? cs.onSurface : Colors.transparent,
                      border: Border.all(
                          color: cs.onSurface
                              .withValues(alpha: today ? 1 : 0.2),
                          width: today ? 2 : 1.5),
                    ),
                    child: Text(dayLetters[i],
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: up
                                ? cs.surface
                                : cs.onSurface.withValues(
                                    alpha: today ? 1 : 0.4))),
                  ),
                );
              }),
          ],
          ),
        ),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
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
                      fontSize: 14,
                      color: cs.onSurface.withValues(alpha: 0.6))),
            ],
          ),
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
        return Scaffold(
          body: SafeArea(
            child: LayoutBuilder(builder: (context, box) {
              final wide = box.maxWidth >= 700;
              final world = CrowWorld(
                accessory: widget.store.accessory,
                crowName: widget.store.crowName,
              );
              if (wide) {
                return Column(
                  children: [
                    _topBar(),
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            flex: 5,
                            child: Column(
                              children: [
                                const Spacer(),
                                _clockBlock(cs, fontSize: 132),
                                const Spacer(flex: 2),
                              ],
                            ),
                          ),
                          Expanded(flex: 6, child: world),
                        ],
                      ),
                    ),
                  ],
                );
              }
              return Column(
                children: [
                  _topBar(),
                  const SizedBox(height: 2),
                  _clockBlock(cs),
                  const SizedBox(height: 8),
                  Expanded(flex: 9, child: world),
                ],
              );
            }),
          ),
        );
      },
    );
  }
}
