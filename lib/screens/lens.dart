import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../camera_view.dart';
import '../lens_engine.dart';
import '../memories.dart';
import '../models.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

/// Point Andy at a thing. If he has seen it before, the memory pops up;
/// if not, he offers to remember it.
///
/// Snap mode checks when you tap. Live mode keeps looking while you point
/// and brings a memory up by itself; the shutter still saves new things.
class LensScreen extends StatefulWidget {
  const LensScreen({super.key});

  @override
  State<LensScreen> createState() => _LensScreenState();
}

class _LensScreenState extends State<LensScreen> {
  final _camera = LensCamera();
  late final _live = LiveLoop(_liveScan, () => mounted && _liveOn);
  bool _sheetOpen = false;

  // Live mode: what Andy half-recognises, and what he last showed.
  MemoryMatch? _hint;
  Sighting? _hintSighting;
  String? _lastShown;
  DateTime _lastShownAt = DateTime.fromMillisecondsSinceEpoch(0);

  bool get _liveOn => AndyScope.of(context).lensLive;

  @override
  void initState() {
    super.initState();
    _camera.addListener(_onCamera);
    _camera.start();
  }

  void _onCamera() {
    if (!mounted) return;
    setState(() {});
    if (_camera.ready && _liveOn) _live.start();
  }

  @override
  void dispose() {
    _live.stop();
    _camera.removeListener(_onCamera);
    _camera.dispose();
    super.dispose();
  }

  void _setLive(bool on) {
    AndyScope.of(context).setLensLive(on);
    setState(() => _hint = null);
    on ? _live.start() : _live.stop();
  }

  Future<void> _liveScan() async {
    if (_sheetOpen || !_camera.ready) return;
    final sighting = await _camera.look();
    if (sighting == null || !mounted || _sheetOpen || !_liveOn) return;
    final s = AndyScope.of(context);
    final found = recognise(s.memories, sighting.signature);
    if (isClearWinner(found)) {
      final m = found.first.memory;
      // Do not pop the same memory up again while it is still in view.
      final recent = m.id == _lastShown &&
          DateTime.now().difference(_lastShownAt).inSeconds < 20;
      if (recent) return;
      setState(() => _hint = null);
      _lastShown = m.id;
      await _showMatch(m, sighting);
      _lastShownAt = DateTime.now();
    } else {
      setState(() {
        _hint = found.isEmpty ? null : found.first;
        _hintSighting = found.isEmpty ? null : sighting;
      });
    }
  }

  Future<T?> _sheet<T>(Widget child) async {
    _sheetOpen = true;
    try {
      return await showAndySheet<T>(context, child);
    } finally {
      _sheetOpen = false;
    }
  }

  Future<void> _showMatch(Memory m, Sighting sighting) async {
    final s = AndyScope.of(context);
    final right = await _sheet<bool>(_RecallSheet(memory: m, fromLens: true));
    if (!mounted) return;
    if (right == false) {
      await _sheet(_SaveSheet(sighting: sighting));
    } else if (right == true) {
      // Each confirmed sighting teaches Andy another angle or distance.
      s.reinforceMemory(m.id, sighting.signature);
    }
  }

  Future<void> _handle(Sighting sighting) async {
    final s = AndyScope.of(context);
    final found = recognise(s.memories, sighting.signature);
    if (found.isEmpty) {
      await _sheet(_SaveSheet(sighting: sighting));
    } else if (isClearWinner(found)) {
      await _showMatch(found.first.memory, sighting);
    } else {
      // Not sure enough to announce it: offer the lookalikes instead.
      final pick = await _sheet<Object>(
          _MaybeSheet(found: found, sighting: sighting));
      if (!mounted) return;
      if (pick is Memory) {
        s.reinforceMemory(pick.id, sighting.signature);
        await _sheet(_RecallSheet(memory: pick));
      } else if (pick == false) {
        await _sheet(_SaveSheet(sighting: sighting));
      }
    }
  }

