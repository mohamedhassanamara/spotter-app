import 'conversion.dart';
import 'modality.dart';
import 'plan_config.dart';
import 'plan_models.dart';

/// The three ways to do a planned session.
enum Intensity {
  planned('Planned'),
  optimized('Optimized for today'),
  push('Push harder');

  const Intensity(this.label);
  final String label;

  static Intensity? fromName(String? n) {
    for (final i in values) {
      if (i.name == n) return i;
    }
    return null;
  }
}

/// How hard "Push harder" may go. Bounded, one lever at a time.
abstract final class PushConfig {
  /// More time in the target zone: at most this much extra.
  static const double maxExtraTime = 0.15;

  /// Steady sessions aim at the upper part of the target zone: from this fraction of the zone up (0 = bottom, 1 = top).
  static const double zoneBias = 0.5;

  /// The extra load a higher part of the zone is worth (the zone model has no finer steps).
  static const double biasLoadFactor = 0.05;
}

/// What Push harder changes.
enum PushLever { extraInterval, moreTime, higherInZone, none }

/// Today's conditions for Push harder and Optimized. All of it known before the session.
class IntensityContext {
  const IntensityContext({
    this.weekLoadOthers = 0,
    this.weekLoadCap,
    this.hardAllowed = true,
    this.pushAllowed = true,
    this.redReadiness = false,
    this.fatiguedLegs = false,
    this.readinessScore,
    this.adjustedSession,
    this.adjustedReason,
    this.adjustedRest = false,
  });

  /// The week's load without this session (finished sessions at what they did, the rest as planned).
  final double weekLoadOthers;

  /// The most load the week may reach (last week + 10 %, or + [PlanConfig.lowVolumeAllowance] points). Null: no cap known.
  final double? weekLoadCap;

  /// False the day before a leg day and on a leg day: no extra hard work.
  final bool hardAllowed;

  /// False for the short easy spin suggested on a leg day: there is nothing to push.
  final bool pushAllowed;
  final bool redReadiness;
  final bool fatiguedLegs;
  final double? readinessScore;

  /// What `adjustForToday` made of the planned session (null when it is a rest day or nothing was checked).
  final PlannedSession? adjustedSession;
  final String? adjustedReason;
  final bool adjustedRest;
}

class IntensityOption {
  const IntensityOption({
    required this.kind,
    required this.label,
    required this.session,
    required this.loadPct,
    required this.description,
    required this.weekLoad,
    this.why,
    this.warning,
    this.capped = false,
    this.lever = PushLever.none,
    this.rangeBias = 0,
  });
  final Intensity kind;

  /// Shown on the card ("Planned (you're good to go)" when Optimized merged into Planned).
  final String label;
  final PlannedSession session;

  /// Load relative to the plan: 0 = as planned, +8 = 8 % more, −20 = 20 % less.
  final int loadPct;
  final String description;

  /// The week's load with this option, and the one line saying why (Optimized) or what changed (Push harder).
  final double weekLoad;
  final String? why;

  /// Shown with a clear warning (Red readiness, Fatigued legs).
  final String? warning;

  /// Push harder was held back by the weekly cap or the hard-session rules.
  final bool capped;
  final PushLever lever;

  /// Where in the target zone the heart-rate range sits: 0 = the whole zone, [PushConfig.zoneBias] = its upper part.
  final double rangeBias;

  int get minutes => session.minutes;
}

class IntensityOptions {
  const IntensityOptions(this.options, this.defaultKind, {required this.merged});
  final List<IntensityOption> options;
  final Intensity defaultKind;

  /// Optimized changed nothing and was folded into Planned.
  final bool merged;

  IntensityOption get defaultOption => of(defaultKind);

  /// The option for [k]; a merged Optimized is the Planned card.
  IntensityOption of(Intensity k) => options.firstWhere((o) => o.kind == k, orElse: () => options.firstWhere((o) => o.kind == Intensity.planned));
}

int _pct(double value, double base) => base <= 0 ? 0 : ((value / base - 1) * 100).round();

