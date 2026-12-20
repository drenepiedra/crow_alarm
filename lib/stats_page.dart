import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'store.dart';
import 'theme.dart';

class StatsPage extends StatefulWidget {
  final AppStore store;
  const StatsPage({super.key, required this.store});

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final store = widget.store;
    return Scaffold(
      appBar: AppBar(title: const Text('Progreso')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final achievements = store.achievements;
          final unlocked = achievements.where((a) => a.unlocked).length;
          final report = store.weeklyReport();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              _ReportCard(report: report, crowName: store.crowName),
              const SizedBox(height: 12),
              Row(
                children: [
                  _StatCard(
                    icon: Icons.local_fire_department,
                    value: '${store.streak}',
                    label: store.streak == 1 ? 'día de racha' : 'días de racha',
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
                    icon: Icons.flag_outlined,
                    value: '${store.totalMissions}',
                    label: 'misiones superadas',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _StatCard(
                    icon: Icons.auto_awesome,
                    value: '${store.shinies}',
                    label: 'brillos',
                  ),
                  const SizedBox(width: 12),
                  _StatCard(
                    icon: Icons.ac_unit,
                    value: '${store.freezes}',
                    label: 'protecciones',
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const _Title('Tiempo hasta levantarte'),
              CrowCard(child: _SecondsChart(store: store)),
              const SizedBox(height: 20),
              _Title('Calendario de misiones',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.chevron_left),
                        onPressed: () => setState(() =>
                            _month = DateTime(_month.year, _month.month - 1)),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.chevron_right),
                        onPressed: () => setState(() =>
                            _month = DateTime(_month.year, _month.month + 1)),
                      ),
                    ],
                  )),
              CrowCard(child: _MonthCalendar(store: store, month: _month)),
              const SizedBox(height: 20),
              _Title('Logros',
                  trailing: Text('$unlocked/${achievements.length}',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: cs.onSurface.withValues(alpha: 0.5)))),
              for (final a in achievements)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: CrowCard(
                    padding: EdgeInsets.zero,
                    color: a.unlocked ? null : Colors.transparent,
                    child: ListTile(
                      leading: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: a.unlocked
                              ? kAccent
                              : cs.onSurface.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          a.icon,
                          color: a.unlocked
                              ? const Color(0xFF141414)
                              : cs.onSurface.withValues(alpha: 0.3),
                        ),
                      ),
                      title: Text(a.title,
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: cs.onSurface
                                  .withValues(alpha: a.unlocked ? 1 : 0.5))),
                      subtitle: Text(a.description),
                      trailing: Icon(
                        a.unlocked ? Icons.check_circle : Icons.lock_outline,
                        color: a.unlocked
                            ? kAccentDark
                            : cs.onSurface.withValues(alpha: 0.25),
                      ),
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

class _Title extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const _Title(this.text, {this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 0, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(text,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// "Informe del cuervo": nota semanal con comentario.
class _ReportCard extends StatelessWidget {
  final WeeklyReport report;
  final String crowName;
  const _ReportCard({required this.report, required this.crowName});

  @override
  Widget build(BuildContext context) {
    final avg = report.avgSeconds;
    final avgText = report.wakes == 0
        ? '–'
        : (avg < 60 ? '$avg s' : '${avg ~/ 60} min ${avg % 60} s');
    return CrowCard(
      color: kAccent,
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Color(0xFF141414)),
        child: Row(
          children: [
            Container(
              width: 72,
              height: 72,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFF141414), width: 3),
              ),
              child: Text(report.grade,
                  style: const TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF141414))),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Informe de $crowName · esta semana',
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(report.comment,
                      style: const TextStyle(
                          fontFamily: kHandFont,
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                          height: 1.05)),
                  const SizedBox(height: 6),
                  Text(
                      '${report.daysUp} días arriba · ${report.missions} misiones · media $avgText',
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Barras de los últimos 7 días: segundos que tardaste en apagar la alarma.
class _SecondsChart extends StatelessWidget {
  final AppStore store;
  const _SecondsChart({required this.store});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final days = [
      for (var i = 6; i >= 0; i--)
        DateTime(now.year, now.month, now.day - i),
    ];
    final values = days.map(store.secondsOn).toList();
    final maxV = values.whereType<int>().fold<int>(60, math.max);
    return SizedBox(
      height: 150,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < days.length; i++)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    values[i] == null
                        ? ''
                        : (values[i]! < 60
                            ? '${values[i]}s'
                            : '${values[i]! ~/ 60}m'),
                    style: const TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: 22,
                    height: values[i] == null
                        ? 4.0
                        : math.max(8.0, 96.0 * values[i]! / maxV),
                    decoration: BoxDecoration(
                      color: values[i] == null
                          ? cs.onSurface.withValues(alpha: 0.1)
                          : kAccent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(dayLetters[days[i].weekday - 1],
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: cs.onSurface.withValues(
                              alpha: i == days.length - 1 ? 1 : 0.5))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

const _monthLong = [
  'Enero',
  'Febrero',
  'Marzo',
  'Abril',
  'Mayo',
  'Junio',
  'Julio',
  'Agosto',
  'Septiembre',
  'Octubre',
  'Noviembre',
  'Diciembre',
];

/// Calendario del mes: días despierto (ámbar) y misiones superadas.
class _MonthCalendar extends StatelessWidget {
  final AppStore store;
  final DateTime month;
  const _MonthCalendar({required this.store, required this.month});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final first = DateTime(month.year, month.month, 1);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final offset = first.weekday - 1;
    final cells = offset + daysInMonth;
    final rows = (cells / 7).ceil();
    final today = DateTime.now();
    return Column(
      children: [
        Text('${_monthLong[month.month - 1]} ${month.year}',
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final l in dayLetters)
              Expanded(
                child: Center(
                  child: Text(l,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: cs.onSurface.withValues(alpha: 0.5))),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        for (var r = 0; r < rows; r++)
          Row(
            children: [
              for (var c = 0; c < 7; c++)
                Expanded(
                  child: Builder(builder: (_) {
                    final n = r * 7 + c - offset + 1;
                    if (n < 1 || n > daysInMonth) {
                      return const SizedBox(height: 40);
                    }
                    final d = DateTime(month.year, month.month, n);
                    final up = store.wasUp(d);
                    final missions = store.missionsOn(d);
                    final isToday = d.year == today.year &&
                        d.month == today.month &&
                        d.day == today.day;
                    return SizedBox(
                      height: 40,
                      child: Center(
                        child: Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: up ? kAccent : Colors.transparent,
                            border: isToday
                                ? Border.all(color: cs.onSurface, width: 2)
                                : null,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text('$n',
                                  style: TextStyle(
                                      fontSize: 13,
                                      height: 1,
                                      fontWeight: FontWeight.w800,
                                      color: up
                                          ? const Color(0xFF141414)
                                          : cs.onSurface.withValues(
                                              alpha: 0.7))),
                              if (missions > 0)
                                Text('•' * math.min(missions, 3),
                                    style: const TextStyle(
                                        fontSize: 9,
                                        height: 1,
                                        color: Color(0xFF141414))),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ),
            ],
          ),
      ],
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
      child: CrowCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 22, color: kAccentDark),
            const SizedBox(height: 8),
            Text(value,
                style:
                    const TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
            Text(label,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: cs.onSurface.withValues(alpha: 0.55))),
          ],
        ),
      ),
    );
  }
}
