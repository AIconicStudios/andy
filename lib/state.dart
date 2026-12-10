import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'alarms.dart';
import 'badges.dart';
import 'exercises.dart';
import 'food_db.dart';
import 'memories.dart';
import 'models.dart';

/// Everything Andy knows, persisted on the device as one JSON document.
class AppState extends ChangeNotifier {
  static const _key = 'andy_state_v1';

  bool loaded = false;
  bool onboarded = false;

  String name = '';
  int kcalGoal = 2200;
  double weightKg = 70;
  int weeklyMinutesGoal = 150;
  int waterGoal = 8;
  ThemeMode themeMode = ThemeMode.system;
  String themeName = 'ember'; // id of an AndyPalette
  bool blackDark = false; // true black instead of charcoal in dark mode
  bool lensLive = false; // the lens checks continuously instead of on tap
  bool remindersOn = true;
  Set<String> remindersOff = {}; // categories switched off

  /// Called after every change, so reminders can be rescheduled.
  void Function(AppState)? onChanged;

  List<FoodEntry> foods = [];
  List<Workout> workouts = [];
  List<Person> people = [];
  List<Habit> habits = [];
  List<Proof> proofs = [];
  List<Memory> memories = []; // newest first
  List<Plate> plates = []; // remembered meals, newest first
  List<WakeAlarm> alarms = [];
  List<String> savedWords = []; // dictionary bookmarks, oldest first

  // Daily puzzle: letters tried on [puzzleDay], and the run of days solved.
  String puzzleDay = '';
  String puzzleDoneDay = ''; // the day the puzzle was last won or lost
  int puzzleLevel = 1; // 0 gentle, 1 hard, 2 brutal
  String puzzleGuesses = '';
  String puzzleLastWin = '';
  int puzzleStreak = 0;
  int puzzleBest = 0;

  // Training plan: weekdays (1 = Monday), reminder time, chosen variations.
  Set<int> trainDays = {1, 3, 5};
  int trainHour = 18;
  int trainMinute = 0;
  Map<String, String> variants = {...defaultVariants};
  List<SetLog> setLogs = [];
  String lastRoutine = ''; // id of the last routine finished
  String lastTrainDay = '';
  Map<String, int> extraSets = {}; // slot -> sets added by progress

  // Body: used for the calorie goal calculator and the weight log.
  String sex = ''; // 'm', 'f' or '' if not given
  int age = 0;
  int heightCm = 0;
  int activity = 1; // index into activityLevels
  int goalType = 0; // -1 lose, 0 keep, 1 gain
  double? targetWeight;
  Map<String, double> weights = {}; // dateKey -> kg

  // History and milestones.
  Map<String, int> scoreHistory = {}; // dateKey -> life score that day
  int alarmsBeaten = 0;
  int levelUps = 0;
  Set<String> unlockedBadges = {};

  /// Badges unlocked since the app last showed them.
  final newBadges = ValueNotifier<List<String>>([]);

