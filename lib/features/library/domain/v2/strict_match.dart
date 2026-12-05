/// Library v2 migration matching: an old library or custom exercise → a canonical v2 entry, only when it is the same movement
/// AND the same equipment. Order: exact name → alias → fuzzy (token similarity with identical variant words and movement).
/// Anything else has no match and becomes (or stays) a custom exercise.
library;

import '../exercise_aliases.dart' show searchTokens;
import 'library_naming.dart';

/// Equipment families that must agree. A broad "machine" (free-exercise-db's word for any machine) agrees with lever and sled
/// machines but never with a Smith machine, which the name always says.
enum GearClass { barbell, ezBar, trapBar, dumbbell, kettlebell, cable, machine, smith, band, bodyweight, weighted, ball, other }

final _nameGear = <(RegExp, GearClass)>[
  (RegExp(r'\bsmith\b'), GearClass.smith),
  (RegExp(r'\b(e-?z|sz)[\s-]?(curl )?bar(bell)?\b'), GearClass.ezBar),
  (RegExp(r'\btrap bar|hex bar\b'), GearClass.trapBar),
  (RegExp(r'\bkettlebells?\b'), GearClass.kettlebell),
  (RegExp(r'\bdumbbells?\b|\bdb\b'), GearClass.dumbbell),
  (RegExp(r'\bcables?\b|\bpulley\b'), GearClass.cable),
  (RegExp(r'\bbands?\b'), GearClass.band),
  (RegExp(r'\bbarbell\b'), GearClass.barbell),
  (RegExp(r'\blever(age)?\b|\bmachine\b|\bsled\b|\bpendulum\b|\bpec deck\b|\bbutterfly\b|\bleg press\b|\bhack squat\b'), GearClass.machine),
  (RegExp(r'\bweighted\b'), GearClass.weighted),
];

/// The equipment family from a name and an equipment value of any source (free-exercise-db, wger, ExerciseDB, v2 gear labels).
/// The name wins when it says the equipment (old libraries filed Smith and lever machines under one "machine").
GearClass gearClass(String? equipment, String name) {
  final n = name.toLowerCase();
  for (final (re, g) in _nameGear) {
    if (re.hasMatch(n)) return g;
  }
  return switch ((equipment ?? '').toLowerCase().trim()) {
    'barbell' || 'olympic barbell' => GearClass.barbell,
    'e-z curl bar' || 'ez barbell' || 'ez-bar' => GearClass.ezBar,
    'trap bar' => GearClass.trapBar,
    'dumbbell' => GearClass.dumbbell,
    'kettlebells' || 'kettlebell' => GearClass.kettlebell,
    'cable' => GearClass.cable,
    'machine' || 'leverage machine' || 'sled machine' || 'sled' => GearClass.machine,
    'smith machine' => GearClass.smith,
    'bands' || 'band' || 'resistance band' => GearClass.band,
    'body only' || 'body weight' || 'bodyweight' || '' => GearClass.bodyweight,
    'weighted' => GearClass.weighted,
    'exercise ball' || 'stability ball' || 'medicine ball' || 'bosu ball' => GearClass.ball,
    _ => GearClass.other,
  };
}

/// Every equipment word (removed before movements are compared).
final Set<String> _gearWords = {
  for (final g in gearSpecs.entries)
    // "hammer" is a grip (hammer curl), not the sledgehammer.
    if (g.key != 'hammer')
      for (final s in g.value.synonyms) ...searchTokens(s),
  'machine', 'lever', 'leverage', 'sled', 'smith', 'ez', 'bar', 'barbell', 'dumbbell', 'cable', 'band', 'kettlebell', 'body', 'only',
  'bodyweight', 'weight', 'pulley', 'db',
};
const Set<String> _filler = {'with', 'on', 'the', 'a', 'an', 'of', 'and', 'using', 'attachment', 'medium', 'grip', 'version', 'exercise'};

/// Words that make a different variant: two names that differ in any of these are never the same exercise.
const Set<String> variantWords = {
  'incline', 'decline', 'flat', 'seated', 'standing', 'lying', 'kneeling', 'single', 'close', 'wide', 'narrow', 'reverse',
  'hammer', 'preacher', 'front', 'rear', 'lateral', 'overhead', 'sumo', 'romanian', 'stiff', 'straight', 'bulgarian', 'split',
  'walking', 'concentration', 'spider', 'goblet', 'hack', 'sissy', 'pendulum', 'upright', 'bent', 'behind', 'high', 'low',
  'jump', 'deficit', 'pause', 'alternating', 'twisting', 'neutral', 'underhand', 'assisted', 'weighted', 'cross', 'drag',
  'chest', 'supported', 'iso', 'unilateral', 'floor', 'face', 'hip', 'leg', 'calf', 'wrist', 'shoulder', 'triceps',
  'lat', 'side', 'donkey', 'hanging', 'crossover', 'fly', 'pullover', 'zottman', 'bayesian', 'pec', 'deck', 'butterfly', 'step',
  'box', 'smith', 'landmine', 't', 'v', 'rope', 'y', 'w', 'l', 'arnold', 'military', 'push', 'clean', 'power', 'full', 'half',
  'partial', 'pin', 'rack', 'good', 'morning', 'glute', 'ham', 'nordic', 'adduction', 'abduction', 'extension', 'curl',
  'press', 'row', 'raise', 'squat', 'lunge', 'deadlift', 'pulldown', 'pull', 'up', 'chin', 'dip', 'shrug', 'thrust', 'bridge',
  'kickback', 'crunch', 'sit', 'plank', 'pushdown', 'twist', 'rollout', 'swing', 'snatch', 'jerk', 'carry', 'walk', 'woodchop',
  'chop', 'rotation', 'palms', 'down', 'pronated', 'supinated',
};

