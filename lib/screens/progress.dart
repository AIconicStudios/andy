import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../andy_brain.dart';
import '../backup.dart';
import '../badges.dart';
import '../body.dart';
import '../lens_engine.dart';
import '../models.dart';
import '../review.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

const _moodFaces = ['😞', '😕', '😐', '🙂', '😁'];
const _monthShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];

String _kg(double v) => v.toStringAsFixed(1);

// ---- weight --------------------------------------------------------------------

/// Current weight, recent change and the trend, on the Me tab.
class WeightPanel extends StatelessWidget {
  const WeightPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AndyScope.of(context);
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final series = s.weightSeries;
    final recent = series
        .where((e) => DateTime.now().difference(e.$1).inDays <= 90)
        .toList();
    final change = s.weightChange(30);
    final target = s.targetWeight;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(series.isEmpty ? 'Weight' : '${_kg(series.last.$2)} kg',
                        style: t.textTheme.headlineSmall),
                    Text(
                      series.isEmpty
                          ? 'Log it once a week, same time of day. Trends matter, days do not.'
                          : [
                              if (change != null)
                                '${change > 0 ? '+' : ''}${_kg(change)} kg in 30 days',
                              if (target != null)
                                '${_kg((series.last.$2 - target).abs())} kg to your ${_kg(target)} kg goal',
                            ].join(' · '),
                      style: t.textTheme.bodySmall
                          ?.copyWith(color: cs.onSurfaceVariant, height: 1.35),
                    ),
                  ],
                ),
              ),
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                onPressed: () => showAndySheet(context, const LogWeightSheet()),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Log'),
              ),
            ],
          ),
          if (recent.length >= 2) ...[
            const SizedBox(height: 14),
            Text('Weight, last 90 days',
                style: t.textTheme.labelMedium
                    ?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: 6),
            SizedBox(
              height: 150,
              child: WeightChart(points: recent, target: target),
            ),
          ],
        ],
      ),
    );
  }
}

/// A single-series line of weight over time. Tap or drag to read a day.
class WeightChart extends StatefulWidget {
  const WeightChart({super.key, required this.points, this.target});
  final List<(DateTime, double)> points;
  final double? target;

  @override
  State<WeightChart> createState() => _WeightChartState();
}

class _WeightChartState extends State<WeightChart> {
  int? _focus;

  void _pick(Offset at, Size size) {
    final pts = widget.points;
    if (pts.length < 2) return;
    final first = pts.first.$1, last = pts.last.$1;
    final span = max(1, last.difference(first).inHours);
    var best = 0;
    var bestDx = double.infinity;
    for (var i = 0; i < pts.length; i++) {
      final x = _WeightPainter.left +
          (size.width - _WeightPainter.left - _WeightPainter.right) *
              pts[i].$1.difference(first).inHours /
              span;
      final dx = (x - at.dx).abs();
      if (dx < bestDx) {
        bestDx = dx;
        best = i;
      }
    }
    setState(() => _focus = best);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pts = widget.points;
    if (pts.length < 2) return const SizedBox.shrink();
    final f = _focus;
    return Semantics(
      label: 'Weight chart. From ${_kg(pts.first.$2)} kg to ${_kg(pts.last.$2)} kg.',
      child: LayoutBuilder(
        builder: (context, box) => GestureDetector(
          onTapDown: (d) => _pick(d.localPosition, box.biggest),
          onHorizontalDragUpdate: (d) => _pick(d.localPosition, box.biggest),
          onHorizontalDragEnd: (_) => setState(() => _focus = null),
          child: CustomPaint(
            size: box.biggest,
            painter: _WeightPainter(
              points: pts,
              target: widget.target,
              focus: f,
              line: AndyColors.brand,
              grid: cs.outlineVariant,
              text: cs.onSurfaceVariant,
              strong: cs.onSurface,
              surface: cs.surfaceContainer,
            ),
          ),
        ),
      ),
    );
  }
}

