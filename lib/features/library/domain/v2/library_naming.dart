/// Library v2 naming: one convention for every exercise, applied by code (never by hand). Rules in docs/library/NAMING.md.
///
/// Format: **Equipment + Movement + Variant**, title case: "Machine Chest Press", "Cable Lateral Raise", "EZ-Bar Curl",
/// "Smith Machine Bench Press". Bodyweight movements carry no equipment word ("Pull-Up", "Crunch"); a few movements read
/// better with the equipment as a suffix ("Lying Leg Curl (Machine)").
library;

/// The dataset's equipment value → the word the name starts with ('' = none) and the words that already say it.
class GearSpec {
  const GearSpec(this.label, this.synonyms);
  final String label;

  /// Lower-case phrases that name this equipment inside a dataset name; longest first.
  final List<String> synonyms;
}

const Map<String, GearSpec> gearSpecs = {
  'dumbbell': GearSpec('Dumbbell', ['dumbbells', 'dumbbell']),
  'barbell': GearSpec('Barbell', ['barbell']),
  'olympic barbell': GearSpec('Barbell', ['olympic barbell', 'barbell']),
  'ez barbell': GearSpec('EZ-Bar', ['ez barbell', 'ez-barbell', 'e-z bar', 'ez bar', 'ez-bar', 'sz-bar', 'sz bar']),
  'trap bar': GearSpec('Trap Bar', ['trap bar']),
  'cable': GearSpec('Cable', ['cable']),
  'leverage machine': GearSpec('Machine', ['leverage machine', 'leverage', 'lever', 'machine']),
  'smith machine': GearSpec('Smith Machine', ['smith machine', 'smith']),
  'sled machine': GearSpec('Sled', ['sled machine', 'sled']),
  'kettlebell': GearSpec('Kettlebell', ['kettlebells', 'kettlebell']),
  'band': GearSpec('Band', ['resistance band', 'band']),
  'resistance band': GearSpec('Band', ['resistance band', 'band']),
  'medicine ball': GearSpec('Medicine Ball', ['medicine ball']),
  'stability ball': GearSpec('Stability Ball', ['stability ball', 'exercise ball', 'swiss ball']),
  'bosu ball': GearSpec('BOSU Ball', ['bosu ball', 'bosu']),
  'weighted': GearSpec('Weighted', ['weighted']),
  'roller': GearSpec('Foam Roller', ['foam roller', 'roller']),
  'wheel roller': GearSpec('Ab Wheel', ['wheel roller', 'ab wheel']),
  'hammer': GearSpec('Sledgehammer', ['sledgehammer', 'hammer']),
  'tire': GearSpec('Tire', ['tire']),
  'body weight': GearSpec('', ['bodyweight', 'body weight']),
  'assisted': GearSpec('', []),
  'rope': GearSpec('', []),
};

/// Presentation-only markers: the same movement filmed another way. Removed from the name; dedupe prefers the plain one.
/// Order = preference (index 0 is the best GIF to keep).
const List<String> presentationMarkers = ['', '(male)', '(female)', 'v. 2', 'v. 3', '(back pov)', '(side pov)'];

/// The result of naming one dataset entry.
class NamedExercise {
  const NamedExercise({required this.name, required this.marker, required this.movement, required this.gear});

  /// The display name, e.g. "Machine Chest Press".
  final String name;

  /// The presentation marker removed from the dataset name ('' when none), e.g. "v. 2" or "(female)".
  final String marker;

  /// The normalised movement words without equipment, lower case, e.g. "chest press" (used for clustering and matching).
  final String movement;

  /// The equipment label ('' for bodyweight).
  final String gear;
}

