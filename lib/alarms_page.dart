import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'store.dart';
import 'theme.dart';

class AlarmsPage extends StatelessWidget {
  final AppStore store;
  const AlarmsPage({super.key, required this.store});

  Future<void> _edit(BuildContext context, [CrowAlarm? existing]) async {
    final result = await Navigator.push<CrowAlarm>(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => AlarmEditorPage(store: store, existing: existing),
      ),
    );
    if (result != null) await store.upsert(result);
  }

  Future<void> _sleepFor(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final minutes = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Dormir…',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text('El cuervo calcula la hora de despertar por ti.',
                  style: TextStyle(
                      color: Theme.of(c)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.6))),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final m in const [20, 90, 360, 420, 450, 480, 540])
                    ActionChip(
                      label: Text(fmtDuration(m),
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 16)),
                      onPressed: () => Navigator.pop(c, m),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (minutes == null) return;
    final a = await store.sleepFor(minutes);
    messenger.showSnackBar(SnackBar(
        content: Text(
            'Alarma a las ${fmtTime(a.hour, a.minute, store.use24h)} (${fmtDuration(minutes)} de sueño)')));
  }

  String _daysText(CrowAlarm a) => a.days.isEmpty
      ? (a.date != null ? fmtDate(a.date!, weekday: true) : 'Una vez')
      : (a.days.length == 7
          ? 'Todos los días'
          : (a.days.length == 5 && !a.days.contains(6) && !a.days.contains(7)
              ? 'Entre semana'
              : (a.days.toList()..sort())
                  .map((d) => dayLetters[d - 1])
                  .join(' ')));

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Alarmas')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kAccent,
        foregroundColor: const Color(0xFF141414),
        onPressed: () => _edit(context),
        icon: const Icon(Icons.add),
        label: const Text('Nueva',
            style: TextStyle(fontWeight: FontWeight.w900)),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              CrowCard(
                onTap: () => _sleepFor(context),
                child: Row(
                  children: [
                    const Icon(Icons.bedtime_outlined),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Dormir X horas',
                              style: TextStyle(
                                  fontWeight: FontWeight.w900, fontSize: 16)),
                          Text('Elige cuánto dormir y te despierto',
                              style: TextStyle(
                                  fontSize: 13,
                                  color: cs.onSurface.withValues(alpha: 0.6))),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (store.alarms.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 60),
                  child: Center(
                      child: Text('Aún no hay alarmas',
                          style: TextStyle(
                              color: cs.onSurface.withValues(alpha: 0.5)))),
                ),
              for (final a in store.alarms)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Dismissible(
                    key: ValueKey(a.id),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      decoration: BoxDecoration(
                          color: kRed, borderRadius: BorderRadius.circular(22)),
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 24),
                      child:
                          const Icon(Icons.delete_outline, color: Colors.white),
                    ),
                    onDismissed: (_) => _removeWithUndo(context, a),
                    child: _AlarmTile(
                      alarm: a,
                      store: store,
                      daysText: _daysText(a),
                      onTap: () => _edit(context, a),
                      onDelete: () => _removeWithUndo(context, a),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  void _removeWithUndo(BuildContext context, CrowAlarm a) {
    final messenger = ScaffoldMessenger.of(context);
    store.remove(a);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content:
            Text('Alarma ${fmtTime(a.hour, a.minute, store.use24h)} borrada'),
        action: SnackBarAction(
          label: 'Deshacer',
          onPressed: () => store.upsert(a),
        ),
      ));
  }
}