/// The three options for [planned] under [ctx].
IntensityOptions buildIntensityOptions(PlannedSession planned, IntensityContext ctx) {
  final base = planned.load;
  final warning = ctx.redReadiness
      ? 'Your readiness is red today. Push harder is allowed, but recovering is probably worth more.'
      : ctx.fatiguedLegs
          ? 'Your legs are still tired. Push harder is allowed, but expect it to feel heavier.'
          : null;

  // Optimized: what the existing rules say about today.
  var optSession = ctx.adjustedSession;
  var optWhy = ctx.adjustedReason;
  if (ctx.adjustedRest) {
    optSession = recoveryRest(planned, optWhy);
    optWhy = optSession.adjustment;
  }
  final changed = optSession != null && !_sameSession(optSession, planned);
  final optimized = !changed
      ? null
      : IntensityOption(
          kind: Intensity.optimized,
          label: Intensity.optimized.label,
          session: optSession,
          loadPct: _pct(optSession.load, base),
          description: _describe(optSession),
          weekLoad: ctx.weekLoadOthers + optSession.load,
          why: _oneLine(optWhy, optSession, planned),
        );

  final plannedOption = IntensityOption(
    kind: Intensity.planned,
    label: changed ? Intensity.planned.label : "Planned (you're good to go)",
    session: planned,
    loadPct: 0,
    description: _describe(planned),
    weekLoad: ctx.weekLoadOthers + base,
    why: changed ? null : 'Nothing in your readiness or leg recovery asks for a change.',
  );

  final push = _push(planned, ctx, warning);
  final options = [plannedOption, ?optimized, push];
  return IntensityOptions(options, changed ? Intensity.optimized : Intensity.planned, merged: !changed);
}

PlannedSession recoveryRest(PlannedSession s, String? reason) => s.copyWith(
      type: SessionType.recovery,
      blocks: const [
        StepBlock([SessionStep(StepKind.warmup, PlanConfig.warmupMin * 60, 1, 'easy warm-up')]),
        StepBlock([SessionStep(StepKind.steady, 20 * 60, 1, 'very easy')]),
        StepBlock([SessionStep(StepKind.cooldown, PlanConfig.cooldownMin * 60, 1, 'easy cool-down')]),
      ],
      adjustment: reason ?? 'Your readiness is very low today: 20 easy minutes instead.',
      clearTitle: true,
    );

bool _sameSession(PlannedSession a, PlannedSession b) =>
    a.type == b.type && a.modality == b.modality && a.seconds == b.seconds && a.structure == b.structure;

/// "Readiness 58 and legs recovering → shorter hard parts" in one sentence: the reason plus what changed.
String _oneLine(String? reason, PlannedSession adjusted, PlannedSession planned) {
  final r = (reason ?? 'Adjusted for today.').trim();
  final delta = adjusted.minutes - planned.minutes;
  final what = adjusted.modality != planned.modality
      ? 'now on the ${adjusted.modality.label.toLowerCase()}'
      : adjusted.isHard != planned.isHard
          ? 'no hard parts'
          : delta == 0
              ? 'same time, easier'
              : '${delta > 0 ? '+' : ''}$delta min';
  return '$r → $what';
}

String _describe(PlannedSession s) {
  final z = <String>[for (final e in (s.zoneMinutes.entries.toList()..sort((a, b) => a.key.compareTo(b.key)))) if (e.value >= 1) 'Z${e.key} ${e.value.round()}'];
  return '${s.minutes} min · ${z.join(' · ')}';
}

IntensityOption _push(PlannedSession planned, IntensityContext ctx, String? warning) {
  final base = planned.load;
  final lever = ctx.pushAllowed ? _pickLever(planned) : PushLever.none;
  var session = planned;
  var bias = 0.0;
  var capped = false;
  String? note;

  PlannedSession? attempt;
  switch (lever) {
    case PushLever.extraInterval:
      attempt = ctx.hardAllowed ? _extraRep(planned) : null;
      if (attempt == null) {
        capped = true;
        note = ctx.hardAllowed ? 'No extra interval fits this session.' : 'No extra hard work the day before or on a leg day.';
      }
    case PushLever.moreTime:
      attempt = _moreTime(planned, ctx.hardAllowed);
      if (attempt == null) {
        capped = true;
        note = 'There is no safe extra time in this session.';
      }
    case PushLever.higherInZone:
      attempt = planned;
      bias = PushConfig.zoneBias;
    case PushLever.none:
      capped = true;
      note = ctx.pushAllowed ? 'Nothing safe to add to this session.' : 'Leg day: keep it easy.';
  }
  if (attempt != null) {
    final load = attempt.load * (1 + (bias > 0 ? PushConfig.biasLoadFactor : 0));
    final cap = ctx.weekLoadCap;
    if (cap != null && ctx.weekLoadOthers + load > cap + 1e-6) {
      // Over the weekly cap: the lever is dropped (a bounded step only, never partial zones).
      capped = true;
      bias = 0;
      note = 'This would take your week to ${(ctx.weekLoadOthers + load).round()} load; the cap is ${cap.round()}. Capped to Planned.';
    } else {
      session = attempt;
    }
  }
  final load = session.load * (1 + (bias > 0 ? PushConfig.biasLoadFactor : 0));
  final leverText = switch (capped ? PushLever.none : lever) {
    PushLever.extraInterval => 'One extra interval.',
    PushLever.moreTime => 'About ${((session.seconds / planned.seconds - 1) * 100).round()}% more time in your target zone.',
    PushLever.higherInZone => 'Aim for the upper half of your target zone.',
    PushLever.none => note ?? '',
  };
  return IntensityOption(
    kind: Intensity.push,
    label: Intensity.push.label,
    session: session,
    loadPct: _pct(load, base),
    description: _describe(session),
    weekLoad: ctx.weekLoadOthers + load,
    why: leverText,
    warning: warning,
    capped: capped,
    lever: capped ? PushLever.none : lever,
    rangeBias: bias,
  );
}

