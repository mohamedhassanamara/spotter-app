/// The beginner run-walk ladder: step → pattern. Run segments target Zone 2 (Z3 tolerated on
/// steps 1–4); walks are Zone 1.
class LadderStep {
  const LadderStep(this.n, this.runSec, this.walkSec, this.reps);
  final int n;
  final int runSec;
  final int walkSec;
  final int reps;

  bool get continuous => walkSec == 0;
  int get totalRunSec => runSec * reps;
  int get totalRunMin => (totalRunSec / 60).round();

  String get pattern {
    String t(int s) => s >= 60 && s % 60 == 0 ? '${s ~/ 60} min' : '$s s';
    if (continuous) return '${runSec ~/ 60} min continuous';
    return '${t(runSec)} run / ${t(walkSec)} walk × $reps';
  }
}

const runWalkLadder = <LadderStep>[
  LadderStep(1, 30, 90, 8),
  LadderStep(2, 60, 120, 8),
  LadderStep(3, 120, 120, 6),
  LadderStep(4, 180, 120, 5),
  LadderStep(5, 300, 120, 4),
  LadderStep(6, 480, 120, 3),
  LadderStep(7, 600, 60, 3),
  LadderStep(8, 900, 60, 2),
  LadderStep(9, 1200, 0, 1),
  LadderStep(10, 1800, 0, 1),
];

LadderStep ladderStep(int n) => runWalkLadder[(n.clamp(1, 10)) - 1];

/// From this step on the user runs 20+ minutes continuously: hard sessions unlock.
const int readyLadderStep = 9;