class _AlarmTile extends StatelessWidget {
  final CrowAlarm alarm;
  final AppStore store;
  final String daysText;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  const _AlarmTile({
    required this.alarm,
    required this.store,
    required this.daysText,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final a = alarm;
    final faded = cs.onSurface.withValues(alpha: a.enabled ? 0.6 : 0.3);
    final skipped =
        a.skipUntil != null && a.skipUntil!.isAfter(DateTime.now());
    return CrowCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(18, 12, 6, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fmtTime(a.hour, a.minute, store.use24h),
                  style: TextStyle(
                    fontSize: 38,
                    height: 1.1,
                    fontWeight: FontWeight.w900,
                    color: a.enabled
                        ? cs.onSurface
                        : cs.onSurface.withValues(alpha: 0.3),
                  ),
                ),
                Text(
                  [
                    if (a.label.isNotEmpty) a.label,
                    daysText,
                    if (skipped) 'Próxima saltada',
                  ].join(' · '),
                  style: TextStyle(fontWeight: FontWeight.w700, color: faded),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (a.missions.isEmpty)
                      Text('Sin misión',
                          style: TextStyle(fontSize: 12, color: faded)),
                    for (final m in a.missions)
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(missionIcons[m], size: 15, color: faded),
                        const SizedBox(width: 2),
                        Text(missionNames[m] ?? m,
                            style: TextStyle(fontSize: 12, color: faded)),
                      ]),
                    if (a.loud)
                      Icon(Icons.campaign_outlined, size: 16, color: faded),
                    if (a.patrol > 0)
                      Icon(Icons.security,
                          size: 16, color: faded),
                  ],
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Más opciones',
            onSelected: (v) async {
              if (v == 'skip') {
                await store.skipNext(a);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(a.days.isEmpty
                        ? 'Alarma saltada y desactivada'
                        : 'Se saltará la próxima vez que suene'),
                  ));
                }
              } else if (v == 'delete') {
                onDelete();
              }
            },
            itemBuilder: (_) => [
              if (a.enabled)
                const PopupMenuItem(
                    value: 'skip', child: Text('Saltar la próxima')),
              const PopupMenuItem(value: 'delete', child: Text('Eliminar')),
            ],
          ),
          Switch(value: a.enabled, onChanged: (v) => store.toggle(a, v)),
        ],
      ),
    );
  }
}

/// Editor de alarma a pantalla completa: rueda de hora, días, misiones
/// encadenadas, sonido, modo extra fuerte y patrulla.
class AlarmEditorPage extends StatefulWidget {
  final AppStore store;
  final CrowAlarm? existing;
  const AlarmEditorPage({super.key, required this.store, this.existing});

  @override
  State<AlarmEditorPage> createState() => _AlarmEditorPageState();
}

