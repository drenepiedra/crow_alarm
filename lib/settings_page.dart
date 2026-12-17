import 'package:flutter/material.dart';
import 'native_extras.dart';
import 'permissions.dart';
import 'stats_page.dart';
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
          for (final e in store.soundOptions.entries)
            ListTile(
              leading: Icon(
                store.defaultSound == e.key
                    ? Icons.check_circle
                    : Icons.circle_outlined,
                size: 22,
              ),
              title: Text(e.value),
              subtitle: soundNames.containsKey(e.key)
                  ? null
                  : const Text('Grabación propia'),
              onTap: () => Navigator.pop(c, e.key),
              trailing: soundNames.containsKey(e.key)
                  ? null
                  : IconButton(
                      tooltip: 'Borrar grabación',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        Navigator.pop(c);
                        await store.removeCustomSound(e.key);
                      },
                    ),
            ),
        ],
      ),
    );
    if (selected == null || !context.mounted) return;
    await store.setSettings(sound: selected);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sonido: ${store.soundLabel(selected)}')));
    }
  }

  Future<void> _pickMinutes(
    BuildContext context, {
    required String title,
    required int current,
    required Future<void> Function(int) onPick,
  }) async {
    const values = [5, 10, 15, 20, 30];
    final selected = await showDialog<int>(
      context: context,
      builder: (c) => SimpleDialog(
        title: Text(title),
        children: [
          for (final v in values)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, v),
              child: Row(
                children: [
                  Icon(
                    current == v ? Icons.check_circle : Icons.circle_outlined,
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Text('$v minutos', style: const TextStyle(fontSize: 16)),
                ],
              ),
            ),
        ],
      ),
    );
    if (selected != null) await onPick(selected);
  }

  Future<void> _pickFade(BuildContext context) async {
    const values = [0, 3, 5, 10, 20, 30];
    final selected = await showDialog<int>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('Volumen gradual'),
        children: [
          for (final v in values)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, v),
              child: Row(
                children: [
                  Icon(
                    store.fadeSeconds == v
                        ? Icons.check_circle
                        : Icons.circle_outlined,
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Text(v == 0 ? 'Sin fundido' : 'Fundido de $v s',
                      style: const TextStyle(fontSize: 16)),
                ],
              ),
            ),
        ],
      ),
    );
    if (selected != null) await store.setSettings(fade: selected);
  }

  Future<void> _pickVibration(BuildContext context) async {
    final selected = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('Patrón de vibración'),
        children: [
          for (final e in vibrationNames.entries)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, e.key),
              child: Row(
                children: [
                  Icon(
                    store.vibrationPattern == e.key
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
    if (selected != null) await store.setSettings(vibration: selected);
  }

  Future<void> _pickAccessory(BuildContext context) async {
    final selected = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('Accesorio del cuervo'),
        children: [
          for (final e in accessoryNames.entries)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, e.key),
              child: Row(
                children: [
                  Icon(
                    store.accessory == e.key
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
    if (selected != null) await store.setSettings(acc: selected);
  }

  Future<void> _editName(BuildContext context) async {
    final controller = TextEditingController(text: store.crowName);
    final name = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Nombre del cuervo'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 18,
          decoration: const InputDecoration(hintText: 'Cuervo'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(c, controller.text),
              child: const Text('Guardar')),
        ],
      ),
    );
    controller.dispose();
    if (name != null) await store.setSettings(name: name);
  }

  Future<void> _recordSound(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await SoundRecorderBridge.requestPermission()) {
      messenger.showSnackBar(const SnackBar(
          content: Text('Concede el permiso de micrófono para grabar')));
      return;
    }
    final path = await SoundRecorderBridge.start();
    if (path == null) {
      messenger.showSnackBar(
          const SnackBar(content: Text('No se pudo iniciar la grabación')));
      return;
    }
    if (!context.mounted) {
      await SoundRecorderBridge.stop();
      return;
    }
    final keep = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (c) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('Grabando sonido'),
          content: const Row(
            children: [
              Icon(Icons.fiber_manual_record, color: Colors.red),
              SizedBox(width: 10),
              Expanded(
                  child: Text('Graba el sonido que quieras para tu alarma.')),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Descartar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Usar este sonido'),
            ),
          ],
        ),
      ),
    );
    final savedPath = await SoundRecorderBridge.stop();
    if (keep == true && savedPath != null) {
      final number = store.customSounds.length + 1;
      await store.addCustomSound(savedPath, 'Mi grabación $number');
      messenger.showSnackBar(
          const SnackBar(content: Text('Sonido guardado y seleccionado')));
    } else {
      if (savedPath != null) await SoundRecorderBridge.delete(savedPath);
      if (keep == true) {
        messenger.showSnackBar(const SnackBar(
            content: Text('La grabación fue demasiado corta. Inténtalo otra vez.')));
      }
    }
  }

  Future<void> _export(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await BackupBridge.exportJson(store.exportData());
    messenger.showSnackBar(SnackBar(
        content: Text(ok
            ? 'Copia de seguridad exportada'
            : 'No se pudo exportar la copia')));
  }

  Future<void> _import(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final raw = await BackupBridge.importJson();
    if (raw == null || !context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Importar copia de seguridad'),
        content: const Text(
            'Se reemplazarán las alarmas y ajustes actuales. ¿Continuar?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Importar')),
        ],
      ),
    );
    if (ok != true) return;
    final done = await store.importData(raw);
    messenger.showSnackBar(SnackBar(
        content: Text(done
            ? 'Copia importada correctamente'
            : 'El archivo no es una copia válida')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) => ListView(
          children: [
            const _SectionTitle('Apariencia'),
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
            const _SectionTitle('Alarma'),
            ListTile(
              leading: const Icon(Icons.music_note_outlined),
              title: const Text('Sonido de alarma'),
              subtitle: Text(store.soundLabel(store.defaultSound)),
              onTap: () => _pickSound(context),
            ),
            ListTile(
              leading: const Icon(Icons.mic_none_outlined),
              title: const Text('Grabar sonido propio'),
              subtitle: const Text('Graba hasta que pulses Detener'),
              onTap: () => _recordSound(context),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.vibration),
              title: const Text('Vibración'),
              value: store.vibrate,
              onChanged: (v) => store.setSettings(vib: v),
            ),
            ListTile(
              leading: const Icon(Icons.settings_input_component),
              title: const Text('Patrón de vibración'),
              subtitle: Text(vibrationNames[store.vibrationPattern] ?? 'Normal'),
              onTap: () => _pickVibration(context),
            ),
            ListTile(
              leading: const Icon(Icons.snooze_outlined),
              title: const Text('Posponer'),
              subtitle: Text('${store.snoozeMinutes} minutos'),
              onTap: () => _pickMinutes(
                context,
                title: 'Posponer alarma',
                current: store.snoozeMinutes,
                onPick: (v) => store.setSettings(snooze: v),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.timer_outlined),
              title: const Text('Silenciar sola'),
              subtitle: Text(
                  'Si no la atiendes, se pospone tras ${store.autoSilenceMinutes} min'),
              onTap: () => _pickMinutes(
                context,
                title: 'Silenciar automáticamente',
                current: store.autoSilenceMinutes,
                onPick: (v) => store.setSettings(autoSilence: v),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.volume_up_outlined),
              title: const Text('Volumen gradual'),
              subtitle: Text(store.fadeSeconds == 0
                  ? 'Sin fundido'
                  : '${store.fadeSeconds} segundos'),
              onTap: () => _pickFade(context),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.notifications_active_outlined),
              title: const Text('Aviso de próxima alarma'),
              subtitle: const Text('Notificación antes de que suene'),
              value: store.upcomingNotice,
              onChanged: (v) => store.setSettings(upcoming: v),
            ),
            if (store.upcomingNotice)
              ListTile(
                leading: const Icon(Icons.schedule_outlined),
                title: const Text('Avisar con antelación'),
                subtitle: Text('${store.upcomingLeadMinutes} minutos antes'),
                onTap: () => _pickMinutes(
                  context,
                  title: 'Avisar antes de la alarma',
                  current: store.upcomingLeadMinutes,
                  onPick: (v) => store.setSettings(upcomingLead: v),
                ),
              ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Con la alarma sonando: botones de volumen posponen; '
                'la notificación permite posponer o detener.',
                style: TextStyle(fontSize: 12),
              ),
            ),
            const _SectionTitle('Cuervo'),
            ListTile(
              leading: const Icon(Icons.badge_outlined),
              title: const Text('Nombre'),
              subtitle: Text(store.crowName),
              onTap: () => _editName(context),
            ),
            ListTile(
              leading: const Icon(Icons.checkroom_outlined),
              title: const Text('Accesorio'),
              subtitle: Text(accessoryNames[store.accessory] ?? 'Ninguno'),
              onTap: () => _pickAccessory(context),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.ac_unit),
              title: const Text('Protección de racha'),
              subtitle: Text(
                  '${store.freezes} congelaciones disponibles esta semana'),
              value: store.streakProtection,
              onChanged: (v) => store.setSettings(protection: v),
            ),
            ListTile(
              leading: const Icon(Icons.emoji_events_outlined),
              title: const Text('Logros y estadísticas'),
              subtitle: Text(
                  'Racha actual ${store.streak} · mejor ${store.bestStreak} · ${store.totalWakes} despertares'),
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => StatsPage(store: store))),
            ),
            const _SectionTitle('Datos'),
            ListTile(
              leading: const Icon(Icons.upload_file_outlined),
              title: const Text('Exportar copia de seguridad'),
              onTap: () => _export(context),
            ),
            ListTile(
              leading: const Icon(Icons.download_outlined),
              title: const Text('Importar copia de seguridad'),
              onTap: () => _import(context),
            ),
            const _SectionTitle('Pruebas y permisos'),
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
            ListTile(
              title: const Text('Notificaciones'),
              subtitle: const Text('Avisos y pantalla completa de la alarma'),
              leading: const Icon(Icons.notifications_outlined),
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                await AlarmPermissions.requestNotifications();
                await Future.delayed(const Duration(milliseconds: 600));
                if (!await AlarmPermissions.areNotificationsEnabled()) {
                  await AlarmPermissions.openNotificationSettings();
                  return;
                }
                messenger.showSnackBar(const SnackBar(
                    content: Text('Notificaciones activadas')));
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
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
      child: Text(text,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
    );
  }
}

