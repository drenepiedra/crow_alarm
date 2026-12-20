import 'package:flutter/material.dart';

import 'alarms_page.dart';
import 'home_page.dart';
import 'nest_page.dart';
import 'settings_page.dart';
import 'stats_page.dart';
import 'store.dart';

/// Navegación principal con barra inferior (Inicio, Alarmas, Nido,
/// Progreso y Ajustes), como en Clucky.
class MainShell extends StatefulWidget {
  final AppStore store;
  const MainShell({super.key, required this.store});

  /// Permite cambiar de pestaña desde dentro (p. ej. "Ver alarmas").
  static void goTo(BuildContext context, int index) {
    context.findAncestorStateOfType<_MainShellState>()?._select(index);
  }

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  void _select(int i) {
    if (i == _index) return;
    setState(() => _index = i);
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomePage(store: widget.store),
      AlarmsPage(store: widget.store),
      NestPage(store: widget.store),
      StatsPage(store: widget.store),
      SettingsPage(store: widget.store),
    ];
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          for (var i = 0; i < pages.length; i++)
            // Solo la pestaña visible anima (ahorra batería).
            TickerMode(enabled: i == _index, child: pages[i]),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _select,
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Inicio'),
          NavigationDestination(
              icon: Icon(Icons.alarm_outlined),
              selectedIcon: Icon(Icons.alarm),
              label: 'Alarmas'),
          NavigationDestination(
              icon: Icon(Icons.egg_outlined),
              selectedIcon: Icon(Icons.egg),
              label: 'Nido'),
          NavigationDestination(
              icon: Icon(Icons.insights_outlined),
              selectedIcon: Icon(Icons.insights),
              label: 'Progreso'),
          NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings),
              label: 'Ajustes'),
        ],
      ),
    );
  }
}
