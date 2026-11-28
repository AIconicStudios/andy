import 'dart:math';

import 'memories.dart';

/// A food Andy knows, with calories for one typical portion.
///
/// Figures are estimates for home-style Ghanaian cooking and common
/// everyday foods. Oil, portion size and recipe change them a lot, so the
/// plate sheet always lets you scale each part.
class FoodItem {
  const FoodItem(this.id, this.name, this.kcal, this.portion,
      [this.aliases = const []]);
  final String id;
  final String name;
  final int kcal;
  final String portion;
  final List<String> aliases;
}

const foodDb = <FoodItem>[
  // Staples and swallows
  FoodItem('banku', 'Banku', 480, '1 ball, about 300 g'),
  FoodItem('kenkey', 'Kenkey', 450, '1 ball, about 350 g',
      ['dokon', 'fante kenkey', 'fanti kenkey', 'ga kenkey']),
  FoodItem('fufu', 'Fufu', 450, '1 ball, about 300 g', ['foofoo', 'fu fu']),
  FoodItem('kokonte', 'Kokonte', 400, '1 ball, about 300 g',
      ['konkonte', 'face the wall']),
  FoodItem('tz', 'Tuo zaafi', 380, '1 ball, about 300 g', ['tuo', 'tuo zaafi', 'tz']),
  FoodItem('akple', 'Akple', 450, '1 ball, about 300 g'),
  FoodItem('omotuo', 'Omo tuo', 400, '2 rice balls', ['rice balls', 'rice ball', 'omo tuo']),
  FoodItem('eba', 'Eba', 450, '1 ball, about 300 g'),
  FoodItem('jollof', 'Jollof rice', 480, '1 plate, about 300 g', ['jollof']),
  FoodItem('fried_rice', 'Fried rice', 480, '1 plate, about 300 g'),
  FoodItem('rice', 'Plain rice', 410, '1 plate, about 2 cups',
      ['white rice', 'plain rice', 'boiled rice']),
  FoodItem('waakye', 'Waakye', 450, '1 plate of rice and beans', ['waache']),
  FoodItem('angwa_moo', 'Angwa moo (oil rice)', 520, '1 plate', ['oil rice', 'angwamo']),
  FoodItem('spaghetti', 'Spaghetti', 220, '1 cup cooked', ['talia', 'pasta', 'macaroni']),
  FoodItem('indomie', 'Indomie noodles', 380, '1 pack', ['noodles', 'indomie']),
  FoodItem('gari', 'Gari', 360, '1 cup, dry'),
  FoodItem('gari_soakings', 'Gari soakings', 450, '1 bowl with sugar and milk',
      ['soakings', 'gari soakings']),
  FoodItem('yam', 'Boiled yam', 240, '2 slices, about 200 g', ['yam', 'ampesi']),
  FoodItem('fried_yam', 'Fried yam', 400, '1 serving', ['yam chips']),
  FoodItem('plantain_boiled', 'Boiled plantain', 220, '1 finger',
      ['boiled plantain', 'apem']),
  FoodItem('plantain_fried', 'Fried plantain', 300, '1 plantain',
      ['plantain', 'fried plantain', 'dodo']),
  FoodItem('kelewele', 'Kelewele', 300, '1 serving', ['kelewele']),
  FoodItem('cocoyam', 'Boiled cocoyam', 230, 'about 200 g', ['cocoyam']),
  FoodItem('red_red', 'Red red', 600, '1 plate of beans and fried plantain', ['redred']),
  FoodItem('beans', 'Beans stew', 280, '1 cup', ['gobe', 'beans', 'beans stew']),
  FoodItem('bread', 'Bread', 160, '2 slices', ['sugar bread', 'tea bread', 'butter bread']),
  // Soups and stews
  FoodItem('okro', 'Okro soup', 200, '1 bowl, about 250 ml',
      ['okro', 'okra', 'okro stew', 'okra soup', 'okra stew', 'okro soup']),
  FoodItem('light_soup', 'Light soup', 120, '1 bowl',
      ['light soup', 'tomato soup', 'pepper soup']),
  FoodItem('groundnut_soup', 'Groundnut soup', 380, '1 bowl',
      ['groundnut soup', 'nkatenkwan', 'peanut soup', 'nkate']),
  FoodItem('palmnut_soup', 'Palm nut soup', 450, '1 bowl',
      ['palm nut soup', 'palmnut soup', 'abenkwan', 'banga']),
  FoodItem('kontomire', 'Kontomire stew', 260, '1 serving',
      ['kontomire', 'nkontomire', 'palava sauce', 'palaver sauce', 'spinach stew']),
  FoodItem('garden_egg', 'Garden egg stew', 230, '1 serving',
      ['garden egg', 'garden eggs', 'eggplant stew']),
  FoodItem('stew', 'Tomato stew', 180, 'about half a cup',
      ['stew', 'tomato stew', 'red stew', 'gravy', 'sauce']),
  FoodItem('egg_stew', 'Egg stew', 250, '1 serving'),
  FoodItem('ayoyo', 'Ayoyo soup', 150, '1 bowl', ['ademe']),
  FoodItem('shito', 'Shito', 70, '1 tablespoon', ['black pepper sauce']),
  FoodItem('pepper', 'Pepper sauce', 15, '1 tablespoon',
      ['pepper', 'ground pepper', 'green pepper', 'chilli']),
  // Proteins
  FoodItem('beef', 'Beef', 250, '100 g, 2 to 3 pieces',
      ['meat', 'beef', 'cow meat', 'cowmeat']),
  FoodItem('goat', 'Goat meat', 200, '100 g', ['goat', 'goat meat', 'aponkye']),
  FoodItem('chicken', 'Chicken', 250, '1 piece, leg or thigh',
      ['chicken', 'fowl', 'chicken leg', 'grilled chicken']),
  FoodItem('fried_chicken', 'Fried chicken', 300, '1 piece'),
  FoodItem('turkey', 'Turkey tail', 300, '1 piece', ['turkey', 'turkey tail']),
  FoodItem('tilapia', 'Grilled tilapia', 250, '1 medium fish',
      ['tilapia', 'grilled tilapia']),
  FoodItem('fried_tilapia', 'Fried tilapia', 350, '1 medium fish'),
  FoodItem('fish', 'Fish', 200, '1 piece', ['fried fish', 'smoked fish', 'herring', 'mackerel', 'salmon', 'koobi']),
  FoodItem('sardine', 'Sardines', 200, '1 tin'),
  FoodItem('tuna', 'Tuna', 180, '1 tin'),
  FoodItem('egg', 'Boiled egg', 78, '1 egg', ['egg', 'eggs', 'boiled egg']),
  FoodItem('fried_egg', 'Fried egg', 90, '1 egg', ['omelette', 'omelet']),
  FoodItem('wele', 'Wele', 120, '1 serving', ['cow skin', 'kanda', 'kpomo']),
  FoodItem('snail', 'Snails', 150, '2 snails', ['snail']),
  FoodItem('crab', 'Crab', 100, '1 crab'),
  FoodItem('shrimp', 'Shrimp', 100, '100 g', ['prawns', 'prawn', 'shrimps']),
  FoodItem('sausage', 'Sausage', 140, '1 sausage'),
  FoodItem('kebab', 'Kebab (chichinga)', 180, '1 stick', ['chichinga', 'khebab']),
  // Breakfast and snacks
  FoodItem('koko', 'Hausa koko', 150, '1 cup', ['koko', 'porridge', 'hausa koko']),
  FoodItem('koose', 'Koose', 240, '3 balls', ['kose', 'akara']),
  FoodItem('bofrot', 'Bofrot', 120, '1 piece', ['puff puff', 'bofroto']),
  FoodItem('oats', 'Oats with milk', 300, '1 bowl', ['oats', 'oatmeal']),
  FoodItem('tom_brown', 'Tom brown', 250, '1 bowl'),
  FoodItem('rice_water', 'Rice water', 220, '1 bowl'),
  FoodItem('meat_pie', 'Meat pie', 380, '1 pie'),
  FoodItem('spring_roll', 'Spring roll', 150, '1 roll'),
  FoodItem('groundnuts', 'Groundnuts', 170, '1 handful', ['peanuts', 'nkatie']),
  FoodItem('plantain_chips', 'Plantain chips', 200, '1 small pack'),
  FoodItem('avocado', 'Avocado', 160, 'half', ['pear', 'avocado pear']),
  FoodItem('salad', 'Salad with dressing', 220, '1 bowl', ['coleslaw']),
  FoodItem('shawarma', 'Shawarma', 550, '1 wrap'),
  FoodItem('pizza', 'Pizza', 570, '2 slices'),
  FoodItem('burger', 'Burger', 550, '1 burger'),
  FoodItem('fries', 'Chips', 365, '1 medium portion', ['fries', 'french fries']),
  FoodItem('biscuit', 'Biscuits', 140, '2 biscuits', ['cookies', 'biscuit']),
  FoodItem('chocolate', 'Chocolate', 230, '1 bar'),
  FoodItem('ice_cream', 'Ice cream', 270, '1 cup', ['fan ice', 'fanice', 'fan milk']),
  // Fruit
  FoodItem('banana', 'Banana', 105, '1 banana'),
  FoodItem('orange', 'Orange', 62, '1 orange'),
  FoodItem('apple', 'Apple', 95, '1 apple'),
  FoodItem('mango', 'Mango', 200, '1 mango'),
  FoodItem('pineapple', 'Pineapple', 80, '1 cup'),
  FoodItem('pawpaw', 'Pawpaw', 60, '1 cup', ['papaya']),
  FoodItem('watermelon', 'Watermelon', 85, '1 slice'),
  // Drinks
  FoodItem('malt', 'Malt drink', 180, '1 bottle', ['malta', 'malta guinness', 'alvaro']),
  FoodItem('soda', 'Soft drink', 140, '1 can or bottle', ['coke', 'fanta', 'sprite', 'soda']),
  FoodItem('beer', 'Beer', 150, '1 bottle', ['club', 'star']),
  FoodItem('sobolo', 'Sobolo', 120, '1 cup', ['bissap', 'hibiscus']),
  FoodItem('milo', 'Milo with milk', 150, '1 cup', ['milo', 'tea']),
  FoodItem('juice', 'Fruit juice', 120, '1 cup'),
  FoodItem('yoghurt', 'Yoghurt drink', 150, '1 sachet or cup', ['fan yogo', 'fanyogo', 'yogurt']),
  FoodItem('coffee', 'Coffee with milk', 60, '1 cup'),
];

