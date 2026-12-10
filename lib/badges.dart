import 'models.dart';
import 'state.dart';

/// A milestone worth celebrating. Progress is worked out from what is
/// already logged, so nothing extra has to be tracked.
class Milestone {
  const Milestone(this.id, this.emoji, this.title, this.detail, this.target,
      this.progress);
  final String id;
  final String emoji;
  final String title;
  final String detail;
  final int target;
  final int Function(AppState s) progress;

  bool earned(AppState s) => progress(s) >= target;
}

/// Longest run of consecutive days among [days] (date keys).
int longestRun(Iterable<String> days) {
  final sorted = days.map(DateTime.parse).map(dayOf).toSet().toList()..sort();
  var best = 0, run = 0;
  DateTime? prev;
  for (final d in sorted) {
    run = prev != null && d.difference(prev).inDays == 1 ? run + 1 : 1;
    if (run > best) best = run;
    prev = d;
  }
  return best;
}

/// Most distinct days with a workout inside any 7-day window.
int bestWeekOfWorkouts(AppState s) {
  final days = s.workouts.map((w) => dayOf(w.time)).toSet().toList()..sort();
  var best = 0;
  for (var i = 0; i < days.length; i++) {
    var n = 0;
    for (var j = i; j < days.length && days[j].difference(days[i]).inDays < 7; j++) {
      n++;
    }
    if (n > best) best = n;
  }
  return best;
}

final milestones = <Milestone>[
  Milestone('first_meal', '🍽️', 'First bite', 'Log your first meal', 1,
      (s) => s.foods.length),
  Milestone('fuel_week', '📒', 'Honest week', 'Log food 7 days in a row', 7,
      (s) => longestRun(s.foods.map((f) => dk(f.time)))),
  Milestone('first_workout', '👟', 'Showed up', 'Finish your first workout', 1,
      (s) => s.workouts.length),
  Milestone('three_a_week', '🔥', 'Three in a week',
      'Work out on 3 days within one week', 3, bestWeekOfWorkouts),
  Milestone('ten_sessions', '💪', 'Ten sessions',
      'Finish 10 guided bodyweight workouts', 10,
      (s) => s.workouts.where((w) => w.type == 'Bodyweight').length),
  Milestone('level_up', '📈', 'Level up', 'Move up to a harder exercise', 1,
      (s) => s.levelUps),
  Milestone('step_goal', '👣', 'Goal getter', 'Hit your step goal once', 1,
      (s) => s.steps.values.any((v) => v >= s.stepGoal) ? 1 : 0),
  Milestone('step_week', '🚶', 'Walking week', 'Hit your step goal 7 days in a row', 7,
      (s) => longestRun(
          s.steps.entries.where((e) => e.value >= s.stepGoal).map((e) => e.key))),
  Milestone('marathon', '🏅', 'Marathon walked',
      'Walk 42 km in total, about 56,000 steps', 56260,
      (s) => s.steps.values.fold(0, (a, v) => a + v)),
  Milestone('hydrated', '💧', 'Hydrated', 'Reach your water goal on 7 days', 7,
      (s) => s.water.values.where((v) => v >= s.waterGoal).length),
  Milestone('mood_14', '🙂', 'Honest with yourself',
      'Check in with your mood on 14 days', 14, (s) => s.mood.length),
  Milestone('circle_five', '🫂', 'Circle of five',
      'Have 5 people on track at once', 5,
      (s) => s.people.where((p) => !p.overdue).length),
  Milestone('proof_10', '🏺', 'Full jar', 'Put 10 things in the proof jar', 10,
      (s) => s.proofs.length),
  Milestone('words_10', '📚', 'Word collector', 'Save 10 words', 10,
      (s) => s.savedWords.length),
  Milestone('puzzle_7', '🧩', 'Puzzle week', 'Solve the daily puzzle 7 days in a row', 7,
      (s) => s.puzzleBest),
  Milestone('alarm_5', '⏰', 'Early riser', 'Beat the brain alarm 5 times', 5,
      (s) => s.alarmsBeaten),
  Milestone('memories_5', '🔍', 'Memory keeper', 'Save 5 memories with the lens', 5,
      (s) => s.memories.length),
  Milestone('plates_5', '🍛', 'Regular', 'Have Andy remember 5 plates', 5,
      (s) => s.plates.length),
  Milestone('weigh_10', '⚖️', 'Keeping count', 'Log your weight 10 times', 10,
      (s) => s.weights.length),
  Milestone('great_day', '🌟', 'Great day', 'Score 80 or more in a day', 80,
      (s) => s.scoreHistory.values.fold(0, (a, v) => v > a ? v : a)),
];

Milestone milestoneById(String id) => milestones.firstWhere((m) => m.id == id);

Set<String> earnedBadgeIds(AppState s) =>
    {for (final m in milestones) if (m.earned(s)) m.id};