class _WeightPainter extends CustomPainter {
  _WeightPainter({
    required this.points,
    required this.target,
    required this.focus,
    required this.line,
    required this.grid,
    required this.text,
    required this.strong,
    required this.surface,
  });
  static const left = 34.0, right = 44.0, top = 10.0, bottom = 18.0;
  final List<(DateTime, double)> points;
  final double? target;
  final int? focus;
  final Color line, grid, text, strong, surface;

  void _label(Canvas c, String s, Offset at, Color color,
      {bool bold = false, TextAlign align = TextAlign.left}) {
    final tp = TextPainter(
      text: TextSpan(
          text: s,
          style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
              fontFeatures: const [FontFeature.tabularFigures()])),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = switch (align) {
      TextAlign.right => at.dx - tp.width,
      TextAlign.center => at.dx - tp.width / 2,
      _ => at.dx,
    };
    tp.paint(c, Offset(dx, at.dy - tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final values = [for (final p in points) p.$2, ?target];
    var lo = values.reduce(min), hi = values.reduce(max);
    if (hi - lo < 2) {
      final mid = (hi + lo) / 2;
      lo = mid - 1;
      hi = mid + 1;
    }
    final pad = (hi - lo) * 0.12;
    lo -= pad;
    hi += pad;
    final w = size.width - left - right, h = size.height - top - bottom;
    final first = points.first.$1, last = points.last.$1;
    final span = max(1, last.difference(first).inHours);
    Offset at(DateTime d, double v) => Offset(
        left + w * d.difference(first).inHours / span,
        top + h * (1 - (v - lo) / (hi - lo)));

    // Recessive grid: three hairlines with their values.
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i < 3; i++) {
      final v = lo + (hi - lo) * (i + 0.5) / 3;
      final y = top + h * (1 - (v - lo) / (hi - lo));
      canvas.drawLine(Offset(left, y), Offset(left + w, y), gridPaint);
      _label(canvas, v.toStringAsFixed(0), Offset(left - 6, y), text,
          align: TextAlign.right);
    }
    _label(canvas, '${first.day} ${_monthShort[first.month - 1]}',
        Offset(left, size.height - 6), text);
    _label(canvas, '${last.day} ${_monthShort[last.month - 1]}',
        Offset(left + w, size.height - 6), text, align: TextAlign.right);

    // Goal as a dashed reference line, labelled at its end.
    final tg = target;
    if (tg != null) {
      final y = top + h * (1 - (tg - lo) / (hi - lo));
      for (var x = left; x < left + w; x += 8) {
        canvas.drawLine(Offset(x, y), Offset(min(x + 4, left + w), y),
            Paint()
              ..color = text
              ..strokeWidth = 1);
      }
      _label(canvas, 'goal', Offset(left + w + 6, y), text);
    }

    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final p = at(points[i].$1, points[i].$2);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = line
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round);

    // The latest value is labelled directly; a tapped day gets a crosshair.
    final end = at(last, points.last.$2);
    canvas.drawCircle(end, 6, Paint()..color = surface);
    canvas.drawCircle(end, 4, Paint()..color = line);
    if (focus == null) {
      _label(canvas, _kg(points.last.$2), end + const Offset(8, 0), strong,
          bold: true);
    } else {
      final f = points[focus!];
      final p = at(f.$1, f.$2);
      canvas.drawLine(Offset(p.dx, top), Offset(p.dx, top + h),
          Paint()
            ..color = text
            ..strokeWidth = 1);
      canvas.drawCircle(p, 6, Paint()..color = surface);
      canvas.drawCircle(p, 4, Paint()..color = line);
      final label =
          '${_kg(f.$2)} kg · ${f.$1.day} ${_monthShort[f.$1.month - 1]}';
      final tp = TextPainter(
        text: TextSpan(
            text: label,
            style: TextStyle(
                color: strong, fontSize: 12, fontWeight: FontWeight.w700)),
        textDirection: TextDirection.ltr,
      )..layout();
      final bx = (p.dx - tp.width / 2 - 6).clamp(0.0, size.width - tp.width - 12);
      final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(bx, 0, tp.width + 12, tp.height + 6),
          const Radius.circular(6));
      canvas.drawRRect(rect, Paint()..color = surface);
      canvas.drawRRect(
          rect,
          Paint()
            ..color = grid
            ..style = PaintingStyle.stroke);
      tp.paint(canvas, Offset(bx + 6, 3));
    }
  }

  @override
  bool shouldRepaint(_WeightPainter old) =>
      old.points != points || old.focus != focus || old.target != target;
}

