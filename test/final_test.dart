import 'package:andy/backup.dart';
import 'package:andy/badges.dart';
import 'package:andy/body.dart';
import 'package:andy/models.dart';
import 'package:andy/reminders.dart';
import 'package:andy/review.dart';
import 'package:andy/state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> fresh() async {
  final s = AppState();
  await s.load();
  s.finishOnboarding('Sam', 2000);
  return s;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('calorie goal', () {
    test('needs sex, age and height first', () async {
      final s = await fresh();
      expect(suggestedGoal(s), isNull);
    });

    test('Mifflin-St Jeor, scaled for activity and aim', () async {
      final s = await fresh();
      s.updateSettings(weightKg: 80);
      s.setProfile(sex: 'm', age: 30, heightCm: 180, activity: 2, goalType: 0);
      // BMR = 800 + 1125 - 150 + 5 = 1780; x1.55 = 2759
      expect(maintenanceCalories(s), 2759);
      expect(suggestedGoal(s), 2750);
      s.setProfile(goalType: -1);
      expect(suggestedGoal(s), 2250);
      s.setProfile(goalType: 1);
      expect(suggestedGoal(s), 3050);
    });

    test('never suggests an unsafe low goal', () async {
      final s = await fresh();
      s.updateSettings(weightKg: 45);
      s.setProfile(sex: 'f', age: 60, heightCm: 150, activity: 0, goalType: -1);
      expect(suggestedGoal(s), 1200);
    });
  });

  test('weight log sets current weight and reports change', () async {
    final s = await fresh();
    final now = DateTime.now();
    s.logWeight(82, on: now.subtract(const Duration(days: 20)));
    s.logWeight(80.5, on: now);
    expect(s.weightKg, 80.5);
    expect(s.weightChange(30), closeTo(-1.5, 1e-9));
    expect(s.weightSeries.length, 2);
    s.removeWeight(dk(now));
    expect(s.weightSeries.length, 1);
  });

  group('badges', () {
    test('longest run of days', () {
      expect(longestRun(['2026-01-01', '2026-01-02', '2026-01-04']), 2);
      expect(longestRun(['2026-01-31', '2026-02-01', '2026-02-02']), 3);
      expect(longestRun([]), 0);
    });

    test('earned badges are announced once', () async {
      final s = await fresh();
      expect(s.unlockedBadges, isEmpty);
      s.addFood('Banku', 480, 'Lunch');
      expect(s.unlockedBadges, contains('first_meal'));
      expect(s.newBadges.value, contains('first_meal'));
      s.newBadges.value = [];
      s.addFood('Egg', 78, 'Snack');
      expect(s.newBadges.value, isEmpty);
    });

    test('every badge has a reachable target', () async {
      final s = await fresh();
      final ids = <String>{};
      for (final m in milestones) {
        expect(ids.add(m.id), true);
        expect(m.target, greaterThan(0));
        expect(m.progress(s), greaterThanOrEqualTo(0));
      }
    });

    test('an existing user gets earlier badges quietly after updating', () async {
      SharedPreferences.setMockInitialValues({
        'andy_state_v1':
            '{"onboarded":true,"name":"Sam","foods":[{"id":"1","name":"Egg","kcal":78,"meal":"Snack","time":"2026-01-01T08:00:00.000"}]}'
      });
      final s = AppState();
      await s.load();
      expect(s.unlockedBadges, contains('first_meal'));
      expect(s.newBadges.value, isEmpty);
    });
  });

  test('the day\'s life score is remembered', () async {
    final s = await fresh();
    s.addWater(8);
    expect(s.scoreHistory[dk(DateTime.now())], s.lifeScore);
  });

  test('week in review adds up the last seven days', () async {
    final s = await fresh();
    s.addFood('Plate', 2000, 'Lunch');
    s.addWorkout('Run', 40, 1);
    s.steps[dk(DateTime.now())] = s.stepGoal;
    s.setMood(4);
    s.addPerson('Ama', 7);
    s.markContacted(s.people.first.id);
    final r = WeekReview.of(s, DateTime.now());
    expect(r.days.length, 7);
    expect(r.daysLogged, 1);
    expect(r.daysOnTarget, 1);
    expect(r.avgKcal, 2000);
    expect(r.workouts, 1);
    expect(r.workoutMinutes, 40);
    expect(r.stepGoalDays, 1);
    expect(r.peopleReached, 1);
    expect(r.avgMood, 4);
    expect(r.areas.keys, ['Food', 'Movement', 'People', 'You']);
    expect(r.areas.values.every((v) => v >= 0 && v <= 1), true);
    expect(r.focus, isNotEmpty);
    expect(r.strongest, 'People');
  });

  test('the week in review notification comes on Sunday evening', () async {
    final s = await fresh();
    final plan = planReminders(s, DateTime.now().copyWith(hour: 6, minute: 0));
    final review = plan.where((r) => r.id == 300).toList();
    expect(review.length, 1);
    expect(review.single.when.weekday, DateTime.sunday);
    expect(review.single.when.hour, 19);
    s.setReminderCategory('review', false);
    expect(planReminders(s, DateTime.now()).any((r) => r.id == 300), false);
  });

  group('backup', () {
    test('round trip restores everything', () async {
      final s = await fresh();
      s.addFood('Banku', 480, 'Lunch');
      s.addPerson('Ama', 7);
      s.logWeight(77);
      s.recordStepCounter(1000);
      final file = Backup.encode(s);

      final other = await fresh();
      other.restore(Backup.decode(file)!);
      expect(other.name, 'Sam');
      expect(other.foods.single.name, 'Banku');
      expect(other.people.single.name, 'Ama');
      expect(other.weightKg, 77);
      expect(other.stepRaw, -1); // the new phone's counter starts over
      expect(other.newBadges.value, isEmpty);
    });

    test('rejects files that are not Andy backups', () {
      expect(Backup.decode('not json'), isNull);
      expect(Backup.decode('{"format":"other","data":{}}'), isNull);
      expect(Backup.decode('[1,2]'), isNull);
    });

    test('delete everything returns to a fresh install', () async {
      final s = await fresh();
      s.addFood('Banku', 480, 'Lunch');
      s.logWeight(90);
      await s.eraseEverything();
      expect(s.onboarded, false);
      expect(s.foods, isEmpty);
      expect(s.weights, isEmpty);
      expect(s.unlockedBadges, isEmpty);
      final again = AppState();
      await again.load();
      expect(again.onboarded, false);
      expect(again.foods, isEmpty);
    });
  });
}
