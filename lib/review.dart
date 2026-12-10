import 'models.dart';
import 'state.dart';

/// The seven days ending on [end], summed up.
class WeekReview {
  WeekReview._(this.days);
  final List<DateTime> days;

  int avgKcal = 0;
  int daysLogged = 0;
  int daysOnTarget = 0; // within 10% of the goal
  int workouts = 0;
  int workoutMinutes = 0;
  int steps = 0;
  int bestSteps = 0;
  DateTime? bestStepDay;
  int stepGoalDays = 0;
  int peopleReached = 0;
  double? avgMood;
  int moodDays = 0;
  int habitPercent = 0;
  int waterGoalDays = 0;
  int? avgScore;
  List<int?> scores = [];
  double? weightChange;

  /// 0..1 for each life area, for the strongest and weakest call-outs.
  Map<String, double> areas = {};

  static WeekReview of(AppState s, DateTime end) {
    final last = dayOf(end);
    final r = WeekReview._(
        List.generate(7, (i) => last.subtract(Duration(days: 6 - i))));
    var kcalSum = 0, moodSum = 0, habitsDone = 0, scoreSum = 0, scoreDays = 0;
    for (final d in r.days) {
      final kcal = s.kcalOn(d);
      if (kcal > 0) {
        r.daysLogged++;
        kcalSum += kcal;
        if ((kcal - s.kcalGoal).abs() <= s.kcalGoal * 0.1) r.daysOnTarget++;
      }
      final w = s.workoutsOn(d);
      r.workouts += w.length;
      r.workoutMinutes += w.fold(0, (a, x) => a + x.minutes);
      final st = s.stepsOn(d);
      r.steps += st;
      if (st > r.bestSteps) {
        r.bestSteps = st;
        r.bestStepDay = d;
      }
      if (st >= s.stepGoal) r.stepGoalDays++;
      final m = s.mood[dk(d)];
      if (m != null) {
        r.moodDays++;
        moodSum += m;
      }
      habitsDone +=
          s.habits.where((h) => s.habitDone.contains('${dk(d)}|${h.id}')).length;
      if ((s.water[dk(d)] ?? 0) >= s.waterGoal) r.waterGoalDays++;
      final sc = s.scoreHistory[dk(d)];
      r.scores.add(sc);
      if (sc != null) {
        scoreSum += sc;
        scoreDays++;
      }
    }
    r.avgKcal = r.daysLogged == 0 ? 0 : (kcalSum / r.daysLogged).round();
    r.avgMood = r.moodDays == 0 ? null : moodSum / r.moodDays;
    r.habitPercent = s.habits.isEmpty
        ? 0
        : (habitsDone / (s.habits.length * 7) * 100).round();
    r.avgScore = scoreDays == 0 ? null : (scoreSum / scoreDays).round();
    final from = r.days.first;
    r.peopleReached = s.people
        .where((p) => p.lastContact != null && !dayOf(p.lastContact!).isBefore(from))
        .length;
    final inWeek = s.weightSeries
        .where((e) => !e.$1.isBefore(from) && !e.$1.isAfter(last))
        .toList();
    if (inWeek.length >= 2) r.weightChange = inWeek.last.$2 - inWeek.first.$2;

    r.areas = {
      'Food': r.daysLogged / 7 * 0.5 + r.daysOnTarget / 7 * 0.5,
      'Movement': ((r.workoutMinutes / s.weeklyMinutesGoal).clamp(0.0, 1.0) * 0.7 +
              r.stepGoalDays / 7 * 0.3)
          .toDouble(),
      'People': s.people.isEmpty ? 0 : r.peopleReached / s.people.length,
      'You': (r.moodDays / 7 * 0.4 + r.habitPercent / 100 * 0.4 + r.waterGoalDays / 7 * 0.2),
    };
    return r;
  }

  String get strongest =>
      (areas.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
  String get weakest =>
      (areas.entries.toList()..sort((a, b) => a.value.compareTo(b.value))).first.key;

  /// One line from Andy about the week.
  String get headline {
    final total = areas.values.fold(0.0, (a, v) => a + v) / areas.length;
    if (total >= 0.75) return 'A week to be proud of. This is what looking after yourself looks like.';
    if (total >= 0.5) return 'A solid week. You kept most of the plates spinning.';
    if (total >= 0.25) return 'A real week with real gaps. That is normal. Pick one thing to tighten.';
    return 'A quiet week for Andy. No judgement: next week starts with one small win.';
  }

  /// The one thing to focus on next week.
  String get focus => switch (weakest) {
        'Food' => 'Log every meal next week, even the messy ones. Honest beats perfect.',
        'Movement' => 'Put your workouts in the calendar like meetings, and add one 10-minute walk a day.',
        'People' => 'Message two people you have been meaning to. Two lines each.',
        _ => 'Check in with yourself every evening: mood, water, non-negotiables.',
      };
}