class LogWeightSheet extends StatefulWidget {
  const LogWeightSheet({super.key});

  @override
  State<LogWeightSheet> createState() => _LogWeightSheetState();
}

class _LogWeightSheetState extends State<LogWeightSheet> {
  late final TextEditingController _kgField, _target;
  bool _init = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Runs again whenever the app state changes; set the fields up once.
    if (_init) return;
    _init = true;
    final s = AndyScope.of(context);
    _kgField = TextEditingController(text: _kg(s.weightKg));
    _target = TextEditingController(
        text: s.targetWeight == null ? '' : _kg(s.targetWeight!));
  }

  @override
  void dispose() {
    _kgField.dispose();
    _target.dispose();
    super.dispose();
  }

  double? _parse(String v) {
    final d = double.tryParse(v.replaceAll(',', '.').trim());
    return d == null || d < 25 || d > 300 ? null : d;
  }

  @override
  Widget build(BuildContext context) {
    final s = AndyScope.of(context);
    final t = Theme.of(context);
    final recent = s.weightSeries.reversed.take(5).toList();
    final kg = _parse(_kgField.text);
    final number = [
      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
    ];
    return SheetBody(
      title: 'Log weight',
      children: [
        TextField(
          controller: _kgField,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: number,
          decoration: const InputDecoration(labelText: 'Today', suffixText: 'kg'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _target,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: number,
          decoration: const InputDecoration(
              labelText: 'Goal weight (optional)', suffixText: 'kg'),
        ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: kg == null
              ? null
              : () {
                  final target = _parse(_target.text);
                  s.setProfile(
                      targetWeight: target, clearTarget: target == null);
                  s.logWeight(kg);
                  HapticFeedback.lightImpact();
                  Navigator.pop(context);
                },
          child: const Text('Save'),
        ),
        if (recent.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Recent', style: t.textTheme.titleSmall),
          for (final (d, v) in recent)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text('${_kg(v)} kg'),
              subtitle: Text('${d.day} ${_monthShort[d.month - 1]} ${d.year}'),
              trailing: IconButton(
                tooltip: 'Delete this entry',
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: () => s.removeWeight(dk(d)),
              ),
            ),
        ],
      ],
    );
  }
}

// ---- calorie goal calculator ----------------------------------------------------

/// Works out a daily calorie goal. Pops with the goal when applied.
class BodySheet extends StatefulWidget {
  const BodySheet({super.key});

  @override
  State<BodySheet> createState() => _BodySheetState();
}