// Spelling: whole-phrase rewrites on the lower-cased name, in order.
final List<(RegExp, String)> _spelling = [
  (RegExp(r'в°|º|˚'), '°'),
  (RegExp(r'\b45 ?degrees?\b'), '45°'),
  (RegExp(r'\brevers\b'), 'reverse'),
  (RegExp(r'\bpeacher\b'), 'preacher'),
  (RegExp(r'\bbent[\s-]over\b'), 'bent-over'),
  (RegExp(r'\bstraight[\s-]legs?\b'), 'straight-leg'),
  (RegExp(r'\bsledge hammer\b'), 'sledgehammer'),
  (RegExp(r'\bsz[\s-]bar\b'), 'ez-bar'),
  (RegExp(r'\bpull[\s-]?ups?\b'), 'pull-up'),
  (RegExp(r'\bchin[\s-]?ups?\b'), 'chin-up'),
  (RegExp(r'\bpush[\s-]?ups?\b'), 'push-up'),
  (RegExp(r'\bsit[\s-]?ups?\b'), 'sit-up'),
  (RegExp(r'\bstep[\s-]?ups?\b'), 'step-up'),
  (RegExp(r'\bmuscle[\s-]?ups?\b'), 'muscle-up'),
  (RegExp(r'\bpull[\s-]?downs?\b'), 'pulldown'),
  (RegExp(r'\blateral pulldown\b'), 'lat pulldown'),
  (RegExp(r'\bpush[\s-]?downs?\b'), 'pushdown'),
  (RegExp(r'\bpress[\s-]?downs?\b'), 'pushdown'),
  (RegExp(r'\btriceps?\b'), 'triceps'),
  (RegExp(r'\bbiceps?\b'), 'biceps'),
  (RegExp(r'\b(?:one|single|1)[\s-]arms?\b'), 'single-arm'),
  (RegExp(r'\b(?:one|single|1)[\s-]legs?\b'), 'single-leg'),
  (RegExp(r'\b(?:one|single)[\s-]hands?\b'), 'single-arm'),
  (RegExp(r'\btwo[\s-]arms?\b'), 'two-arm'),
  (RegExp(r'\btwo[\s-]legs?\b'), 'two-leg'),
  (RegExp(r'\balternate\b'), 'alternating'),
  (RegExp(r'\b(close|wide|narrow|reverse|neutral|medium|parallel|mixed|hammer|underhand|overhand|clean)[\s-]grip\b'), '\$1-grip'),
  (RegExp(r'\bflyes?\b|\bflys\b'), 'fly'),
  (RegExp(r'\brdl\b'), 'romanian deadlift'),
  (RegExp(r'\bstiff[\s-]leg(?:ged)?\b'), 'stiff-leg'),
  (RegExp(r'\bskull[\s-]?crushers?\b'), 'skull crusher'),
  (RegExp(r'\by[\s-]raises?\b'), 'y raise'),
  (RegExp(r'\bt[\s-]bar\b'), 't-bar'),
  (RegExp(r'\bv[\s-]bar\b'), 'v-bar'),
  (RegExp(r'\bv[\s-]ups?\b'), 'v-up'),
  (RegExp(r'\bsquats\b'), 'squat'),
  (RegExp(r'\blunges\b'), 'lunge'),
  (RegExp(r'\bcrunches\b'), 'crunch'),
  (RegExp(r'\braises\b'), 'raise'),
  (RegExp(r'\bcurls\b'), 'curl'),
  (RegExp(r'\brows\b'), 'row'),
  (RegExp(r'\bdips\b'), 'dip'),
  (RegExp(r'\bshrugs\b'), 'shrug'),
  (RegExp(r'\bextensions\b'), 'extension'),
  (RegExp(r'\bdeadlifts\b'), 'deadlift'),
  (RegExp(r'\bthrusts\b'), 'thrust'),
  (RegExp(r'\bkickbacks\b'), 'kickback'),
  (RegExp(r'\(with rope(?: attachment)?\)|\(rope attachment\)|\(with rope\)'), '(rope)'),
  (RegExp(r'\s+'), ' '),
];

/// Movements that read badly with the equipment first: "Lying Leg Curl (Machine)", not "Machine Lying Leg Curl".
const Map<String, Set<String>> suffixForms = {
  'Machine': {'lying leg curl', 'seated leg curl', 'kneeling leg curl', 'standing leg curl'},
};

