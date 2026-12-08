import 'dart:async';
import 'package:alarm/alarm.dart';
import 'package:flutter/material.dart';
import 'home_page.dart';
import 'permissions.dart';
import 'ring_page.dart';
import 'store.dart';

final navKey = GlobalKey<NavigatorState>();
final store = AppStore();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Alarm.init();
  await store.load();
  await store.restoreSchedules();
  runApp(const CrowAlarmApp());
}

class CrowAlarmApp extends StatefulWidget {
  const CrowAlarmApp({super.key});

  @override
  State<CrowAlarmApp> createState() => _CrowAlarmAppState();
}

class _CrowAlarmAppState extends State<CrowAlarmApp> {
  StreamSubscription<AlarmSettings>? _sub;

  @override
  void initState() {
    super.initState();
    // Se engancha tras el primer frame: si la app arranca con una alarma ya
    // sonando (por ejemplo al tocar la notificación), el evento se conserva y
    // el navegador ya existe para poder abrir la pantalla de la alarma.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _sub = Alarm.ringStream.stream.listen(_openRing);
      AlarmPermissions.requestNotifications();
    });
  }

  void _openRing(AlarmSettings settings) {
    final nav = navKey.currentState;
    if (nav == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openRing(settings));
      return;
    }
    nav.push(MaterialPageRoute(
      builder: (_) => RingPage(alarmId: settings.id, store: store),
    ));
  }

  @override
  void dispose() {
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
        home: HomePage(store: store),
      ),
    );
  }
}