class _BodySheetState extends State<BodySheet> {
  late final TextEditingController _age, _height, _weight;
  bool _init = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    final s = AndyScope.of(context);
    _age = TextEditingController(text: s.age > 0 ? '${s.age}' : '');
    _height = TextEditingController(text: s.heightCm > 0 ? '${s.heightCm}' : '');
    _weight = TextEditingController(text: s.weightKg.round().toString());
  }

  @override
  void dispose() {
    _age.dispose();
    _height.dispose();
    _weight.dispose();
    super.dispose();
  }

  void _update() {
    final s = AndyScope.of(context);
    final age = int.tryParse(_age.text);
    final height = int.tryParse(_height.text);
    final weight = double.tryParse(_weight.text);
    s.setProfile(
      age: age != null && age >= 13 && age <= 100 ? age : 0,
      heightCm: height != null && height >= 120 && height <= 230 ? height : 0,
    );
    if (weight != null && weight >= 30 && weight <= 250) {
      s.updateSettings(weightKg: weight);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AndyScope.of(context);
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final keep = maintenanceCalories(s);
    final goal = suggestedGoal(s);
    final digits = [FilteringTextInputFormatter.digitsOnly];
    return SheetBody(
      title: 'Your calorie goal',
      children: [
        SegmentedButton<String>(
          showSelectedIcon: false,
          emptySelectionAllowed: true,
          segments: const [
            ButtonSegment(value: 'f', label: Text('Female')),
            ButtonSegment(value: 'm', label: Text('Male')),
          ],
          selected: {if (s.sex.isNotEmpty) s.sex},
          onSelectionChanged: (v) =>
              s.setProfile(sex: v.isEmpty ? '' : v.first),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _age,
                keyboardType: TextInputType.number,
                inputFormatters: digits,
                decoration: const InputDecoration(labelText: 'Age'),
                onChanged: (_) => _update(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _height,
                keyboardType: TextInputType.number,
                inputFormatters: digits,
                decoration: const InputDecoration(
                    labelText: 'Height', suffixText: 'cm'),
                onChanged: (_) => _update(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _weight,
                keyboardType: TextInputType.number,
                inputFormatters: digits,
                decoration: const InputDecoration(
                    labelText: 'Weight', suffixText: 'kg'),
                onChanged: (_) => _update(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text('How active are you?', style: t.textTheme.titleSmall),
        RadioGroup<int>(
          groupValue: s.activity,
          onChanged: (v) {
            if (v != null) s.setProfile(activity: v);
          },
          child: Column(
            children: [
              for (var i = 0; i < activityLevels.length; i++)
                RadioListTile<int>(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: i,
                  title: Text(activityLevels[i].$1),
                  subtitle: Text(activityLevels[i].$2),
                ),
            ],
          ),
        ),
        Text('Your aim', style: t.textTheme.titleSmall),
        const SizedBox(height: 8),
        SegmentedButton<int>(
          showSelectedIcon: false,
          segments: [
            for (final e in goalTypes.entries)
              ButtonSegment(value: e.key, label: Text(e.value.$1)),
          ],
          selected: {s.goalType},
          onSelectionChanged: (v) => s.setProfile(goalType: v.first),
        ),
        const SizedBox(height: 16),
        Panel(
          color: AndyColors.fuel.withValues(alpha: 0.12),
          child: goal == null
              ? Text('Fill in the details above and I will work it out.',
                  style: t.textTheme.bodyLarge)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$goal kcal a day', style: t.textTheme.headlineSmall),
                    const SizedBox(height: 4),
                    Text(
                      'You burn about $keep a day. ${goalTypes[s.goalType]!.$2}. '
                      'This is an estimate from the Mifflin-St Jeor formula: watch '
                      'your weight for two weeks and adjust.',
                      style: t.textTheme.bodySmall
                          ?.copyWith(color: cs.onSurfaceVariant, height: 1.35),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: goal == null
              ? null
              : () {
                  s.updateSettings(kcalGoal: goal);
                  Navigator.pop(context, goal);
                },
          child: Text(goal == null ? 'Use this goal' : 'Use $goal kcal'),
        ),
      ],
    );
  }
}

// ---- mood history ------------------------------------------------------------------

/// The last 14 days of mood check-ins, oldest first.
class MoodStrip extends StatelessWidget {
  const MoodStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AndyScope.of(context);
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final today = dayOf(DateTime.now());
    final days =
        List.generate(14, (i) => today.subtract(Duration(days: 13 - i)));
    if (days.every((d) => s.mood[dk(d)] == null)) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        Text('Last 14 days',
            style: t.textTheme.labelMedium?.copyWith(color: cs.onSurfaceVariant)),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final d in days)
              Expanded(
                child: Semantics(
                  label: s.mood[dk(d)] == null
                      ? 'No check-in'
                      : 'Mood ${s.mood[dk(d)]} of 5',
                  child: Center(
                    child: s.mood[dk(d)] == null
                        ? Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                                color: cs.outlineVariant,
                                shape: BoxShape.circle),
                          )
                        : Text(_moodFaces[s.mood[dk(d)]! - 1],
                            style: const TextStyle(fontSize: 16)),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

// ---- weekly review --------------------------------------------------------------

class WeekReviewScreen extends StatelessWidget {
  const WeekReviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AndyScope.of(context);
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final r = WeekReview.of(s, DateTime.now());
    final first = r.days.first, last = r.days.last;
    String range() =>
        '${first.day} ${_monthShort[first.month - 1]} – ${last.day} ${_monthShort[last.month - 1]}';

    Widget tile(String emoji, String value, String label) => Panel(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 26)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(value, style: t.textTheme.titleLarge),
                    Text(label,
                        style: t.textTheme.bodySmall
                            ?.copyWith(color: cs.onSurfaceVariant)),
                  ],
                ),
              ),
            ],
          ),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Your week')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
        children: [
          Text(range(),
              style: t.textTheme.labelLarge?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 6),
          Text(r.headline, style: t.textTheme.headlineSmall),
          const SizedBox(height: 16),
          if (r.avgScore != null) ...[
            Text('Life score, day by day', style: t.textTheme.titleMedium),
            const SizedBox(height: 8),
            Panel(
              child: WeekBars(
                days: r.days,
                values: [for (final v in r.scores) v ?? 0],
                color: AndyColors.brand,
                height: 90,
              ),
            ),
            const SizedBox(height: 6),
            Text('Average ${r.avgScore} of 100',
                style: t.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: 16),
          ],
          tile('🍽️', r.daysLogged == 0 ? 'No meals logged' : '${r.avgKcal} kcal a day',
              '${r.daysLogged} of 7 days logged · ${r.daysOnTarget} within 10% of your goal'),
          const SizedBox(height: 10),
          tile('💪', '${r.workouts} ${r.workouts == 1 ? 'workout' : 'workouts'}',
              '${r.workoutMinutes} of ${s.weeklyMinutesGoal} active minutes'),
          const SizedBox(height: 10),
          tile('👣', '${thousands(r.steps)} steps',
              '${r.stepGoalDays} days at goal${r.bestStepDay == null ? '' : ' · best ${thousands(r.bestSteps)} on ${const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][r.bestStepDay!.weekday - 1]}'}'),
          const SizedBox(height: 10),
          tile('🫂', '${r.peopleReached} of ${s.people.length} people',
              'reached this week'),
          const SizedBox(height: 10),
          tile(
              r.avgMood == null ? '🙂' : _moodFaces[(r.avgMood!.round() - 1).clamp(0, 4)],
              r.avgMood == null ? 'No mood check-ins' : 'Mood ${r.avgMood!.toStringAsFixed(1)} of 5',
              '${r.moodDays} check-ins · non-negotiables ${r.habitPercent}% done · water goal on ${r.waterGoalDays} days'),
          if (r.weightChange != null) ...[
            const SizedBox(height: 10),
            tile('⚖️', '${r.weightChange! > 0 ? '+' : ''}${_kg(r.weightChange!)} kg',
                'weight change this week'),
          ],
          const SizedBox(height: 18),
          Panel(
            color: AndyColors.self.withValues(alpha: 0.12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Strongest: ${r.strongest}', style: t.textTheme.titleMedium),
                const SizedBox(height: 10),
                Text('Next week, focus on ${r.weakest.toLowerCase()}',
                    style: t.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(r.focus, style: t.textTheme.bodyMedium?.copyWith(height: 1.35)),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(worthForToday(),
              textAlign: TextAlign.center,
              style: t.textTheme.titleMedium?.copyWith(
                  fontStyle: FontStyle.italic, color: cs.onSurfaceVariant)),
        ],
      ),
    );
  }
}

