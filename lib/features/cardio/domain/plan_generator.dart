import 'dart:math' as math;

import 'cardio_goal.dart';
import 'modality.dart';
import 'plan_config.dart';
import 'plan_models.dart';
import 'questionnaire.dart';
import 'run_walk_ladder.dart';
import 'starting_level.dart';

class PlanInput {
  const PlanInput({
    required this.questionnaire,
    required this.level,
    required this.start,
    this.bodyKg,
    this.blockedWeekdays = const {},
    this.weeks,
  });
  final Questionnaire questionnaire;
  final int level;
  final DateTime start;
  final double? bodyKg;

  /// Weekdays (DateTime.monday…) where no cardio may be placed (leg days, Phase 3).
  final Set<int> blockedWeekdays;

  /// Overrides the computed plan length (tests).
  final int? weeks;
}

/// Deterministic, rule-based plan generation. No randomness, no network, no LLM.
CardioPlan generatePlan(PlanInput input) => _PlanGenerator(input).generate();

/// Weekdays for [n] sessions: spread as evenly as possible, honouring preferred days and avoiding blocked ones.
List<int> chooseWeekdays(int n, Set<int> preferred, Set<int> blocked) {
  final free = [for (var d = 1; d <= 7; d++) if (!blocked.contains(d)) d];
  final k = math.min(n, free.length);
  List<int>? best;
  double bestScore = double.infinity;
  void rec(int from, List<int> cur) {
    if (cur.length == k) {
      final gaps = [for (var i = 0; i < k; i++) (i == k - 1 ? cur.first + 7 : cur[i + 1]) - cur[i]];
      var score = gaps.fold<double>(0, (s, g) => s + g * g);
      if (preferred.isNotEmpty) {
        final chosen = cur.toSet();
        score += (preferred.length >= k ? chosen.difference(preferred).length : preferred.difference(chosen).length) * 1000;
      }
      if (score < bestScore) {
        bestScore = score;
        best = [...cur];
      }
      return;
    }
    for (var i = from; i < free.length; i++) {
      cur.add(free[i]);
      rec(i + 1, cur);
      cur.removeLast();
    }
  }

  rec(0, []);
  return best ?? const [];
}

class _PlanGenerator {
  _PlanGenerator(this.input) : q = input.questionnaire;
  final PlanInput input;
  final Questionnaire q;

  late List<int> offsets; // chronological day offsets within a week
  late List<int> weekdays; // matching weekdays
  var _rot = 0;

  double _allowed(double? ref) => ref == null ? double.infinity : math.max(ref * (1 + PlanConfig.loadGrowthCap), ref + PlanConfig.lowVolumeAllowance);

  // ── building blocks ──────────────────────────────────────────────────
  static const _wu = SessionStep(StepKind.warmup, PlanConfig.warmupMin * 60, 1, 'easy warm-up');
  static const _cd = SessionStep(StepKind.cooldown, PlanConfig.cooldownMin * 60, 1, 'easy cool-down');
  List<StepBlock> _wrap(List<StepBlock> main) => [const StepBlock([_wu]), ...main, const StepBlock([_cd])];

  List<StepBlock> _steady(int min, {int zone = 2, String label = 'steady'}) =>
      _wrap([StepBlock([SessionStep(StepKind.steady, min * 60, zone, label)])]);

  List<StepBlock> _runWalk(LadderStep s) => _wrap([
        if (s.continuous)
          StepBlock([SessionStep(StepKind.work, s.runSec, 2, 'run')])
        else
          StepBlock([SessionStep(StepKind.work, s.runSec, 2, 'run'), SessionStep(StepKind.recovery, s.walkSec, 1, 'walk')], reps: s.reps),
      ]);

