import 'package:flutter/material.dart';
import 'store.dart';

class SettingsPage extends StatelessWidget {
  final AppStore store;
  const SettingsPage({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) => ListView(
          children: [
            SwitchListTile(
              title: const Text('Formato de 24 horas'),
              value: store.use24h,
              onChanged: (v) => store.setSettings(h24: v),
            ),
            SwitchListTile(
              title: const Text('Modo oscuro'),
              value: store.dark,
              onChanged: (v) => store.setSettings(isDark: v),
            ),
            SwitchListTile(
              title: const Text('Vibración'),
              value: store.vibrate,
              onChanged: (v) => store.setSettings(vib: v),
            ),
            ListTile(
              title: const Text('Probar alarma (10 segundos)'),
              leading: const Icon(Icons.play_arrow_outlined),
              onTap: () async {
                await store.testIn10s();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Sonará en 10 segundos')));
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
