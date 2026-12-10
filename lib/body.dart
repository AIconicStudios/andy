import 'state.dart';

const activityLevels = [
  ('Mostly sitting', 'Desk job, little exercise', 1.2),
  ('Lightly active', 'On your feet some of the day, or light exercise', 1.375),
  ('Active', 'Exercise 3 to 5 days a week', 1.55),
  ('Very active', 'Hard exercise most days', 1.725),
  ('Athlete', 'Physical job plus daily training', 1.9),
];

const goalTypes = {
  -1: ('Lose weight', 'About 0.5 kg a week'),
  0: ('Stay where I am', 'Maintain'),
  1: ('Build muscle', 'A small surplus with your workouts'),
};

/// Daily calories to burn at rest and through the day, from the
/// Mifflin-St Jeor equation. Null until sex, age and height are known.
int? maintenanceCalories(AppState s) {
  if (s.sex.isEmpty || s.age <= 0 || s.heightCm <= 0) return null;
  final bmr = 10 * s.weightKg +
      6.25 * s.heightCm -
      5 * s.age +
      (s.sex == 'm' ? 5 : -161);
  return (bmr * activityLevels[s.activity.clamp(0, 4)].$3).round();
}

/// A daily calorie goal for the chosen aim, rounded to 50.
int? suggestedGoal(AppState s) {
  final keep = maintenanceCalories(s);
  if (keep == null) return null;
  final adjusted = keep + switch (s.goalType) { -1 => -500, 1 => 300, _ => 0 };
  // Never suggest a goal low enough to be unsafe without a doctor.
  final floor = s.sex == 'm' ? 1500 : 1200;
  return ((adjusted < floor ? floor : adjusted) / 50).round() * 50;
}