  Future<void> _snap() async {
    // In live mode a scan may be running: wait for the camera to be free.
    for (var i = 0; i < 20 && _camera.busy; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
    _sheetOpen = true; // keep live mode from jumping in
    final sighting = await _camera.look();
    _sheetOpen = false;
    if (!mounted) return;
    if (sighting == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('I could not get a clear look. Try again.')));
      return;
    }
    setState(() => _hint = null);
    await _handle(sighting);
  }

  @override
  Widget build(BuildContext context) {
    final s = AndyScope.of(context);
    final live = s.lensLive;
    final hint = _hint;
    return Theme(
      data: andyTheme(Brightness.dark),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            CameraBackdrop(camera: _camera),
            SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      IconButton.filled(
                        tooltip: 'Close',
                        style: IconButton.styleFrom(
                            backgroundColor: Colors.black54,
                            foregroundColor: Colors.white),
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                      const Spacer(),
                      LensModeToggle(live: live, onChanged: _setLive),
                      const Spacer(),
                      IconButton.filled(
                        tooltip: '${s.memories.length} saved memories',
                        style: IconButton.styleFrom(
                            backgroundColor: Colors.black54,
                            foregroundColor: Colors.white),
                        onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const MemoriesScreen())),
                        icon: Badge(
                          label: Text('${s.memories.length}'),
                          isLabelVisible: s.memories.isNotEmpty,
                          child: const Icon(Icons.auto_stories_rounded),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_camera.ready)
              SafeArea(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (live && hint != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: ActionChip(
                              backgroundColor: Colors.black87,
                              side: BorderSide.none,
                              avatar: const Icon(Icons.help_outline_rounded,
                                  color: Colors.white, size: 18),
                              label: Text(
                                  'Could be: ${hint.memory.title} · tap',
                                  style: const TextStyle(color: Colors.white)),
                              onPressed: () {
                                final sg = _hintSighting;
                                setState(() => _hint = null);
                                if (sg != null) _handle(sg);
                              },
                            ),
                          ),
                        CameraCaption(
                          live
                              ? (s.memories.isEmpty
                                  ? 'Live: nothing saved yet. Tap to save a thing'
                                  : 'Live: point at something you saved')
                              : _camera.busy
                                  ? 'Looking…'
                                  : 'Centre one thing, near or far, then tap',
                          live: live,
                        ),
                        const SizedBox(height: 18),
                        ShutterButton(
                          busy: !live && _camera.busy,
                          onTap: _snap,
                          icon: live
                              ? Icons.add_a_photo_rounded
                              : Icons.visibility_rounded,
                          label: live ? 'Snap to save something new' : 'Look at this',
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The saved photo of a memory, or a placeholder when there is none.
class MemoryPhoto extends StatelessWidget {
  const MemoryPhoto(this.memory, {super.key, this.size});
  final Memory memory;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final file = kIsWeb ? null : lens.photo(memory.photo);
    return ClipRRect(
      borderRadius: BorderRadius.circular(size == null ? 20 : 14),
      child: file != null
          ? Image.file(file,
              width: size,
              height: size ?? 200,
              fit: BoxFit.cover,
              semanticLabel: 'Photo of ${memory.title}')
          : Container(
              width: size,
              height: size ?? 120,
              color: AndyColors.fuel.withValues(alpha: 0.18),
              child: const Icon(Icons.auto_awesome_rounded,
                  color: AndyColors.fuel),
            ),
    );
  }
}

/// The pop-up: Andy recognised the thing and plays the memory back.
class _RecallSheet extends StatelessWidget {
  const _RecallSheet({required this.memory, this.fromLens = false});
  final Memory memory;
  final bool fromLens;

  @override
  Widget build(BuildContext context) {
    final s = AndyScope.of(context);
    final t = Theme.of(context);
    final cs = t.colorScheme;
    return SheetBody(
      title: memory.title,
      children: [
        SizedBox(width: double.infinity, child: MemoryPhoto(memory)),
        const SizedBox(height: 16),
        Text(fromLens && memory.note.isNotEmpty ? 'YOU TOLD ME' : 'MEMORY',
            style: t.textTheme.labelSmall?.copyWith(
                color: AndyColors.brand,
                fontWeight: FontWeight.w800,
                letterSpacing: 2)),
        const SizedBox(height: 6),
        Text(
            memory.note.isEmpty
                ? (fromLens ? 'I know this one.' : 'Saved so I recognise it.')
                : memory.note,
            style: t.textTheme.titleLarge
                ?.copyWith(height: 1.35, fontWeight: FontWeight.w600)),
        if (memory.remindAt != null) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                  memory.remindAt!.isAfter(DateTime.now())
                      ? Icons.alarm_rounded
                      : Icons.alarm_on_rounded,
                  size: 20,
                  color: AndyColors.brand),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  memory.remindAt!.isAfter(DateTime.now())
                      ? 'Alarm set for ${whenText(memory.remindAt!)}'
                      : 'Reminded you on ${whenText(memory.remindAt!)}',
                  style: t.textTheme.bodyLarge
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        Text('Saved ${ago(memory.created).toLowerCase()}',
            style: t.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
        const SizedBox(height: 20),
        if (fromLens)
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 52),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16))),
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Not this'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('That\'s it'),
                ),
              ),
            ],
          )
        else
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                      foregroundColor: cs.error,
                      minimumSize: const Size(0, 52),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16))),
                  onPressed: () {
                    lens.forgetPhoto(memory.photo);
                    s.removeMemory(memory.id);
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Forget'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    showAndySheet(context, _SaveSheet(editing: memory));
                  },
                  icon: const Icon(Icons.edit_rounded),
                  label: const Text('Edit'),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// Andy is not certain: show the lookalikes and let the user decide.
