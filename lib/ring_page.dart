import 'dart:async';
import 'package:flutter/material.dart';
import 'crow/crow_world.dart';
import 'mission_page.dart';
import 'ring_bridge.dart';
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
  bool _leaving = false;

  CrowAlarm? get _alarm =>
      widget.store.alarms.where((x) => x.id == widget.alarmId).firstOrNull;

  String get _mission => _alarm?.mission ?? 'none';
  String get _label => _alarm?.label ?? '';

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1),
        (_) => mounted ? setState(() => _now = DateTime.now()) : null);
    RingBridge.setActive(true);
    RingBridge.channel.setMethodCallHandler((call) async {
      if (call.method == 'snoozeFromVolume') {
        await _snooze();
      }
      return null;
    });
  }

  @override
  void dispose() {
    _t.cancel();
    RingBridge.setActive(false);
    RingBridge.channel.setMethodCallHandler(null);
    super.dispose();
  }

  Future<void> _snooze() async {
    if (_leaving) return;
    _leaving = true;
    await widget.store.snooze(widget.alarmId);
    if (!mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  Future<void> _stop() async {
    if (_leaving) return;
    if (_mission != 'none') {
      final ok = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
              builder: (_) => MissionPage(
                    mission: _mission,
                    difficulty: widget.store.streak,
                    accessory: widget.store.accessory,
                    crowName: widget.store.crowName,
                  )));
      if (ok != true) return;
    }
    if (!mounted) return;
    _leaving = true;
    await widget.store.onStopped(widget.alarmId);
    if (!mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  Widget _info(ColorScheme cs) {
    final hasMission = _mission != 'none';
    final snooze = widget.store.snoozeMinutes;
    final autoSilence = widget.store.autoSilenceMinutes;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
            _label.isEmpty ? '¡Despierta!' : '¡Despierta! · $_label',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 17,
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
        Text(
          'Se pospone sola en $autoSilence min',
          style: TextStyle(
              fontSize: 13,
              color: cs.onSurface.withValues(alpha: 0.45)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16)),
                  onPressed: _snooze,
                  child: Text('Posponer $snooze min'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16)),
                  onPressed: _stop,
                  child: Text(hasMission
                      ? 'Misión: ${missionNames[_mission]}'
                      : 'Detener'),
                ),
              ),
            ],
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              decoration: BoxDecoration(
                  border: Border.all(color: cs.onSurface, width: 2),
                  borderRadius: BorderRadius.circular(20)),
              child: const Text('¡CRAAA!',
                  style: TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 18)),
            ),
            const SizedBox(width: 10),
            IconButton(
              tooltip: 'Volumen: posponer',
              onPressed: _snooze,
              icon: const Icon(Icons.volume_up_outlined),
            ),
          ],
        ),
      ],
    );
  }

  Widget _crow() => CrowWorld(
        alarm: true,
        accessory: widget.store.accessory,
        crowName: widget.store.crowName,
      );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: LayoutBuilder(builder: (context, box) {
            final wide = box.maxWidth > box.maxHeight;
            if (wide) {
              return Row(
                children: [
                  Expanded(
                    flex: 6,
                    child: SingleChildScrollView(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: _info(cs),
                      ),
                    ),
                  ),
                  Expanded(flex: 5, child: _crow()),
                ],
              );
            }
            return Column(
              children: [
                Expanded(
                  flex: 5,
                  child: SingleChildScrollView(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: _info(cs),
                      ),
                    ),
                  ),
                ),
                Expanded(flex: 4, child: _crow()),
              ],
            );
          }),
        ),
      ),
    );
  }
}