final _byId = {for (final f in foodDb) f.id: f};
FoodItem? foodById(String? id) => id == null ? null : _byId[id];

/// One part of a plate: a known food (or something typed that Andy does
/// not know) and how many portions of it.
class PlatePart {
  PlatePart({this.foodId, required this.name, required this.kcal, this.portions = 1});
  final String? foodId;
  final String name;

  /// Calories for one portion.
  int kcal;
  double portions;

  int get total => (kcal * portions).round();
  FoodItem? get food => foodById(foodId);
  bool get known => foodId != null;

  PlatePart copy() =>
      PlatePart(foodId: foodId, name: name, kcal: kcal, portions: portions);

  Map<String, dynamic> toJson() =>
      {'f': foodId, 'n': name, 'k': kcal, 'p': portions};
  static PlatePart fromJson(Map<String, dynamic> j) => PlatePart(
      foodId: j['f'],
      name: j['n'],
      kcal: j['k'],
      portions: (j['p'] as num).toDouble());

  static PlatePart of(FoodItem f, [double portions = 1]) =>
      PlatePart(foodId: f.id, name: f.name, kcal: f.kcal, portions: portions);
}

/// A plate Andy has seen and remembers: what was on it, how much, and how
/// it looks.
class Plate {
  Plate({
    required this.id,
    required this.parts,
    required this.photo,
    required this.signatures,
    required this.created,
    this.logged = 1,
  });
  final String id;
  List<PlatePart> parts;
  final String photo;
  final List<Signature> signatures;
  final DateTime created;
  int logged;