const Set<String> _smallWords = {'with', 'on', 'of', 'and', 'to', 'the', 'a', 'an', 'in', 'at', 'for', 'or', 'into', 'onto', 'from', 'vs'};
const Map<String, String> _acronyms = {'ez-bar': 'EZ-Bar', 'jm': 'JM', 'bosu': 'BOSU', 'trx': 'TRX', 'v-bar': 'V-Bar', 't-bar': 'T-Bar', 'v-up': 'V-Up', 'l-sit': 'L-Sit', 'w': 'W', 'y': 'Y', 'i': 'I', 't': 'T', 'x': 'X'};

String _cap(String w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1);

/// Title case: every word capitalised (each part of a hyphenated word), small joining words lower case except first.
String titleCase(String s) {
  final words = s.split(' ').where((w) => w.isNotEmpty).toList();
  final out = <String>[];
  for (final (i, raw) in words.indexed) {
    final open = raw.startsWith('(') ? '(' : '';
    final close = raw.endsWith(')') ? ')' : '';
    final w = raw.substring(open.length, raw.length - close.length);
    String word;
    if (_acronyms.containsKey(w)) {
      word = _acronyms[w]!;
    } else if (i > 0 && open.isEmpty && _smallWords.contains(w)) {
      word = w;
    } else {
      final parts = w.split('-');
      word = [for (final (j, p) in parts.indexed) _acronyms[p] ?? (j > 0 && _smallWords.contains(p) ? p : _cap(p))].join('-');
    }
    out.add('$open$word$close');
  }
  return out.join(' ');
}

/// Lower-case, normalised spelling of any exercise name (dataset, my routines, Liftoff), markers kept.
String normalizeSpelling(String raw) {
  var s = raw.toLowerCase().trim();
  for (final (re, to) in _spelling) {
    s = s.replaceAllMapped(re, (m) => to.replaceAll(r'$1', m.groupCount > 0 ? m.group(1) ?? '' : ''));
  }
  return s.trim();
}

String _removeGear(String s, GearSpec gear) {
  var out = ' $s ';
  for (final syn in gear.synonyms) {
    out = out
        .replaceAll('(on $syn, ', '(')
        .replaceAll('(on $syn)', ' ')
        .replaceAll('(with $syn)', ' ')
        .replaceAll(' on $syn ', ' ')
        .replaceAll(' on an $syn ', ' ')
        .replaceAll(' on a $syn ', ' ')
        .replaceAll(' with $syn ', ' ')
        .replaceAll(' $syn ', ' ');
  }
  return out.replaceAll(RegExp(r'\(\s*\)'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Names one dataset entry ([datasetName] as published, [equipment] the dataset's equipment value).
NamedExercise nameExercise(String datasetName, String equipment) {
  var s = normalizeSpelling(datasetName);
  var marker = '';
  for (final m in presentationMarkers.skip(1)) {
    final re = RegExp('${RegExp.escape(m)}\$|${RegExp.escape(m)}(?=\\s)');
    if (re.hasMatch(s)) {
      marker = m;
      s = s.replaceFirst(re, '').trim();
      break;
    }
  }
  s = s.replaceAll(RegExp(r'\s*-\s*$'), '').replaceAll(RegExp(r'\s+'), ' ').trim();
  final gear = gearSpecs[equipment] ?? const GearSpec('', []);
  var movement = _removeGear(s, gear);
  // "assisted pull-up" on a lever machine is the assisted machine itself: no "Machine" word in front.
  final assistedMachine = equipment == 'leverage machine' && movement.startsWith('assisted ');
  // The name is only the equipment ("sledgehammer"): it stays as it is.
  final label = assistedMachine || movement.isEmpty ? '' : gear.label;
  if (movement.isEmpty) movement = s;
  final String name;
  if (suffixForms[label]?.contains(movement) ?? false) {
    name = '${titleCase(movement)} ($label)';
  } else {
    name = label.isEmpty ? titleCase(movement) : '$label ${titleCase(movement)}';
  }
  return NamedExercise(name: name, marker: marker, movement: movement, gear: label);
}
