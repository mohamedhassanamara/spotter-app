/// Library v2, second matching pass for the exercises that fell back to custom: library exercises with a similar movement,
/// offered as a borrowed demo ("Similar movement"). Identity stays strict: a candidate never changes the custom exercise's
/// id, history, muscles or ranks; it is only shown after the owner approves it (Library review → overrides.json).
library;

import '../exercise_aliases.dart' show searchTokens;
import 'library_naming.dart';
import 'strict_match.dart';

/// Movement concepts: the dataset's words and the gym words for the same movement family. A name with any phrase of a group
/// carries the group's concept, so "skullcrusher" meets "lying triceps extension" and "hip thrust" meets "glute bridge".
const Map<String, List<String>> movementConcepts = {
  'lying-triceps-extension': ['skull crusher', 'lying triceps extension', 'lying triceps press', 'lying extension', 'skull press'],
  'hip-thrust': ['hip thrust', 'glute bridge', 'hip bridge'],
  'hip-extension': ['hip extension', 'glute kickback', 'donkey kick', 'leg kickback', 'cable kickback'],
  'face-pull': ['face pull', 'rear delt row', 'rear delt pull', 'rear pull'],
  'machine-squat': ['pendulum squat', 'hack squat', 'lever squat', 'machine squat', 'sled squat', 'lever full squat', 'belt squat'],
  'lunge': ['walking lunge', 'lunge', 'rear lunge', 'forward lunge', 'split squat'],
  'lateral-lunge': ['side lunge', 'lateral lunge', 'cossack squat'],
  'leg-extension': ['leg extension'],
  't-bar-row': ['t-bar row', 'landmine row', 'meadows row', 'lying row', 'chest supported row', 'incline row', 'chest-supported row'],
  'row': ['row', 'iso row', 'seated row', 'high row'],
  'pulldown': ['pulldown', 'lat pulldown'],
  'reverse-fly': ['reverse fly', 'rear delt fly', 'rear fly', 'rear lateral raise', 'rear delt raise'],
  'preacher-curl': ['preacher curl', 'scott curl'],
  'hip-abduction': ['hip abduction', 'abduction', 'side leg raise', 'side lying leg raise', 'lateral leg raise', 'outer hip', 'abductor', 'clam'],
  'pallof': ['pallof press', 'pallof', 'anti-rotation press'],
  'wood-chop': ['wood chop', 'woodchop', 'woodchopper', 'cable twist', 'standing twist', 'high to low twist', 'low to high twist'],
  'russian-twist': ['russian twist', 'seated twist'],
  'dragon-flag': ['dragon flag', 'lying leg raise', 'leg raise', 'hip raise', 'leg lift'],
  'grip': ['gripper', 'hand gripper', 'hand squeeze', 'grip strengthener'],
  'bench-press': ['bench press', 'chest press', 'squeeze press', 'supine press', 'hex press', 'floor press', 'close-grip press'],
  'press': ['press'],
  'kickback-triceps': ['triceps kickback', 'tricep kickback'],
};

final Map<String, List<(String, RegExp)>> _conceptPatterns = {
  for (final e in movementConcepts.entries)
    e.key: [
      for (final p in e.value) (normalizeSpelling(p), RegExp('(^| )${RegExp.escape(normalizeSpelling(p))}(s|es)?( |\$)')),
    ],
};

/// The movement concepts a name (any vocabulary) carries. The most specific phrase wins: "side leg raise" is an abduction,
/// not a leg raise, and "pallof press" is not a press, because a matched phrase inside a longer matched phrase of another
/// concept does not count.
Set<String> conceptsOf(String name) {
  final n = normalizeSpelling(name).replaceAll(RegExp(r'[()_]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  final hits = <(String, String)>[
    for (final e in _conceptPatterns.entries)
      for (final (phrase, re) in e.value)
        if (re.hasMatch(n)) (e.key, phrase),
  ];
  return {
    for (final (concept, phrase) in hits)
      if (!hits.any((o) => o.$1 != concept && o.$2.length > phrase.length && o.$2.contains(phrase))) concept,
  };
}

/// One candidate.
class BorrowMatch {
  const BorrowMatch({required this.id, required this.media, required this.name, required this.score, required this.why, required this.sameGear, required this.sameConcept});
  final String id;
  final String media;
  final String name;
  final double score;
  final String why;
  final bool sameGear;

  /// Shares a movement concept (or every movement word).
  final bool sameConcept;
}

/// The library side of the pass.
class BorrowTarget {
  const BorrowTarget({required this.id, required this.media, required this.name, required this.datasetName, required this.datasetEquipment, required this.gear});
  final String id;
  final String media;
  final String name;
  final String datasetName;
  final String datasetEquipment;
  final String gear;
}

/// Words that say which variant (for the score, never a hard rule here).
Set<String> _words(String name) => {...movementTokens(name), ...searchTokens(normalizeSpelling(name))};

/// Concepts too broad to stand next to a specific one: "Pallof press" is a Pallof, not any press.
const _generic = {'press', 'row'};

/// The best [top] library exercises to borrow a demo from, for an exercise known by [names] (its name, the names it was
/// logged under, the Liftoff name … any source's vocabulary) with [equipment]. Concepts and words of all the names count
/// together. Score: shared movement concepts 0.45, word overlap 0.35, same equipment family 0.2.
List<BorrowMatch> borrowCandidates({required Iterable<String> names, required String? equipment, required Iterable<BorrowTarget> library, int top = 3}) {
  final all = names.where((n) => n.trim().isNotEmpty).toList();
  final gear = gearClass(equipment, all.first);
  final raw = {for (final n in all) ...conceptsOf(n)};
  final concepts = raw.difference(_generic).isEmpty ? raw : raw.difference(_generic);
  final words = {for (final n in all) ..._words(n)};
  final out = <BorrowMatch>[];
  for (final t in library) {
    final tConcepts = {...conceptsOf(t.name), ...conceptsOf(t.datasetName)};
    final tWords = {..._words(t.name), ..._words(t.datasetName)};
    final shared = concepts.intersection(tConcepts);
    final conceptScore = concepts.isEmpty ? 0.0 : shared.length / concepts.length;
    final wordScore = dice(words, tWords);
    final tGear = gearClass(t.datasetEquipment, t.datasetName);
    final sameGear = tGear == gear;
    final score = 0.45 * conceptScore + 0.35 * wordScore + (sameGear ? 0.2 : 0);
    if (score < 0.25 || (shared.isEmpty && wordScore < 0.5)) continue;
    final why = [
      if (shared.isNotEmpty) 'same movement family (${shared.join(', ')})',
      'words ${(wordScore * 100).round()}%',
      sameGear ? 'same equipment' : 'other equipment (${t.gear.isEmpty ? 'bodyweight' : t.gear})',
    ].join(' · ');
    out.add(BorrowMatch(
      id: t.id,
      media: t.media,
      name: t.name,
      score: double.parse(score.toStringAsFixed(3)),
      why: why,
      sameGear: sameGear,
      sameConcept: shared.isNotEmpty,
    ));
  }
  out.sort((a, b) {
    final c = b.score.compareTo(a.score);
    return c != 0 ? c : a.name.compareTo(b.name);
  });
  return out.take(top).toList();
}
