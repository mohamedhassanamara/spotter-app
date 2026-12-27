import 'dart:math' as math;

import 'cardio_goal.dart';
import 'modality.dart';
import 'plan_config.dart';
import 'plan_models.dart';
import 'week_placement.dart';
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
    this.strictLoadWeeks = const {},
    this.fastWeeks = const {},
    this.allFast = false,
    this.noHardWeekdays = const {},
    this.baseReady = false,
    this.fromWeek = 1,
    this.seedStep,
    this.seedRef,
    this.seedLongMin,
    this.seedD,
    this.seedPeakLoad,
    this.seedTempo = 0,
    this.seedIntervals = 0,
    this.seedSprints = 0,
    this.seedPush = 0,
    this.seedHardWeeks = 0,
    this.holdWeeks = const {},
  });
  final Questionnaire questionnaire;
  final int level;
  final DateTime start;
  final double? bodyKg;

  /// Weekdays (DateTime.monday…) where no cardio may be placed (leg days, Phase 3).
  final Set<int> blockedWeekdays;

  /// Overrides the computed plan length (tests).
  final int? weeks;

  /// Weeks where the +15-point allowance is off (strict +10 %): the previous week was not fully
  /// completed or had a session rated "hard". Unknown future weeks assume a clean previous week.
  final Set<int> strictLoadWeeks;

  /// Weeks where the last two sessions were easy / just right with ≥ 70 % in zone: the run-walk
  /// ladder may advance one step. [allFast] is the optimistic projection used for the length range.
  final Set<int> fastWeeks;
  final bool allFast;

  /// Weekdays where no hard session may be placed (the day before a leg day).
  final Set<int> noHardWeekdays;

  /// An aerobic base already exists (Engine ≥ Flame or 4 completed Zone 2 weeks): sprints unlock at once.
  final bool baseReady;

  /// Weekly re-plan: generate only the weeks from [fromWeek] on, continuing from the state the user actually reached.
  /// (Phases, easy weeks and the length keep their original, global week numbers.)
  final int fromWeek;
  final int? seedStep;
  final double? seedRef;
  final int? seedLongMin;
  final int? seedD;
  final double? seedPeakLoad;
  final int seedTempo, seedIntervals, seedSprints, seedPush, seedHardWeeks;

  /// Weeks where nothing progresses (the last session was hard or not finished: repeat it).
  final Set<int> holdWeeks;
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
  late List<int> _roleSlot; // role index (the order sessions are built in) → chronological day index
  late Placement _placement;
  late List<SessionRole> _roles;
  var _rot = 0;

  double _allowed(double? ref, int week) {
    if (ref == null) return double.infinity;
    final strict = ref * (1 + PlanConfig.loadGrowthCap);
    return input.strictLoadWeeks.contains(week) ? strict : math.max(strict, ref + PlanConfig.lowVolumeAllowance);
  }

  bool _fast(int week) => input.allFast || input.fastWeeks.contains(week);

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
          StepBlock([SessionStep(StepKind.work, w * 60, 3, 'faster'), SessionStep(StepKind.recovery, rec * 60, 1, 'slower')], reps: r),
        ]);
    }
  }

  /// A session built for role index [slot]; it lands on the day the placement rules gave that role, and says why.
  PlannedSession _session(int week, int slot, SessionType type, CardioModality m, List<StepBlock> blocks, String why, {int? ladder, String? title}) {
    final day = _roleSlot[slot];
    return PlannedSession(week: week, dayOffset: offsets[day], weekday: weekdays[day], type: type, modality: m, blocks: blocks, why: '$why ${_placeWhy(slot, type, day)}', ladderStep: ladder, title: title);
  }

  String _placeWhy(int role, SessionType type, int day) {
    final kind = switch (type) {
      SessionType.longEasy => SessionRole.long,
      SessionType.tempo || SessionType.intervals || SessionType.sprints || SessionType.machineIntervals => SessionRole.hard,
      SessionType.recovery => SessionRole.recovery,
      _ => SessionRole.easy,
    };
    if (_roles[role] == kind) return _placement.reasons[role];
    const names = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    return 'On ${names[weekdays[day] - 1]}: one of the days you picked.';
  }

  /// Roles in the order [_distanceWeek] and [_healthWeek] build their sessions.
  List<SessionRole> _templateRoles(int n) {
    if (q.isDistance) {
      final t = switch (n) {
        2 => ['q1'],
        3 => ['easy', 'q1'],
        4 => ['easy', 'q1', 'easy'],
        5 => ['recovery', 'q1', 'easy', 'q2'],
        _ => ['recovery', 'easy', 'q1', 'easy', 'q2'],
      };
      return [
        for (final s in t) s.startsWith('q') ? SessionRole.hard : (s == 'recovery' ? SessionRole.recovery : SessionRole.easy),
        SessionRole.long,
      ];
    }
    final hardAt = switch (n) { 2 => 0, 3 => 1, 4 => 1, 5 => 1, _ => 2 };
    return [
      for (var i = 0; i < n - 1; i++) i == hardAt ? SessionRole.hard : ((n >= 6 && i == 0) ? SessionRole.recovery : SessionRole.easy),
      SessionRole.long,
    ];
  }

  double _load(List<PlannedSession> s) => s.fold(0.0, (a, x) => a + x.load);

  // ── entry ────────────────────────────────────────────────────────────
  CardioPlan generate() {
    final n = q.sessionsPerWeek.clamp(2, 6);
    // The days the person chose are final. Only plans from before the days were asked for (none stored) get days picked for them.
    final chosen = ([...q.preferredWeekdays]..sort());
    weekdays = chosen.length >= 2 ? chosen.take(6).toList() : chooseWeekdays(n, q.preferredWeekdays, input.blockedWeekdays);
    final startWd = input.start.weekday;
    final pairs = [for (final w in weekdays) ((w - startWd) % 7, w)]..sort((a, b) => a.$1.compareTo(b.$1));
    offsets = [for (final p in pairs) p.$1];
    weekdays = [for (final p in pairs) p.$2];
    // Which session goes on which of those days (documented in docs/DECISIONS.md).
    _roles = _templateRoles(weekdays.length);
    _placement = placeRoles(weekdays, _roles);
    _roleSlot = _placement.slotOfRole;
    final plan = q.isDistance ? _distance() : _health();
    // Weeks list their sessions in day order.
    return CardioPlan(
      start: plan.start,
      title: plan.title,
      phases: plan.phases,
      weeks: [
        for (final w in plan.weeks)
          PlanWeek(index: w.index, phase: w.phase, isEasy: w.isEasy, sessions: [...w.sessions]..sort((a, b) => a.dayOffset.compareTo(b.dayOffset)), note: w.note),
      ],
      notes: plan.notes,
      startLevel: plan.startLevel,
    );
  }

  List<String> _notes() {
    final s = q.screening;
    return [
      if (s.needsClearance) 'You answered yes to a heart or dizziness question: please get medical clearance before you start. The plan stays available; you decide.',
      if (s.hasJointProblems) 'Joint problems (${s.joints.map((j) => j.label.toLowerCase()).join(', ')}): the plan prefers low-impact machines.',
      if (input.blockedWeekdays.isNotEmpty && weekdays.length < q.sessionsPerWeek) 'Only ${weekdays.length} days are free of rest-day rules, so the plan has ${weekdays.length} sessions a week.',
      'Every session has a 5 min easy warm-up and a 5 min cool-down. Effort is set by your heart rate and time, so a session means the same on every machine.',
    ];
  }

  // ── distance goals ───────────────────────────────────────────────────
  CardioPlan _distance() {
    final goal = q.raceGoal!;
    final td = q.targetDate;
    // The week the race is in, also when it is that week's first day. In UTC, because a change to summer time makes a day short.
    final days = td == null ? null : DateTime.utc(td.year, td.month, td.day).difference(DateTime.utc(input.start.year, input.start.month, input.start.day)).inDays;
    final available = days == null ? null : days ~/ 7 + 1;
    // A race on a Monday or Tuesday leaves no room to ease off in its own week: the week before does it.
    final early = days != null && days % 7 <= 1;
    var total = input.weeks ?? available ?? minWeeksFor(goal, input.level, q.runAbility, q.sessionsPerWeek);
    total = total.clamp(4, 60);

    final step0 = q.runAbility == RunAbility.thirtyPlus ? 10 : input.level;
    final taperF = PlanConfig.taperFactors[goal]!;
    final taper = math.min(taperF.length, math.max(1, total ~/ 5)) + (early ? 1 : 0);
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
    add('Base', base, startsOnLadder ? 'Build easy running time and the walk-run habit. No hard sessions until you can run 20–30 minutes continuously.' : 'Easy running volume: a solid aerobic base before any hard work.');
    add('Build', build, 'Longer long runs and the first quality session each week (tempo, intervals) once you are ready for them.');
    add('Peak', peak, 'Your biggest weeks: the longest long run and sharpest quality sessions.');
    add('Taper', taper, 'Load drops while intensity stays, so you arrive fresh for your ${goal.label}.');
    String phaseOf(int w) => phases.firstWhere((p) => w >= p.firstWhere0 && w <= p.lastWeek, orElse: () => phases.last).name;

    final runMod = q.equipment.outdoor ? CardioModality.outdoorRun : CardioModality.treadmill;
    final weeks = <PlanWeek>[];

    var step = (input.seedStep ?? step0).clamp(1, 10);
    var ready = step >= readyLadderStep;
    double? ref = input.seedRef; // last non-easy week load
    var peakLoad = input.seedPeakLoad ?? input.seedRef ?? 0.0;
    var tempoI = input.seedTempo, intervalI = input.seedIntervals, qCount = input.seedHardWeeks;
    var longMin = input.seedLongMin ?? 30;
    final longCap = PlanConfig.peakLongRunMin[goal]!;
    final n = weekdays.length;
    var prevVec = List.filled(n, step);
    // Re-planning: "last week's steps" must be consistent with the load the user actually did, so lower the earliest
    // sessions until the vector's load fits it.
    if (ref != null) {
      // The top session keeps the step reached; the earlier ones come down first.
      for (var i = 0; i < n - 1 && _ladderLoad(prevVec) > ref; i++) {
        while (prevVec[i] > 1 && _ladderLoad(prevVec) > ref) {
          prevVec[i]--;
        }
      }
      while (prevVec.last > 1 && _ladderLoad(prevVec) > ref) {
        prevVec[n - 1]--;
      }
      step = prevVec.last;
    }

    for (var w = input.fromWeek; w <= total; w++) {
      final phase = phaseOf(w);
      final hold = input.holdWeeks.contains(w);
      final isTaper = phase == 'Taper';
      final isEasy = w % PlanConfig.easyWeekEvery == 0 && !isTaper && w != total;
      final lighten = isEasy || isTaper;
      final budget = _allowed(ref, w);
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
        } else if (ref != null && !hold) {
          // Level up: always raise the lowest session (the last of the lowest group, so the steps
          // stay non-decreasing), never past one step above last week's top step.
          final top = math.min(10, cur + PlanConfig.maxLadderStepsPerWeek);
          if (_fast(w) && cur < 10) {
            // Adapting well (last two sessions easy / just right, ≥ 70 % in zone): the top session
            // advances one step even if the cap alone would hold it; the rest of the week is eased
            // down as far as needed to stay within the load rule.
            v[n - 1] = math.max(v[n - 1], cur + 1);
            for (var i = 0; i < n - 1 && _ladderLoad(v) > budget; i++) {
              while (v[i] > 1 && _ladderLoad(v) > budget) {
                v[i]--;
              }
            }
          }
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
          note = w == total ? (early ? 'Goal week: rest, then your ${goal.label}.' : 'Goal week: short easy sessions, then your ${goal.label}.') : 'Taper: less volume, same sharpness.';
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
          final cap = (isEasy || isTaper || hold) ? longMin : longCap;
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

    _addGoalEvent(weeks, goal, runMod, total);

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

  /// The goal itself, the last thing in the plan: on the race date, else on the last of the chosen days. Nothing comes after it, and nothing long
  /// comes before it in its week. Not part of the weekly load rule.
  void _addGoalEvent(List<PlanWeek> weeks, RaceGoal goal, CardioModality m, int total) {
    final last = weeks.last, td = q.targetDate;
    var off = last.sessions.map((s) => s.dayOffset).reduce(math.max);
    if (td != null) {
      final o = DateTime.utc(td.year, td.month, td.day).difference(DateTime.utc(input.start.year, input.start.month, input.start.day)).inDays - 7 * (total - 1);
      if (o >= 0 && o <= 6) off = o;
    }
    final est = q.targetTime?.inMinutes ?? (goal.km * 7).round();
    final before = last.sessions.where((s) => s.dayOffset < off).toList();
    final short = [for (final s in before) if (s.type == SessionType.easy) s.seconds].fold<int?>(null, (a, b) => a == null ? b : math.min(a, b)) ?? 20 * 60;
    last.sessions
      ..clear()
      ..addAll([
        for (final s in before)
          if (s.type == SessionType.longEasy && s.seconds > short)
            PlannedSession(
              week: s.week, dayOffset: s.dayOffset, weekday: s.weekday, type: SessionType.easy, modality: s.modality,
              blocks: _wrap([StepBlock([SessionStep(StepKind.steady, math.max(5 * 60, short - (PlanConfig.warmupMin + PlanConfig.cooldownMin) * 60), 2, 'easy')])]),
              why: 'Short and easy: it keeps your legs awake for the ${goal.label}. The work is done.',
            )
          else
            s,
        PlannedSession(
          week: last.index,
          dayOffset: off,
          weekday: ((input.start.weekday - 1 + off) % 7) + 1,
          type: SessionType.easy,
          modality: m,
          title: 'Goal event: your ${goal.label}',
          isGoalEvent: true,
          blocks: _wrap([StepBlock([SessionStep(StepKind.steady, est * 60, 3, 'goal effort')])]),
          why: 'The day you have been training for. Start easy, settle into a steady effort, and finish strong. About $est min at your own pace.',
        ),
      ]);
  }

  double _ladderLoad(List<int> steps) => steps.fold(0.0, (s, st) => s + _runWalkLoad(ladderStep(st)));

  double _runWalkLoad(LadderStep s) {
    final run = s.totalRunSec / 60.0, walk = s.walkSec * s.reps / 60.0;
    return (PlanConfig.warmupMin + PlanConfig.cooldownMin) * 1.0 + run * 2 + walk * 1;
  }

  String _ladderWhy(int w, String phase, int step, bool progressed, bool easy) {
    final s = ladderStep(step);
    String t(int x) => x >= 60 && x % 60 == 0 ? '${x ~/ 60} min' : '$x s';
    final what = s.continuous ? 'run ${s.runSec ~/ 60} min without stopping' : 'run ${t(s.runSec)}, walk ${t(s.walkSec)}, ${s.reps} times';
    final lead = easy
        ? 'Easy week: a gentler walk-run ($what) so your body can absorb the last weeks.'
        : progressed
            ? 'A small step up: $what, ${s.totalRunMin} min of running in total.'
            : 'Walk-run: $what, ${s.totalRunMin} min of running in total. Repeating a step builds the habit before it gets longer.';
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
        out.add(_session(w, i, SessionType.longEasy, m, _steady(L), 'Your long easy run is the key session for your ${goal.label}. $L min at an easy effort (Zone 2) builds endurance without hard effort.${isEasy ? ' Shorter this week (easy week).' : ''}', title: null));
      } else if (s == 'recovery') {
        out.add(_session(w, i, SessionType.recovery, m, _steady(20, zone: 1, label: 'very easy'), 'A very easy 20 minutes adds almost no fatigue and keeps the habit going between harder days (Zone 1).'));
      } else if (s == 'easy') {
        out.add(_session(w, i, SessionType.easy, m, _steady(easyMin), 'Easy run, $easyMin min: the aerobic base of every plan. If you can speak in full sentences you are in the right zone (Zone 2).'));
      } else {
        final t = qType(s);
        final idx = t == SessionType.tempo ? tempoI : intervalI;
        final b = _quality(t, idx);
        out.add(_session(w, i, t, m, b,
            t == SessionType.tempo
                ? 'Steady-effort blocks raise the pace you can hold (Zone 3). Unlocked because you now run 20+ minutes continuously.'
                : 'Short hard efforts with easy recovery lift your top-end fitness (Zone 4–5). Unlocked because you now run 20+ minutes continuously.'));
      }
    }
    return out;
  }

  // ── health goals ─────────────────────────────────────────────────────
  /// Machine-day modalities. Running modalities are kept for run-walk days when the user owns any
  /// other machine. Joint problems → low-impact machines (bike, elliptical) when available, and no
  /// stair machine for knees / ankles.
  List<CardioModality> _machineModalities() {
    final avail = q.equipment.available;
    final s = q.screening;
    var list = [...avail];
    if (list.any((m) => !m.isRunning)) list.removeWhere((m) => m.isRunning);
    if (s.joints.contains(JointProblem.knees) || s.joints.contains(JointProblem.ankles)) {
      list.removeWhere((m) => m == CardioModality.stairMachine);
    }
    if (s.hasJointProblems) {
      final low = [for (final m in avail) if (m.lowImpact) m];
      if (low.isNotEmpty) list = low;
    }
    return list.isEmpty ? avail : list;
  }

  CardioModality _nextMachine() {
    final l = _machineModalities();
    return l[_rot++ % l.length];
  }

  CardioModality get _runModality => q.equipment.outdoor ? CardioModality.outdoorRun : CardioModality.treadmill;

  /// Sprints: bike or stair machine first; runners sprint on a hill / treadmill.
  CardioModality _sprintModality() {
    final l = _machineModalities();
    for (final m in [CardioModality.bike, CardioModality.stairMachine, CardioModality.elliptical, CardioModality.treadmill, CardioModality.outdoorRun]) {
      if (l.contains(m)) return m;
    }
    return l.first;
  }

  /// Slot (0-based among non-long slots) for the week's hard session, avoiding forbidden weekdays for sprints.
  int? _pickQSlot(int n, {required bool sprint}) {
    final order = switch (n) { 2 => [0], 3 => [1, 0], 4 => [1, 2, 0], 5 => [1, 2, 3], _ => [2, 3, 1, 4] };
    for (final i in order) {
      if (sprint && input.noHardWeekdays.contains(weekdays[i])) continue;
      return i;
    }
    return null;
  }

  CardioPlan _health() {
    final goals = q.healthGoals.isEmpty ? {HealthGoal.generalHealth} : q.healthGoals;
    final total = input.weeks ?? PlanConfig.healthCycleWeeks;
    final n = weekdays.length;
    final target = goals.map((g) => PlanConfig.weeklyTargetMin[g]!).reduce(math.max);
    final stamina = goals.contains(HealthGoal.stamina);
    final vo2 = goals.contains(HealthGoal.vo2Max);
    final explosive = goals.contains(HealthGoal.explosiveness);
    final dPeak = math.min(stamina ? 75 : 60, (target / (n + (stamina ? 0.6 : 0.3))).round());
    final band = PlanConfig.levelBand(input.level);
    final d0 = math.min(PlanConfig.startSteadyMin[band], dPeak);
    final canRun = q.equipment.canRun && !q.screening.hasJointProblems;
    final runDays = !canRun ? 0 : (n >= 4 ? 2 : 1);
    var rw = (input.seedStep ?? (q.runAbility == RunAbility.thirtyPlus ? 10 : input.level.clamp(1, 8))).clamp(1, 10);
    // Quality kinds in rotation: the chosen goals decide what the one hard session a week is.
    final kinds = <SessionType>[
      if (vo2) SessionType.intervals,
      if (explosive) SessionType.sprints,
      if (stamina) SessionType.tempo,
      if (!vo2 && !explosive && !stamina) SessionType.machineIntervals,
    ];

    final phases = [
      PlanPhase('Base', 1, math.min(4, total), 'Four weeks of easy, consistent cardio: the foundation. No hard sessions yet.'),
      if (total > 4)
        PlanPhase('Build', 5, math.min(8, total), explosive
            ? 'Short all-out sprints join the easy cardio now that your base is in place.'
            : vo2
                ? 'Adds one interval session a week to lift your fitness ceiling, on top of easy cardio.'
                : stamina
                    ? 'Longer easy sessions, plus a steady-effort session once a week.'
                    : 'Adds one session of easy intervals a week and grows your easy time.'),
      if (total > 8) PlanPhase('Maintain', 9, total, 'Hold the load you built, keep the harder session, and let the gains settle. Then the cycle repeats.'),
    ];
    String phaseOf(int w) => w <= 4 ? 'Base' : w <= 8 ? 'Build' : 'Maintain';

    final weeks = <PlanWeek>[];
    double? ref = input.seedRef;
    var d = input.seedD ?? d0;
    var qCount = input.seedHardWeeks, intervalI = input.seedIntervals, tempoI = input.seedTempo, sprintI = input.seedSprints, pushI = input.seedPush, normalWeeks = input.fromWeek ~/ 2;
    for (var w = input.fromWeek; w <= total; w++) {
      final hold = input.holdWeeks.contains(w);
      final phase = phaseOf(w);
      final isEasy = w % PlanConfig.easyWeekEvery == 0;
      final kind = kinds[qCount % kinds.length];
      final unlocked = kind == SessionType.sprints
          ? (input.baseReady || w >= PlanConfig.sprintUnlockWeek)
          : w >= PlanConfig.healthHardUnlockWeek;
      var withQ = unlocked && !isEasy;
      final qSlot = withQ ? _pickQSlot(n, sprint: kind == SessionType.sprints) : null;
      if (withQ && qSlot == null) withQ = false;
      // Run-walk progression: one step every other normal week, or every normal week when adapting well.
      if (!isEasy && w > 1) {
        normalWeeks++;
        if (!hold && (_fast(w) || normalWeeks.isEven)) rw = math.min(10, rw + 1);
      }
      final rwUse = isEasy ? math.max(1, rw - 1) : rw;
      final budget = _allowed(ref, w);
      final upper = isEasy ? (ref ?? double.infinity) * 0.75 : budget;
      final rotSave = _rot;
      List<PlannedSession> mk(int D, bool q2, int rws) {
        _rot = rotSave;
        return _healthWeek(
          w, phase, D, q2 ? kind : null, q2 ? qSlot : null, rws, runDays, stamina, isEasy,
          idx: switch (kind) { SessionType.intervals => intervalI, SessionType.sprints => sprintI, SessionType.tempo => tempoI, _ => pushI },
        );
      }

      final dCap = (phase == 'Maintain' || hold) ? d : math.max(d, dPeak);
      var D = d0, rwFinal = rwUse;
      if (ref != null) {
        var found = false;
        outer:
        for (var attempt = 0; attempt < 2; attempt++) {
          for (var r = rwUse; r >= 1; r--) {
            for (var c = isEasy ? d : dCap; c >= 10; c--) {
              if (_load(mk(c, withQ, r)) <= upper) {
                D = c;
                rwFinal = r;
                found = true;
                break outer;
              }
            }
          }
          withQ = false;
        }
        if (!found) {
          D = 10;
          rwFinal = 1;
        }
      }
      final sessions = mk(D, withQ, rwFinal);
      if (withQ) {
        switch (kind) {
          case SessionType.intervals:
            intervalI++;
          case SessionType.sprints:
            sprintI++;
          case SessionType.tempo:
            tempoI++;
          default:
            pushI++;
        }
        qCount++;
      } else if (!isEasy && w >= PlanConfig.healthHardUnlockWeek) {
        qCount++; // keep the rotation moving when a hard slot could not be used
      }
      if (!isEasy) {
        d = D;
        ref = _load(sessions);
        rw = math.max(rw, rwFinal);
      }
      weeks.add(PlanWeek(
        index: w,
        phase: phase,
        isEasy: isEasy,
        sessions: sessions,
        note: isEasy
            ? 'Easy week: about 30% less load.'
            : explosive && !withQ && kinds.length == 1 && !unlocked
                ? 'Building your aerobic base. Sprints unlock after four weeks of easy cardio, or at Engine Flame.'
                : (withQ && w == (input.baseReady ? 1 : PlanConfig.sprintUnlockWeek) && kind == SessionType.sprints
                    ? 'First sprints: short, all-out, with long easy recoveries.'
                    : (w == PlanConfig.healthHardUnlockWeek && withQ ? 'First harder session: unlocked after four weeks of easy cardio.' : null)),
      ));
    }

    // Several goals make one name; the plan's screen lists them.
    final title = goals.length == 1 ? goals.first.label : 'Fitness plan';
    return CardioPlan(
      start: input.start,
      title: '$title · $total weeks',
      phases: phases,
      weeks: weeks,
      notes: [
        ..._notes(),
        if (explosive)
          input.baseReady
              ? 'Explosiveness mostly comes from lifting and jumping. Your aerobic base is already there, so sprint work starts right away to support it.'
              : 'Explosiveness mostly comes from lifting and jumping. This plan supports it with sprints, which unlock after an aerobic base exists (four weeks of easy cardio, or Engine Flame). Until then it builds that base.',
        if (runDays > 0 && (input.bodyKg ?? 0) >= PlanConfig.heavyBodyKg)
          'At your body weight the walk-run days start at the gentlest step; walk whenever your joints complain. The machine days carry most of the volume.',
        'This plan covers one ${PlanConfig.healthCycleWeeks}-week cycle (base → build → maintain). Continue and the next cycle is re-planned from how you did.',
      ],
      startLevel: input.level,
    );
  }

  List<PlannedSession> _healthWeek(int w, String phase, int D, SessionType? qKind, int? qSlot, int rw, int runDays, bool stamina, bool isEasy, {required int idx}) {
    final n = weekdays.length;
    final longFactor = stamina ? PlanConfig.staminaLongFactor : 1.3;
    final longMin = math.min(stamina ? PlanConfig.staminaMaxMainMin : PlanConfig.maxSessionMainMin, (D * longFactor).round());
    final slots = <String>[
      for (var i = 0; i < n - 1; i++) (n >= 6 && i == 0) ? 'recovery' : 'steady',
      'long',
    ];
    if (qKind != null && qSlot != null) slots[qSlot] = 'q';
    var assigned = 0;
    for (final i in [0, 2, 4]) {
      if (assigned < runDays && i < n - 1 && slots[i] == 'steady') {
        slots[i] = 'run';
        assigned++;
      }
    }
    final walkJog = q.runAbility.index < RunAbility.fiveTo15.index;
    final out = <PlannedSession>[];
    for (var i = 0; i < slots.length; i++) {
      final s = slots[i];
      final phaseWhy = phase == 'Base' ? 'Easy, consistent cardio is what builds your aerobic engine.' : phase == 'Build' ? 'More easy time on top of your harder session.' : 'Holding the load you built.';
      switch (s) {
        case 'run':
          if (rw >= readyLadderStep) {
            final m = _runModality;
            out.add(_session(w, i, SessionType.easy, m, _steady(D), 'An easy run of $D min keeps your running fitness growing. $phaseWhy', title: walkJog ? 'Easy walk / jog' : null));
          } else {
            out.add(_session(w, i, SessionType.runWalk, _runModality, _runWalk(ladderStep(rw)), _ladderWhy(w, phase, rw, false, isEasy), ladder: rw));
          }
        case 'long':
          final m = _nextMachine();
          final title = m.isRunning && walkJog ? 'Long easy walk / jog' : null;
          out.add(_session(w, i, SessionType.longEasy, m, _steady(longMin), 'Your longest session of the week: $longMin min at an easy effort on the ${m.label.toLowerCase()}. $phaseWhy${stamina ? ' Stamina comes from time on your feet.' : ''}', title: title));
        case 'recovery':
          out.add(_session(w, i, SessionType.recovery, _nextMachine(), _steady(20, zone: 1, label: 'very easy'), 'A very easy 20 minutes adds almost no fatigue and keeps the habit going.'));
        case 'q':
          out.add(_hardSession(w, i, qKind!, idx));
        default:
          final m = _nextMachine();
          final running = m.isRunning;
          out.add(_session(w, i, running ? SessionType.easy : SessionType.steadyMachine, m, _steady(D),
              'Steady easy cardio for $D min on the ${m.label.toLowerCase()}. $phaseWhy', title: running && walkJog ? 'Easy walk / jog' : null));
      }
    }
    return out;
  }

  PlannedSession _hardSession(int w, int slot, SessionType kind, int idx) {
    switch (kind) {
      case SessionType.sprints:
        final (reps, sec, rest) = PlanConfig.sprintLadder[math.min(idx, PlanConfig.sprintLadder.length - 1)];
        final m = _sprintModality();
        final prev = idx == 0 ? null : PlanConfig.sprintLadder[math.min(idx - 1, PlanConfig.sprintLadder.length - 1)];
        final lever = prev == null ? 'First sprint session.' : reps != prev.$1 ? 'One more sprint than last time.' : sec != prev.$2 ? 'Each sprint is a little longer.' : rest != prev.$3 ? 'A little less rest.' : 'Same as last time: own it.';
        return _session(w, slot, SessionType.sprints, m, [
          const StepBlock([_wu]),
          StepBlock([
            SessionStep(StepKind.work, sec, 5, 'all-out sprint', byEffort: true),
            SessionStep(StepKind.recovery, rest, 1, 'easy spin, full recovery', byEffort: true, gateZone: 2),
          ], reps: reps),
          const StepBlock([_cd]),
        ], 'Short, all-out sprints build the power your lifting and jumping rely on. $lever $reps × $sec s with ${rest ~/ 60 == rest / 60 ? '${rest ~/ 60}' : (rest / 60).toStringAsFixed(1)} min rest: go all-out, then recover fully before the next one.');
      case SessionType.intervals:
        return _session(w, slot, kind, _nextMachine(), _quality(kind, idx), 'Short hard efforts with easy recovery are the strongest known way to raise your fitness ceiling (VO2 max). Unlocked after four weeks of easy cardio.');
      case SessionType.tempo:
        return _session(w, slot, kind, _nextMachine(), _quality(kind, idx), 'Steady, comfortably hard blocks teach your body to hold a stronger effort for longer. Unlocked after four weeks of easy cardio.');
      default:
        return _session(w, slot, SessionType.machineIntervals, _nextMachine(), _quality(SessionType.machineIntervals, idx),
            'Alternating faster and slower minutes teaches your body to recover while moving. Unlocked after four weeks of easy cardio.');
    }
  }
}

