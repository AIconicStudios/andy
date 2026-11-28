import 'dart:math';
import 'dart:typed_data';

import 'package:andy/food_db.dart';
import 'package:andy/memories.dart';
import 'package:andy/state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Int8List look(int seed, [double noise = 0, int view = 0]) {
  final base = Random(seed), jitter = Random(seed * 1000 + view);
  return quantize([
    for (var i = 0; i < 1024; i++)
      base.nextDouble() * 2 - 1 + noise * (jitter.nextDouble() * 2 - 1)
  ]);
}

Signature sig(int seed, [double noise = 0, int view = 0]) => Signature(
    labels: const {}, words: const {}, colors: const [], embeds: [look(seed, noise, view)]);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('reads a plate the way people say it', () {
    final p = parsePlate('banku and okro and meat');
    expect(p.map((x) => x.foodId), ['banku', 'okro', 'beef']);
    expect(p.every((x) => x.portions == 1), true);
    expect(plateTitle(p), 'Banku, okro soup and beef');
  });

  test('understands amounts, commas and "with"', () {
    final p = parsePlate('2 eggs, half kenkey with fried fish & shito');
    expect(p.map((x) => x.foodId), ['egg', 'kenkey', 'fish', 'shito']);
    expect(p[0].portions, 2);
    expect(p[1].portions, 0.5);
    expect(p[0].total, 156);
  });

  test('forgives spelling and local names', () {
    expect(matchFood('bankuu')?.id, 'banku');
    expect(matchFood('okra stew')?.id, 'okro');
    expect(matchFood('nkontomire')?.id, 'kontomire');
    expect(matchFood('groundnut soup')?.id, 'groundnut_soup');
    expect(matchFood('light soup')?.id, 'light_soup');
    expect(matchFood('waakye')?.id, 'waakye');
    expect(matchFood('tz')?.id, 'tz');
    expect(matchFood('qwxzv'), isNull);
  });

  test('keeps unknown foods so you can give the calories', () {
    final p = parsePlate('banku and grandma special');
    expect(p[1].known, false);
    expect(p[1].name, 'Grandma special');
    expect(p[1].kcal, 0);
  });

  test('every food in the table is sane', () {
    final ids = <String>{};
    for (final f in foodDb) {
      expect(ids.add(f.id), true, reason: 'duplicate ${f.id}');
      expect(f.kcal, inInclusiveRange(1, 1200), reason: f.id);
      expect(f.portion, isNotEmpty);
      expect(matchFood(f.name)?.id, f.id, reason: f.name);
    }
  });

  test('logging a plate adds the food and remembers the plate', () async {
    final s = AppState();
    await s.load();
    final parts = parsePlate('banku, okro and meat');
    parts[0].portions = 1.5;
    s.logPlate(parts: parts, meal: 'Lunch', seen: sig(7), photo: 'p.jpg');
    expect(s.foods.single.kcal, 720 + 200 + 250);
    expect(s.foods.single.name, 'Banku, okro soup and beef');
    expect(s.plates.single.logged, 1);

    // Seen again from a slightly different angle: recognised.
    final found = recognisePlates(s.plates, sig(7, 0.4, 1));
    expect(isClearPlate(found), true);
    final known = found.first.plate;
    expect(known.parts.first.portions, 1.5); // your usual amount

    s.logPlate(
        parts: [for (final p in known.parts) p.copy()],
        meal: 'Dinner',
        known: known,
        seen: sig(7, 0.4, 1));
    expect(s.plates.single.logged, 2);
    expect(s.plates.single.signatures.length, 2);
    expect(s.foods.length, 2);

    // A different meal is not mistaken for it.
    expect(recognisePlates(s.plates, sig(99)), isEmpty);
  });

  test('typed foods take your usual portions from a known plate', () async {
    final s = AppState();
    await s.load();
    final usual = parsePlate('banku and okro')..first.portions = 2;
    s.logPlate(parts: usual, meal: 'Lunch', seen: sig(3));
    final typed = withUsualPortions(parsePlate('banku and okro'), s.plates.first);
    expect(typed.first.portions, 2);
    final explicit = withUsualPortions(parsePlate('3 banku'), s.plates.first);
    expect(explicit.first.portions, 3);
  });

  test('the live lens setting is saved', () async {
    final s = AppState();
    await s.load();
    expect(s.lensLive, false);
    s.setLensLive(true);
    await Future<void>.delayed(Duration.zero);
    final again = AppState();
    await again.load();
    expect(again.lensLive, true);
  });
}
