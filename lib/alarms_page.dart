import 'package:flutter/material.dart';
import 'store.dart';

class AlarmsPage extends StatelessWidget {
  final AppStore store;
  const AlarmsPage({super.key, required this.store});

  Future<void> _edit(BuildContext context, [CrowAlarm? existing]) async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
          hour: existing?.hour ?? TimeOfDay.now().hour,
          minute: existing?.minute ?? TimeOfDay.now().minute),
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: store.use24h),
        child: child!,
      ),
    );
    if (t == null || !context.mounted) return;

    final days = <int>{...?existing?.days};
    final label = TextEditingController(text: existing?.label ?? '');
    String mission = existing?.mission ?? 'math';
    String? sound = existing?.sound;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setS) => AlertDialog(
          title: Text(fmtTime(t.hour, t.minute, store.use24h)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: label,
                  decoration:
                      const InputDecoration(hintText: 'Nombre (opcional)'),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 6,
                  children: [
                    for (int i = 1; i <= 7; i++)
                      FilterChip(
                        label: Text(dayLetters[i - 1]),
                        selected: days.contains(i),
                        showCheckmark: false,
                        onSelected: (v) =>
                            setS(() => v ? days.add(i) : days.remove(i)),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(days.isEmpty ? 'Una sola vez' : 'Se repite',
                    style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 16),
                const Text('Misión para apagarla',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final e in missionNames.entries)
                      ChoiceChip(
                        label: Text(e.value),
                        selected: mission == e.key,
                        showCheckmark: false,
                        onSelected: (_) => setS(() => mission = e.key),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text('Sonido',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: [
                    ChoiceChip(
                      label: Text(
                          'Predeterminado (${store.soundLabel(store.defaultSound)})'),
                      selected: sound == null,
                      showCheckmark: false,
                      onSelected: (_) => setS(() => sound = null),
                    ),
                    for (final e in store.soundOptions.entries)
                      ChoiceChip(
                        label: Text(e.value),
                        selected: sound == e.key,
                        showCheckmark: false,
                        onSelected: (_) => setS(() => sound = e.key),
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Cancelar')),
            TextButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Guardar')),
          ],
        ),
      ),
    );
    final labelText = label.text.trim();
    label.dispose();
    if (ok != true) return;

    await store.upsert(CrowAlarm(
      id: existing?.id ?? store.newId(),
      hour: t.hour,
      minute: t.minute,
      days: days,
      label: labelText,
      mission: mission,
      sound: sound,
      enabled: existing?.enabled ?? true,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Alarmas')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _edit(context),
        child: const Icon(Icons.add),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          if (store.alarms.isEmpty) {
            return Center(
                child: Text('Aún no hay alarmas',
                    style:
                        TextStyle(color: cs.onSurface.withValues(alpha: 0.5))));
          }
          return ListView.separated(
            itemCount: store.alarms.length,
            separatorBuilder: (_, __) =>
                Divider(height: 1, color: cs.onSurface.withValues(alpha: 0.1)),
            itemBuilder: (_, i) {
              final a = store.alarms[i];
              final sub = [
                if (a.label.isNotEmpty) a.label,
                missionNames[a.mission] ?? '',
                store.soundLabel(a.sound ?? store.defaultSound),
                if (a.skipUntil != null && a.skipUntil!.isAfter(DateTime.now()))
                  'Próxima saltada',
                a.days.isEmpty
                    ? 'Una vez'
                    : (a.days.length == 7
                        ? 'Todos los días'
                        : (a.days.toList()..sort())
                            .map((d) => dayLetters[d - 1])
                            .join(' ')),
              ].join(' · ');
              return Dismissible(
                key: ValueKey(a.id),
                direction: DismissDirection.endToStart,
                background: Container(
                  color: cs.onSurface,
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 24),
                  child: Icon(Icons.delete_outline, color: cs.surface),
                ),
                onDismissed: (_) {
                  final messenger = ScaffoldMessenger.of(context);
                  store.remove(a);
                  messenger
                    ..hideCurrentSnackBar()
                    ..showSnackBar(SnackBar(
                      content: Text(
                          'Alarma ${fmtTime(a.hour, a.minute, store.use24h)} borrada'),
                      action: SnackBarAction(
                        label: 'Deshacer',
                        onPressed: () => store.upsert(a),
                      ),
                    ));
                },
                child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
                  onTap: () => _edit(context, a),
                  title: Text(
                    fmtTime(a.hour, a.minute, store.use24h),
                    style: TextStyle(
                      fontSize: 38,
                      fontWeight: FontWeight.w700,
                      color: a.enabled
                          ? cs.onSurface
                          : cs.onSurface.withValues(alpha: 0.3),
                    ),
                  ),
                  subtitle: Text(sub),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PopupMenuButton<String>(
                        tooltip: 'Más opciones',
                        onSelected: (v) async {
                          if (v == 'skip') {
                            await store.skipNext(a);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(a.days.isEmpty
                                      ? 'Alarma saltada y desactivada'
                                      : 'Se saltará la próxima vez que suene'),
                                ),
                              );
                            }
                          } else if (v == 'delete') {
                            final messenger = ScaffoldMessenger.of(context);
                            await store.remove(a);
                            messenger.showSnackBar(SnackBar(
                              content: Text(
                                  'Alarma ${fmtTime(a.hour, a.minute, store.use24h)} borrada'),
                              action: SnackBarAction(
                                label: 'Deshacer',
                                onPressed: () => store.upsert(a),
                              ),
                            ));
                          }
                        },
                        itemBuilder: (_) => [
                          if (a.enabled)
                            const PopupMenuItem(
                              value: 'skip',
                              child: Text('Saltar la próxima'),
                            ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Text('Eliminar'),
                          ),
                        ],
                      ),
                      Switch(
                          value: a.enabled,
                          onChanged: (v) => store.toggle(a, v)),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