PushLever _pickLever(PlannedSession s) {
  if (s.isGoalEvent) return PushLever.none;
  final repeating = s.blocks.any((b) => b.reps > 1 && b.steps.any((x) => x.kind == StepKind.work));
  if (s.isHard) return repeating ? PushLever.extraInterval : PushLever.moreTime;
  if (repeating) return PushLever.moreTime;
  return PushLever.higherInZone;
}

/// One more rep of the main work block (interval sessions). Never changes a zone.
PlannedSession? _extraRep(PlannedSession s) {
  final i = _mainBlock(s);
  if (i == null) return null;
  return _withBlock(s, i, StepBlock(s.blocks[i].steps, reps: s.blocks[i].reps + 1));
}

/// Up to [PushConfig.maxExtraTime] more time in the target zone: one more rep when it fits in the limit (walk-run and other repeating
/// sessions), else longer work steps (a single tempo block). Never past the planned zone.
PlannedSession? _moreTime(PlannedSession s, bool hardAllowed) {
  if (s.isHard && !hardAllowed) return null;
  final i = _mainBlock(s);
  if (i == null) return null;
  final b = s.blocks[i];
  final targetSec = s.steps.where((x) => x.kind == StepKind.work && x.zone == _mainZone(s)).fold(0, (a, x) => a + x.seconds);
  if (targetSec == 0) return null;
  if (b.reps > 1) {
    final perRep = b.steps.where((x) => x.kind == StepKind.work && x.zone == _mainZone(s)).fold(0, (a, x) => a + x.seconds);
    if (perRep > 0 && perRep <= targetSec * PushConfig.maxExtraTime) return _withBlock(s, i, StepBlock(b.steps, reps: b.reps + 1));
    return null;
  }
  final grow = (targetSec * PushConfig.maxExtraTime / 30).floor() * 30;
  if (grow <= 0) return null;
  final w = b.steps.indexWhere((x) => x.kind == StepKind.work && x.zone == _mainZone(s));
  if (w < 0) return null;
  final steps = [...b.steps];
  final x = steps[w];
  steps[w] = SessionStep(x.kind, x.seconds + grow, x.zone, x.label, byEffort: x.byEffort, gateZone: x.gateZone);
  return _withBlock(s, i, StepBlock(steps, reps: b.reps));
}

int _mainZone(PlannedSession s) {
  final byZone = <int, int>{};
  for (final x in s.steps) {
    if (x.kind == StepKind.work || x.kind == StepKind.steady) byZone[x.zone] = (byZone[x.zone] ?? 0) + x.seconds;
  }
  if (byZone.isEmpty) return 2;
  return byZone.entries.reduce((a, b) => b.value > a.value ? b : a).key;
}

/// The block that holds the work (the one with the most work time).
int? _mainBlock(PlannedSession s) {
  int? best;
  var bestSec = 0;
  for (var i = 0; i < s.blocks.length; i++) {
    final b = s.blocks[i];
    final sec = b.steps.where((x) => x.kind == StepKind.work).fold(0, (a, x) => a + x.seconds) * b.reps;
    if (sec > bestSec) {
      best = i;
      bestSec = sec;
    }
  }
  return best;
}

PlannedSession _withBlock(PlannedSession s, int i, StepBlock b) => s.copyWith(blocks: [for (var k = 0; k < s.blocks.length; k++) k == i ? b : s.blocks[k]]);

/// The session of an option on [machine] (the machine conversion rules; "faster / slower" wording stays).
IntensityOption onMachine(IntensityOption o, CardioModality machine) => IntensityOption(
      kind: o.kind,
      label: o.label,
      session: convertSession(o.session, machine),
      loadPct: o.loadPct,
      description: o.description,
      weekLoad: o.weekLoad,
      why: o.why,
      warning: o.warning,
      capped: o.capped,
      lever: o.lever,
      rangeBias: o.rangeBias,
    );

/// The weekly load cap for [week]: the previous week's load + 10 % (or + [PlanConfig.lowVolumeAllowance] points, whichever is more).
double weeklyLoadCap(double reference) {
  final strict = reference * (1 + PlanConfig.loadGrowthCap);
  return strict > reference + PlanConfig.lowVolumeAllowance ? strict : reference + PlanConfig.lowVolumeAllowance;
}
