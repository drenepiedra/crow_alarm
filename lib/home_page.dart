import 'dart:async';
import 'package:flutter/material.dart';
import 'crow/crow_world.dart';
import 'permissions.dart';
import 'shell.dart';
import 'store.dart';
import 'theme.dart';

const _weekdayNames = [
  'lunes',
  'martes',
  'miércoles',
  'jueves',
  'viernes',
  'sábado',
  'domingo',
];
const _monthNames = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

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
      final dayChanged = now.day != _now.day ||
          now.month != _now.month ||
          now.year != _now.year;
      // Solo se reconstruye cuando cambia el minuto (el cuervo anima aparte).
      if (now.minute != _now.minute || dayChanged) {
        setState(() => _now = now);
      } else {
        _now = now;
      }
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

  String _countdown(DateTime at) {
    final diff = at.difference(DateTime.now());
    final h = diff.inHours;
    final m = diff.inMinutes % 60;
    if (h >= 24) return 'en ${diff.inDays} d ${h % 24} h';
    return h > 0 ? 'en $h h $m min' : 'en ${m + 1} min';
  }

  Widget _header(ColorScheme cs) {
    final s = widget.store;
    final date =
        '${_weekdayNames[_now.weekday - 1]} ${_now.day} ${_monthNames[_now.month - 1]}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 16, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              date[0].toUpperCase() + date.substring(1),
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: cs.onSurface.withValues(alpha: 0.6)),
            ),
          ),
          ShinyChip(
            value: s.shinies,
            onTap: () => MainShell.goTo(context, 2),
          ),
        ],
      ),
    );
  }

  Widget _clock(ColorScheme cs, double fontSize) {
    final time = fmtTime(_now.hour, _now.minute, widget.store.use24h);
    return Semantics(
      label: 'Hora actual $time',
      child: FittedBox(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            time,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w900,
              letterSpacing: -3,
              height: 1.0,
              color: cs.onSurface,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }

  Widget _nextCard(ColorScheme cs) {
    final s = widget.store;
    final a = s.nextAlarm;
    if (a == null) {
      return CrowCard(
        onTap: () => MainShell.goTo(context, 1),
        child: Row(
          children: [
            Icon(Icons.alarm_add_outlined, color: cs.onSurface),
            const SizedBox(width: 12),
            const Expanded(
              child: Text('Sin alarmas. Toca para crear una',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      );
    }
    final at = s.effectiveNextTime(a);
    return CrowCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      onTap: () => MainShell.goTo(context, 1),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
                color: kAccent, borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.alarm, color: Color(0xFF141414)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Próxima alarma',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface.withValues(alpha: 0.55))),
                Text(
                    '${fmtTime(at.hour, at.minute, s.use24h)} · ${_countdown(at)}',
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w900)),
                if (a.missions.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Row(
                      children: [
                        for (final m in a.missions)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Icon(missionIcons[m],
                                size: 16,
                                color: cs.onSurface.withValues(alpha: 0.6)),
                          ),
                        if (a.loud)
                          Icon(Icons.campaign_outlined,
                              size: 16,
                              color: cs.onSurface.withValues(alpha: 0.6)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          TextButton(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              await s.testIn10s();
              messenger.showSnackBar(const SnackBar(
                  content: Text('Prueba: sonará en 10 segundos')));
            },
            child: const Text('Probar',
                style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  Widget _weekCard(ColorScheme cs) {
    final monday =
        DateTime(_now.year, _now.month, _now.day - (_now.weekday - 1));
    final streak = widget.store.streak;
    return CrowCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      onTap: () => MainShell.goTo(context, 3),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                for (int i = 0; i < 7; i++)
                  Builder(builder: (_) {
                    final d =
                        DateTime(monday.year, monday.month, monday.day + i);
                    final up = widget.store.wasUp(d);
                    final today = d.day == _now.day && d.month == _now.month;
                    return Semantics(
                      label:
                          '${dayLetters[i]} ${up ? 'despierto' : 'sin despertar'}',
                      child: Container(
                        width: 36,
                        height: 36,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: up ? kAccent : Colors.transparent,
                          border: Border.all(
                              color: up
                                  ? kAccent
                                  : cs.onSurface
                                      .withValues(alpha: today ? 1 : 0.2),
                              width: today ? 2.5 : 1.5),
                        ),
                        child: up
                            ? const Icon(Icons.check_rounded,
                                size: 20, color: Color(0xFF141414))
                            : Text(dayLetters[i],
                                style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: cs.onSurface.withValues(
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
              children: [
                Icon(Icons.local_fire_department,
                    size: 20,
                    color: streak > 0
                        ? kAccentDark
                        : cs.onSurface.withValues(alpha: 0.5)),
                const SizedBox(width: 4),
                Text(
                    streak == 0
                        ? 'Despierta hoy para empezar tu racha'
                        : 'Racha: $streak ${streak == 1 ? 'día' : 'días'}',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface.withValues(alpha: 0.7))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final world = CrowWorld(
          accessory: widget.store.accessory,
          crowName: widget.store.crowName,
          sleepAtNight: true,
        );
        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: LayoutBuilder(builder: (context, box) {
              final wide = box.maxWidth >= 700;
              final info = Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _clock(cs, wide ? 132 : 100),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: _nextCard(cs),
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: _weekCard(cs),
                  ),
                ],
              );
              if (wide) {
                return Column(
                  children: [
                    _header(cs),
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            flex: 5,
                            child: Center(
                                child: SingleChildScrollView(child: info)),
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
                  _header(cs),
                  info,
                  const SizedBox(height: 4),
                  Expanded(child: world),
                ],
              );
            }),
          ),
        );
      },
    );
  }
}
