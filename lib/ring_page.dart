import 'dart:async';
import 'package:flutter/material.dart';
import 'crow_ring.dart';
import 'mission_page.dart';
import 'store.dart';

class RingPage extends StatefulWidget {
  final int alarmId;
  final AppStore store;
  const RingPage({super.key, required this.alarmId, required this.store});

  @override
  State<RingPage> createState() => _RingPageState();
}

class _RingPageState extends State<RingPage> {
  late Timer _t;
  DateTime _now = DateTime.now();

  String get _mission =>
      widget.store.alarms
          .where((x) => x.id == widget.alarmId)
          .firstOrNull
          ?.mission ??
      'none';

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1),
        (_) => mounted ? setState(() => _now = DateTime.now()) : null);
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  Future<void> _stop() async {
    if (_mission != 'none') {
      final ok = await Navigator.push<bool>(context,
          MaterialPageRoute(builder: (_) => MissionPage(mission: _mission)));
      if (ok != true) return;
    }
    await widget.store.onStopped(widget.alarmId);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hasMission = _mission != 'none';
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              const Spacer(),
              Text('¡Despierta!',
                  style: TextStyle(
                      fontSize: 18,
                      color: cs.onSurface.withValues(alpha: 0.6))),
              FittedBox(
                child: Text(
                  fmtTime(_now.hour, _now.minute, widget.store.use24h),
                  style: TextStyle(
                    fontSize: 120,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -4,
                    color: cs.onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                child: Row(
                  children: [
                    // Posponer solo si no hay misión: "el snooze se gana"
                    if (!hasMission) ...[
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 16)),
                          onPressed: () async {
                            await widget.store.snooze(widget.alarmId);
                            if (context.mounted) Navigator.pop(context);
                          },
                          child: const Text('Posponer 5 min'),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16)),
                        onPressed: _stop,
                        child: Text(hasMission
                            ? 'Empezar misión: ${missionNames[_mission]}'
                            : 'Detener'),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                decoration: BoxDecoration(
                    border: Border.all(color: cs.onSurface, width: 2),
                    borderRadius: BorderRadius.circular(20)),
                child: const Text('¡CRAAA!',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
              ),
              const Expanded(flex: 4, child: CrowRing(speed: 2.5)),
            ],
          ),
        ),
      ),
    );
  }
}