/// Pops with the chosen [Memory], or `false` for "none of these".
class _MaybeSheet extends StatelessWidget {
  const _MaybeSheet({required this.found, required this.sighting});
  final List<MemoryMatch> found;
  final Sighting sighting;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    return SheetBody(
      title: found.length == 1 ? 'This could be…' : 'This could be one of these',
      children: [
        Text('I am not certain. Tap the right one and I will learn it better.',
            style:
                t.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
        const SizedBox(height: 14),
        for (final m in found)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Panel(
              padding: EdgeInsets.zero,
              child: InkWell(
                onTap: () => Navigator.pop(context, m.memory),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      MemoryPhoto(m.memory, size: 64),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(m.memory.title,
                                style: t.textTheme.titleMedium),
                            Text('${m.percent}% alike',
                                style: t.textTheme.bodySmall
                                    ?.copyWith(color: cs.onSurfaceVariant)),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded,
                          color: cs.onSurfaceVariant),
                    ],
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 6),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 52),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16))),
          onPressed: () => Navigator.pop(context, false),
          child: const Text('None of these. Save as new'),
        ),
      ],
    );
  }
}

/// Save a new memory for a sighting, or edit the words of an existing one.
class _SaveSheet extends StatefulWidget {
  const _SaveSheet({this.sighting, this.editing})
      : assert(sighting != null || editing != null);
  final Sighting? sighting;
  final Memory? editing;

  @override
  State<_SaveSheet> createState() => _SaveSheetState();
}

class _SaveSheetState extends State<_SaveSheet> {
  late final TextEditingController _title, _note;
  bool _saving = false;
  DateTime? _remindAt;

  @override
  void initState() {
    super.initState();
    final labels = widget.sighting?.signature.labels ?? const {};
    _title = TextEditingController(
        text: widget.editing?.title ??
            (labels.isEmpty ? '' : labels.keys.first));
    _note = TextEditingController(text: widget.editing?.note ?? '');
    _remindAt = widget.editing?.remindAt;
  }

