import 'dart:math' as math;

import '../../../core/domain/training.dart';

/// XP rules.
class XpRules {
  const XpRules();

  static const int perWorkingSet = 10;
  static const int perPr = 50;
  static const int perQuest = 40;

  /// Extra XP for a clean override (heavier than the suggestion, still in the rep range): a real gain.
  static const int perCleanOverride = 5;

  /// 10 XP per completed working set, whatever the suggestion said.
  int forSet(LoggedSet s) => s.isWorking ? perWorkingSet : 0;

  /// The clean-override bonus of a workout ([perCleanOverride] per clean override set).
  int cleanOverrideBonus(Iterable<LoggedSet> sets) => sets.where((s) => s.isCleanOverride).length * perCleanOverride;

  int forSession({required Iterable<LoggedSet> sets, required int prCount}) =>
      sets.fold<int>(0, (sum, s) => sum + forSet(s)) + prCount * perPr;
}

class LevelInfo {
  const LevelInfo({required this.level, required this.xpIntoLevel, required this.xpForNext, required this.totalXp});
  final int level;
  final int xpIntoLevel;
  final int xpForNext;
  final int totalXp;

  double get progress => xpForNext == 0 ? 0 : xpIntoLevel / xpForNext;
}

/// XP needed to go from [level] to level + 1: `100 × level^1.5`.
int xpToAdvance(int level) => (100 * math.pow(level, 1.5)).round();

LevelInfo levelFor(int totalXp) {
  var level = 1;
  var remaining = math.max(0, totalXp);
  while (remaining >= xpToAdvance(level)) {
    remaining -= xpToAdvance(level);
    level++;
  }
  return LevelInfo(level: level, xpIntoLevel: remaining, xpForNext: xpToAdvance(level), totalXp: totalXp);
}

/// PR detection: a session's best valid e1RM beats the previous all-time best valid e1RM.
/// The first ever session of an exercise is not a PR (it sets the baseline).
bool isPr({required double previousBest, required double sessionBest}) =>
    previousBest > 0 && sessionBest > previousBest + 0.05;