  List<StepBlock> _quality(SessionType t, int i) {
    switch (t) {
      case SessionType.tempo:
        final (r, w, rec) = PlanConfig.tempoLadder[math.min(i, PlanConfig.tempoLadder.length - 1)];
        return _wrap([
          StepBlock([
            SessionStep(StepKind.work, w * 60, 3, 'tempo'),
            if (rec > 0) SessionStep(StepKind.recovery, rec * 60, 1, 'easy'),
          ], reps: r),
        ]);
      case SessionType.intervals:
        final idx = math.min(i, PlanConfig.intervalLadder.length - 1);
        final (r, w, rec) = PlanConfig.intervalLadder[idx];
        return _wrap([
          StepBlock([SessionStep(StepKind.work, w * 60, idx >= 4 ? 5 : 4, 'hard'), SessionStep(StepKind.recovery, rec * 60, 1, 'easy')], reps: r),
        ]);
      default:
        final (r, w, rec) = PlanConfig.pushEaseLadder[math.min(i, PlanConfig.pushEaseLadder.length - 1)];
        return _wrap([
          StepBlock([SessionStep(StepKind.work, w * 60, 3, 'push'), SessionStep(StepKind.recovery, rec * 60, 1, 'ease')], reps: r),
        ]);
    }
  }

  PlannedSession _session(int week, int slot, SessionType type, CardioModality m, List<StepBlock> blocks, String why, {int? ladder, String? title}) =>
      PlannedSession(week: week, dayOffset: offsets[slot], weekday: weekdays[slot], type: type, modality: m, blocks: blocks, why: why, ladderStep: ladder, title: title);

  double _load(List<PlannedSession> s) => s.fold(0.0, (a, x) => a + x.load);

  // ── entry ────────────────────────────────────────────────────────────
  CardioPlan generate() {
    final n = q.sessionsPerWeek.clamp(2, 6);
    weekdays = chooseWeekdays(n, q.preferredWeekdays, input.blockedWeekdays);
    final startWd = input.start.weekday;
    final pairs = [for (final w in weekdays) ((w - startWd) % 7, w)]..sort((a, b) => a.$1.compareTo(b.$1));
    offsets = [for (final p in pairs) p.$1];
    weekdays = [for (final p in pairs) p.$2];
    return q.isDistance ? _distance() : _health();
  }

  List<String> _notes() {
    final s = q.screening;
    return [
      if (s.needsClearance) 'You answered yes to a heart or dizziness question: please get medical clearance before you start. The plan stays available; you decide.',
      if (s.hasJointProblems) 'Joint problems (${s.joints.map((j) => j.label.toLowerCase()).join(', ')}): the plan prefers low-impact machines.',
      if (input.blockedWeekdays.isNotEmpty && weekdays.length < q.sessionsPerWeek) 'Only ${weekdays.length} days are free of rest-day rules, so the plan has ${weekdays.length} sessions a week.',
      'Every session has a 5 min easy warm-up and a 5 min cool-down. Intensity is heart-rate zones × time, so a session means the same on every machine.',
    ];
  }