// ---- badges -------------------------------------------------------------------------

class BadgesScreen extends StatelessWidget {
  const BadgesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AndyScope.of(context);
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final earned = milestones.where((m) => s.unlockedBadges.contains(m.id)).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Badges')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
        children: [
          Text('$earned of ${milestones.length} earned',
              style: t.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text('Every one of these is just looking after yourself, on repeat.',
              style: t.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.95,
            children: [
              for (final m in milestones)
                () {
                  final got = s.unlockedBadges.contains(m.id);
                  final p = m.progress(s).clamp(0, m.target);
                  return Semantics(
                    label: '${m.title}. ${m.detail}. ${got ? 'Earned' : '$p of ${m.target}'}',
                    child: Panel(
                      color: got ? AndyColors.fuel.withValues(alpha: 0.14) : null,
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Opacity(
                            opacity: got ? 1 : 0.35,
                            child: Text(m.emoji, style: const TextStyle(fontSize: 34)),
                          ),
                          const Spacer(),
                          Text(m.title, style: t.textTheme.titleSmall),
                          Text(m.detail,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: t.textTheme.bodySmall
                                  ?.copyWith(color: cs.onSurfaceVariant)),
                          const SizedBox(height: 6),
                          if (got)
                            Text('Earned ✓',
                                style: t.textTheme.labelMedium
                                    ?.copyWith(color: AndyColors.self))
                          else
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: p / m.target,
                                minHeight: 5,
                                color: AndyColors.brand,
                                backgroundColor: cs.surfaceContainerHighest,
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                }(),
            ],
          ),
        ],
      ),
    );
  }
}