  // Steps: daily totals, and the phone's raw counter when last read.
  Map<String, int> steps = {};
  int stepRaw = -1;
  int stepGoal = 8000;
  Set<String> habitDone = {}; // "<dateKey>|<habitId>"
  Map<String, int> mood = {}; // dateKey -> 1..5
  Map<String, int> water = {}; // dateKey -> glasses

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    var j = <String, dynamic>{};
    if (raw != null) {
      try {
        j = jsonDecode(raw) as Map<String, dynamic>;
      } catch (_) {
        // Corrupt store: start clean rather than crash on launch.
      }
    }
    applyJson(j);
    // Badges already earned before badges existed are granted quietly.
    if (!j.containsKey('unlockedBadges')) {
      unlockedBadges = earnedBadgeIds(this);
    }
    loaded = true;
    notifyListeners();
  }

  /// Replaces everything with [j]. An empty map resets to a fresh install.
  void applyJson(Map<String, dynamic> j) {
    {
      try {
        onboarded = j['onboarded'] ?? false;
        name = j['name'] ?? '';
        kcalGoal = j['kcalGoal'] ?? 2200;
        weightKg = (j['weightKg'] ?? 70).toDouble();
        weeklyMinutesGoal = j['weeklyMinutesGoal'] ?? 150;
        waterGoal = j['waterGoal'] ?? 8;
        themeMode = ThemeMode.values[j['themeMode'] ?? 0];
        themeName = j['themeName'] ?? 'ember';
        blackDark = j['blackDark'] ?? false;
        lensLive = j['lensLive'] ?? false;
        remindersOn = j['remindersOn'] ?? true;
        remindersOff = Set<String>.from(j['remindersOff'] ?? []);
        List<T> list<T>(String k, T Function(Map<String, dynamic>) f) =>
            ((j[k] ?? []) as List)
                .map((e) => f(Map<String, dynamic>.from(e)))
                .toList();
        foods = list('foods', FoodEntry.fromJson);
        workouts = list('workouts', Workout.fromJson);
        people = list('people', Person.fromJson);
        habits = list('habits', Habit.fromJson);
        proofs = list('proofs', Proof.fromJson);
        memories = list('memories', Memory.fromJson);
        plates = list('plates', Plate.fromJson);
        alarms = list('alarms', WakeAlarm.fromJson);
        savedWords = List<String>.from(j['savedWords'] ?? []);
        puzzleDay = j['puzzleDay'] ?? '';
        puzzleDoneDay = j['puzzleDoneDay'] ?? '';
        puzzleLevel = j['puzzleLevel'] ?? 1;
        puzzleGuesses = j['puzzleGuesses'] ?? '';
        puzzleLastWin = j['puzzleLastWin'] ?? '';
        puzzleStreak = j['puzzleStreak'] ?? 0;
        puzzleBest = j['puzzleBest'] ?? 0;
        trainDays = Set<int>.from(j['trainDays'] ?? [1, 3, 5]);
        trainHour = j['trainHour'] ?? 18;
        trainMinute = j['trainMinute'] ?? 0;
        variants = {
          ...defaultVariants,
          ...Map<String, String>.from(j['variants'] ?? {}),
        };
        setLogs = list('setLogs', SetLog.fromJson);
        lastRoutine = j['lastRoutine'] ?? '';
        lastTrainDay = j['lastTrainDay'] ?? '';
        extraSets = Map<String, int>.from(j['extraSets'] ?? {});
        steps = Map<String, int>.from(j['steps'] ?? {});
        stepRaw = j['stepRaw'] ?? -1;
        stepGoal = j['stepGoal'] ?? 8000;
        habitDone = Set<String>.from(j['habitDone'] ?? []);
        mood = Map<String, int>.from(j['mood'] ?? {});
        water = Map<String, int>.from(j['water'] ?? {});
        sex = j['sex'] ?? '';
        age = j['age'] ?? 0;
        heightCm = j['heightCm'] ?? 0;
        activity = j['activity'] ?? 1;
        goalType = j['goalType'] ?? 0;
        targetWeight = (j['targetWeight'] as num?)?.toDouble();
        weights = Map<String, dynamic>.from(j['weights'] ?? {})
            .map((k, v) => MapEntry(k, (v as num).toDouble()));
        scoreHistory = Map<String, int>.from(j['scoreHistory'] ?? {});
        alarmsBeaten = j['alarmsBeaten'] ?? 0;
        levelUps = j['levelUps'] ?? 0;
        unlockedBadges = Set<String>.from(j['unlockedBadges'] ?? []);
        // Drop exercise choices that no longer fit their slot.
        variants.removeWhere((slot, id) =>
            !(slotLadders[slot]?.contains(id) ?? false));
        variants = {...defaultVariants, ...variants};
      } catch (_) {
        // A damaged field: keep what was read so far.
      }
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(toJson()));
  }

  /// Saves now, e.g. when the app goes to the background.
  Future<void> flush() => _save();

  /// Replaces everything with a backup's data.
  void restore(Map<String, dynamic> data) {
    applyJson(data);
    // The step counter reading belongs to the phone the backup came from.
    stepRaw = -1;
    unlockedBadges = earnedBadgeIds(this);
    _changed();
  }

  /// Deletes every record and returns Andy to a fresh install.
  Future<void> eraseEverything() async {
    applyJson({});
    unlockedBadges = {};
    newBadges.value = [];
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
    notifyListeners();
    onChanged?.call(this); // clears scheduled reminders and alarms
  }

  Map<String, dynamic> toJson() => {
        'onboarded': onboarded,
        'name': name,
        'kcalGoal': kcalGoal,
        'weightKg': weightKg,
        'weeklyMinutesGoal': weeklyMinutesGoal,
        'waterGoal': waterGoal,
        'themeMode': themeMode.index,
        'themeName': themeName,
        'blackDark': blackDark,
        'lensLive': lensLive,
        'remindersOn': remindersOn,
        'remindersOff': remindersOff.toList(),
        'foods': foods.map((e) => e.toJson()).toList(),
        'workouts': workouts.map((e) => e.toJson()).toList(),
        'people': people.map((e) => e.toJson()).toList(),
        'habits': habits.map((e) => e.toJson()).toList(),
        'proofs': proofs.map((e) => e.toJson()).toList(),
        'memories': memories.map((e) => e.toJson()).toList(),
        'plates': plates.map((e) => e.toJson()).toList(),
        'alarms': alarms.map((e) => e.toJson()).toList(),
        'savedWords': savedWords,
        'puzzleDay': puzzleDay,
        'puzzleDoneDay': puzzleDoneDay,
        'puzzleLevel': puzzleLevel,
        'puzzleGuesses': puzzleGuesses,
        'puzzleLastWin': puzzleLastWin,
        'puzzleStreak': puzzleStreak,
        'puzzleBest': puzzleBest,
        'trainDays': trainDays.toList()..sort(),
        'trainHour': trainHour,
        'trainMinute': trainMinute,
        'variants': variants,
        'setLogs': setLogs.map((e) => e.toJson()).toList(),
        'lastRoutine': lastRoutine,
        'lastTrainDay': lastTrainDay,
        'extraSets': extraSets,
        'steps': steps,
        'stepRaw': stepRaw,
        'stepGoal': stepGoal,
        'habitDone': habitDone.toList(),
        'mood': mood,
        'water': water,
        'sex': sex,
        'age': age,
        'heightCm': heightCm,
        'activity': activity,
        'goalType': goalType,
        'targetWeight': targetWeight,
        'weights': weights,
        'scoreHistory': scoreHistory,
        'alarmsBeaten': alarmsBeaten,
        'levelUps': levelUps,
        'unlockedBadges': unlockedBadges.toList(),
      };

  /// Rebuilds the UI without saving, after something outside the state loads.
  void refresh() => notifyListeners();

  void _changed() {
    if (onboarded) {
      scoreHistory[_today] = lifeScore;
      if (scoreHistory.length > 400) {
        final keys = scoreHistory.keys.toList()..sort();
        for (final k in keys.take(scoreHistory.length - 400)) {
          scoreHistory.remove(k);
        }
      }
      final earned = earnedBadgeIds(this).difference(unlockedBadges);
      if (earned.isNotEmpty) {
        unlockedBadges.addAll(earned);
        newBadges.value = [...newBadges.value, ...earned];
      }
    }
    notifyListeners();
    _save();
    onChanged?.call(this);
  }

  // ---- body and weight ------------------------------------------------------

  void setProfile({
    String? sex,
    int? age,
    int? heightCm,
    int? activity,
    int? goalType,
    double? targetWeight,
    bool clearTarget = false,
  }) {
    this.sex = sex ?? this.sex;
    this.age = age ?? this.age;
    this.heightCm = heightCm ?? this.heightCm;
    this.activity = activity ?? this.activity;
    this.goalType = goalType ?? this.goalType;
    this.targetWeight = clearTarget ? null : (targetWeight ?? this.targetWeight);
    _changed();
  }

  void logWeight(double kg, {DateTime? on}) {
    weights[dk(on ?? DateTime.now())] = kg;
    // The newest entry is your current weight for calorie maths.
    final latest = (weights.keys.toList()..sort()).last;
    weightKg = weights[latest]!;
    _changed();
  }

  void removeWeight(String day) {
    weights.remove(day);
    _changed();
  }

  /// Weight entries in date order.
  List<(DateTime, double)> get weightSeries {
    final keys = weights.keys.toList()..sort();
    return [for (final k in keys) (DateTime.parse(k), weights[k]!)];
  }

  /// Change over the last [days] days, from the entry nearest that far back.
  double? weightChange(int days) {
    final series = weightSeries;
    if (series.length < 2) return null;
    final since = dayOf(DateTime.now()).subtract(Duration(days: days));
    final start = series.firstWhere((e) => !e.$1.isBefore(since),
        orElse: () => series.first);
    return series.last.$2 - start.$2;
  }


  void setAppearance({ThemeMode? mode, String? theme, bool? black}) {
    themeMode = mode ?? themeMode;
    themeName = theme ?? themeName;
    blackDark = black ?? blackDark;
    _changed();
  }

  void setLensLive(bool on) {
    lensLive = on;
    _changed();
  }

  void setReminders(bool on) {
    remindersOn = on;
    _changed();
  }

  void setReminderCategory(String cat, bool on) {
    on ? remindersOff.remove(cat) : remindersOff.add(cat);
    _changed();
  }

  // ---- setup -------------------------------------------------------------

  void finishOnboarding(String n, int goal) {
    name = n.trim();
    kcalGoal = goal;
    onboarded = true;
    if (habits.isEmpty) {
      habits = [
        Habit(id: newId(), title: 'Slept 7+ hours', emoji: '😴'),
        Habit(id: newId(), title: 'Stepped outside', emoji: '🌤️'),
        Habit(id: newId(), title: 'Read 10 pages', emoji: '📖'),
        Habit(id: newId(), title: 'One thing for future me', emoji: '🎯'),
      ];
    }
    _changed();
  }

  void updateSettings({
    String? name,
    int? kcalGoal,
    double? weightKg,
    int? weeklyMinutesGoal,
    ThemeMode? themeMode,
  }) {
    this.name = name ?? this.name;
    this.kcalGoal = kcalGoal ?? this.kcalGoal;
    this.weightKg = weightKg ?? this.weightKg;
    this.weeklyMinutesGoal = weeklyMinutesGoal ?? this.weeklyMinutesGoal;
    this.themeMode = themeMode ?? this.themeMode;
    _changed();
  }

  // ---- food --------------------------------------------------------------

  void addFood(String name, int kcal, String meal) {
    foods.add(FoodEntry(
        id: newId(), name: name, kcal: kcal, meal: meal, time: DateTime.now()));
    _changed();
  }

  void removeFood(String id) {
    foods.removeWhere((f) => f.id == id);
    _changed();
  }

  List<FoodEntry> foodsOn(DateTime d) =>
      foods.where((f) => dk(f.time) == dk(d)).toList();

  int kcalOn(DateTime d) => foodsOn(d).fold(0, (a, f) => a + f.kcal);

  // ---- workouts ----------------------------------------------------------

  void addWorkout(String type, int minutes, int intensity) {
    workouts.add(Workout(
        id: newId(),
        type: type,
        minutes: minutes,
        intensity: intensity,
        time: DateTime.now()));
    _changed();
  }

  void removeWorkout(String id) {
    workouts.removeWhere((w) => w.id == id);
    _changed();
  }

  List<Workout> workoutsOn(DateTime d) =>
      workouts.where((w) => dk(w.time) == dk(d)).toList();

  int minutesOn(DateTime d) => workoutsOn(d).fold(0, (a, w) => a + w.minutes);

  int burnedOn(DateTime d) =>
      workoutsOn(d).fold(0, (a, w) => a + w.kcal(weightKg)) + stepKcal(stepsOn(d));

  /// The last seven days, oldest first, ending today.
  List<DateTime> get last7 {
    final t = dayOf(DateTime.now());
    return List.generate(7, (i) => t.subtract(Duration(days: 6 - i)));
  }

  int get weekMinutes => last7.fold(0, (a, d) => a + minutesOn(d));

  /// Consecutive active days. Today not being done yet does not break it.
  int get streak {
    var d = dayOf(DateTime.now());
    if (minutesOn(d) == 0) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (minutesOn(d) > 0) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  int? get daysSinceWorkout {
    if (workouts.isEmpty) return null;
    final last =
        workouts.map((w) => w.time).reduce((a, b) => a.isAfter(b) ? a : b);
    return dayOf(DateTime.now()).difference(dayOf(last)).inDays;
  }

  // ---- people ------------------------------------------------------------

  void addPerson(String name, int everyDays) {
    people.add(Person(id: newId(), name: name.trim(), everyDays: everyDays));
    _changed();
  }

  void removePerson(String id) {
    people.removeWhere((p) => p.id == id);
    _changed();
  }

  void markContacted(String id) {
    people.firstWhere((p) => p.id == id).lastContact = DateTime.now();
    _changed();
  }

  List<Person> get peopleByDrift =>
      [...people]..sort((a, b) => b.drift.compareTo(a.drift));

  List<Person> get overduePeople =>
      peopleByDrift.where((p) => p.overdue).toList();

  // ---- training ------------------------------------------------------------

  bool isTrainDay(DateTime d) => trainDays.contains(d.weekday);
  bool get trainedToday => lastTrainDay == _today;

  /// The routine for the next workout (today's, if it is still to do).
  Routine get upcomingRoutine =>
      trainedToday ? routineById(lastRoutine) : nextRoutine(lastRoutine);

  /// The next training day from tomorrow, if any.
  DateTime? get nextTrainDay {
    final t = dayOf(DateTime.now());
    for (var i = 1; i <= 7; i++) {
      final d = t.add(Duration(days: i));
      if (isTrainDay(d)) return d;
    }
    return null;
  }

  void setTrainingPlan({Set<int>? days, int? hour, int? minute, int? goal}) {
    trainDays = days ?? trainDays;
    trainHour = hour ?? trainHour;
    trainMinute = minute ?? trainMinute;
    stepGoal = goal ?? stepGoal;
    _changed();
  }

  /// Most extra sets progress can add to an exercise.
  static const maxExtraSets = 2;

  /// Sets for [slot] in a routine that lists [base] of them.
  int setsFor(String slot, int base) => base + (extraSets[slot] ?? 0);

  /// Targets for the next session of [slot].
  Prescription prescriptionFor(String slot, int base) {
    final id = variants[slot]!;
    final e = exercises[id]!;
    // Based on the last earlier session, so it holds steady mid-workout.
    return prescribe(e, setsFor(slot, base), lastSession(id));
  }

  void _countLevelUp(String slot, String to) {
    final ladder = slotLadders[slot]!;
    if (ladder.indexOf(to) > ladder.indexOf(variants[slot] ?? '')) levelUps++;
  }

  void setVariant(String slot, String exerciseId) {
    _countLevelUp(slot, exerciseId);
    if (variants[slot] != exerciseId) extraSets.remove(slot);
    variants[slot] = exerciseId;
    _changed();
  }

  /// Puts [exerciseId] in place of whichever exercise in its ladder is in
  /// the plan now.
  void useInPlan(String exerciseId) {
    for (final e in slotLadders.entries) {
      if (e.value.contains(exerciseId) &&
          e.value.contains(variants[e.key])) {
        _countLevelUp(e.key, exerciseId);
        if (variants[e.key] != exerciseId) extraSets.remove(e.key);
        variants[e.key] = exerciseId;
      }
    }
    _changed();
  }

  void logSet(String exerciseId, int amount, Effort effort) {
    setLogs.add(SetLog(
        exercise: exerciseId, day: _today, amount: amount, effort: effort));
    if (setLogs.length > 3000) setLogs.removeRange(0, setLogs.length - 3000);
    _changed();
  }

  void undoLastSet(String exerciseId) {
    final i = setLogs.lastIndexWhere(
        (l) => l.exercise == exerciseId && l.day == _today);
    if (i >= 0) setLogs.removeAt(i);
    _changed();
  }

  List<SetLog> setsToday(String exerciseId) => setLogs
      .where((l) => l.exercise == exerciseId && l.day == _today)
      .toList();

  /// Sets from the most recent earlier day this exercise was done.
  List<SetLog> lastSession(String exerciseId) {
    String? day;
    for (final l in setLogs.reversed) {
      if (l.exercise == exerciseId && l.day != _today) {
        day = l.day;
        break;
      }
    }
    if (day == null) return const [];
    return setLogs
        .where((l) => l.exercise == exerciseId && l.day == day)
        .toList();
  }

  int? bestSet(String exerciseId) {
    int? best;
    for (final l in setLogs) {
      if (l.exercise == exerciseId && (best == null || l.amount > best)) {
        best = l.amount;
      }
    }
    return best;
  }

  /// Records a finished workout as a Bodyweight session for the Move stats,
  /// and adds a set to any exercise where every set reached the top of its
  /// range (switching to a harder version resets that).
  void finishWorkout(String routineId, int minutes) {
    for (final (slot, base) in routineById(routineId).blocks) {
      final e = exercises[variants[slot]]!;
      final done = setsToday(e.id);
      final full = done.length >= setsFor(slot, base);
      if (full && done.every((l) => l.amount >= e.hi)) {
        extraSets[slot] = ((extraSets[slot] ?? 0) + 1).clamp(0, maxExtraSets);
      }
    }
    lastRoutine = routineId;
    lastTrainDay = _today;
    workouts.add(Workout(
        id: newId(),
        type: 'Bodyweight',
        minutes: minutes.clamp(1, 240),
        intensity: 1,
        time: DateTime.now()));
    _changed();
  }

  // ---- steps -----------------------------------------------------------------

  int stepsOn(DateTime d) => steps[dk(d)] ?? 0;

  /// Roughly 0.5 kcal per kilogram per thousand steps.
  int stepKcal(int count) => (count * weightKg * 0.0005).round();

  DateTime _lastStepSave = DateTime.fromMillisecondsSinceEpoch(0);

  /// Takes a reading of the phone's step counter, which counts up from the
  /// last restart. The difference since the previous reading is added to
  /// today. Steps taken while Andy was closed land on the day it is next
  /// opened.
  void recordStepCounter(int raw, {DateTime? now}) {
    final when = now ?? DateTime.now();
    if (stepRaw >= 0) {
      var delta = raw - stepRaw;
      if (delta < 0) delta = raw; // the phone restarted and began from 0
      if (delta > 100000) delta = 0; // a glitch, not a walk
      if (delta > 0) {
        final key = dk(when);
        steps[key] = (steps[key] ?? 0) + delta;
      }
    }
    stepRaw = raw;
    if (steps.length > 120) {
      final keys = steps.keys.toList()..sort();
      for (final k in keys.take(steps.length - 120)) {
        steps.remove(k);
      }
    }
    notifyListeners();
    // The sensor fires on every step: save at most every 20 seconds.
    if (when.difference(_lastStepSave).inSeconds >= 20) {
      _lastStepSave = when;
      _save();
    }
  }

  // ---- self --------------------------------------------------------------

  String get _today => dk(DateTime.now());

  bool habitDoneToday(String id) => habitDone.contains('$_today|$id');

  void toggleHabit(String id) {
    final k = '$_today|$id';
    habitDone.contains(k) ? habitDone.remove(k) : habitDone.add(k);
    _changed();
  }

  void addHabit(String title, String emoji) {
    habits.add(Habit(id: newId(), title: title.trim(), emoji: emoji));
    _changed();
  }

  void removeHabit(String id) {
    habits.removeWhere((h) => h.id == id);
    _changed();
  }

  int get habitsDoneToday => habits.where((h) => habitDoneToday(h.id)).length;

  int? get moodToday => mood[_today];

  void setMood(int v) {
    mood[_today] = v;
    _changed();
  }

  int get waterToday => water[_today] ?? 0;

  void addWater(int delta) {
    water[_today] = (waterToday + delta).clamp(0, 30);
    _changed();
  }

  void addProof(String text) {
    proofs.insert(
        0, Proof(id: newId(), text: text.trim(), time: DateTime.now()));
    _changed();
  }

  void removeProof(String id) {
    proofs.removeWhere((p) => p.id == id);
    _changed();
  }

  // ---- dictionary --------------------------------------------------------

  void toggleWord(String word) {
    savedWords.contains(word) ? savedWords.remove(word) : savedWords.add(word);
    _changed();
  }

  // ---- daily puzzle ------------------------------------------------------

  /// Letters tried so far today (yesterday's are forgotten).
  String get puzzleGuessesToday => puzzleDay == _today ? puzzleGuesses : '';

  /// Days solved in a row, counting only a run that is still alive.
  int get puzzleStreakNow {
    final yesterday =
        dk(DateTime.now().subtract(const Duration(days: 1)));
    return puzzleLastWin == _today || puzzleLastWin == yesterday
        ? puzzleStreak
        : 0;
  }

  bool get puzzleDoneToday => puzzleDoneDay == _today;

  /// Changing level mid-game would change the free letters, so it applies
  /// from the next puzzle unless today's has not been started.
  void setPuzzleLevel(int level) {
    puzzleLevel = level;
    _changed();
  }

  /// Stores the letters tried today. [won] and [lost] say how it ended.
  void recordPuzzle(String guesses, {required bool won, required bool lost}) {
    puzzleDay = _today;
    puzzleGuesses = guesses;
    if (won || lost) puzzleDoneDay = _today;
    if (won && puzzleLastWin != _today) {
      puzzleStreak = puzzleStreakNow + 1;
      puzzleLastWin = _today;
      if (puzzleStreak > puzzleBest) puzzleBest = puzzleStreak;
    } else if (lost) {
      puzzleStreak = 0;
    }
    _changed();
  }

  // ---- wake-up alarms ----------------------------------------------------

  /// Creates an alarm, or updates the one with [id]. Saving switches it on.
  void saveAlarm({
    int? id,
    required int hour,
    required int minute,
    String label = '',
    bool daily = true,
  }) {
    if (id == null) {
      // Small ids, clear of the ones reminders use for notifications.
      var next = 1000;
      for (final a in alarms) {
        if (a.id >= next) next = a.id + 1;
      }
      alarms.add(WakeAlarm(
          id: next, hour: hour, minute: minute, label: label, daily: daily));
    } else {
      final a = alarms.firstWhere((a) => a.id == id);
      a
        ..hour = hour
        ..minute = minute
        ..label = label
        ..daily = daily
        ..enabled = true;
    }
    _changed();
  }

  void setAlarmEnabled(int id, bool on) {
    alarms.firstWhere((a) => a.id == id).enabled = on;
    _changed();
  }

  void removeAlarm(int id) {
    alarms.removeWhere((a) => a.id == id);
    _changed();
  }

  /// The quiz was solved: a one-off alarm is finished, a daily one stays on
  /// and is rescheduled for tomorrow.
  void alarmBeaten(int id) {
    alarmsBeaten++;
    for (final a in alarms) {
      if (a.id == id && !a.daily) a.enabled = false;
    }
    _changed();
  }

  // ---- plates ------------------------------------------------------------

  /// Logs a plate as one food entry and, if [remember], saves or updates
  /// what Andy knows about it for next time.
  void logPlate({
    required List<PlatePart> parts,
    required String meal,
    Plate? known,
    Signature? seen,
    String? photo,
    bool remember = true,
  }) {
    final total = parts.fold(0, (a, p) => a + p.total);
    addFood(plateTitle(parts), total, meal);
    if (!remember) return;
    if (known != null) {
      known.parts = [for (final p in parts) p.copy()];
      known.logged++;
      if (seen != null && known.signatures.length < maxSignaturesPerMemory) {
        known.signatures.add(seen);
      }
      plates
        ..remove(known)
        ..insert(0, known);
    } else if (seen != null) {
      plates.insert(
          0,
          Plate(
            id: newId(),
            parts: [for (final p in parts) p.copy()],
            photo: photo ?? '',
            signatures: [seen],
            created: DateTime.now(),
          ));
      if (plates.length > 60) plates.removeLast();
    }
    _changed();
  }

  void removePlate(String id) {
    plates.removeWhere((p) => p.id == id);
    _changed();
  }

  // ---- memories ----------------------------------------------------------

  void addMemory(Memory m) {
    memories.insert(0, m);
    _changed();
  }

  void updateMemory(String id, String title, String note, DateTime? remindAt) {
    final m = memories.firstWhere((m) => m.id == id);
    m.title = title;
    m.note = note;
    m.remindAt = remindAt;
    _changed();
  }

  void removeMemory(String id) {
    memories.removeWhere((m) => m.id == id);
    _changed();
  }

  /// Adds another confirmed sighting so the thing is recognised more easily.
  void reinforceMemory(String id, Signature seen) {
    final m = memories.firstWhere((m) => m.id == id);
    if (m.signatures.length >= maxSignaturesPerMemory) return;
    m.signatures.add(seen);
    _changed();
  }

  // ---- the life score ----------------------------------------------------
  // Four equal quarters, each 0..1. Deliberately forgiving: showing up counts.

  double get fuelScore {
    final eaten = kcalOn(DateTime.now());
    if (eaten == 0) return 0;
    final r = eaten / kcalGoal;
    // Logging at all is half the credit; the rest is landing near the goal.
    double fit;
    if (r < 0.75) {
      fit = r / 0.75;
    } else if (r <= 1.1) {
      fit = 1;
    } else {
      fit = (1 - (r - 1.1) / 0.5).clamp(0.0, 1.0);
    }
    return 0.5 + 0.5 * fit;
  }

  /// Workout minutes for the week, with today's steps as a bonus of up to
  /// 30%, so a day of walking counts even without a workout.
  double get moveScore => (weekMinutes / weeklyMinutesGoal +
          0.3 * (stepsOn(DateTime.now()) / stepGoal).clamp(0.0, 1.0))
      .clamp(0.0, 1.0)
      .toDouble();

  double get peopleScore {
    if (people.isEmpty) return 0;
    return people.where((p) => !p.overdue).length / people.length;
  }

  double get selfScore {
    final parts = <double>[
      (waterToday / waterGoal).clamp(0.0, 1.0).toDouble(),
      moodToday == null ? 0 : 1,
      if (habits.isNotEmpty) habitsDoneToday / habits.length,
    ];
    return parts.reduce((a, b) => a + b) / parts.length;
  }

  int get lifeScore =>
      ((fuelScore + moveScore + peopleScore + selfScore) * 25).round();
}

class AndyScope extends InheritedNotifier<AppState> {
  const AndyScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AndyScope>()!.notifier!;
}
