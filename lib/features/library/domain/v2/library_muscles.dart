/// Library v2 muscles: the dataset's target, secondary muscles and body part mapped onto the app's 20 muscles with
/// contribution weights (target 1.0, secondary 0.3), refined by movement keywords; plus the validation rules that send an
/// exercise to the review queue when its primary muscle contradicts its movement.
library;

import 'dart:math' as math;

import '../../../../core/domain/muscles.dart';

bool _has(String name, List<String> words) => words.any(name.contains);

/// Which delt a shoulder movement trains, from its name.
Muscle deltFor(String name) {
  final n = name.toLowerCase();
  if (_has(n, ['reverse fly', 'rear delt', 'rear deltoid', 'face pull', 'rear lateral', 'bent-over lateral', 'bent over lateral', 'rear fly', 'reverse pec', 'pull apart', 'rear drive'])) {
    return Muscle.rearDelt;
  }
  if (_has(n, ['lateral raise', 'side raise', 'side lateral', 'upright row', 'y raise', 'lateral', 'lu raise', 'cuban'])) return Muscle.middleDelt;
  return Muscle.frontDelt;
}

/// Movements whose dataset target is "glutes" but that the app ranks as quad-dominant (knee-dominant leg movements).
final RegExp _quadDominant = RegExp(r'squat|lunge|leg press|split|step-up|hack|sissy|pistol|wall sit|leg extension');
final RegExp _hipDominant = RegExp(r'hip thrust|glute bridge|bridge|kickback|good morning|deadlift|abduct|hip extension|pull through|swing|clam|donkey|fire hydrant|hyperextension|back extension');
final RegExp _oblique = RegExp(r'oblique|twist|side bend|woodchop|wood chop|side plank|side bridge|pallof|russian|windmill|side crunch|side jackknife|lateral flexion|rotation|bicycle');
final RegExp _pull = RegExp(r'row|pull|chin|pulldown|face pull|shrug');

/// The dataset's muscle words → one of the 20 muscles (null = not tracked: hip flexors, ankles, neck…).
Muscle? _muscleWord(String word, String name) {
  final n = name.toLowerCase();
  switch (word.toLowerCase().trim()) {
    case 'abs' || 'abdominals' || 'core' || 'lower abs':
      return _oblique.hasMatch(n) ? Muscle.obliques : Muscle.abdominals;
    case 'obliques':
      return Muscle.obliques;
    case 'pectorals' || 'chest':
      if (_has(n, ['incline', 'upper chest', 'low to high', 'low-to-high', 'reverse-grip bench', 'reverse-grip press'])) return Muscle.upperChest;
      return Muscle.lowerChest;
    case 'upper chest':
      return Muscle.upperChest;
    case 'delts' || 'shoulders' || 'deltoids':
      // Shoulders helping a pull are the rear delts; helping a press, the front delts.
      if (_pull.hasMatch(n) && !_has(n, ['upright row', 'pullover', 'push'])) return Muscle.rearDelt;
      return deltFor(n);
    case 'rear deltoids':
      return Muscle.rearDelt;
    case 'biceps' || 'brachialis':
      return Muscle.biceps;
    case 'triceps':
      return Muscle.triceps;
    case 'forearms' || 'wrist flexors' || 'wrist extensors' || 'grip muscles' || 'wrists' || 'hands':
      return Muscle.forearms;
    case 'lats' || 'latissimus dorsi':
      return Muscle.lats;
    case 'upper back' || 'rhomboids' || 'back':
      return Muscle.upperBack;
    case 'traps' || 'trapezius' || 'levator scapulae':
      return Muscle.traps;
    case 'spine' || 'lower back':
      return Muscle.lowerBack;
    case 'quads' || 'quadriceps':
      return Muscle.quadriceps;
    case 'hamstrings':
      return Muscle.hamstrings;
    case 'glutes':
      return Muscle.glutes;
    case 'calves' || 'soleus':
      return Muscle.calves;
    case 'adductors' || 'inner thighs' || 'groin':
      return Muscle.adductors;
    case 'abductors':
      return Muscle.abductors;
    default:
      return null; // hip flexors, ankles, feet, shins, rotator cuff, serratus anterior, sternocleidomastoid, cardiovascular system
  }
}