/// Shows a celebration whenever a badge is unlocked, anywhere in the app.
class BadgeCelebrations extends StatefulWidget {
  const BadgeCelebrations(
      {super.key, required this.state, required this.messenger, required this.child});
  final AppState state;
  final GlobalKey<ScaffoldMessengerState> messenger;
  final Widget child;

  @override
  State<BadgeCelebrations> createState() => _BadgeCelebrationsState();
}

class _BadgeCelebrationsState extends State<BadgeCelebrations> {
  @override
  void initState() {
    super.initState();
    widget.state.newBadges.addListener(_show);
  }

  @override
  void dispose() {
    widget.state.newBadges.removeListener(_show);
    super.dispose();
  }

  void _show() {
    final ids = widget.state.newBadges.value;
    if (ids.isEmpty) return;
    widget.state.newBadges.value = [];
    final m = milestoneById(ids.last);
    HapticFeedback.mediumImpact();
    widget.messenger.currentState?.showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 4),
      content: Text(
          '${m.emoji}  Badge earned: ${m.title}${ids.length > 1 ? ' (+${ids.length - 1} more)' : ''}'),
    ));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

// ---- your data ------------------------------------------------------------------

/// Backup, restore and delete, for the settings sheet.
class DataSection extends StatelessWidget {
  const DataSection({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AndyScope.of(context);
    final t = Theme.of(context);
    final cs = t.colorScheme;

    Future<void> restore() async {
      final messenger = ScaffoldMessenger.of(context);
      try {
        final data = await Backup.pick();
        if (data == null || !context.mounted) return;
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Restore this backup?'),
            content: const Text(
                'Everything in Andy now will be replaced by the backup.'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel')),
              FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Restore')),
            ],
          ),
        );
        if (ok == true) {
          s.restore(data);
          messenger.showSnackBar(
              const SnackBar(content: Text('Backup restored.')));
        }
      } on FormatException {
        messenger.showSnackBar(const SnackBar(
            content: Text('That file is not an Andy backup.')));
      } catch (_) {
        messenger.showSnackBar(
            const SnackBar(content: Text('Could not open that file.')));
      }
    }

    Future<void> erase() async {
      final nav = Navigator.of(context);
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Delete everything?'),
          content: const Text(
              'Every meal, workout, person, memory, photo and setting will be '
              'deleted from this phone. This cannot be undone. Make a backup '
              'first if you might want it back.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep my data')),
            FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.error),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Delete everything')),
          ],
        ),
      );
      if (ok != true) return;
      nav.popUntil((r) => r.isFirst);
      await lens.forgetAllPhotos();
      await s.eraseEverything();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Your data', style: t.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
            'Everything stays on this phone. Android also backs Andy up with '
            'your Google account. Save your own copy to move it anywhere.',
            style: t.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => Backup.export(s),
                icon: const Icon(Icons.upload_file_rounded),
                label: const Text('Back up'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: restore,
                icon: const Icon(Icons.restore_rounded),
                label: const Text('Restore'),
              ),
            ),
          ],
        ),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: cs.error),
          onPressed: erase,
          icon: const Icon(Icons.delete_forever_rounded),
          label: const Text('Delete all my data'),
        ),
      ],
    );
  }
}
