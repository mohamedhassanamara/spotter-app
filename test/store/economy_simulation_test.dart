// The economy simulation: a real training history replayed through the earn rules (the same PR, rank, streak and weekly logic the
// finish screen uses), as if every workout had been logged live in the app with the store running. It reports credits per week
// and how many weeks each store item costs, and checks the pricing targets: a simple theme in about 1–2 weeks, a premium pack in
// about 1–2 months.
//
// Uses the gitignored real database when present (test/fixtures/private/before_real_db.json), else the committed sample.
// Run with SIM_OUT=<file> to write the report (docs/store/SIMULATION.md is made this way).
//
// Assumptions (stated in the report): one weekly challenge completed per week; every daily task, level checkpoint and season chest
// claimed; achievements left out of the weekly rate (one-offs);
// a constant 80 kg bodyweight for the ranks (the snapshot holds no weigh-ins); weekly target 3 workouts; no ego flags.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/domain/dates.dart';
import 'package:spotter/core/domain/history.dart';
import 'package:spotter/features/gamification/domain/stats.dart';
import 'package:spotter/features/gamification/domain/streaks.dart';
import 'package:spotter/features/gamification/domain/xp.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/ranks/data/ranks_repository.dart';
import 'package:spotter/features/ranks/domain/ranks.dart';
import 'package:spotter/features/store/domain/credit_rules.dart';
import 'package:spotter/features/store/domain/daily_tasks.dart';
import 'package:spotter/features/store/domain/rewards.dart';
import 'package:spotter/features/store/domain/seasons.dart';
import 'package:spotter/features/store/domain/store_catalog.dart';
import 'package:spotter/features/workout/data/finish_service.dart';
import 'package:spotter/features/workout/data/history_repository.dart';

Future<AppDatabase> restore(Map<String, dynamic> snapshot) async {
  final db = AppDatabase(NativeDatabase.memory());
  await db.customSelect('SELECT 1').get();
  await db.customStatement('PRAGMA foreign_keys = OFF');
  final tables = snapshot['tables'] as Map<String, dynamic>;
  await db.transaction(() async {
    for (final t in tables.entries) {
      // An old snapshot has tables and a column the app no longer does.
      if (const {'media_matches', 'edb_v2_maps'}.contains(t.key)) continue;
      await db.customStatement('DELETE FROM "${t.key}"');
      for (final row in (t.value as List).cast<Map<String, dynamic>>()) {
        final cols = [for (final c in row.keys) if (c != 'edb_v1_id') c];
        await db.customInsert(
          'INSERT INTO "${t.key}" (${cols.map((c) => '"$c"').join(', ')}) VALUES (${List.filled(cols.length, '?').join(', ')})',
          variables: [for (final c in cols) Variable(row[c])],
        );
      }
    }
  });
  return db;
}

