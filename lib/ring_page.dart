import 'dart:async';
import 'package:flutter/material.dart';
import 'crow/crow_world.dart';
import 'mission_page.dart';
import 'ring_bridge.dart';
import 'store.dart';
import 'theme.dart';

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
  final DateTime _start = DateTime.now();
  bool _leaving = false;
  bool _inMission = false;

  CrowAlarm? get _alarm =>
      widget.store.alarms.where((x) => x.id == widget.alarmId).firstOrNull;

  bool get _isPatrol => widget.store.isPatrol(widget.alarmId);
  List<String> get _missions => _isPatrol ? const [] : (_alarm?.missions ?? const []);
  String get _label => _alarm?.label ?? '';

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final now = DateTime.now();
      if (now.minute != _now.minute) setState(() => _now = now);
    });
    RingBridge.setActive(true);
    RingBridge.channel.setMethodCallHandler((call) async {
      // "Posponer se gana": con misiones, los botones de volumen no posponen.
      if (call.method == 'snoozeFromVolume' &&
          _missions.isEmpty &&
          !_isPatrol) {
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
    if (_leaving || _inMission) return;
    final missions = List<String>.from(_missions);
    if (missions.isNotEmpty) {
      _inMission = true;
      for (var i = 0; i < missions.length; i++) {
        final ok = await Navigator.push<bool>(
            context,
            MaterialPageRoute(
                builder: (_) => MissionPage(
                      mission: missions[i],
                      step: i + 1,
                      total: missions.length,
                      difficulty: widget.store.streak,
                      accessory: widget.store.accessory,
                      crowName: widget.store.crowName,
                    )));
        if (!mounted) return;
        if (ok != true) {
          _inMission = false;
          return;
        }
      }
      _inMission = false;
    }
    if (!mounted) return;
    _leaving = true;
    final seconds = DateTime.now().difference(_start).inSeconds;
    final result = await widget.store.onStopped(widget.alarmId,
        seconds: seconds, missionsDone: missions.length);
    if (!mounted) return;
    if (result == null) {
      Navigator.of(context).popUntil((r) => r.isFirst);
      return;
    }
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => WakeDonePage(
        store: widget.store,
        result: result,
        seconds: seconds,
        missions: missions.length,
      ),
    ));
  }

  Widget _info(ColorScheme cs) {
    final missions = _missions;
    final hasMission = missions.isNotEmpty;
    final snooze = widget.store.snoozeMinutes;
    final autoSilence = widget.store.autoSilenceMinutes;
    final title = _isPatrol
        ? 'Patrulla del cuervo'
        : (_label.isEmpty ? '¡Despierta!' : '¡Despierta! · $_label');
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: cs.onSurface.withValues(alpha: 0.65))),
        FittedBox(
          child: Text(
            fmtTime(_now.hour, _now.minute, widget.store.use24h),
            style: TextStyle(
              fontSize: 120,
              fontWeight: FontWeight.w900,
              letterSpacing: -4,
              height: 1.05,
              color: cs.onSurface,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        if (_isPatrol)
          Text('¿Sigues despierto? Demuéstralo.',
              style: TextStyle(
                  fontSize: 15, color: cs.onSurface.withValues(alpha: 0.6)))
        else if (hasMission)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              for (var i = 0; i < missions.length; i++)
                Chip(
                  avatar: Icon(missionIcons[missions[i]], size: 18),
                  label: Text('${i + 1}. ${missionNames[missions[i]]}',
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
            ],
          )
        else
          Text('Se pospone sola en $autoSilence min',
              style: TextStyle(
                  fontSize: 13, color: cs.onSurface.withValues(alpha: 0.45))),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
          child: Row(
            children: [
              if (!hasMission && !_isPatrol) ...[
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 18)),
                    onPressed: _snooze,
                    child: Text('Posponer $snooze min'),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: kAccent,
                      foregroundColor: const Color(0xFF141414),
                      padding: const EdgeInsets.symmetric(vertical: 18)),
                  onPressed: _stop,
                  child: Text(
                    _isPatrol
                        ? '¡Estoy despierto!'
                        : (hasMission
                            ? (missions.length == 1
                                ? 'Misión: ${missionNames[missions.first]}'
                                : 'Empezar ${missions.length} misiones')
                            : 'Detener'),
                    style: const TextStyle(fontSize: 17),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (hasMission)
          Text('Posponer se gana: completa las misiones para apagarla',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 12, color: cs.onSurface.withValues(alpha: 0.45))),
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

/// Pantalla de "¡Buenos días!" al apagar la alarma: el cuervo celebra y
/// muestra los brillos ganados.
class WakeDonePage extends StatefulWidget {
  final AppStore store;
  final WakeResult result;
  final int seconds;
  final int missions;
  const WakeDonePage({
    super.key,
    required this.store,
    required this.result,
    required this.seconds,
    required this.missions,
  });

  @override
  State<WakeDonePage> createState() => _WakeDonePageState();
}

class _WakeDonePageState extends State<WakeDonePage> {
  void _close() {
    if (!mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  String _secondsText(int s) {
    if (s < 60) return '$s s';
    return '${s ~/ 60} min ${s % 60} s';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final r = widget.result;
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 24),
              const Text('¡Buenos días!',
                  style:
                      TextStyle(fontSize: 40, fontWeight: FontWeight.w900)),
              const SizedBox(height: 6),
              Text(
                  'Te levantaste en ${_secondsText(widget.seconds)}'
                  '${widget.missions > 0 ? ' · ${widget.missions} ${widget.missions == 1 ? 'misión' : 'misiones'}' : ''}',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurface.withValues(alpha: 0.6))),
              const SizedBox(height: 16),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.4, end: 1),
                duration: const Duration(milliseconds: 600),
                curve: Curves.elasticOut,
                builder: (_, v, child) =>
                    Transform.scale(scale: v, child: child),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                  decoration: BoxDecoration(
                      color: kAccent, borderRadius: BorderRadius.circular(24)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.auto_awesome,
                          color: Color(0xFF141414)),
                      const SizedBox(width: 8),
                      Text('+${r.shinies} brillos',
                          style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF141414))),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                r.streakBonus
                    ? '¡Bonus por ${r.streak} días de racha!'
                    : 'Racha: ${r.streak} ${r.streak == 1 ? 'día' : 'días'}',
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w800),
              ),
              Expanded(
                child: CrowWorld(
                  accessory: widget.store.accessory,
                  crowName: widget.store.crowName,
                  mood: CrowMood.celebrate,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 18)),
                    onPressed: _close,
                    child: const Text('Empezar el día'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