  // ── distance goals ───────────────────────────────────────────────────
  CardioPlan _distance() {
    final goal = q.raceGoal!;
    final td = q.targetDate;
    final available = td == null ? null : (DateTime(td.year, td.month, td.day).difference(DateTime(input.start.year, input.start.month, input.start.day)).inDays / 7).ceil();
    var total = input.weeks ?? available ?? minWeeksFor(goal, input.level, q.runAbility, q.sessionsPerWeek);
    total = total.clamp(4, 60);

    final step0 = q.runAbility == RunAbility.thirtyPlus ? 10 : input.level;
    final taperF = PlanConfig.taperFactors[goal]!;
    final taper = math.min(taperF.length, math.max(1, total ~/ 5));
    final peak = total >= 8 ? PlanConfig.peakWeeks : (total >= 5 ? 1 : 0);
    final rest = math.max(0, total - taper - peak);
    final base = rest == 0 ? 0 : (rest >= 3 ? math.min(rest - 1, math.max(2, (rest * 0.4).round())) : 1);
    final build = rest - base;
    final phases = <PlanPhase>[];
    var w0 = 1;
    void add(String name, int len, String why) {
      if (len <= 0) return;
      phases.add(PlanPhase(name, w0, w0 + len - 1, why));
      w0 += len;
    }

    final startsOnLadder = step0 < readyLadderStep;
    add('Base', base, startsOnLadder ? 'Build easy Zone 2 running time and the run-walk habit. No hard sessions until you can run 20–30 minutes continuously.' : 'Easy Zone 2 running volume: a solid aerobic base before any hard work.');
    add('Build', build, 'Longer long runs and the first quality session each week (tempo, intervals) once you are ready for them.');
    add('Peak', peak, 'Your biggest weeks: the longest long run and sharpest quality sessions.');
    add('Taper', taper, 'Load drops while intensity stays, so you arrive fresh for your ${goal.label}.');
    String phaseOf(int w) => phases.firstWhere((p) => w >= p.firstWhere0 && w <= p.lastWeek, orElse: () => phases.last).name;

    final runMod = q.equipment.outdoor ? CardioModality.outdoorRun : CardioModality.treadmill;
    final weeks = <PlanWeek>[];

    var step = step0;
    var ready = step >= readyLadderStep;
    double? ref; // last non-easy week load
    var peakLoad = 0.0;
    var tempoI = 0, intervalI = 0, qCount = 0;
    var longMin = 30;
    final longCap = PlanConfig.peakLongRunMin[goal]!;
    final n = weekdays.length;
    var prevVec = List.filled(n, step);

    for (var w = 1; w <= total; w++) {
      final phase = phaseOf(w);
      final isTaper = phase == 'Taper';
      final isEasy = w % PlanConfig.easyWeekEvery == 0 && !isTaper && w != total;
      final lighten = isEasy || isTaper;
      final budget = _allowed(ref);
      List<PlannedSession> sessions;
      String? note;

      if (!ready) {
        // Ladder week.
        final cur = step;
        // Start from last normal week's steps (never lower), then climb from the last session back.
        var v = [...prevVec];
        if (lighten) {
          final target = ref == null ? double.infinity : ref * (isTaper ? 0.6 : 0.75);
          var s = cur;
          while (s > 1 && _ladderLoad(List.filled(n, s)) > target) {
            s--;
          }
          v = List.filled(n, s);
          note = isTaper ? 'Taper: a gentler step so you arrive fresh.' : 'Easy week: the same run-walk at a gentler step, about 30% less load.';
        } else if (ref != null) {
          // Level up: always raise the lowest session (the last of the lowest group, so the steps
          // stay non-decreasing), never past one step above last week's top step.
          final top = math.min(10, cur + PlanConfig.maxLadderStepsPerWeek);
          while (true) {
            final low = v.reduce(math.min);
            if (low >= top) break;
            final i = v.lastIndexOf(low);
            final t = [...v]..[i] = low + 1;
            if (_ladderLoad(t) > budget) break;
            v = t;
          }
        }
        sessions = [
          for (var i = 0; i < n; i++)
            _session(w, i, SessionType.runWalk, runMod, _runWalk(ladderStep(v[i])), _ladderWhy(w, phase, v[i], v[i] > cur, lighten), ladder: v[i]),
        ];
        if (!lighten) {
          step = v.last;
          prevVec = v;
          if (ready == false && step >= readyLadderStep) ready = true;
        }
        if (!lighten) ref = _load(sessions);
      } else {
        // Runner week.
        final quality = !isEasy && (phase == 'Build' || phase == 'Peak' || isTaper) && w != total;
        final wantQ2 = phase == 'Peak' && n >= 5;
        List<PlannedSession> mk(int L, bool withQ) => _runnerWeek(
              w, phase, L, withQ, wantQ2 && withQ, runMod, goal,
              tempoI: tempoI, intervalI: intervalI, qCount: qCount, isEasy: isEasy, isTaper: isTaper,
            );
        double upper;
        if (isTaper) {
          upper = peakLoad * taperF[math.min(w - phases.firstWhere((p) => p.name == 'Taper').firstWeek, taperF.length - 1)];
          note = w == total ? 'Goal week: run your ${goal.label} when you are ready. Keep these sessions short and easy.' : 'Taper: less volume, same sharpness.';
        } else if (isEasy) {
          upper = (ref ?? double.infinity) * 0.75;
          note = 'Easy week: about 30% less load to absorb the work.';
        } else {
          upper = budget;
        }
        var L = longMin;
        var withQ = quality;
        var found = false;
        for (var attempt = 0; attempt < 2 && !found; attempt++) {
          if (ref == null) {
            L = longMin;
            found = true;
            break;
          }
          final cap = (isEasy || isTaper) ? longMin : longCap;
          for (var c = cap; c >= 15; c--) {
            if (_load(mk(c, withQ)) <= upper) {
              L = c;
              found = true;
              break;
            }
          }
          if (!found) withQ = false;
        }
        if (!found) L = 15;
        sessions = mk(L, withQ);
        if (withQ) {
          for (final s in sessions) {
            if (s.type == SessionType.tempo) tempoI++;
            if (s.type == SessionType.intervals) intervalI++;
          }
          qCount++;
        }
        if (!isEasy && !isTaper) {
          longMin = math.max(L, 15);
          ref = _load(sessions);
        }
      }
      final wl = _load(sessions);
      if (!isTaper && !isEasy) peakLoad = math.max(peakLoad, wl);
      weeks.add(PlanWeek(index: w, phase: phase, isEasy: isEasy, sessions: sessions, note: note));
    }

    return CardioPlan(
      start: input.start,
      title: '${goal.label} plan · $total weeks',
      phases: phases,
      weeks: weeks,
      notes: [
        ..._notes(),
        if (step0 < readyLadderStep && (input.bodyKg ?? 0) >= PlanConfig.heavyBodyKg) 'At your body weight run-walk is hard on the joints: stay on the gentlest step that keeps you in Zone 2, walk whenever your shins or knees complain, and consider the lower-impact health plan first (it builds the same aerobic base).',
        if (q.targetTime != null) 'Target time noted. Spotter coaches by heart-rate zone, not pace, so there are no pace targets: building the aerobic engine is what lowers your time.',
      ],
      startLevel: input.level,
    );
  }