  String get title => plateTitle(parts);
  int get total => parts.fold(0, (a, p) => a + p.total);

  Map<String, dynamic> toJson() => {
        'id': id,
        'parts': parts.map((p) => p.toJson()).toList(),
        'photo': photo,
        'signatures': signatures.map((s) => s.toJson()).toList(),
        'created': created.toIso8601String(),
        'logged': logged,
      };
  static Plate fromJson(Map<String, dynamic> j) => Plate(
        id: j['id'],
        parts: ((j['parts'] ?? []) as List)
            .map((e) => PlatePart.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        photo: j['photo'] ?? '',
        signatures: ((j['signatures'] ?? []) as List)
            .map((e) => Signature.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        created: DateTime.parse(j['created']),
        logged: j['logged'] ?? 1,
      );
}

/// "Banku, okro soup and beef"
String plateTitle(List<PlatePart> parts) {
  if (parts.isEmpty) return 'Plate';
  final names = [
    parts.first.name,
    for (final p in parts.skip(1)) p.name.toLowerCase(),
  ];
  if (names.length == 1) return names.first;
  return '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';
}

// ---- reading what was typed ---------------------------------------------------

const _numbers = {
  'a': 1.0, 'an': 1.0, 'one': 1.0, 'two': 2.0, 'three': 3.0, 'four': 4.0,
  'five': 5.0, 'half': 0.5, 'quarter': 0.25, 'double': 2.0,
};
const _filler = {
  'of', 'some', 'small', 'big', 'large', 'medium', 'piece', 'pieces', 'ball',
  'balls', 'plate', 'plates', 'bowl', 'bowls', 'cup', 'cups', 'serving',
  'servings', 'slice', 'slices', 'portion', 'portions', 'the', 'my', 'little',
  'x',
};

String _norm(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9 /.,]'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ').trim();

int _distance(String a, String b) {
  final d = List.generate(a.length + 1, (i) => List.filled(b.length + 1, 0));
  for (var i = 0; i <= a.length; i++) {
    d[i][0] = i;
  }
  for (var j = 0; j <= b.length; j++) {
    d[0][j] = j;
  }
  for (var i = 1; i <= a.length; i++) {
    for (var j = 1; j <= b.length; j++) {
      d[i][j] = [
        d[i - 1][j] + 1,
        d[i][j - 1] + 1,
        d[i - 1][j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1),
      ].reduce(min);
    }
  }
  return d[a.length][b.length];
}

Iterable<String> _keys(FoodItem f) sync* {
  yield _norm(f.name);
  yield _norm(f.id.replaceAll('_', ' '));
  for (final a in f.aliases) {
    yield _norm(a);
  }
}

/// The food best matching [text], allowing small spelling slips.
FoodItem? matchFood(String text) {
  final t = _norm(text);
  if (t.isEmpty) return null;
  final singular = t.endsWith('s') && !t.endsWith('ss') ? t.substring(0, t.length - 1) : t;
  FoodItem? best;
  var bestScore = 0.0;
  for (final f in foodDb) {
    for (final k in _keys(f)) {
      double score;
      if (k == t || k == singular) {
        score = 100;
      } else if (RegExp('(^| )${RegExp.escape(k)}( |\$)').hasMatch(t)) {
        score = 70 + k.length.toDouble(); // longer phrases are more specific
      } else if (t.length >= 4 && k.startsWith(t)) {
        score = 55;
      } else {
        final dist = _distance(t, k);
        final allowed = k.length >= 7 ? 2 : (k.length >= 4 ? 1 : 0);
        score = dist <= allowed ? 50.0 - dist : 0;
      }
      if (score > bestScore) {
        bestScore = score;
        best = f;
      }
    }
  }
  return best;
}

/// Foods whose name or alias starts with or contains [text], for
/// suggestions while typing.
List<FoodItem> searchFoods(String text, {int limit = 8}) {
  final t = _norm(text);
  if (t.isEmpty) return const [];
  final starts = <FoodItem>[], contains = <FoodItem>[];
  for (final f in foodDb) {
    final keys = _keys(f).toList();
    if (keys.any((k) => k.startsWith(t))) {
      starts.add(f);
    } else if (keys.any((k) => k.contains(t))) {
      contains.add(f);
    }
  }
  return [...starts, ...contains].take(limit).toList();
}

/// Turns "banku and okro and meat" or "2 eggs, half kenkey with fish" into
/// plate parts. Parts Andy does not know keep their typed name and 0 kcal,
/// for you to fill in.
List<PlatePart> parsePlate(String text) {
  final out = <PlatePart>[];
  final chunks = _norm(text.replaceAll('&', ',').replaceAll('+', ','))
      .split(RegExp(r',| and | with | n | plus '))
      .map((c) => c.replaceAll(',', ' ').trim());
  for (var chunk in chunks) {
    chunk = chunk.trim();
    if (chunk.isEmpty) continue;
    var portions = 1.0;
    final words = chunk.split(' ');
    final kept = <String>[];
    for (final w in words) {
      final n = double.tryParse(w) ??
          (w.contains('/') && w.split('/').length == 2
              ? (double.tryParse(w.split('/')[0]) ?? 0) /
                  (double.tryParse(w.split('/')[1]) ?? 1)
              : null);
      if (n != null && n > 0 && kept.isEmpty) {
        portions = n;
      } else if (_numbers.containsKey(w) && kept.isEmpty) {
        portions = _numbers[w]!;
      } else if (!_filler.contains(w)) {
        kept.add(w);
      }
    }
    final name = kept.join(' ');
    if (name.isEmpty) continue;
    final f = matchFood(name);
    if (f != null) {
      out.add(PlatePart.of(f, portions.clamp(0.25, 10)));
    } else {
      out.add(PlatePart(
          name: name[0].toUpperCase() + name.substring(1),
          kcal: 0,
          portions: portions.clamp(0.25, 10)));
    }
  }
  return out;
}

// ---- recognising a plate ------------------------------------------------------

class PlateMatch {
  PlateMatch(this.plate, this.score);
  final Plate plate;
  final double score;
  bool get sure => score >= sureAt;
}

/// Saved plates this photo might be, most likely first.
List<PlateMatch> recognisePlates(List<Plate> plates, Signature seen) {
  final out = <PlateMatch>[];
  for (final p in plates) {
    var best = -1.0;
    for (final s in p.signatures) {
      best = max(best, similarity(seen, s));
    }
    if (best >= maybeAt) out.add(PlateMatch(p, best));
  }
  out.sort((a, b) => b.score.compareTo(a.score));
  return out.take(3).toList();
}

bool isClearPlate(List<PlateMatch> found) =>
    found.isNotEmpty &&
    found.first.sure &&
    (found.length == 1 || found[0].score - found[1].score >= 0.06);

/// Typed parts, with portions taken from a remembered plate where the same
/// food appears, so "banku and okro" gets your usual amounts.
List<PlatePart> withUsualPortions(List<PlatePart> typed, Plate? usual) {
  if (usual == null) return typed;
  return [
    for (final t in typed)
      () {
        final same = usual.parts.where((u) => u.foodId != null && u.foodId == t.foodId);
        // Only fill in amounts that were not typed ("2 banku" stays 2).
        if (same.isEmpty || t.portions != 1) return t;
        return t..portions = same.first.portions;
      }(),
  ];
}