/// Contributions for one dataset entry. [name] is the v2 name (or the dataset name: only keywords matter).
MuscleTargets mapDatasetMuscles({required String name, required String target, required List<String> secondary, String bodyPart = ''}) {
  final n = name.toLowerCase();
  final out = <Muscle, double>{};
  void add(Muscle m, double w) => out[m] = math.max(out[m] ?? 0, w);

  final primary = _muscleWord(target, n);
  for (final s in secondary) {
    final m = _muscleWord(s, n);
    if (m != null && m != primary) add(m, 0.3);
  }
  if (primary == null) return MuscleTargets(out); // nothing at 1.0: fails validation, goes to the review queue

  switch (primary) {
    case Muscle.glutes when _quadDominant.hasMatch(n) && !_hipDominant.hasMatch(n):
      // Squats, lunges, leg presses: the dataset says glutes; the app ranks them as quads first.
      add(Muscle.quadriceps, 1.0);
      add(Muscle.glutes, 0.7);
    case Muscle.lowerChest:
      add(Muscle.lowerChest, 1.0);
      if (!_has(n, ['decline', 'dip'])) add(Muscle.upperChest, 0.4);
    case Muscle.upperChest:
      add(Muscle.upperChest, 1.0);
      add(Muscle.lowerChest, 0.4);
    case Muscle.frontDelt when _has(n, ['press', 'military', 'overhead', 'arnold', 'push press', 'jerk', 'handstand']):
      add(Muscle.frontDelt, 1.0);
      add(Muscle.middleDelt, 0.4);
    default:
      add(primary, 1.0);
  }
  // A secondary that the refinement made primary keeps the primary's weight only.
  return MuscleTargets(out);
}

/// What a movement may have as its primary muscle. First matching rule wins; no rule = nothing to contradict.
class MovementRule {
  const MovementRule(this.label, this.pattern, this.allowed);
  final String label;
  final RegExp pattern;
  final Set<Muscle> allowed;
}

const _chest = {Muscle.upperChest, Muscle.lowerChest};
const _delts = {Muscle.frontDelt, Muscle.middleDelt, Muscle.rearDelt};
const _back = {Muscle.lats, Muscle.upperBack, Muscle.traps, Muscle.rearDelt};
const _abs = {Muscle.abdominals, Muscle.obliques};
const _legs = {Muscle.quadriceps, Muscle.glutes, Muscle.adductors};