  double _ladderLoad(List<int> steps) => steps.fold(0.0, (s, st) => s + _runWalkLoad(ladderStep(st)));

  double _runWalkLoad(LadderStep s) {
    final run = s.totalRunSec / 60.0, walk = s.walkSec * s.reps / 60.0;
    return (PlanConfig.warmupMin + PlanConfig.cooldownMin) * 1.0 + run * 2 + walk * 1;
  }

  String _ladderWhy(int w, String phase, int step, bool progressed, bool easy) {
    final s = ladderStep(step);
    final lead = easy
        ? 'Easy week: dropping to run-walk step $step (${s.pattern}) so your body can absorb the last weeks.'
        : progressed
            ? 'Step up to run-walk step $step (${s.pattern}): ${s.totalRunMin} min of running in total, the next small increase.'
            : 'Run-walk step $step (${s.pattern}): ${s.totalRunMin} min of running. Repeating a step builds the habit before it gets longer.';
    final String tail;
    if (step <= 4) {
      tail = ' Run segments target Zone 2 (Zone 3 is tolerated at this stage); if your heart rate goes above the target, walk until it drops back.';
    } else if (step < readyLadderStep) {
      tail = ' Keep run segments in Zone 2; walk until your heart rate comes back down if it climbs above.';
    } else {
      tail = ' A continuous run in Zone 2: this is the milestone that unlocks tempo and interval work.';
    }
    return lead + tail;
  }

