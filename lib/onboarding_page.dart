import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'crow/crow_world.dart';
import 'permissions.dart';
import 'store.dart';
import 'theme.dart';

/// Introducción guiada por el cuervo (inspirada en la de Clucky):
/// despertarlo, conocerlo, contar tus hábitos, elegir hora, días y misiones,
/// prometer levantarte y activar permisos. Al final crea la primera alarma.
class OnboardingPage extends StatefulWidget {
  final AppStore store;

  /// true = se abre desde Ajustes para verla otra vez (al terminar, vuelve).
  final bool replay;
  const OnboardingPage({super.key, required this.store, this.replay = false});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  static const _steps = 10;
  static const _obstacles = [
    'Pospongo la alarma una y otra vez',
    'La apago medio dormido',
    'Me quedo mirando el móvil',
    'Me cuesta salir de la cama',
  ];

  final _crowKey = GlobalKey<CrowWorldState>();
  final _pages = PageController();
  late final TextEditingController _name;
  int _step = 0;
  bool _woke = false;
  String _obstacle = '';
  int _usualH = 8, _usualM = 0;
  int _goalH = 7, _goalM = 0;
  final Set<int> _days = {1, 2, 3, 4, 5};
  final List<String> _missions = ['math'];
  double _hold = 0;
  bool _promised = false;
  Timer? _holdTimer;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.store.crowName);
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _pages.dispose();
    _name.dispose();
    super.dispose();
  }

  bool get _canContinue => switch (_step) {
        0 => _woke,
        2 => _obstacle.isNotEmpty,
        8 => _promised,
        _ => true,
      };

  void _go(int step) {
    FocusScope.of(context).unfocus();
    setState(() => _step = step);
    _pages.animateToPage(step,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic);
  }

  Future<void> _next() async {
    if (!_canContinue) return;
    if (_step < _steps - 1) {
      _go(_step + 1);
      return;
    }
    await _finish();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    final store = widget.store;
    // Al repetir la introducción desde Ajustes no se crea otra alarma.
    if (!widget.replay) {
      try {
        await store.upsert(CrowAlarm(
        id: store.newId(),
        hour: _goalH,
        minute: _goalM,
        days: {..._days},
        label: 'Despertar',
        missions: [..._missions],
      ));
      } catch (e) {
        debugPrint('Onboarding: no se pudo programar la alarma: $e');
      }
    }
    await store.finishOnboarding(name: _name.text, obstacleText: _obstacle);
    if (!mounted) return;
    if (widget.replay) Navigator.of(context).pop();
    // Si no es repetición, la app cambia sola a la pantalla principal.
  }

  // --------------------------------------------------------------- pasos

  Widget _title(String text, {String? sub}) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text,
              style: const TextStyle(
                  fontSize: 28, fontWeight: FontWeight.w900, height: 1.1)),
          if (sub != null) ...[
            const SizedBox(height: 6),
            Text(sub,
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.6))),
          ],
          const SizedBox(height: 18),
        ],
      );

  Widget _timeWheel(int h, int m, void Function(int, int) onChange) {
    final cs = Theme.of(context).colorScheme;
    return CrowCard(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: SizedBox(
        height: 170,
        child: CupertinoTheme(
          data: CupertinoThemeData(
            brightness: Theme.of(context).brightness,
            textTheme: CupertinoTextThemeData(
              dateTimePickerTextStyle: TextStyle(
                  fontFamily: kFont,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: cs.onSurface),
            ),
          ),
          child: CupertinoDatePicker(
            mode: CupertinoDatePickerMode.time,
            use24hFormat: widget.store.use24h,
            itemExtent: 42,
            initialDateTime: DateTime(2000, 1, 1, h, m),
            onDateTimeChanged: (d) => onChange(d.hour, d.minute),
          ),
        ),
      ),
    );
  }

  Widget _stepWake() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title(_woke ? '¡Ya está despierto!' : 'Shhh… está dormido',
              sub: _woke
                  ? 'Así de fácil será para ti a partir de mañana.'
                  : 'Toca al cuervo para despertarlo.'),
        ],
      );

  Widget _stepHello() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title('¡Hola! Soy tu cuervo despertador',
              sub:
                  'No me callo hasta que estés de pie. ¿Cómo quieres llamarme?'),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            maxLength: 20,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            decoration: InputDecoration(
              filled: true,
              fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none),
            ),
          ),
        ],
      );

  Widget _stepObstacle() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title('¿Qué te impide levantarte?',
              sub: 'Sé sincero, no se lo diré a nadie.'),
          for (final o in _obstacles)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _Choice(
                text: o,
                selected: _obstacle == o,
                onTap: () => setState(() => _obstacle = o),
              ),
            ),
        ],
      );

  Widget _stepUsual() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title('¿A qué hora te levantas normalmente?'),
          _timeWheel(_usualH, _usualM, (h, m) {
            _usualH = h;
            _usualM = m;
          }),
        ],
      );

  Widget _stepGoal() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title('¿Y a qué hora quieres levantarte?',
              sub: 'Será tu primera alarma.'),
          _timeWheel(_goalH, _goalM, (h, m) {
            _goalH = h;
            _goalM = m;
          }),
        ],
      );

  Widget _stepSaved() {
    final usual = _usualH * 60 + _usualM;
    final goal = _goalH * 60 + _goalM;
    final diff = usual - goal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title(diff > 0 ? 'Vas a ganar tiempo' : 'Mantener la hora ya es ganar',
            sub: diff > 0
                ? 'Levantarte a tu hora te da cada semana:'
                : 'Sin posponer, cada minuto en la cama cuenta.'),
        if (diff > 0)
          CrowCard(
            color: kAccent,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('+${fmtDuration(diff * 7)}',
                    style: const TextStyle(
                        fontSize: 44,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF141414))),
                Text('${fmtDuration(diff)} más cada mañana',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF141414))),
              ],
            ),
          ),
      ],
    );
  }

  Widget _stepDays() {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title('¿Qué días te despierto?',
            sub: 'Puedes cambiarlo cuando quieras.'),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (int i = 1; i <= 7; i++)
              Expanded(
 child: Center(
 child: ConstrainedBox(
constraints: const BoxConstraints(maxWidth: 46),
child: Padding(
padding: const EdgeInsets.symmetric(horizontal: 2),
child: AspectRatio(
aspectRatio: 1,
child: GestureDetector(
                onTap: () => setState(
                    () => _days.contains(i) ? _days.remove(i) : _days.add(i)),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _days.contains(i)
                        ? kAccent
                        : cs.surfaceContainerHighest,
                  ),
                  child: Text(dayLetters[i - 1],
                      style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: _days.contains(i)
                              ? const Color(0xFF141414)
                              : cs.onSurface)),
                ),
              )))))),
          ],
        ),
        const SizedBox(height: 10),
        Text(_days.isEmpty ? 'Una sola vez' : '',
            style: TextStyle(color: cs.onSurface.withValues(alpha: 0.6))),
      ],
    );
  }

  Widget _stepMissions() {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title('¿Cómo apagarás la alarma?',
            sub:
                'Elige hasta 3 misiones. Tu cerebro despierta resolviéndolas.'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final m in missionNames.keys.where((k) => k != 'none'))
              FilterChip(
                avatar: Icon(missionIcons[m],
                    size: 18,
                    color: _missions.contains(m)
                        ? const Color(0xFF141414)
                        : cs.onSurface),
                label: Text(missionNames[m] ?? m,
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: _missions.contains(m)
                            ? const Color(0xFF141414)
                            : cs.onSurface)),
                selected: _missions.contains(m),
                showCheckmark: false,
                onSelected: (v) => setState(() {
                  if (v) {
                    if (_missions.length < kMaxMissions) _missions.add(m);
                  } else {
                    _missions.remove(m);
                  }
                }),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text('${_missions.length} de $kMaxMissions elegidas',
            style: TextStyle(
                fontWeight: FontWeight.w700,
                color: cs.onSurface.withValues(alpha: 0.6))),
      ],
    );
  }

  void _holdStart() {
    if (_promised) return;
    _holdTimer?.cancel();
    HapticFeedback.selectionClick();
    _holdTimer = Timer.periodic(const Duration(milliseconds: 30), (t) {
      if (!mounted) return;
      setState(() => _hold = (_hold + 0.03 / 2.2).clamp(0.0, 1.0));
      if (_hold >= 1) {
        t.cancel();
        HapticFeedback.heavyImpact();
        setState(() => _promised = true);
        _crowKey.currentState?.celebrate();
      }
    });
  }

  /// Activación accesible (lector de pantalla): cumple la promesa al momento.
  void _promiseNow() {
    if (_promised) return;
    _holdTimer?.cancel();
    setState(() {
      _hold = 1;
      _promised = true;
    });
    _crowKey.currentState?.celebrate();
  }

  void _holdEnd() {
    _holdTimer?.cancel();
    if (!_promised) setState(() => _hold = 0);
  }

  Widget _stepPromise() {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title('Hazme una promesa',
            sub: 'Mantén pulsada la pluma: prometo levantarme cuando suene.'),
        Center(
          child: Semantics(
            button: true,
            label: 'Prometo levantarme cuando suene',
            onTap: _promiseNow,
            child: Listener(
            onPointerDown: (_) => _holdStart(),
            onPointerUp: (_) => _holdEnd(),
            onPointerCancel: (_) => _holdEnd(),
            child: SizedBox(
              width: 150,
              height: 150,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CircularProgressIndicator(
                    value: _hold,
                    strokeWidth: 10,
                    color: kAccent,
                    backgroundColor: cs.onSurface.withValues(alpha: 0.1),
                  ),
                  Center(
                    child: AnimatedScale(
                      scale: _promised ? 1.15 : (0.9 + _hold * 0.2),
                      duration: const Duration(milliseconds: 120),
                      child: Icon(
                          _promised ? Icons.check_circle : Icons.edit,
                          size: 64,
                          color: _promised ? kAccentDark : cs.onSurface),
                    ),
                  ),
                ],
              ),
            ),
          ),
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: Text(_promised ? '¡Trato hecho!' : 'Mantén pulsado…',
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
        ),
      ],
    );
  }

  Widget _stepReady() {
    final cs = Theme.of(context).colorScheme;
    final days = _days.isEmpty
        ? 'Una vez'
        : (_days.length == 7
            ? 'Todos los días'
            : (_days.toList()..sort()).map((d) => dayLetters[d - 1]).join(' '));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title(widget.replay ? 'Así funciona tu plan' : 'Tu primera alarma',
            sub: 'Activa los permisos para que pueda despertarte siempre.'),
        CrowCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(fmtTime(_goalH, _goalM, widget.store.use24h),
                  style: const TextStyle(
                      fontSize: 44, fontWeight: FontWeight.w900, height: 1)),
              const SizedBox(height: 4),
              Text(days,
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: cs.onSurface.withValues(alpha: 0.6))),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (_missions.isEmpty) const Chip(label: Text('Sin misión')),
                  for (final m in _missions)
                    Chip(
                      avatar: Icon(missionIcons[m], size: 16),
                      label: Text(missionNames[m] ?? m),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52)),
          icon: const Icon(Icons.verified_user_outlined),
          label: const Text('Activar permisos'),
          onPressed: () async {
            await AlarmPermissions.requestNotifications();
            if (!await AlarmPermissions.canScheduleExactAlarms()) {
              await AlarmPermissions.requestExactAlarms();
            }
            if (!await AlarmPermissions.canUseFullScreenIntent()) {
              await AlarmPermissions.requestFullScreenIntent();
            }
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pages = [
      _stepWake(),
      _stepHello(),
      _stepObstacle(),
      _stepUsual(),
      _stepGoal(),
      _stepSaved(),
      _stepDays(),
      _stepMissions(),
      _stepPromise(),
      _stepReady(),
    ];
    return PopScope(
      canPop: widget.replay && _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _step > 0) _go(_step - 1);
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 20, 0),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: _step > 0
                          ? () => _go(_step - 1)
                          : (widget.replay
                              ? () => Navigator.of(context).pop()
                              : null),
                      icon: const Icon(Icons.arrow_back),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(end: (_step + 1) / _steps),
                          duration: const Duration(milliseconds: 300),
                          builder: (_, v, __) => LinearProgressIndicator(
                            value: v,
                            minHeight: 8,
                            color: kAccent,
                            backgroundColor:
                                cs.onSurface.withValues(alpha: 0.1),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: MediaQuery.sizeOf(context).height * 0.3,
                child: CrowWorld(
                  key: _crowKey,
                  startAsleep: true,
                  accessory: widget.store.accessory,
                  crowName: widget.store.crowName,
                  talk: false,
                  onWake: () => setState(() => _woke = true),
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _pages,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    for (final p in pages)
                      SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                        child: p,
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      backgroundColor: kAccent,
                      foregroundColor: const Color(0xFF141414),
                      disabledBackgroundColor:
                          cs.onSurface.withValues(alpha: 0.1),
                    ),
                    onPressed: _canContinue ? _next : null,
                    child: Text(_step == _steps - 1
                        ? '¡Empezar!'
                        : (_step == 0 && !_woke
                            ? 'Toca al cuervo'
                            : 'Continuar')),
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

class _Choice extends StatelessWidget {
  final String text;
  final bool selected;
  final VoidCallback onTap;
  const _Choice(
      {required this.text, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: selected ? kAccent : cs.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Row(
            children: [
              Expanded(
                child: Text(text,
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: selected
                            ? const Color(0xFF141414)
                            : cs.onSurface)),
              ),
              Icon(selected ? Icons.check_circle : Icons.circle_outlined,
                  color: selected ? const Color(0xFF141414) : cs.onSurface),
            ],
          ),
        ),
      ),
    );
  }
}