  DateTime get _defaultAlarm {
    final t = DateTime.now().add(const Duration(days: 1));
    return DateTime(t.year, t.month, t.day, 9);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final at = _remindAt ?? _defaultAlarm;
    final d = await showDatePicker(
      context: context,
      initialDate: at.isBefore(now) ? now : at,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365 * 3)),
    );
    if (d != null) {
      setState(() =>
          _remindAt = DateTime(d.year, d.month, d.day, at.hour, at.minute));
    }
  }

  Future<void> _pickTime() async {
    final at = _remindAt ?? _defaultAlarm;
    final t = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(at));
    if (t != null) {
      setState(() => _remindAt =
          DateTime(at.year, at.month, at.day, t.hour, t.minute));
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  // Only a name is required: a note and an alarm are both optional.
  bool get _valid => _title.text.trim().isNotEmpty && !_saving;

  Future<void> _save() async {
    setState(() => _saving = true);
    final s = AndyScope.of(context);
    final nav = Navigator.of(context);
    final editing = widget.editing;
    if (editing != null) {
      s.updateMemory(
          editing.id, _title.text.trim(), _note.text.trim(), _remindAt);
    } else {
      final id = newId();
      final photo = await lens.keepPhoto(id, widget.sighting!.thumbnail);
      s.addMemory(Memory(
        id: id,
        title: _title.text.trim(),
        note: _note.text.trim(),
        photo: photo,
        created: DateTime.now(),
        signatures: [widget.sighting!.signature],
        remindAt: _remindAt,
      ));
    }
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final sighting = widget.sighting;
    return SheetBody(
      title: widget.editing != null ? 'Edit memory' : 'I don\'t know this yet',
      children: [
        if (sighting != null && sighting.thumbnail.isNotEmpty) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Image.memory(sighting.thumbnail,
                height: 160, width: double.infinity, fit: BoxFit.cover),
          ),
          const SizedBox(height: 14),
        ],
        TextField(
          controller: _title,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'What is it?'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _note,
          minLines: 2,
          maxLines: 5,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Note (optional)',
            alignLabelWithHint: true,
            hintText: 'Leave empty if the name is enough.',
          ),
        ),
        const SizedBox(height: 4),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.alarm_rounded),
          title: const Text('Set an alarm for this'),
          subtitle: Text(_remindAt == null
              ? 'I will notify you at a date and time you choose'
              : _remindAt!.isBefore(DateTime.now())
                  ? 'That time has passed. Pick a new one.'
                  : whenText(_remindAt!)),
          value: _remindAt != null,
          onChanged: (on) =>
              setState(() => _remindAt = on ? _defaultAlarm : null),
        ),
        if (_remindAt != null)
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.calendar_month_rounded, size: 18),
                  label: Text(whenText(_remindAt!).split(',').first),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickTime,
                  icon: const Icon(Icons.schedule_rounded, size: 18),
                  label: Text(whenText(_remindAt!).split(', ').last),
                ),
              ),
            ],
          ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: _valid ? _save : null,
          child: Text(widget.editing != null ? 'Save' : 'Remember this'),
        ),
      ],
    );
  }
}

/// Everything Andy has been asked to remember.
class MemoriesScreen extends StatefulWidget {
  const MemoriesScreen({super.key});

  @override
  State<MemoriesScreen> createState() => _MemoriesScreenState();
}

class _MemoriesScreenState extends State<MemoriesScreen> {
  @override
  void initState() {
    super.initState();
    lens.init().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = AndyScope.of(context);
    final t = Theme.of(context);
    final cs = t.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Memories')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
        children: [
          if (s.memories.isEmpty)
            const EmptyHint('🔍',
                'Nothing saved yet. Point me at a book, your TV, a gift, anything, and tell me what it means to you.')
          else
            for (final m in s.memories)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Panel(
                  padding: EdgeInsets.zero,
                  child: InkWell(
                    onTap: () =>
                        showAndySheet(context, _RecallSheet(memory: m)),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          MemoryPhoto(m, size: 64),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(m.title, style: t.textTheme.titleMedium),
                                const SizedBox(height: 2),
                                Text(
                                    [
                                      if (m.remindAt != null &&
                                          m.remindAt!.isAfter(DateTime.now()))
                                        '⏰ ${whenText(m.remindAt!)}',
                                      if (m.note.isNotEmpty) m.note,
                                    ].join('  ·  ').isEmpty
                                        ? 'Saved ${ago(m.created).toLowerCase()}'
                                        : [
                                            if (m.remindAt != null &&
                                                m.remindAt!
                                                    .isAfter(DateTime.now()))
                                              '⏰ ${whenText(m.remindAt!)}',
                                            if (m.note.isNotEmpty) m.note,
                                          ].join('  ·  '),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: t.textTheme.bodyMedium?.copyWith(
                                        color: cs.onSurfaceVariant,
                                        height: 1.3)),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded,
                              color: cs.onSurfaceVariant),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