  List<PlannedSession> _runnerWeek(
    int w,
    String phase,
    int L,
    bool withQ,
    bool withQ2,
    CardioModality m,
    RaceGoal goal, {
    required int tempoI,
    required int intervalI,
    required int qCount,
    required bool isEasy,
    required bool isTaper,
  }) {
    final n = weekdays.length;
    final easyMin = math.max(15, (L * 0.6).round());
    // Slot types by sessions per week; the last slot is always the long run, the first is never hard.
    final slots = <String>[
      ...switch (n) {
        2 => [withQ ? 'q1' : 'easy'],
        3 => ['easy', withQ ? 'q1' : 'easy'],
        4 => ['easy', withQ ? 'q1' : 'easy', 'easy'],
        5 => ['recovery', withQ ? 'q1' : 'easy', 'easy', withQ2 ? 'q2' : 'easy'],
        _ => ['recovery', 'easy', withQ ? 'q1' : 'easy', 'easy', withQ2 ? 'q2' : 'easy'],
      },
      'long',
    ];
    // Quality alternates tempo / intervals; long-distance goals lean on tempo.
    final tempoFirst = goal.index >= RaceGoal.half.index || qCount.isEven;
    SessionType qType(String s) => (s == 'q1' ? tempoFirst : !tempoFirst) ? SessionType.tempo : SessionType.intervals;
    final out = <PlannedSession>[];
    for (var i = 0; i < slots.length; i++) {
      final s = slots[i];
      if (s == 'long') {
        out.add(_session(w, i, SessionType.longEasy, m, _steady(L), 'Long easy run: the key session for your ${goal.label}. $L min in Zone 2 builds endurance and fat-burning without hard effort.${isEasy ? ' Shorter this week (easy week).' : ''}', title: null));
      } else if (s == 'recovery') {
        out.add(_session(w, i, SessionType.recovery, m, _steady(20, zone: 1, label: 'very easy'), 'Recovery (Zone 1): 20 min of very easy movement. It adds almost no fatigue and keeps the habit going between harder days.'));
      } else if (s == 'easy') {
        out.add(_session(w, i, SessionType.easy, m, _steady(easyMin), 'Easy run in Zone 2, $easyMin min: the aerobic base of every plan. If you can speak in full sentences you are in the right zone.'));
      } else {
        final t = qType(s);
        final idx = t == SessionType.tempo ? tempoI : intervalI;
        final b = _quality(t, idx);
        out.add(_session(w, i, t, m, b,
            t == SessionType.tempo
                ? 'Tempo (Zone 3): comfortably hard blocks that raise the pace you can hold. Unlocked because you now run 20+ minutes continuously.'
                : 'Intervals (Zone 4–5): short hard efforts with easy recovery to lift your top-end fitness. Unlocked because you now run 20+ minutes continuously.'));
      }
    }
    return out;
  }

  // ── health goals ─────────────────────────────────────────────────────
  bool _heavyEarly(int week) => (input.bodyKg ?? 0) >= PlanConfig.heavyBodyKg && week <= 4;
  bool _restricted(int week) => q.screening.hasJointProblems || _heavyEarly(week);

  /// Modalities for a health-goal session. Joint problems → low-impact machines (bike, elliptical)
  /// when the user has them; heavy early weeks → no outdoor running.
  List<CardioModality> _allowedModalities(int week) {
    final avail = q.equipment.available;
    final s = q.screening;
    var list = [...avail];
    if (s.joints.contains(JointProblem.knees) || s.joints.contains(JointProblem.ankles)) {
      list.removeWhere((m) => m == CardioModality.stairMachine);
    }
    if (s.hasJointProblems && list.any((m) => m.lowImpact)) {
      list = [for (final m in list) if (m.lowImpact) m];
    } else if (_restricted(week)) {
      list.removeWhere((m) => m == CardioModality.outdoorRun);
    }
    return list.isEmpty ? avail : list;
  }

  CardioModality _nextModality(int week) {
    final l = _allowedModalities(week);
    return l[_rot++ % l.length];
  }

