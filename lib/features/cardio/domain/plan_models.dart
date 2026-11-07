import 'modality.dart';
import 'plan_config.dart';

enum SessionType {
  runWalk('Run-walk'),
  easy('Easy run (Zone 2)'),
  longEasy('Long easy'),
  recovery('Recovery (Zone 1)'),
  tempo('Tempo (Zone 3)'),
  intervals('Intervals (Zone 4–5)'),
  steadyMachine('Steady Zone 2'),
  machineIntervals('Push / ease intervals');

  const SessionType(this.label);
  final String label;
}

enum StepKind { warmup, work, recovery, steady, cooldown }

/// One timed step: a warm-up, a run or push segment, a walk or ease segment, a steady block.
class SessionStep {
  const SessionStep(this.kind, this.seconds, this.zone, this.label);
  final StepKind kind;
  final int seconds;

  /// Target zone 1–5.
  final int zone;
  final String label;
}

/// Steps repeated [reps] times (the compact form shown in the plan).
class StepBlock {
  const StepBlock(this.steps, {this.reps = 1});
  final List<SessionStep> steps;
  final int reps;

  String get description {
    String d(SessionStep s) {
      final t = s.seconds >= 60 && s.seconds % 60 == 0 ? '${s.seconds ~/ 60} min' : s.seconds >= 60 ? '${(s.seconds / 60).toStringAsFixed(1)} min' : '${s.seconds} s';
      return '$t ${s.label} Z${s.zone}';
    }

    final inner = steps.map(d).join(' / ');
    return reps == 1 ? inner : '$reps × ($inner)';
  }
}

class PlannedSession {
  PlannedSession({
    required this.week,
    required this.dayOffset,
    required this.weekday,
    required this.type,
    required this.modality,
    required this.blocks,
    required this.why,
    this.ladderStep,
    this.title,
  });

  /// 1-based plan week and the day within it (0–6 from the plan start).
  final int week;
  final int dayOffset;
  final int weekday;
  final SessionType type;
  final CardioModality modality;
  final List<StepBlock> blocks;
  final String why;
  final int? ladderStep;
  final String? title;

  List<SessionStep> get steps => [
        for (final b in blocks)
          for (var i = 0; i < b.reps; i++) ...b.steps,
      ];

  int get seconds => steps.fold(0, (s, x) => s + x.seconds);
  int get minutes => (seconds / 60).round();

  Map<int, double> get zoneMinutes {
    final m = <int, double>{};
    for (final s in steps) {
      m[s.zone] = (m[s.zone] ?? 0) + s.seconds / 60;
    }
    return m;
  }

  /// Session load = Σ minutes in zone × zone weight (simplified Edwards TRIMP).
  double get load => zoneMinutes.entries.fold(0.0, (s, e) => s + e.value * PlanConfig.zoneWeight[e.key]!);

  /// Hard = any work step at or above Zone 3.
  bool get isHard => steps.any((s) => s.kind == StepKind.work && s.zone >= 3);

  String get structure => blocks.map((b) => b.description).join(' · ');
}

class PlanPhase {
  const PlanPhase(this.name, this.firstWeek, this.lastWeek, this.purpose);
  final String name;
  final int firstWeek;
  final int lastWeek;
  final String purpose;
  int get weeks => lastWeek - firstWeek + 1;
}

class PlanWeek {
  PlanWeek({required this.index, required this.phase, required this.isEasy, required this.sessions, this.note});
  final int index;
  final String phase;
  final bool isEasy;
  final List<PlannedSession> sessions;
  final String? note;
  double get load => sessions.fold(0.0, (s, x) => s + x.load);
  int get minutes => sessions.fold(0, (s, x) => s + x.minutes);
}

class CardioPlan {
  CardioPlan({required this.start, required this.title, required this.phases, required this.weeks, required this.notes, required this.startLevel});
  final DateTime start;
  final String title;
  final List<PlanPhase> phases;
  final List<PlanWeek> weeks;
  final List<String> notes;
  final int startLevel;
  DateTime weekStart(int week) => DateTime(start.year, start.month, start.day + 7 * (week - 1));
  DateTime dateOf(PlannedSession s) => DateTime(start.year, start.month, start.day + 7 * (s.week - 1) + s.dayOffset);
}
