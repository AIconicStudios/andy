import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../camera_view.dart';
import '../food_db.dart';
import '../lens_engine.dart';
import '../models.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

String _mealForNow() {
  final h = DateTime.now().hour;
  if (h < 11) return 'Breakfast';
  if (h < 16) return 'Lunch';
  if (h < 22) return 'Dinner';
  return 'Snack';
}

String _portionText(double p) {
  final whole = p.floor();
  final frac = p - whole;
  final f = frac >= 0.74
      ? '¾'
      : frac >= 0.49
          ? '½'
          : frac >= 0.24
              ? '¼'
              : '';
  if (whole == 0) return f.isEmpty ? '0' : f;
  return '$whole$f';
}

/// Point the camera at a plate. Say what is on it the first time; after
/// that Andy recognises the plate and fills in your usual portions.
class FoodScanScreen extends StatefulWidget {
  const FoodScanScreen({super.key});

  @override
  State<FoodScanScreen> createState() => _FoodScanScreenState();
}

class _FoodScanScreenState extends State<FoodScanScreen> {
  final _camera = LensCamera();
  final _text = TextEditingController();
  late final _live = LiveLoop(_liveScan, () => mounted && _liveOn);
  bool _sheetOpen = false;
  PlateMatch? _hint;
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
    _text.dispose();
    super.dispose();
  }

  void _setLive(bool on) {
    AndyScope.of(context).setLensLive(on);
    setState(() => _hint = null);
    on ? _live.start() : _live.stop();
  }

  Future<void> _open({
    required List<PlatePart> parts,
    Sighting? sighting,
    Plate? known,
  }) async {
    _sheetOpen = true;
    try {
      final logged = await showAndySheet<bool>(
          context, PlateSheet(parts: parts, sighting: sighting, known: known));
      if (logged == true && mounted) {
        _text.clear();
        Navigator.pop(context, true);
      }
    } finally {
      _sheetOpen = false;
    }
  }

  Future<void> _liveScan() async {
    // While you type, wait for the snap instead.
    if (_sheetOpen || !_camera.ready || _text.text.trim().isNotEmpty) return;
    final sighting = await _camera.look();
    if (sighting == null || !mounted || _sheetOpen || !_liveOn) return;
    final s = AndyScope.of(context);
    final found = recognisePlates(s.plates, sighting.signature);
    if (isClearPlate(found)) {
      final p = found.first.plate;
      if (p.id == _lastShown &&
          DateTime.now().difference(_lastShownAt).inSeconds < 20) {
        return;
      }
      setState(() => _hint = null);
      _lastShown = p.id;
      await _open(
          parts: [for (final x in p.parts) x.copy()],
          sighting: sighting,
          known: p);
      _lastShownAt = DateTime.now();
    } else {
      setState(() {
        _hint = found.isEmpty ? null : found.first;
        _hintSighting = found.isEmpty ? null : sighting;
      });
    }
  }

  Future<void> _snap() async {
    FocusScope.of(context).unfocus();
    for (var i = 0; i < 20 && _camera.busy; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
    _sheetOpen = true;
    final sighting = _camera.ready ? await _camera.look() : null;
    _sheetOpen = false;
    if (!mounted) return;
    final s = AndyScope.of(context);
    final found = sighting == null
        ? <PlateMatch>[]
        : recognisePlates(s.plates, sighting.signature);
    final known = isClearPlate(found) ? found.first.plate : null;
    final typed = _text.text.trim();
    setState(() => _hint = null);
    if (typed.isNotEmpty) {
      // What you typed wins; a recognised plate supplies your usual amounts.
      final parts = withUsualPortions(parsePlate(typed), known);
      final sameFoods = known != null &&
          {for (final p in parts) p.foodId} ==
              {for (final p in known.parts) p.foodId};
      await _open(
          parts: parts, sighting: sighting, known: sameFoods ? known : null);
    } else if (known != null) {
      await _open(
          parts: [for (final x in known.parts) x.copy()],
          sighting: sighting,
          known: known);
    } else if (found.isNotEmpty) {
      final p = found.first.plate;
      await _open(
          parts: [for (final x in p.parts) x.copy()],
          sighting: sighting,
          known: p);
    } else {
      await _open(parts: [], sighting: sighting);
    }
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
        resizeToAvoidBottomInset: true,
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
                        tooltip: '${s.plates.length} saved plates',
                        style: IconButton.styleFrom(
                            backgroundColor: Colors.black54,
                            foregroundColor: Colors.white),
                        onPressed: () =>
                            showAndySheet(context, const SavedPlatesSheet()),
                        icon: Badge(
                          label: Text('${s.plates.length}'),
                          isLabelVisible: s.plates.isNotEmpty,
                          child: const Icon(Icons.restaurant_menu_rounded),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (live && hint != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: ActionChip(
                            backgroundColor: Colors.black87,
                            side: BorderSide.none,
                            avatar: const Icon(Icons.help_outline_rounded,
                                color: Colors.white, size: 18),
                            label: Text('Could be: ${hint.plate.title} · tap',
                                style: const TextStyle(color: Colors.white)),
                            onPressed: () {
                              final p = hint.plate;
                              setState(() => _hint = null);
                              _open(
                                  parts: [for (final x in p.parts) x.copy()],
                                  sighting: _hintSighting,
                                  known: p);
                            },
                          ),
                        ),
                      CameraCaption(
                        live && _text.text.trim().isEmpty
                            ? (s.plates.isEmpty
                                ? 'Live: no plates saved yet. Type what it is, then snap'
                                : 'Live: point at a plate you have had before')
                            : _camera.busy
                                ? 'Looking…'
                                : 'Say what is on the plate, then snap',
                        live: live && _text.text.trim().isEmpty,
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _text,
                        style: const TextStyle(color: Colors.white),
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: Colors.black54,
                          hintText: 'e.g. banku, okro soup and meat',
                          hintStyle: const TextStyle(color: Colors.white60),
                          prefixIcon: const Icon(Icons.edit_note_rounded,
                              color: Colors.white70),
                        ),
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _snap(),
                      ),
                      const SizedBox(height: 14),
                      if (_camera.ready)
                        ShutterButton(
                          busy: _camera.busy && !live,
                          onTap: _snap,
                          icon: Icons.restaurant_rounded,
                          label: 'Scan this plate',
                        )
                      else if (_camera.problem != null)
                        FilledButton.icon(
                          onPressed: _snap,
                          icon: const Icon(Icons.keyboard_rounded),
                          label: const Text('No camera: work it out from the text'),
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

/// Check and adjust what is on the plate, then log it.
class PlateSheet extends StatefulWidget {
  const PlateSheet({super.key, required this.parts, this.sighting, this.known});
  final List<PlatePart> parts;
  final Sighting? sighting;

  /// A remembered plate this is, if Andy recognised it.
  final Plate? known;

  @override
  State<PlateSheet> createState() => _PlateSheetState();
}

class _PlateSheetState extends State<PlateSheet> {
  late final List<PlatePart> _parts = [...widget.parts];
  final _add = TextEditingController();
  String _meal = _mealForNow();
  late bool _remember = widget.sighting != null || widget.known != null;
  bool _saving = false;

  int get _total => _parts.fold(0, (a, p) => a + p.total);

  @override
  void dispose() {
    _add.dispose();
    super.dispose();
  }

  void _addText(String text) {
    final parts = parsePlate(text);
    if (parts.isEmpty) return;
    setState(() {
      _parts.addAll(parts);
      _add.clear();
    });
  }

  Future<void> _log() async {
    setState(() => _saving = true);
    final s = AndyScope.of(context);
    final nav = Navigator.of(context);
    String? photo;
    final sg = widget.sighting;
    if (_remember && widget.known == null && sg != null && !kIsWeb) {
      try {
        await lens.init();
        photo = await lens.keepPhoto('plate_${newId()}', sg.thumbnail);
      } catch (_) {}
    }
    s.logPlate(
      parts: _parts,
      meal: _meal,
      known: widget.known,
      seen: sg?.signature,
      photo: photo,
      remember: _remember,
    );
    nav.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final known = widget.known;
    final sg = widget.sighting;
    final suggestions = searchFoods(_add.text);
    final unknown = _parts.where((p) => !p.known && p.kcal == 0).length;
    return SheetBody(
      title: known != null ? 'Looks like your usual' : 'Your plate',
      children: [
        if (sg != null && sg.thumbnail.isNotEmpty)
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.memory(sg.thumbnail,
                height: 140, width: double.infinity, fit: BoxFit.cover),
          ),
        if (known != null) ...[
          const SizedBox(height: 8),
          Text(
              'I recognise this plate. You have logged it ${known.logged} '
              '${known.logged == 1 ? 'time' : 'times'}, so these are your usual portions.',
              style: t.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
        ],
        const SizedBox(height: 12),
        if (_parts.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
                'I do not know this plate yet. Tell me what is on it and I will '
                'work out the calories, and recognise it next time.',
                style: t.textTheme.bodyLarge),
          ),
        for (var i = 0; i < _parts.length; i++) _partRow(i, t),
        const SizedBox(height: 6),
        TextField(
          controller: _add,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: _parts.isEmpty ? 'What is on the plate?' : 'Add something',
            hintText: 'banku, okro soup and meat',
            suffixIcon: IconButton(
              tooltip: 'Add',
              onPressed: () => _addText(_add.text),
              icon: const Icon(Icons.add_circle_rounded),
            ),
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: _addText,
        ),
        if (suggestions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final f in suggestions)
                  ActionChip(
                    label: Text('${f.name} · ${f.kcal}'),
                    onPressed: () => setState(() {
                      _parts.add(PlatePart.of(f));
                      _add.clear();
                    }),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 14),
        SegmentedButton<String>(
          showSelectedIcon: false,
          segments: [
            for (final m in meals) ButtonSegment(value: m, label: Text(m)),
          ],
          selected: {_meal},
          onSelectionChanged: (v) => setState(() => _meal = v.first),
        ),
        if (sg != null)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Remember this plate'),
            subtitle: const Text('Next time, just point the camera at it'),
            value: _remember,
            onChanged: (v) => setState(() => _remember = v),
          ),
        const SizedBox(height: 6),
        Text(
          'Calories are estimates for typical portions. Scale each part to '
          'what is really on your plate.',
          style: t.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _parts.isEmpty || _saving || unknown == _parts.length
              ? null
              : _log,
          child: Text('Log $_total kcal'),
        ),
      ],
    );
  }

  Widget _partRow(int i, ThemeData t) {
    final cs = t.colorScheme;
    final p = _parts[i];
    final f = p.food;
    return Padding(
      // Keyed by part, so a typed calorie value stays with its row when
      // another row is removed.
      key: ObjectKey(p),
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name, style: t.textTheme.titleMedium),
                  if (f != null)
                    Text('${f.kcal} kcal per ${f.portion}',
                        style: t.textTheme.bodySmall
                            ?.copyWith(color: cs.onSurfaceVariant))
                  else
                    Row(
                      children: [
                        Text('Not in my list. kcal each: ',
                            style: t.textTheme.bodySmall
                                ?.copyWith(color: cs.onSurfaceVariant)),
                        SizedBox(
                          width: 64,
                          height: 32,
                          child: TextField(
                            keyboardType: TextInputType.number,
                            style: t.textTheme.bodyMedium,
                            decoration: const InputDecoration(
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 6)),
                            onChanged: (v) =>
                                setState(() => p.kcal = int.tryParse(v) ?? 0),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Less',
              visualDensity: VisualDensity.compact,
              onPressed: p.portions <= 0.25
                  ? null
                  : () => setState(() => p.portions =
                      p.portions <= 0.5 ? 0.25 : p.portions - 0.5),
              icon: const Icon(Icons.remove_circle_outline_rounded),
            ),
            SizedBox(
              width: 58,
              child: Column(
                children: [
                  Text('× ${_portionText(p.portions)}',
                      style: t.textTheme.titleSmall),
                  Text('${p.total} kcal',
                      style: t.textTheme.labelSmall
                          ?.copyWith(color: AndyColors.fuel)),
                ],
              ),
            ),
            IconButton(
              tooltip: 'More',
              visualDensity: VisualDensity.compact,
              onPressed: p.portions >= 6
                  ? null
                  : () => setState(() => p.portions =
                      p.portions < 0.5 ? 0.5 : p.portions + 0.5),
              icon: const Icon(Icons.add_circle_outline_rounded),
            ),
            IconButton(
              tooltip: 'Remove',
              visualDensity: VisualDensity.compact,
              onPressed: () => setState(() => _parts.removeAt(i)),
              icon: Icon(Icons.close_rounded, color: cs.onSurfaceVariant, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}

/// Plates Andy remembers, with a way to forget them.
class SavedPlatesSheet extends StatelessWidget {
  const SavedPlatesSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AndyScope.of(context);
    final t = Theme.of(context);
    final cs = t.colorScheme;
    return SheetBody(
      title: 'Saved plates',
      children: [
        if (s.plates.isEmpty)
          const EmptyHint('🍛',
              'Scan a plate and say what is on it. Next time, Andy will know it on sight.')
        else
          for (final p in s.plates)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 52,
                  height: 52,
                  child: !kIsWeb && lens.photo(p.photo) != null
                      ? Image.file(lens.photo(p.photo)!, fit: BoxFit.cover)
                      : Container(
                          color: AndyColors.fuel.withValues(alpha: 0.2),
                          child: const Icon(Icons.restaurant_rounded,
                              color: AndyColors.fuel)),
                ),
              ),
              title: Text(p.title, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text('${p.total} kcal · logged ${p.logged}×',
                  style: TextStyle(color: cs.onSurfaceVariant)),
              trailing: IconButton(
                tooltip: 'Forget this plate',
                onPressed: () {
                  lens.forgetPhoto(p.photo);
                  s.removePlate(p.id);
                },
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ),
      ],
    );
  }
}