  CardioPlan _health() {
    final goals = q.healthGoals.isEmpty ? {HealthGoal.generalHealth} : q.healthGoals;
    final total = input.weeks ?? PlanConfig.healthCycleWeeks;
    final n = weekdays.length;
    final target = goals.map((g) => PlanConfig.weeklyTargetMin[g]!).reduce(math.max);
    final dPeak = math.min(60, (target / (n + 0.3)).round());
    final band = PlanConfig.levelBand(input.level);
    final d0 = math.min(PlanConfig.startSteadyMin[band], dPeak);
    final vo2 = goals.contains(HealthGoal.vo2Max);

    final phases = [
      PlanPhase('Base', 1, math.min(4, total), 'Four weeks of consistent Zone 2: the aerobic foundation. No hard sessions yet.'),
      if (total > 4) PlanPhase('Build', 5, math.min(8, total), vo2 ? 'Adds one interval session a week (Zone 4) to lift VO2 max, on top of steady Zone 2.' : 'Adds one push / ease session a week and grows your Zone 2 time.'),
      if (total > 8) PlanPhase('Maintain', 9, total, 'Hold the load you built, keep the quality session, and let the gains settle. Then the cycle repeats.'),
    ];
    String phaseOf(int w) => w <= 4 ? 'Base' : w <= 8 ? 'Build' : 'Maintain';

    final weeks = <PlanWeek>[];
    double? ref;
    var d = d0;
    var qi = 0;
    for (var w = 1; w <= total; w++) {
      final phase = phaseOf(w);
      final isEasy = w % PlanConfig.easyWeekEvery == 0;
      final hardOk = w >= PlanConfig.healthHardUnlockWeek && !isEasy;
      final budget = _allowed(ref);
      final upper = isEasy ? (ref ?? double.infinity) * 0.75 : budget;
      final rotSave = _rot;
      List<PlannedSession> mk(int D, bool withQ) {
        _rot = rotSave;
        return _healthWeek(w, phase, D, withQ, vo2, qi, isEasy);
      }

      final dCap = phase == 'Maintain' ? d : math.max(d, dPeak);
      final startQ = hardOk;
      var withQ = startQ;
      var D = d0;
      if (ref != null) {
        var found = false;
        for (var attempt = 0; attempt < 2 && !found; attempt++) {
          for (var c = isEasy ? d : dCap; c >= 10; c--) {
            if (_load(mk(c, withQ)) <= upper) {
              D = c;
              found = true;
              break;
            }
          }
          if (!found) withQ = false;
        }
        if (!found) D = 10;
      }
      final sessions = mk(D, withQ);
      if (withQ) qi++;
      if (!isEasy) {
        d = D;
        ref = _load(sessions);
      }
      weeks.add(PlanWeek(
        index: w,
        phase: phase,
        isEasy: isEasy,
        sessions: sessions,
        note: isEasy ? 'Easy week: about 30% less load.' : (w == PlanConfig.healthHardUnlockWeek ? 'First hard session: unlocked after four weeks of consistent Zone 2.' : null),
      ));
    }

    final title = goals.length == 1 ? goals.first.label : goals.map((g) => g.label).join(' + ');
    return CardioPlan(
      start: input.start,
      title: '$title · $total weeks',
      phases: phases,
      weeks: weeks,
      notes: [
        ..._notes(),
        if ((input.bodyKg ?? 0) >= PlanConfig.heavyBodyKg) 'Your body weight means the first four weeks avoid running to protect your joints: bike, elliptical, stairs and incline walking build the same aerobic base.',
        'This plan covers one ${PlanConfig.healthCycleWeeks}-week cycle (base → build → maintain). Continue and the next cycle is re-planned from how you did.',
      ],
      startLevel: input.level,
    );
  }

