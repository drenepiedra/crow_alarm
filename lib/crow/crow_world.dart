import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'crow_view.dart';
import 'speech_bubble.dart';

/// Estado de ánimo que se le puede pedir al cuervo desde fuera.
enum CrowMood { normal, celebrate, sad }

/// Lo que está haciendo el cuervo en cada momento.
enum CrowActivity {
  walk,
  idle,
  peck,
  sleep,
  wake,
  jump,
  tilt,
  hop,
  dance,
  shake,
  fly,
  celebrate,
  sad,
  alarm,
}

/// Muelle amortiguado para el movimiento secundario (la cabeza y el ala
/// siguen al cuerpo con un pequeño retraso, como si tuvieran peso).
class _Spring {
  double x = 0, v = 0;
  void step(double target, double dt, {double k = 160, double d = 16}) {
    // Pasos fijos pequeños: estable aunque un fotograma tarde 100 ms.
    const h = 1 / 240;
    var left = dt;
    while (left > 1e-6) {
      final s = left < h ? left : h;
      final a = k * (target - x) - d * v;
      v += a * s;
      x += v * s;
      left -= s;
    }
  }
}

double _smooth(double x) {
  final t = x.clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

double _easeOut(double x) {
  final t = x.clamp(0.0, 1.0);
  return 1 - (1 - t) * (1 - t) * (1 - t);
}

/// Pulso 0→1→0 entre a y b.
double _bump(double x, double a, double b) {
  if (x <= a || x >= b) return 0;
  return math.sin(math.pi * (x - a) / (b - a));
}

/// Escena completa: mundo girando + cuervo animado encima.
///  - Anima a la tasa de refresco de la pantalla (60/90/120 Hz).
///  - Todas las animaciones se mezclan entre sí: nunca hay cortes bruscos.
///  - Toque sobre el cuervo -> reacciona (salta, vuela, baila, ladea la cabeza…)
///  - De noche (si [sleepAtNight]) se duerme; un toque lo despierta.
///  - [alarm]: grita, tiembla, aletea y el mundo gira más rápido.
///  - [mood]: celebrate / sad lanzan esas animaciones una vez.
class CrowWorld extends StatefulWidget {
  final bool alarm;
  final String accessory;
  final String crowName;
  final CrowMood mood;
  final bool sleepAtNight;
  final bool startAsleep;
  final bool talk;
  final bool showGlobe;
  final VoidCallback? onWake;

  const CrowWorld({
    super.key,
    this.alarm = false,
    this.accessory = 'none',
    this.crowName = 'Cuervo',
    this.mood = CrowMood.normal,
    this.sleepAtNight = false,
    this.startAsleep = false,
    this.talk = true,
    this.showGlobe = true,
    this.onWake,
  });

  @override
  State<CrowWorld> createState() => CrowWorldState();
}

class CrowWorldState extends State<CrowWorld>
    with SingleTickerProviderStateMixin {
  static const double globeSecondsPerTurn = 70;
  static const double _blendTime = 0.32;

  static const idleLines = [
    'Caminar en círculos es cardio.',
    '¿Será que esa roca brilla?',
    'Hoy huele a semillas.',
    'Yo no madrugo, yo vigilo.',
    'Los cuervos nunca olvidan una cara.',
    'Llevo 3 vueltas y ningún destino.',
    '¿Y si el mundo es un cacahuate?',
    'Cra... digo, buenos días.',
    '5 minutos más? Mi mundo gira igual.',
    'Guardo cosas brillantes en mi nido.',
  ];
  static const pokeLines = [
    '¡Eh! ¡Cuidado con las plumas!',
    '¡Cra!',
    '¿Me traes semillas?',
    'Tócame otra vez y lo apunto.',
    'Estoy trabajando, ¿no ves?',
    '¡Qué cosquillas!',
    '¡Mira cómo vuelo!',
  ];
  static const alarmLines = [
    '¡CRAAA!',
    '¡DESPIERTA!',
    '¡YA ES HORA!',
    '¡LEVANTA ESAS PLUMAS!',
    '¡CRÁ CRÁ CRÁ!',
  ];
  static const celebrateLines = [
    '¡Lo lograste!',
    '¡Cra-tástico!',
    '¡Buenos días, campeón!',
    '¡Eso es madrugar!',
  ];
  static const sadLines = [
    'Mañana lo intentamos otra vez…',
    'Mi racha… snif.',
    'Bueno, ¿un café?',
  ];
  static const wakeLines = [
    '¡Ah! ¿Ya es hora?',
    'Mmm… cinco minutos más…',
    '¡Estoy despierto! Más o menos.',
  ];

  final _rng = math.Random();
  late final Ticker _ticker;
  final _frame = ValueNotifier<int>(0);
  final _bubble = ValueNotifier<String?>(null);

  double _t = 0; // segundos desde el inicio (continuo)
  Duration _lastElapsed = Duration.zero;
  double _globeAngle = 0;
  double _globeSpeed = 1; // suavizada
  double _walkAmt = 1; // 0..1 suavizada
  double _walkPhase = 0;

  CrowActivity _act = CrowActivity.walk;
  double _actStart = 0;
  double _actDur = 10;
  CrowPose _fromPose = const CrowPose();
  CrowPose _shown = const CrowPose();

  double _nextBlink = 2;
  double _blinkAt = -10;
  bool _doubleBlink = false;

  double _lookX = 0, _lookY = 0;
  double _lookTX = 0, _lookTY = 0;
  double _lookUntil = 0;
  double _nextLookChange = 1;

  double _nextThought = 3;
  double _bubbleUntil = 0;
  double _nextAlarmLine = 0;
  double _lastInteraction = 0;

  final _headSpring = _Spring();
  final _wingSpring = _Spring();

  CrowArt? _art;
  bool? _dark;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
    if (widget.alarm) {
      _setAct(CrowActivity.alarm, 1e9, blend: false);
    } else if (widget.startAsleep) {
      _setAct(CrowActivity.sleep, 1e9, blend: false);
    } else {
      _setAct(CrowActivity.walk, 8 + _rng.nextDouble() * 6, blend: false);
    }
    _applyMood();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (dark != _dark) {
      _dark = dark;
      _art = CrowArt.peek(dark);
      if (_art == null) {
        CrowArt.load(dark).then((a) {
          if (mounted && _dark == dark) setState(() => _art = a);
        });
      }
    }
  }

  @override
  void didUpdateWidget(covariant CrowWorld old) {
    super.didUpdateWidget(old);
    if (old.alarm != widget.alarm) {
      if (widget.alarm) {
        _setAct(CrowActivity.alarm, 1e9);
        _nextAlarmLine = _t;
      } else {
        _bubble.value = null;
        _setAct(CrowActivity.idle, 2);
      }
    }
    if (old.mood != widget.mood) _applyMood();
  }

  void _applyMood() {
    switch (widget.mood) {
      case CrowMood.celebrate:
        celebrate();
        break;
      case CrowMood.sad:
        sad();
        break;
      case CrowMood.normal:
        break;
    }
  }

  // ------------------------------------------------------------ API pública

  /// Salta, aletea y grita de alegría.
  void celebrate() {
    _setAct(CrowActivity.celebrate, 2.6);
    HapticFeedback.mediumImpact();
    if (widget.talk) _say(_pick(celebrateLines), secs: 2.6);
  }

  /// Agacha la cabeza, triste.
  void sad() {
    _setAct(CrowActivity.sad, 3.0);
    if (widget.talk) _say(_pick(sadLines), secs: 3);
  }

  /// Despierta al cuervo si está dormido.
  void wake() {
    if (_act != CrowActivity.sleep) return;
    _setAct(CrowActivity.wake, 1.8);
    HapticFeedback.lightImpact();
    if (widget.talk) _say(_pick(wakeLines), secs: 2.6);
    widget.onWake?.call();
  }

  bool get isAsleep => _act == CrowActivity.sleep;

  // ---------------------------------------------------------------- lógica

  String _pick(List<String> l) => l[_rng.nextInt(l.length)];

  String _idleLine() {
    final name = widget.crowName.trim().isEmpty ? 'Cuervo' : widget.crowName;
    final named = [
      'Soy $name y ya estoy despierto.',
      '$name no madruga: vigila el amanecer.',
      'Otra vuelta al mundo, dice $name.',
      '$name recomienda semillas y sueño.',
    ];
    return _rng.nextInt(4) == 0 ? _pick(named) : _pick(idleLines);
  }

  void _say(String text, {double secs = 3.8}) {
    _bubble.value = text;
    _bubbleUntil = _t + secs;
  }

  void _setAct(CrowActivity a, double dur, {bool blend = true}) {
    _fromPose = blend ? _shown : _targetPose(a, 0);
    _act = a;
    _actStart = _t;
    _actDur = dur;
  }

  bool get _isNight {
    final h = DateTime.now().hour;
    return h >= 23 || h < 6;
  }

  void _chooseNext() {
    if (widget.alarm) {
      _setAct(CrowActivity.alarm, 1e9);
      return;
    }
    if (widget.sleepAtNight &&
        _isNight &&
        _t - _lastInteraction > 25 &&
        _act != CrowActivity.wake) {
      _setAct(CrowActivity.sleep, 1e9);
      return;
    }
    switch (_act) {
      case CrowActivity.walk:
        final r = _rng.nextInt(10);
        if (r < 5) {
          _setAct(CrowActivity.idle, 3 + _rng.nextDouble() * 3);
        } else if (r < 8) {
          _setAct(CrowActivity.peck, 1.8);
        } else {
          _setAct(_rng.nextBool() ? CrowActivity.dance : CrowActivity.hop,
              _rng.nextBool() ? 1.6 : 1.2);
        }
        break;
      default:
        _setAct(CrowActivity.walk, 8 + _rng.nextDouble() * 8);
    }
  }

  void _onTapDown(TapDownDetails d, double c) {
    _lastInteraction = _t;
    // La pupila mira hacia el dedo.
    final eye = Offset(190 / 600 * c, 200 / 600 * c);
    final v = d.localPosition - eye;
    final len = v.distance;
    if (len > 1) {
      _lookTX = (v.dx / len).clamp(-1.0, 1.0);
      _lookTY = (v.dy / len).clamp(-1.0, 1.0);
      _lookUntil = _t + 1.6;
    }
    if (_act == CrowActivity.sleep) {
      wake();
      return;
    }
    if (widget.alarm) {
      HapticFeedback.lightImpact();
      return;
    }
    HapticFeedback.lightImpact();
    const kinds = [
      CrowActivity.jump,
      CrowActivity.tilt,
      CrowActivity.hop,
      CrowActivity.dance,
      CrowActivity.shake,
      CrowActivity.fly,
    ];
    final k = kinds[_rng.nextInt(kinds.length)];
    final dur = switch (k) {
      CrowActivity.jump => 0.9,
      CrowActivity.tilt => 1.3,
      CrowActivity.hop => 1.2,
      CrowActivity.dance => 1.6,
      CrowActivity.shake => 1.0,
      CrowActivity.fly => 1.9,
      _ => 1.0,
    };
    _setAct(k, dur);
    if (widget.talk) {
      _say(k == CrowActivity.fly ? '¡Mira cómo vuelo!' : _pick(pokeLines),
          secs: 2.6);
    }
  }

  void _onTick(Duration elapsed) {
    var dt = (elapsed - _lastElapsed).inMicroseconds / 1e6;
    _lastElapsed = elapsed;
    if (dt <= 0) return;
    if (dt > 0.1) dt = 0.1; // tras una pausa, no dar saltos
    _t += dt;

    final lt = _t - _actStart;
    if (lt >= _actDur) _chooseNext();

    // Velocidad del mundo y de la caminata (suavizadas)
    final walking = _act == CrowActivity.walk || _act == CrowActivity.alarm;
    final targetSpeed = switch (_act) {
      CrowActivity.walk => 1.0,
      CrowActivity.alarm => 3.0,
      CrowActivity.fly => 1.6,
      _ => 0.0,
    };
    final f = 1 - math.exp(-dt * 3.0);
    _globeSpeed += (targetSpeed - _globeSpeed) * f;
    _walkAmt += ((walking ? 1.0 : 0.0) - _walkAmt) * (1 - math.exp(-dt * 6));
    final period = widget.alarm ? 0.5 : 0.9;
    _walkPhase += dt * 2 * math.pi / period;
    _globeAngle += 2 * math.pi / globeSecondsPerTurn * _globeSpeed * dt;

    // Parpadeo
    if (_t >= _nextBlink) {
      _blinkAt = _t;
      _doubleBlink = _rng.nextInt(4) == 0;
      _nextBlink = _t + 2.2 + _rng.nextDouble() * 3.4;
    }

    // Mirada
    if (_t > _lookUntil && _t > _nextLookChange) {
      _lookTX = (_rng.nextDouble() * 2 - 1) * 0.6;
      _lookTY = (_rng.nextDouble() * 2 - 1) * 0.4;
      _nextLookChange = _t + 1.2 + _rng.nextDouble() * 2.5;
    }
    final lf = 1 - math.exp(-dt * 10);
    _lookX += (_lookTX - _lookX) * lf;
    _lookY += (_lookTY - _lookY) * lf;

    // Globos de texto
    if (_bubble.value != null && _t > _bubbleUntil) _bubble.value = null;
    if (widget.talk) {
      if (widget.alarm) {
        if (_t >= _nextAlarmLine) {
          _say(_pick(alarmLines), secs: 1.5);
          _nextAlarmLine = _t + 1.6;
        }
      } else if (_t >= _nextThought) {
        if (_bubble.value == null && _act != CrowActivity.sleep) {
          _say(_idleLine());
        }
        _nextThought = _t + 10 + _rng.nextDouble() * 5;
      }
    }

    // Pose final
    final target = _targetPose(_act, _t - _actStart);
    final u = _smooth((_t - _actStart) / _blendTime);
    var pose = CrowPose.lerp(_fromPose, target, u);

    // Movimiento secundario: cabeza y ala con retraso
    _headSpring.step(pose.bodyDy, dt, k: 220, d: 18);
    _wingSpring.step(pose.bodyDy, dt, k: 120, d: 10);
    final headLag = (_headSpring.x - pose.bodyDy).clamp(-20.0, 20.0);
    final wingLag = (_wingSpring.x - pose.bodyDy).clamp(-30.0, 30.0);
    pose = pose.copyWith(
      headDy: pose.headDy + headLag * 0.55,
      wingRot: pose.wingRot + wingLag * 0.004,
      lid: pose.lid * _blinkFactor(),
      lookX: pose.lookX + _lookX,
      lookY: pose.lookY + _lookY,
    );
    _shown = pose;
    _frame.value++;
  }

  double _blinkFactor() {
    if (_act == CrowActivity.sleep) return 1;
    double one(double start) {
      final x = (_t - start) / 0.16;
      if (x < 0 || x > 1) return 1;
      return 1 - math.sin(math.pi * x);
    }

    var v = one(_blinkAt);
    if (_doubleBlink) v = math.min(v, one(_blinkAt + 0.3));
    return v;
  }

  // ----------------------------------------------------------------- POSES

  CrowPose _targetPose(CrowActivity a, double lt) {
    final t = _t;
    // Respiración (siempre)
    final br = math.sin(t * 2 * math.pi / 3.2);
    double bodyDx = 0, bodyDy = br * 1.6, bodyRot = 0, squash = br * 0.01;
    double wing = br * 0.02;
    double headDx = 0, headDy = 0, headRot = br * 0.01;
    double upper = 0, lower = 0, mouth = 0;
    double lid = 1, wide = 0, happy = 0, tuck = 0, sit = 0;
    double lookX = 0, lookY = 0;

    // Caminata (con amplitud suavizada para arrancar y frenar sin cortes)
    final w = _walkAmt;
    final ph = _walkPhase;
    double legF = math.sin(ph) * 0.38 * w;
    double legB = math.sin(ph + math.pi) * 0.38 * w;
    double liftF =
        math.pow(math.max(0.0, math.cos(ph)), 1.5).toDouble() * 16 * w;
    double liftB =
        math.pow(math.max(0.0, math.cos(ph + math.pi)), 1.5).toDouble() *
            16 *
            w;
    final bob = -math.cos(ph * 2);
    bodyDy += bob * 3.5 * w;
    squash += -bob * 0.018 * w;
    // Cabeceo tipo paloma: la cabeza avanza rápido y luego se queda quieta.
    final stepFrac = ((ph * 2) / (2 * math.pi)) % 1.0;
    final thrust = stepFrac < 0.3
        ? _easeOut(stepFrac / 0.3)
        : 1 - _smooth((stepFrac - 0.3) / 0.7);
    headDx += (-7 * thrust + 3.5) * w;
    headRot += math.sin(ph * 2) * 0.025 * w;
    wing += math.sin(ph * 2 + 1) * 0.03 * w;

    switch (a) {
      case CrowActivity.walk:
        break;

      case CrowActivity.idle:
        // Mira a su alrededor
        headRot += 0.1 * math.sin(lt * 1.3) + 0.04 * math.sin(lt * 3.1);
        lookX += 0.5 * math.sin(lt * 1.3);
        break;

      case CrowActivity.peck:
        // Picotea el suelo dos veces
        final pp = _bump(lt, 0.2, 0.7) + _bump(lt, 0.9, 1.4);
        headRot -= 0.55 * pp;
        headDy += 34 * pp;
        headDx -= 10 * pp;
        bodyRot -= 0.1 * pp;
        lid = 1 - 0.3 * pp;
        break;

      case CrowActivity.sleep:
        final sb = math.sin(t * 2 * math.pi / 4.0);
        tuck = 1;
        sit = 1;
        lid = 0;
        legF = 0;
        legB = 0;
        liftF = 0;
        liftB = 0;
        bodyDy = sb * 2.5;
        squash = 0.05 + sb * 0.015;
        headRot = -0.16 + sb * 0.03;
        headDy = 14 + sb * 2;
        headDx = 6;
        wing = 0.03 + sb * 0.015;
        break;

      case CrowActivity.wake:
        // Se estira, bosteza y abre mucho los ojos
        final wo = _smooth(lt / 0.35);
        lid = wo;
        wide = _bump(lt, 0.2, 1.2);
        final ws = _bump(lt, 0.3, 1.3);
        squash = -0.12 * ws;
        wing = -0.95 * ws;
        final wy = _bump(lt, 0.5, 1.5);
        lower = -0.45 * wy;
        upper = 0.12 * wy;
        mouth = wy;
        headRot = -0.12 * wy;
        tuck = 1 - _smooth(lt / 0.6);
        sit = tuck;
        break;

      case CrowActivity.jump:
        // Anticipación (se agacha) → salto → aterriza aplastándose
        final jc = _bump(lt, 0.0, 0.24);
        final ja = _bump(lt, 0.14, 0.62);
        final jl = _bump(lt, 0.58, 0.82);
        squash = 0.16 * jc - 0.12 * ja + 0.14 * jl;
        bodyDy = 14 * jc - 75 * ja + 8 * jl;
        tuck = 0.35 * ja;
        wing = -0.8 * ja;
        final jo = _bump(lt, 0.14, 0.7);
        lower = -0.5 * jo;
        upper = 0.15 * jo;
        mouth = jo;
        wide = _bump(lt, 0.0, 0.7);
        break;

      case CrowActivity.tilt:
        // Curioso: ladea la cabeza
        headRot += 0.3 * _bump(lt, 0.0, 1.3);
        wide = _bump(lt, 0.0, 0.5);
        lookY -= 0.4 * _bump(lt, 0.2, 1.2);
        break;

      case CrowActivity.hop:
        // Saltitos con ojos felices
        final hh = (math.sin(lt * math.pi * 3)).abs() * (lt < 1.0 ? 1.0 : 0.0);
        bodyDy -= hh * 22;
        squash += (0.08 - hh * 0.14) * (lt < 1.0 ? 1.0 : 0.0);
        wing = -0.5 * hh;
        happy = lt < 1.05 ? 1.0 : 0.0;
        break;

      case CrowActivity.dance:
        final dd = math.sin(lt * math.pi * 5);
        bodyDy -= dd.abs() * 12;
        bodyRot = dd * 0.07;
        squash += dd.abs() * -0.05;
        wing = -(0.35 + 0.55 * dd.abs());
        headRot = dd * 0.14;
        happy = 1;
        break;

      case CrowActivity.shake:
        // Sacude la cabeza (se amortigua)
        final damp = 1 - _smooth(lt / 1.0);
        headRot += math.sin(lt * math.pi * 9) * 0.22 * damp;
        headDx += math.sin(lt * math.pi * 9) * 8 * damp;
        wide = lt < 0.5 ? 1.0 : 0.0;
        break;

      case CrowActivity.fly:
        // Toma impulso, vuela aleteando y aterriza
        final fc = _bump(lt, 0.0, 0.25);
        final fa = _smooth((lt - 0.15) / 0.35) * (1 - _smooth((lt - 1.3) / 0.45));
        final ff = math.sin(lt * 2 * math.pi * 7);
        final fl = _bump(lt, 1.65, 1.9);
        bodyDy = 14 * fc - 110 * fa + 10 * fl + ff * 6 * fa;
        squash = 0.16 * fc - 0.08 * fa + 0.12 * fl;
        bodyRot = -0.08 * fa;
        tuck = 0.85 * fa;
        wing = -0.15 - (0.55 + 0.45 * ff) * fa - 0.4 * fc;
        happy = fa > 0.5 ? 1.0 : 0.0;
        legF = legF * (1 - fa);
        legB = legB * (1 - fa);
        break;

      case CrowActivity.celebrate:
        final ch = (math.sin(lt * math.pi * 3.2)).abs();
        final con = lt < _actDur - 0.3 ? 1.0 : 0.0;
        bodyDy -= ch * 40 * con;
        squash += (0.1 - ch * 0.18) * con;
        wing = -(0.4 + 0.6 * math.sin(lt * 2 * math.pi * 4).abs()) * con;
        final co = 0.5 + 0.5 * math.sin(lt * 2 * math.pi * 1.6);
        lower = -0.5 * co * con;
        upper = 0.15 * co * con;
        mouth = co * con;
        happy = con;
        tuck = 0.2 * ch * con;
        break;

      case CrowActivity.sad:
        final ss = _smooth(lt / 0.6) * (1 - _smooth((lt - 2.4) / 0.6));
        headRot -= 0.28 * ss;
        headDy += 16 * ss;
        headDx -= 4 * ss;
        wing += 0.1 * ss;
        lid = 1 - 0.45 * ss;
        squash += 0.06 * ss;
        lookY += 0.8 * ss;
        bodyDy += math.sin(lt * 2.0) * 1.5 * ss;
        break;

      case CrowActivity.alarm:
        final ao = 0.5 + 0.5 * math.sin(t * 2 * math.pi * 2.4);
        lower = -0.55 * ao;
        upper = 0.2 * ao;
        mouth = ao;
        wide = 1;
        headRot = -0.18 + math.sin(t * 2 * math.pi * 4.7) * 0.03;
        headDy = -6;
        wing = -(0.4 + 0.5 * math.sin(t * 2 * math.pi * 3).abs());
        // Temblor suave (dos frecuencias) en vez de un salto de ±5 px
        bodyDx = math.sin(t * 2 * math.pi * 9) * 3.5 +
            math.sin(t * 2 * math.pi * 13.3) * 1.5;
        bodyRot = math.sin(t * 2 * math.pi * 7) * 0.02;
        squash += 0.03 * math.sin(t * 2 * math.pi * 2.4);
        break;
    }

    return CrowPose(
      bodyDx: bodyDx,
      bodyDy: bodyDy,
      bodyRot: bodyRot,
      squash: squash,
      legFRot: legF,
      legBRot: legB,
      legFLift: liftF,
      legBLift: liftB,
      tuck: tuck,
      sit: sit,
      wingRot: wing,
      headRot: headRot,
      headDx: headDx,
      headDy: headDy,
      upperBeak: upper,
      lowerBeak: lower,
      mouth: mouth,
      lid: lid,
      wide: wide,
      happy: happy,
      lookX: lookX,
      lookY: lookY,
    );
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    _bubble.dispose();
    super.dispose();
  }

  // ----------------------------------------------------------------- BUILD
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ink = cs.onSurface;
    final paper = cs.surface;

    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth, h = box.maxHeight;
      final c = math.min(w * 0.5, h * 0.42); // tamaño del cuervo
      final topY = widget.showGlobe ? h * 0.62 : h * 0.98 - c * 0.04;
      final d = w * 1.6; // diámetro del mundo
      // El círculo del SVG deja ~2.2% arriba: apoyamos las patas en la cima
      // real del mundo para que el cuervo no flote.
      final globeTop = (topY - 0.02 * d) + (22.1 / 1000) * d;
      final crowTop = (widget.showGlobe ? globeTop : topY) - c * 0.93;
      final headX = (w - c) / 2 + c * 0.33;
      final headTop = crowTop + c * 0.19;
      const estimatedBubbleHeight = 88.0;
      final bubbleTop = math.max(8.0, headTop - estimatedBubbleHeight - 8.0);
      final bubbleLeft = math.max(8.0, headX - 28);

      final scene = RepaintBoundary(
        child: AnimatedBuilder(
          animation: _frame,
          builder: (_, __) {
            final art = _art;
            if (art == null) return const SizedBox.expand();
            final asleep = _act == CrowActivity.sleep;
            return Stack(clipBehavior: Clip.hardEdge, children: [
              if (widget.showGlobe)
                Positioned(
                  left: (w - d) / 2,
                  top: topY - 0.02 * d,
                  width: d,
                  height: d,
                  child: CustomPaint(
                    painter: _GlobePainter(
                      picture: art.globe,
                      angle: _globeAngle,
                      border: ink,
                    ),
                  ),
                ),
              Positioned(
                left: (w - c) / 2,
                top: crowTop,
                width: c,
                height: c,
                child: Semantics(
                  button: true,
                  label: asleep
                      ? 'Cuervo ${widget.crowName} dormido. Toca para despertarlo.'
                      : 'Cuervo ${widget.crowName}. Toca para jugar con él.',
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTapDown: (det) => _onTapDown(det, c),
                    child: CustomPaint(
                      painter: CrowPainter(
                        art: art,
                        pose: _shown,
                        accessory: widget.accessory,
                        time: _t,
                        ink: ink,
                        paper: paper,
                      ),
                    ),
                  ),
                ),
              ),
              if (asleep) ..._zzz(headX + c * 0.05, headTop + c * 0.2, ink),
            ]);
          },
        ),
      );

      return Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: scene),
        Positioned(
          left: bubbleLeft,
          top: bubbleTop,
          child: ValueListenableBuilder<String?>(
            valueListenable: _bubble,
            builder: (_, text, __) => text == null
                ? const SizedBox.shrink()
                : ConstrainedBox(
                    constraints: BoxConstraints(
                        maxWidth: math.max(120.0, w - bubbleLeft - 12)),
                    child: SpeechBubble(text: text, loud: widget.alarm),
                  ),
          ),
        ),
      ]);
    });
  }

  List<Widget> _zzz(double x, double y, Color color) {
    final out = <Widget>[];
    for (var i = 0; i < 3; i++) {
      final p = (_t * 0.42 + i / 3) % 1.0;
      out.add(Positioned(
        left: x + 20 + p * 46 + math.sin(p * 6) * 6,
        top: y - p * 80,
        child: IgnorePointer(
          child: Opacity(
            opacity: math.sin(math.pi * p).clamp(0.0, 1.0),
            child: Text(
              'z',
              style: TextStyle(
                fontFamily: 'Caveat',
                fontWeight: FontWeight.w700,
                fontSize: 20 + p * 18,
                color: color,
              ),
            ),
          ),
        ),
      ));
    }
    return out;
  }
}

/// Mundo girando (picture precargada) recortado a su círculo, con el borde
/// dibujado encima para que ninguna masa de tierra lo tape.
class _GlobePainter extends CustomPainter {
  final ui.Picture? picture;
  final double angle;
  final Color border;
  _GlobePainter(
      {required this.picture, required this.angle, required this.border});

  // Centro y radio reales del círculo dentro del SVG (viewBox 1000x1000).
  static const _cx = 498.75, _cy = 501.45;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 1000;
    final center = Offset(_cx * k, _cy * k);
    canvas.save();
    canvas.clipPath(Path()
      ..addOval(Rect.fromCircle(center: center, radius: 485.45 * k)));
    final pic = picture;
    if (pic != null) {
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);
      canvas.translate(-center.dx, -center.dy);
      canvas.scale(k);
      canvas.drawPicture(pic);
    }
    canvas.restore();
    canvas.drawCircle(
      center,
      480.95 * k,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9 * k
        ..color = border,
    );
  }

  @override
  bool shouldRepaint(covariant _GlobePainter old) =>
      old.angle != angle || old.picture != picture || old.border != border;
}
