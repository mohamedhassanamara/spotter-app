import 'dart:math' as math;

import '../../gamification/domain/quests.dart';

/// How hard a daily task is: one of each is picked every day (the last one is a stretch).
enum DailyTaskTier { easy, medium, stretch }

/// Daily tasks: three a day, each one done inside a workout, paying credits (never XP). Like the earn rules they never pay for
/// sets, minutes, kilos or volume, nor for following the coach's suggestions: they reward good habits in a session.
/// Measured with the weekly challenges' engine over the day's workouts.
enum DailyTaskKind {
  warmup('Warm up before your lifts', 3, DailyTaskTier.easy, QuestKey.warmups, 1),
  regions('Train 2 different body regions', 3, DailyTaskTier.easy, QuestKey.regions, 2),
  quick('Finish a workout in 75 minutes or less', 3, DailyTaskTier.easy, QuestKey.quickSession, 1),
  logEffort('Log your effort on every working set', 5, DailyTaskTier.medium, QuestKey.logRpe, 1),
  topOfRange('Hit the top of your rep range on a lift', 5, DailyTaskTier.medium, QuestKey.topOfRange, 1),
  toFailure('Take a set to failure', 5, DailyTaskTier.medium, QuestKey.toFailure, 1),
  pr('Set a personal record', 8, DailyTaskTier.stretch, QuestKey.pr, 1);

  const DailyTaskKind(this.title, this.credits, this.tier, this.quest, this.target);
  final String title;
  final int credits;
  final DailyTaskTier tier;
  final QuestKey quest;
  final int target;

  /// Done by the day's workouts.
  bool doneBy(List<SessionActivity> today) => const QuestEngine().progress(QuestDef(key: quest, target: target), QuestWeek(sessions: today)) >= target;

  /// The ledger's source id: a task pays once a day.
  String sourceFor(String dayKey) => 'daily:$dayKey:$name';

  static DailyTaskKind? tryParse(String s) => values.where((k) => k.name == s).firstOrNull;
}

/// All three done in a day: a bonus on top.
abstract final class DailyTaskRules {
  static const allDoneBonus = 5;
  static String allDoneSource(String dayKey) => 'daily:$dayKey:all';
}

/// The day's three tasks: an easy one, a medium one, and a stretch (a record half the days, else a second medium one).
/// The same day always gives the same three.
List<DailyTaskKind> dailyTasksFor(DateTime day) {
  final n = DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
  final rng = math.Random(n * 7907 + 11);
  List<DailyTaskKind> tier(DailyTaskTier t) => [for (final k in DailyTaskKind.values) if (k.tier == t) k];
  final easy = tier(DailyTaskTier.easy)[rng.nextInt(3)];
  final mediums = tier(DailyTaskTier.medium)..shuffle(rng);
  final stretch = rng.nextBool() ? DailyTaskKind.pr : mediums[1];
  return [easy, mediums[0], stretch];
}