final List<MovementRule> movementRules = [
  MovementRule('calf', RegExp(r'calf|calves|toe raise|heel raise|donkey'), {Muscle.calves}),
  MovementRule('wrist curl', RegExp(r'wrist|gripper|hand grip|finger|forearm'), {Muscle.forearms}),
  MovementRule('leg curl', RegExp(r'leg curl|hamstring curl|nordic|inverse leg curl|glute-ham|glute ham'), {Muscle.hamstrings, Muscle.glutes}),
  MovementRule('crunch / sit-up / leg raise', RegExp(r'crunch|sit-up|curl-up|curl up|v-up|jackknife|jack knife|\bleg raise\b|\bknee raise\b|leg-hip raise|leg hip raise|\bhip raise\b|knee tuck|toes to bar|hollow|ab roll|rollout|rollerout|plank|dead bug|flutter|scissor|wiper|mountain climber|pallof'), _abs),
  MovementRule('curl', RegExp(r'curl'), {Muscle.biceps, Muscle.forearms}),
  MovementRule('straight-arm pulldown', RegExp(r'straight[- ]arm|pullover'), {Muscle.lats, ..._chest, Muscle.triceps}),
  MovementRule('triceps', RegExp(r'triceps|pushdown|skull crusher|kickback(?!.*glute)|french press|jm press|tate press|close-grip bench|close-grip press|diamond push|bench dip|triceps dip'), {Muscle.triceps}),
  MovementRule('y raise', RegExp(r'y raise'), {Muscle.middleDelt, Muscle.rearDelt, Muscle.traps, Muscle.upperBack}),
  MovementRule('reverse fly / face pull', RegExp(r'reverse fly|rear delt|rear lateral|face pull|rear fly|pull apart'), {Muscle.rearDelt, Muscle.upperBack}),
  MovementRule('raise (delts)', RegExp(r'lateral raise|front raise|side raise|upright row|shoulder raise|\braise\b'), {..._delts, Muscle.traps}),
  MovementRule('row / pulldown / pull-up', RegExp(r'\brow\b|pulldown|pull-up|chin-up|chin up|muscle-up|lat pull'), _back),
  MovementRule('leg press', RegExp(r'leg (?:\w+ )?press|hack squat|pendulum'), _legs),
  MovementRule('squat / lunge', RegExp(r'squat|lunge|split|step-up|pistol|sissy'), {..._legs, Muscle.hamstrings}),
  MovementRule('leg extension', RegExp(r'leg extension'), {Muscle.quadriceps}),
  MovementRule('hip thrust / bridge', RegExp(r'hip thrust|glute bridge|kickback|fire hydrant|clam|pull through'), {Muscle.glutes, Muscle.hamstrings}),
  MovementRule('abduction', RegExp(r'abduct'), {Muscle.abductors, Muscle.glutes}),
  MovementRule('adduction', RegExp(r'adduct'), {Muscle.adductors}),
  MovementRule('deadlift / hinge', RegExp(r'deadlift|good morning|hyperextension|back extension|hip extension|swing'), {Muscle.lowerBack, Muscle.hamstrings, Muscle.glutes}),
  MovementRule('shrug', RegExp(r'shrug'), {Muscle.traps}),
  MovementRule('fly', RegExp(r'\bfly\b|crossover|cross-over|pec deck|butterfly'), _chest),
  MovementRule('shoulder press', RegExp(r'shoulder press|overhead press|military|arnold|behind neck press|push press|\bjerk\b|handstand|pike push|z press|landmine press'), {..._delts, Muscle.triceps}),
  MovementRule('chest press / push-up / dip', RegExp(r'bench press|chest press|floor press|push-up|\bdip\b|incline press|decline press|\bpress\b'), {..._chest, Muscle.triceps, ..._delts}),
  MovementRule('twist / side bend', RegExp(r'twist|side bend|woodchop|wood chop|pallof|russian'), _abs),
];

/// The muscle at weight 1.0, when there is exactly one.
Muscle? primaryOf(MuscleTargets t) {
  final top = [for (final e in t.weights.entries) if (e.value >= 1.0) e.key];
  return top.length == 1 ? top.single : null;
}

/// Why [targets] are not acceptable for an exercise called [name] (empty = valid).
List<String> validateMuscles(String name, MuscleTargets targets) {
  final n = name.toLowerCase();
  final top = [for (final e in targets.weights.entries) if (e.value >= 1.0) e.key];
  if (top.isEmpty) return ['no primary muscle (the dataset\'s target is not one of the 20 muscles)'];
  if (top.length > 1) return ['${top.length} primary muscles: ${top.map((m) => m.label).join(', ')}'];
  final primary = top.single;
  for (final r in movementRules) {
    if (!r.pattern.hasMatch(n)) continue;
    if (r.allowed.contains(primary)) return const [];
    return ['"${r.label}" movement with ${primary.label} as primary (expected ${r.allowed.map((m) => m.label).join(' / ')})'];
  }
  return const [];
}

/// Dataset muscle words for a 20-muscle profile (the columns older code and the export read).
List<String> datasetWordsFor(Iterable<Muscle> muscles) {
  String word(Muscle m) => switch (m) {
        Muscle.upperChest || Muscle.lowerChest => 'chest',
        Muscle.frontDelt || Muscle.middleDelt || Muscle.rearDelt => 'shoulders',
        Muscle.upperBack => 'middle back',
        Muscle.lowerBack => 'lower back',
        Muscle.obliques || Muscle.abdominals => 'abdominals',
        _ => m.key,
      };
  return {for (final m in muscles) word(m)}.toList();
}