extension on PlanPhase {
  int get firstWhere0 => firstWeek;
}

final _readyMemo = <String, int>{};

/// Weeks until the user reaches ladder step [target], under the weekly load rule. Simulated with
/// the generator itself so the feasibility check and the plans always agree. [fast] = the user
/// adapts well every week (see [PlanInput.fastWeeks]).
int weeksUntilStep(int target, int level, RunAbility run, int sessionsPerWeek, {bool fast = false}) {
  final start = run == RunAbility.thirtyPlus ? 10 : level;
  if (start >= target) return 0;
  return _readyMemo.putIfAbsent('$target-$level-$sessionsPerWeek-$fast', () {
    final plan = generatePlan(PlanInput(
      questionnaire: Questionnaire(raceGoal: RaceGoal.r5k, runAbility: run, sessionsPerWeek: sessionsPerWeek),
      level: level,
      start: DateTime(2026, 1, 5),
      weeks: 80,
      allFast: fast,
    ));
    for (final w in plan.weeks) {
      if (w.sessions.any((s) => (s.ladderStep ?? 0) >= target)) return w.index;
    }
    return 80;
  });
}

/// Minimum plan length for [goal]; [fast] = the best case where every week goes well.
int minWeeksFor(RaceGoal goal, int level, RunAbility run, int sessionsPerWeek, {bool fast = false}) =>
    weeksUntilStep(PlanConfig.goalReadyStep[goal]!, level, run, sessionsPerWeek, fast: fast) + PlanConfig.buildWeeksAfterReady[goal]!;

/// "About lo–hi weeks, depending on how you adapt."
({int lo, int hi}) planLengthRange(RaceGoal goal, int level, RunAbility run, int sessionsPerWeek) => (
      lo: minWeeksFor(goal, level, run, sessionsPerWeek, fast: true),
      hi: minWeeksFor(goal, level, run, sessionsPerWeek),
    );
