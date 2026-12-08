import 'package:flutter/material.dart';
import 'permissions.dart';
import 'store.dart';

class SettingsPage extends StatelessWidget {
  final AppStore store;
  const SettingsPage({super.key, required this.store});

  Future<void> _pickSound(BuildContext context) async {
    final selected = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('Sonido de alarma'),
        children: [
          for (final e in soundNames.entries)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, e.key),
              child: Row(
                children: [
                  Icon(
                    store.defaultSound == e.key
                        ? Icons.check_circle
                        : Icons.circle_outlined,
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Text(e.value, style: const TextStyle(fontSize: 16)),
                ],
              ),
            ),
        ],
      ),
    );
    if (selected == null || !context.mounted) return;
    await store.setSettings(sound: selected);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sonido: ${soundNames[selected]}')));
    }
  }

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
              leading: const Icon(Icons.music_note_outlined),
              title: const Text('Sonido de alarma'),
              subtitle: Text(
                  soundNames[store.defaultSound] ?? soundNames[kDefaultSound]!),
              onTap: () => _pickSound(context),
            ),
            const Divider(),
            ListTile(
              title: const Text('Probar alarma (10 segundos)'),
              leading: const Icon(Icons.play_arrow_outlined),
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                await store.testIn10s();
                messenger.showSnackBar(
                    const SnackBar(content: Text('Sonará en 10 segundos')));
              },
            ),
            const Divider(),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text('Permisos',
                  style: TextStyle(fontWeight: FontWeight.w600)),
            ),
            ListTile(
              title: const Text('Notificaciones'),
              subtitle: const Text('Avisos y pantalla completa de la alarma'),
              leading: const Icon(Icons.notifications_outlined),
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                await AlarmPermissions.requestNotifications();
                messenger.showSnackBar(const SnackBar(
                    content: Text('Revisa el permiso de notificaciones')));
              },
            ),
            ListTile(
              title: const Text('Alarmas exactas'),
              subtitle: const Text('Necesario para que suene a la hora exacta'),
              leading: const Icon(Icons.alarm_outlined),
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                await AlarmPermissions.requestExactAlarms();
                messenger.showSnackBar(const SnackBar(
                    content: Text('Activa "Alarmas y recordatorios"')));
              },
            ),
            ListTile(
              title: const Text('Pantalla completa'),
              subtitle:
                  const Text('Mostrar la alarma sobre la pantalla bloqueada'),
              leading: const Icon(Icons.fullscreen_outlined),
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                await AlarmPermissions.requestFullScreenIntent();
                messenger.showSnackBar(const SnackBar(
                    content: Text('Permiso de pantalla completa')));
              },
            ),
          ],
        ),
      ),
    );
  }
}