  List<PlannedSession> _healthWeek(int w, String phase, int D, bool withQ, bool vo2, int qi, bool isEasy) {
    final n = weekdays.length;
    final longMin = math.min(PlanConfig.maxSessionMainMin, (D * 1.3).round());
    final slots = <String>[
      ...switch (n) {
        2 => [withQ ? 'q' : 'steady'],
        3 => ['steady', withQ ? 'q' : 'steady'],
        4 => ['steady', withQ ? 'q' : 'steady', 'steady'],
        5 => ['steady', withQ ? 'q' : 'steady', 'steady', 'steady'],
        _ => ['recovery', 'steady', withQ ? 'q' : 'steady', 'steady', 'steady'],
      },
      'long',
    ];
    final out = <PlannedSession>[];
    final walkJog = q.runAbility.index < RunAbility.fiveTo15.index;
    for (var i = 0; i < slots.length; i++) {
      final s = slots[i];
      final m = _nextModality(w);
      final running = m.isRunning;
      final SessionType steadyType = running ? SessionType.easy : SessionType.steadyMachine;
      final title = !running ? null : (_restricted(w) ? 'Zone 2 incline walk' : (walkJog ? 'Zone 2 walk / jog' : null));
      final where = m.label.toLowerCase();
      final phaseWhy = phase == 'Base' ? 'Base phase: consistent Zone 2 is what builds the aerobic engine.' : phase == 'Build' ? 'Build phase: more Zone 2 time on top of the quality session.' : 'Maintain phase: holding the load you built.';
      final lowImpact = q.screening.hasJointProblems || (input.bodyKg ?? 0) >= PlanConfig.heavyBodyKg && w <= 4
          ? ' ${m.label} is low impact, kind to your joints.'
          : '';
      switch (s) {
        case 'long':
          out.add(_session(w, i, SessionType.longEasy, m, _steady(longMin), 'Longest session of the week: $longMin min in Zone 2 on the $where. $phaseWhy$lowImpact', title: title == null ? null : 'Long $title'));
        case 'recovery':
          out.add(_session(w, i, SessionType.recovery, m, _steady(20, zone: 1, label: 'very easy'), 'Recovery (Zone 1): 20 easy minutes that add almost no fatigue and keep your streak and habit going.'));
        case 'q':
          final t = vo2 ? SessionType.intervals : SessionType.machineIntervals;
          out.add(_session(w, i, t, m, _quality(t, qi),
              vo2
                  ? 'Intervals (Zone 4): short hard efforts with easy recovery are the strongest known way to raise VO2 max. Unlocked after four weeks of Zone 2.'
                  : 'Push / ease: alternating a Zone 3 push with an easy ease. It teaches your body to recover while moving. Unlocked after four weeks of Zone 2.'));
        default:
          out.add(_session(w, i, steadyType, m, _steady(D), 'Steady Zone 2 for $D min on the $where. $phaseWhy$lowImpact', title: title));
      }
    }
    return out;
  }
}

extension on PlanPhase {
  int get firstWhere0 => firstWeek;
}

final _readyMemo = <String, int>{};

/// Weeks until the user runs 20+ minutes continuously (ladder step 9), under the weekly load rule.
/// Simulated with the generator itself so the feasibility check and the plans always agree.
int weeksUntilReady(int level, RunAbility run, int sessionsPerWeek) {
  if (run == RunAbility.thirtyPlus || level >= readyLadderStep) return 0;
  return _readyMemo.putIfAbsent('$level-$sessionsPerWeek', () {
    final plan = generatePlan(PlanInput(
      questionnaire: Questionnaire(raceGoal: RaceGoal.r5k, runAbility: run, sessionsPerWeek: sessionsPerWeek),
      level: level,
      start: DateTime(2026, 1, 5),
      weeks: 80,
    ));
    for (final w in plan.weeks) {
      if (w.sessions.any((s) => (s.ladderStep ?? 0) >= readyLadderStep)) return w.index;
    }
    return 80;
  });
}

/// Minimum plan length for [goal]: weeks to continuous running + the goal's build weeks.
int minWeeksFor(RaceGoal goal, int level, RunAbility run, int sessionsPerWeek) =>
    weeksUntilReady(level, run, sessionsPerWeek) + PlanConfig.buildWeeksAfterReady[goal]!;