const challengesPerWeek = 1;
const bodyweightKg = 80.0;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const real = 'test/fixtures/private/before_real_db.json';
  const sample = 'test/fixtures/library_v2/sample/before_db.json';
  final source = File(real).existsSync() ? real : sample;

  test('economy simulation over ${source.contains('private') ? 'the real' : 'the sample'} history', () async {
    final db = await restore(jsonDecode(File(source).readAsStringSync()) as Map<String, dynamic>);
    addTearDown(db.close);
    await ExerciseRepository(db).ensureSeeded();
    final catalog = await ExerciseRepository(db).watchCatalog().first;
    final full = await HistoryRepository(db).load(catalog);
    final standards = await RanksRepository.standardsFor(catalog);
    final sessions = [for (final s in full.sessions) if (s.workingSets.isNotEmpty) s];
    expect(sessions, isNotEmpty);
    final bw = BodyweightTimeline([(sessions.first.startedAt.subtract(const Duration(days: 400)), bodyweightKg)]);
    final myIds = {for (final r in await db.select(db.routineExercises).get()) r.exerciseId};

    RankSummary ranks(TrainingHistory h, DateTime at) =>
        RanksRepository.compute(history: h, standards: standards, catalog: catalog, bodyweights: bw, now: at, myExerciseIds: myIds);

    const calc = CreditCalculator();
    final paidEvents = <String>{};
    final byReason = <CreditReason, int>{};
    final byWeek = <String, int>{};
    var prevRanks = RankSummary.empty;
    var prevStreak = 0;
    DateTime? prevDay;
    var xp = 0;

    for (var i = 0; i < sessions.length; i++) {
      final s = sessions[i];
      final at = s.endedAt ?? s.startedAt.add(const Duration(hours: 1));
      final before = TrainingHistory(sessions.sublist(0, i));
      final after = TrainingHistory(sessions.sublist(0, i + 1));
      // Ranks: the state just before this workout (the rolling window moves with time), then after it.
      final rBefore = i == 0 ? prevRanks : ranks(before, at);
      final rAfter = ranks(after, at);
      prevRanks = rAfter;
      final allPrs = findPrs(after);
      final prs = allPrs.where((p) => p.sessionId == s.id).map((p) => p.exerciseId).toSet().toList();
      final ex = {for (final e in s.exercises) e.name: e.exerciseId};
      final steps = [
        for (final r in FinishService.rankChangesBetween(rBefore, rAfter))
          if (r.isRankUp && r.scope != RankChangeScope.region)
            RankStep(
              scope: switch (r.scope) { RankChangeScope.exercise => RankScope.exercise, RankChangeScope.muscle => RankScope.muscle, _ => RankScope.overall },
              id: r.scope == RankChangeScope.exercise ? (ex[r.name] ?? r.name) : r.name,
              name: r.name,
              tierIndex: r.toScore.tier.index,
              division: r.toScore.divisionIndex,
              newTier: r.fromScore!.tier != r.toScore.tier,
              label: r.to,
            ),
      ];
      final streak = const DayStreakCalculator().compute(workoutStarts: streakWorkoutStarts(after), now: at);
      final streakBefore = i == 0 ? 0 : const DayStreakCalculator().compute(workoutStarts: streakWorkoutStarts(before), now: at).days;
      prevStreak = streak.days;
      final day = dateOnly(s.startedAt);
      final week = weekStart(day);
      final thisWeek = sessions.sublist(0, i + 1).where((x) => !x.startedAt.isBefore(week)).length;
      final starts = [for (final x in sessions.sublist(0, i + 1)) x.startedAt];
      final month = DateTime(day.year, day.month);
      // XP and the level, as the finish screen adds them (sets and records; quests left out).
      final xpBefore = xp;
      xp += const XpRules().forSession(sets: s.workingSets, prCount: prs.length);
      final earns = [...calc.forWorkout(WorkoutFacts(
        sessionId: s.id,
        name: s.name,
        workingSets: s.workingSets.length,
        loggedAfterwards: false,
        prExerciseIds: prs,
        rankSteps: steps,
        streakRunStart: streak.runStart == null ? null : dayKey(streak.runStart!),
        streakBefore: streakBefore,
        streakAfter: streak.days,
        workoutsThisWeek: thisWeek,
        weekKey: dayKey(week),
        daysSincePrevious: prevDay == null ? null : day.difference(prevDay).inDays,
        targetWeeksInARow: targetWeeksInARow(starts, week: week, target: CreditRules.defaultWeeklyTargetWorkouts),
        workoutsThisMonth: starts.where((t) => !t.isBefore(month) && t.isBefore(DateTime(day.year, day.month + 1))).length,
        monthKey: '${day.year}-${day.month}',
        levelBefore: levelFor(xpBefore).level,
        levelAfter: levelFor(xp).level,
      )),
        // Claimed by hand (assumed always claimed): the day's done tasks and every level checkpoint reached.
        for (final k in dailyTasksFor(day))
          if (k.doneBy([for (final a in weekActivity(after, day, prs: allPrs).sessions) if (dateOnly(a.date) == day) a]))
            CreditEarn(reason: CreditReason.dailyTask, amount: dailyTaskReward(k).credits, sourceEventId: dailyClaimKey(dayKey(day), k)),
        for (var l = levelFor(xpBefore).level + 1; l <= levelFor(xp).level; l++)
          if (l % levelStep == 0) CreditEarn(reason: CreditReason.levelReward, amount: levelReward(l).credits, sourceEventId: levelClaimKey(l)),
      ];
      prevDay = day;
      final fresh = [for (final e in earns) if (paidEvents.add(e.sourceEventId)) e];
      for (final e in fresh) {
        final amount = e.amount;
        byReason[e.reason] = (byReason[e.reason] ?? 0) + amount;
        byWeek[dayKey(week)] = (byWeek[dayKey(week)] ?? 0) + amount;
      }
    }
    expect(prevStreak, greaterThanOrEqualTo(0));

    // Weeks from the first workout to the last, empty weeks included; weekly challenges as assumed.
    final first = weekStart(dateOnly(sessions.first.startedAt)), last = weekStart(dateOnly(sessions.last.startedAt));
    final weeks = [for (var w = first; !w.isAfter(last); w = addDays(w, 7)) dayKey(w)];
    for (final w in weeks) {
      if (byWeek.containsKey(w)) {
        byWeek[w] = byWeek[w]! + CreditRules.challenge * challengesPerWeek;
        byReason[CreditReason.challenge] = (byReason[CreditReason.challenge] ?? 0) + CreditRules.challenge * challengesPerWeek;
      }
    }
    final starts = [for (final x in sessions) x.startedAt];
    for (var season = Season.of(starts.first); season.endedBy(starts.last); season = season.next) {
      final days = seasonTrainingDays(season, starts).length;
      final w = dayKey(weekStart(dateOnly(season.end.subtract(const Duration(days: 1)))));
      for (final c in seasonChests(season).where((c) => days >= c.days)) {
        byWeek[w] = (byWeek[w] ?? 0) + c.reward.credits;
        byReason[CreditReason.seasonChest] = (byReason[CreditReason.seasonChest] ?? 0) + c.reward.credits;
      }
    }
    final perWeek = [for (final w in weeks) byWeek[w] ?? 0];
    final total = perWeek.fold(0, (a, b) => a + b);
    final mean = total / weeks.length;
    final active = perWeek.where((v) => v > 0).toList()..sort();
    final median = active.isEmpty ? 0 : active[active.length ~/ 2];
    final grant = CreditRules.startingGrant(sessions.length);
    // Steady state: the last 12 weeks (the first months of any history are full of first records and first ranks).
    final recent = perWeek.sublist(math.max(0, perWeek.length - 12));
    final recentMean = recent.fold(0, (a, b) => a + b) / recent.length;

    double weeksFor(int price) => mean == 0 ? double.infinity : price / mean;
    final items = <(String, int)>[
      ('Simple theme', StoreCatalog.simpleThemePrice),
      ('Premium pack', StoreCatalog.premiumThemePrice),
      ('Legendary theme', StoreCatalog.legendaryThemePrice),
      for (final m in StoreCatalog.mascots) (m.name, m.price),
      for (final c in StoreCatalog.cosmetics.where((c) => c.price > 0)) (c.name, c.price),
      for (final b in StoreCatalog.boosts) (b.name, b.price),
      (StoreCatalog.shield.name, StoreCatalog.shield.price),
      for (final r in StoreCatalog.starterRewards) ('${r.name} (real-life)', r.price),
    ];

    final out = StringBuffer()
      ..writeln('# Economy simulation')
      ..writeln()
      ..writeln('Source: ${source.contains('private') ? 'the real history (gitignored snapshot)' : 'the committed sample history'}: '
          '${sessions.length} workouts, ${dayKey(sessions.first.startedAt)} to ${dayKey(sessions.last.startedAt)}, ${weeks.length} weeks.')
      ..writeln()
      ..writeln('Assumptions: every workout logged live in the app; $challengesPerWeek weekly challenge completed in each week with a workout; '
          'every done daily task, level checkpoint and finished season chest claimed; achievements and mascot perks left out; level from set and record XP only; ranks scored at a constant ${bodyweightKg.round()} kg bodyweight; weekly target 3; no ego flags.')
      ..writeln()
      ..writeln('| | Credits |')
      ..writeln('|---|---:|')
      ..writeln('| Total earned | $total |')
      ..writeln('| Mean per week (all weeks) | ${mean.toStringAsFixed(1)} |')
      ..writeln('| Mean per week, last 12 weeks (steady state) | ${recentMean.toStringAsFixed(1)} |')
      ..writeln('| Median per training week | $median |')
      ..writeln('| Min / max week | ${perWeek.reduce(math.min)} / ${perWeek.reduce(math.max)} |')
      ..writeln('| Starting grant for this history | $grant |')
      ..writeln()
      ..writeln('By rule:')
      ..writeln()
      ..writeln('| Rule | Credits | Share |')
      ..writeln('|---|---:|---:|');
    for (final e in byReason.entries.toList()..sort((a, b) => b.value.compareTo(a.value))) {
      out.writeln('| ${e.key.label} | ${e.value} | ${(100 * e.value / total).toStringAsFixed(0)}% |');
    }
    out
      ..writeln()
      ..writeln('Weeks of training per item (at the mean rate, and at the steady-state rate):')
      ..writeln()
      ..writeln('| Item | Price | Weeks (mean) | Weeks (steady) |')
      ..writeln('|---|---:|---:|---:|');
    for (final (name, price) in items) {
      out.writeln('| $name | $price | ${weeksFor(price).toStringAsFixed(1)} | ${(price / recentMean).toStringAsFixed(1)} |');
    }
    out
      ..writeln()
      ..writeln('Credits per week:')
      ..writeln()
      ..writeln('| Week of | Credits |')
      ..writeln('|---|---:|');
    for (final (i, w) in weeks.indexed) {
      out.writeln('| $w | ${perWeek[i]} |');
    }
    final path = Platform.environment['SIM_OUT'];
    if (path != null) File(path).writeAsStringSync(out.toString());
    // ignore: avoid_print
    print(out.toString().split('Credits per week:').first);

    // The pricing targets.
    for (final rate in [mean, recentMean]) {
      expect(StoreCatalog.simpleThemePrice / rate, inInclusiveRange(0.75, 2.0), reason: 'a simple theme in about 1–2 weeks (a little faster since the daily cap is gone)');
      expect(StoreCatalog.premiumThemePrice / rate, inInclusiveRange(3.5, 9.0), reason: 'a premium pack in about 1–2 months');
      expect(StoreCatalog.legendaryThemePrice / rate, inInclusiveRange(8.0, 26.0), reason: 'a legendary theme in about 2–6 months');
      for (final m in StoreCatalog.mascots.where((m) => !m.freeUnlock && !m.mythic)) {
        expect(m.price / rate, inInclusiveRange(6.0, 30.0), reason: '${m.name}: a special Spotter in about 2–7 months');
      }
      // Mythic: the most expensive things in the store, on top of a level and rank gate.
      for (final m in StoreCatalog.mascots.where((m) => m.mythic)) {
        expect(m.price / rate, inInclusiveRange(18.0, 60.0), reason: '${m.name}: a mythic Spotter in about 5–14 months');
      }
      expect(StoreCatalog.mythicThemePrice / rate, inInclusiveRange(18.0, 50.0), reason: 'a mythic theme in about 5–12 months');
    }
    // The rules that should carry the economy do: the workout itself is the biggest source, not records, ranks or daily tasks.
    final top = byReason.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    expect(top, CreditReason.workout);
    expect(byReason[CreditReason.workout]! / total, greaterThan(0.2));
  }, timeout: const Timeout(Duration(minutes: 10)));
}
