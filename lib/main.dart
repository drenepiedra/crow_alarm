import 'dart:async';
import 'package:alarm/alarm.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'home_page.dart';
import 'permissions.dart';
import 'ring_page.dart';
import 'store.dart';

final navKey = GlobalKey<NavigatorState>();
final store = AppStore();

const _eventsChannel = MethodChannel('crow_alarm/events');
const _debugChannel = MethodChannel('crow_alarm/debug');

void _log(String msg) {
  try {
    _debugChannel.invokeMethod('log', {'msg': msg});
  } catch (_) {}
}

void main() {
  runZonedGuarded(() {
    FlutterError.onError = (details) {
      _log('FlutterError: ${details.exceptionAsString()}');
      FlutterError.presentError(details);
    };
    _log('main start');
    WidgetsFlutterBinding.ensureInitialized();
    _log('binding ok');
    runApp(const CrowAlarmApp());
    _log('runApp called');
  }, (error, stack) {
    _log('ZONE ERROR: $error\n$stack');
  });
}

class CrowAlarmApp extends StatefulWidget {
  const CrowAlarmApp({super.key});

  @override
  State<CrowAlarmApp> createState() => _CrowAlarmAppState();
}

class _CrowAlarmAppState extends State<CrowAlarmApp>
    with WidgetsBindingObserver {
  StreamSubscription<AlarmSettings>? _sub;
  int? _openRingId;
  bool _askedPermissions = false;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // La interfaz se pinta de inmediato. La inicialización pesada (plugins,
    // preferencias, alarmas) se hace después y con tiempo máximo de espera,
    // para que ningún fallo de un plugin deje la pantalla en blanco o negra.
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
  }

  Future<void> _bootstrap() async {
    if (!mounted) return;
    _log('bootstrap start');
    _eventsChannel.setMethodCallHandler((call) async {
      if (call.method == 'alarmAction') {
        final args = call.arguments as Map?;
        final id = args?['id'] as int?;
        final action = args?['action'] as String?;
        if (id != null) {
          if (action == 'stop') {
            await store.forceStop(id);
          } else {
            await store.snooze(id);
          }
          navKey.currentState?.popUntil((r) => r.isFirst);
        }
      }
      return null;
    });
    _sub = Alarm.ringStream.stream.listen((s) => _openRing(s.id));

    try {
      await Future.wait([
        Alarm.init(),
        store.load(),
      ]).timeout(const Duration(seconds: 4));
      _log('alarm init + store load ok');
    } catch (e) {
      _log('alarm init / store load error: $e');
    }
    try {
      await store.restoreSchedules().timeout(const Duration(seconds: 3));
      _log('restoreSchedules ok');
    } catch (e) {
      _log('restoreSchedules error: $e');
    }
    if (!mounted) return;
    setState(() => _ready = true);
    _log('ready=true (UI home)');

    try {
      await _eventsChannel.invokeMethod('ready');
    } catch (_) {}
    try {
      await store.refreshDaily();
    } catch (_) {}
    try {
      await store.pushWidgets();
    } catch (_) {}
    // Si el aviso nativo no llegó (app cerrada, evento perdido...) nos
    // fijamos directamente en si hay alguna alarma sonando ahora mismo.
    try {
      await _syncRinging();
    } catch (_) {}
    if (!mounted) return;
    AlarmPermissions.requestNotifications();
    await _checkPermissions();
  }

  /// Pregunta al plugin nativo si hay una alarma sonando y, si es así, abre
  /// la pantalla para poder detenerla aunque el evento se hubiera perdido.
  Future<void> _syncRinging() async {
    final id = await store.firstRingingId();
    if (id != null && mounted) _openRing(id);
  }

  void _openRing(int id) {
    // Si ya hay una alarma en pantalla, se atiende primero esa; al cerrarla
    // se vuelve a comprobar si queda otra sonando.
    if (_openRingId != null) return;
    final nav = navKey.currentState;
    if (nav == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openRing(id);
      });
      return;
    }
    _openRingId = id;
    nav
        .push(MaterialPageRoute(
          builder: (_) => RingPage(alarmId: id, store: store),
        ))
        .whenComplete(() {
      _openRingId = null;
      _syncRinging();
    });
  }

  /// Si falta algún permiso, la alarma puede sonar sin poder mostrarse.
  /// Se avisa al usuario una vez por arranque para que lo active.
  Future<void> _checkPermissions() async {
    if (_askedPermissions) return;
    final canNotify = await AlarmPermissions.areNotificationsEnabled();
    final canFull = await AlarmPermissions.canUseFullScreenIntent();
    final canExact = await AlarmPermissions.canScheduleExactAlarms();
    if (canNotify && canFull && canExact) return;
    _askedPermissions = true;
    if (!mounted) return;
    final ctx = navKey.currentContext;
    if (ctx == null || !ctx.mounted) return;
    await showDialog<void>(
      context: ctx,
      builder: (c) => AlertDialog(
        title: const Text('Para que la alarma se muestre'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!canNotify)
              const Text('• Notificaciones: sin ellas no aparece el aviso.'),
            if (!canFull)
              const Text('• Pantalla completa: para abrirse sobre el bloqueo.'),
            if (!canExact)
              const Text('• Alarmas exactas: para sonar a la hora justa.'),
            const SizedBox(height: 12),
            const Text('Actívalos para poder apagar la alarma desde la pantalla.'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Ahora no'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(c);
              if (!canNotify) AlarmPermissions.requestNotifications();
              if (!canExact) AlarmPermissions.requestExactAlarms();
              if (!canFull) AlarmPermissions.requestFullScreenIntent();
            },
            child: const Text('Activar'),
          ),
        ],
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncRinging();
      store.restoreSchedules();
      store.refreshDaily();
      _checkPermissions();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _eventsChannel.setMethodCallHandler(null);
    _sub?.cancel();
    super.dispose();
  }

  ThemeData _theme(Brightness b) {
    final dark = b == Brightness.dark;
    final bg = dark ? Colors.black : Colors.white;
    final fg = dark ? Colors.white : Colors.black;
    return ThemeData(
      useMaterial3: true,
      brightness: b,
      scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.black,
        brightness: b,
      ).copyWith(surface: bg, onSurface: fg, primary: fg, onPrimary: bg),
      appBarTheme: AppBarTheme(
          backgroundColor: bg,
          foregroundColor: fg,
          elevation: 0,
          scrolledUnderElevation: 0),
      dialogTheme: DialogThemeData(backgroundColor: bg),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (_, __) => MaterialApp(
        title: 'Despertador Cuervo',
        debugShowCheckedModeBanner: false,
        navigatorKey: navKey,
        themeMode: store.dark ? ThemeMode.dark : ThemeMode.light,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        home: _ready
            ? HomePage(store: store)
            : const Scaffold(
                body: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Despertador Cuervo',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                      SizedBox(height: 16),
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