/// Movement tokens of a name: spelling normalised, equipment and filler removed, plurals stemmed.
Set<String> movementTokens(String name) {
  final s = normalizeSpelling(name).replaceAll(RegExp(r'[()]'), ' ');
  return {
    for (final t in searchTokens(s))
      if (!_gearWords.contains(t) && !_filler.contains(t)) t,
  };
}

/// A canonical v2 entry as the matcher sees it.
class MatchTarget {
  const MatchTarget({required this.id, required this.name, required this.gear, this.aliases = const []});
  final String id;
  final String name;

  /// The v2 gear label ('' = bodyweight), or a dataset equipment value.
  final String gear;
  final List<String> aliases;
}

enum MatchMethod { exact, alias, fuzzy }

class StrictMatch {
  const StrictMatch(this.target, this.method, this.score);
  final MatchTarget target;
  final MatchMethod method;
  final double score;
}

String _key(String s) => normalizeSpelling(s).replaceAll(RegExp(r'[^a-z0-9]'), '');

double dice(Set<String> a, Set<String> b) => a.isEmpty || b.isEmpty ? 0 : 2 * a.intersection(b).length / (a.length + b.length);

GearClass _gearOfLabel(String gear) => switch (gear) {
      'Machine' || 'Sled' => GearClass.machine,
      'Smith Machine' => GearClass.smith,
      'EZ-Bar' => GearClass.ezBar,
      'Trap Bar' => GearClass.trapBar,
      'Dumbbell' => GearClass.dumbbell,
      'Barbell' => GearClass.barbell,
      'Kettlebell' => GearClass.kettlebell,
      'Cable' => GearClass.cable,
      'Band' => GearClass.band,
      'Weighted' => GearClass.weighted,
      'Stability Ball' || 'Medicine Ball' || 'BOSU Ball' => GearClass.ball,
      '' => GearClass.bodyweight,
      _ => GearClass.other,
    };

/// The equipment family of a v2 entry (its gear label, or a machine for assisted machines named without one).
GearClass targetGear(MatchTarget t) {
  if (t.gear.isEmpty && RegExp(r'^assisted (pull-up|chin-up|dip|triceps dip|chest dip|parallel|standing|wide)', caseSensitive: false).hasMatch(t.name)) {
    return GearClass.machine;
  }
  return _gearOfLabel(t.gear);
}

/// Matches old exercises against the v2 library with the strict rule.
class StrictMatcher {
  StrictMatcher(Iterable<MatchTarget> targets) : _targets = targets.toList() {
    for (final t in _targets) {
      (_byName[_key(t.name)] ??= []).add(t);
      for (final a in t.aliases) {
        (_byAlias[_key(a)] ??= []).add(t);
      }
      _tokens[t.id] = movementTokens(t.name);
    }
  }

  final List<MatchTarget> _targets;
  final Map<String, List<MatchTarget>> _byName = {};
  final Map<String, List<MatchTarget>> _byAlias = {};
  final Map<String, Set<String>> _tokens = {};

  /// The best match for an old exercise, or null when none is confident (→ custom).
  StrictMatch? match({required String name, required String? equipment, double minFuzzy = 0.8}) {
    final gear = gearClass(equipment, name);
    bool sameGear(MatchTarget t) => targetGear(t) == gear;
    final exact = (_byName[_key(name)] ?? const []).where(sameGear).toList();
    if (exact.length == 1) return StrictMatch(exact.single, MatchMethod.exact, 1);
    final alias = (_byAlias[_key(name)] ?? const []).where(sameGear).toSet().toList();
    if (alias.length == 1) return StrictMatch(alias.single, MatchMethod.alias, 1);

    final tokens = movementTokens(name);
    final variants = tokens.intersection(variantWords);
    StrictMatch? best;
    var ambiguous = false;
    for (final t in _targets) {
      if (!sameGear(t)) continue;
      final tt = _tokens[t.id]!;
      // Same movement: identical variant and movement words; the remaining words may differ a little ("biceps" in "biceps curl").
      if (!setEquals(tt.intersection(variantWords), variants)) continue;
      final score = dice(tokens, tt);
      if (score < minFuzzy) continue;
      if (best == null || score > best.score) {
        ambiguous = false;
        best = StrictMatch(t, MatchMethod.fuzzy, score);
      } else if (score == best.score) {
        ambiguous = true;
      }
    }
    return ambiguous ? null : best;
  }
}

bool setEquals<T>(Set<T> a, Set<T> b) => a.length == b.length && a.containsAll(b);