class _AlarmEditorPageState extends State<AlarmEditorPage> {
  late int _hour, _minute;
  late Set<int> _days;
  DateTime? _date;
  late List<String> _missions;
  String? _sound;
  late bool _loud;
  late int _patrol;
  late final TextEditingController _label;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _hour = e?.hour ?? 7;
    _minute = e?.minute ?? 0;
    _days = {...?e?.days};
    // Una fecha que ya pasó no se vuelve a mostrar al editar.
    _date = (e != null && e.hasFutureDate) ? e.date : null;
    _missions = e == null ? ['math'] : [...e.missions];
    _sound = e?.sound;
    _loud = e?.loud ?? false;
    _patrol = e?.patrol ?? 0;
    _label = TextEditingController(text: e?.label ?? '');
  }

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  void _toggleMission(String m) {
    setState(() {
      if (_missions.contains(m)) {
        _missions.remove(m);
      } else if (_missions.length < kMaxMissions) {
        _missions.add(m);
      } else {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(
              content: Text('Máximo 3 misiones por alarma')));
      }
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDialog<DateTime>(
      context: context,
      builder: (_) => _DatePickerDialog(
        initial: _date ?? today,
        first: today,
      ),
    );
    if (picked == null) return;
    setState(() {
      _date = picked;
      _days.clear(); // una fecha concreta es de una sola vez
    });
  }

  void _save() {
    final e = widget.existing;
    final d = _date;
    if (d != null &&
        !DateTime(d.year, d.month, d.day, _hour, _minute)
            .isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
            content: Text('Esa fecha y hora ya pasaron. Elige otra.')));
      return;
    }
    Navigator.pop(
      context,
      CrowAlarm(
        id: e?.id ?? widget.store.newId(),
        hour: _hour,
        minute: _minute,
        days: _days,
        date: _days.isEmpty ? _date : null,
        label: _label.text.trim(),
        missions: _missions,
        sound: _sound,
        enabled: e?.enabled ?? true,
        loud: _loud,
        patrol: _patrol,
      ),
    );
  }

  Widget _section(String title, {String? trailing}) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
        child: Row(
          children: [
            Expanded(
              child: Text(title,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w900)),
            ),
            if (trailing != null)
              Text(trailing,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w700)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final store = widget.store;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Nueva alarma' : 'Editar alarma'),
        actions: [
          TextButton(
            onPressed: _save,
            child: const Text('Guardar',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        // Margen extra abajo para no quedar pegado a la barra de gestos.
        padding: EdgeInsets.fromLTRB(
            16, 0, 16, 48 + MediaQuery.viewPaddingOf(context).bottom),
        children: [
          CrowCard(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: SizedBox(
              height: 190,
              child: CupertinoTheme(
                data: CupertinoThemeData(
                  brightness: Theme.of(context).brightness,
                  textTheme: CupertinoTextThemeData(
                    dateTimePickerTextStyle: TextStyle(
                        fontFamily: kFont,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface),
                  ),
                ),
                child: CupertinoDatePicker(
                  mode: CupertinoDatePickerMode.time,
                  use24hFormat: store.use24h,
                  itemExtent: 44,
                  initialDateTime: DateTime(2000, 1, 1, _hour, _minute),
                  onDateTimeChanged: (d) {
                    _hour = d.hour;
                    _minute = d.minute;
                  },
                ),
              ),
            ),
          ),
          _section('Nombre'),
          TextField(
            controller: _label,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            scrollPadding: const EdgeInsets.only(bottom: 160),
            decoration: InputDecoration(
              hintText: 'Ej.: Gimnasio (opcional)',
              prefixIcon: const Icon(Icons.edit_outlined),
              filled: true,
              fillColor: cs.surfaceContainerHighest,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none),
            ),
          ),
          _section('Repetir',
              trailing: _days.isNotEmpty
                  ? null
                  : (_date != null ? 'Solo ese día' : 'Una sola vez')),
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
                  onTap: () => setState(() {
                    _days.contains(i) ? _days.remove(i) : _days.add(i);
                    if (_days.isNotEmpty) _date = null;
                  }),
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
          const SizedBox(height: 12),
          Material(
            color: _date != null ? kAccent : cs.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: _pickDate,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                child: Row(
                  children: [
                    Icon(Icons.event,
                        color: _date != null
                            ? const Color(0xFF141414)
                            : cs.onSurface),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _date == null
                            ? 'O elige un día concreto del calendario'
                            : 'El ${weekdayShort[_date!.weekday - 1]} ${_date!.day} de ${monthLong[_date!.month - 1]}${_date!.year == DateTime.now().year ? '' : ' de ${_date!.year}'}',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: _date != null
                                ? const Color(0xFF141414)
                                : cs.onSurface),
                      ),
                    ),
                    if (_date != null)
                      IconButton(
                        tooltip: 'Quitar fecha',
                        icon: const Icon(Icons.close,
                            color: Color(0xFF141414)),
                        onPressed: () => setState(() => _date = null),
                      )
                    else
                      const Padding(
                        padding: EdgeInsets.only(right: 8),
                        child: Icon(Icons.chevron_right),
                      ),
                  ],
                ),
              ),
            ),
          ),
          _section('Misiones para apagarla',
              trailing: '${_missions.length} de $kMaxMissions'),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 0.85,
            children: [
              for (final m in missionNames.keys.where((k) => k != 'none'))
                _MissionTile(
                  id: m,
                  order: _missions.indexOf(m),
                  onTap: () => _toggleMission(m),
                ),
            ],
          ),
          if (_missions.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                  'Sin misión: se podrá apagar con un toque (y posponer).',
                  style: TextStyle(
                      fontSize: 13,
                      color: cs.onSurface.withValues(alpha: 0.6))),
            ),
          _section('Sonido'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: Text(
                    'Predeterminado (${store.soundLabel(store.defaultSound)})'),
                selected: _sound == null,
                showCheckmark: false,
                onSelected: (_) => setState(() => _sound = null),
              ),
              for (final e in store.soundOptions.entries)
                ChoiceChip(
                  label: Text(e.value),
                  selected: _sound == e.key,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _sound = e.key),
                ),
            ],
          ),
          const SizedBox(height: 12),
          CrowCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.campaign_outlined),
                  title: const Text('Extra fuerte',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: const Text('Sube el volumen al máximo al sonar'),
                  value: _loud,
                  onChanged: (v) => setState(() => _loud = v),
                ),
                ListTile(
                  leading: const Icon(Icons.security),
                  title: const Text('Patrulla del cuervo',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: Text(_patrol == 0
                      ? 'Desactivada'
                      : '$_patrol ${_patrol == 1 ? 'comprobación' : 'comprobaciones'} cada 10 min'),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<int>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: 0, label: Text('No')),
                        ButtonSegment(value: 1, label: Text('1 vez')),
                        ButtonSegment(value: 2, label: Text('2 veces')),
                      ],
                      selected: {_patrol},
                      onSelectionChanged: (sel) =>
                          setState(() => _patrol = sel.first),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MissionTile extends StatelessWidget {
  final String id;
  final int order; // -1 = no seleccionada
  final VoidCallback onTap;
  const _MissionTile(
      {required this.id, required this.order, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final selected = order >= 0;
    return Material(
      color: selected ? kAccent : cs.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Stack(
          children: [
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(missionIcons[id],
                      size: 28,
                      color: selected ? const Color(0xFF141414) : cs.onSurface),
                  const SizedBox(height: 4),
                  Text(missionNames[id] ?? id,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: selected
                              ? const Color(0xFF141414)
                              : cs.onSurface)),
                ],
              ),
            ),
            if (selected)
              Positioned(
                right: 6,
                top: 6,
                child: CircleAvatar(
                  radius: 10,
                  backgroundColor: const Color(0xFF141414),
                  child: Text('${order + 1}',
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: Colors.white)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Calendario sencillo en español para elegir un día (sin días pasados).
class _DatePickerDialog extends StatefulWidget {
  final DateTime initial;
  final DateTime first;
  const _DatePickerDialog({required this.initial, required this.first});

  @override
  State<_DatePickerDialog> createState() => _DatePickerDialogState();
}

class _DatePickerDialogState extends State<_DatePickerDialog> {
  late DateTime _month; // día 1 del mes visible
  late DateTime _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.initial.isBefore(widget.first)
        ? widget.first
        : widget.initial;
    _month = DateTime(_selected.year, _selected.month);
  }

  bool get _canGoBack => _month.isAfter(
      DateTime(widget.first.year, widget.first.month));

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final lead = _month.weekday - 1; // lunes primero
    return AlertDialog(
      contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Mes anterior',
                  onPressed: _canGoBack
                      ? () => setState(() =>
                          _month = DateTime(_month.year, _month.month - 1))
                      : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    '${monthLong[_month.month - 1][0].toUpperCase()}${monthLong[_month.month - 1].substring(1)} ${_month.year}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                ),
                IconButton(
                  tooltip: 'Mes siguiente',
                  onPressed: () => setState(() =>
                      _month = DateTime(_month.year, _month.month + 1)),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                for (final l in dayLetters)
                  Expanded(
                    child: Center(
                      child: Text(l,
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: cs.onSurface.withValues(alpha: 0.5))),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (var i = 0; i < lead; i++) const SizedBox.shrink(),
                for (var d = 1; d <= daysInMonth; d++)
                  _dayCell(DateTime(_month.year, _month.month, d), cs),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _selected),
          child: const Text('Elegir'),
        ),
      ],
    );
  }

  Widget _dayCell(DateTime day, ColorScheme cs) {
    final past = day.isBefore(widget.first);
    final selected = day == _selected;
    final today = day == widget.first;
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        color: selected ? kAccent : Colors.transparent,
        shape: CircleBorder(
            side: today && !selected
                ? const BorderSide(color: kAccent, width: 2)
                : BorderSide.none),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: past ? null : () => setState(() => _selected = day),
          child: Center(
            child: Text(
              '${day.day}',
              style: TextStyle(
                fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
                color: past
                    ? cs.onSurface.withValues(alpha: 0.25)
                    : (selected ? const Color(0xFF141414) : cs.onSurface),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
