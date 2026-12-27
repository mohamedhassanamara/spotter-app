import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../../../core/db/database.dart';
import '../../ranks/domain/fallback_standards.dart';
import '../../../core/domain/dates.dart';
import '../../../core/domain/history.dart';
import '../../../core/health/health_data_source.dart';
import '../../../core/settings/app_settings.dart';
import '../../coach/data/coach_context.dart';
import '../../coach/domain/guardrail.dart';
import '../../gamification/data/gamification_repository.dart';
import '../../gamification/domain/achievements.dart';
import '../../gamification/domain/quests.dart';
import '../../store/data/daily_task_log.dart';
import '../../store/domain/daily_tasks.dart';
import '../../store/domain/ego_penalty.dart';
import '../../store/domain/rewards.dart';
import '../../gamification/domain/stats.dart';
import '../../gamification/data/streak_service.dart';
import '../../gamification/domain/streaks.dart';
import '../../gamification/domain/xp.dart';
import '../../library/domain/exercise_info.dart';
import '../../ranks/data/rank_exclusions.dart';
import '../../ranks/data/ranks_repository.dart';
import '../../ranks/domain/ranks.dart';
import '../../readiness/data/readiness_repository.dart';
import '../../store/data/credits_repository.dart';
import '../../store/data/store_repository.dart';
import '../../store/domain/boosts_shields.dart';
import '../../store/domain/credit_rules.dart';
import '../../store/domain/store_catalog.dart';
import 'history_repository.dart';

enum RankChangeScope { exercise, muscle, region, overall }

class RankChange {
  const RankChange({required this.name, required this.fromScore, required this.toScore, required this.scope});
  final String name;
  final RankScore? fromScore;
  final RankScore toScore;
  final RankChangeScope scope;

  String? get from => fromScore?.label;
  String get to => toScore.label;

  /// A first placement counts as up.
  bool get up => fromScore == null || toScore.value > fromScore!.value;

  /// Moved to a better division or tier (not just RR), i.e. worth a rank-up animation.
  bool get isRankUp => fromScore != null && toScore.value > fromScore!.value;
}

class GuardrailFlag {
  const GuardrailFlag({required this.exerciseName, required this.message, required this.freezeUntil});
  final String exerciseName;
  final String message;
  final DateTime? freezeUntil;
}

class SessionSummary {
  const SessionSummary({
    required this.sessionId,
    required this.name,
    required this.duration,
    required this.volume,
    required this.workingSets,
    required this.prs,
    required this.xpSession,
    required this.xpBonus,
    required this.levelBefore,
    required this.levelAfter,
    required this.rankChanges,
    required this.overrideSets,
    required this.flags,
    required this.achievements,
    required this.questsCompleted,
    required this.healthSaved,
    this.healthByWatch = false,
    this.rankGains = const [],
    this.xpBefore,
    this.disciplinePct,
    this.avgEffort,
    this.streakBefore = 0,
    this.streakAfter = 0,
    this.credits = const [],
    this.xpStreak = 0,
    this.xpBoost = 0,
    this.xpPerk = 0,
    this.xpGear = 0,
    this.perk,
    this.xpOverride = 0,
    this.xpPenalty = 0,
    this.creditsPenalty = 0,
    this.egoSets = 0,
    this.penaltyBefore = 0,
    this.penaltyAfter = 0,
  });

  final int sessionId;
  final String name;
  final Duration duration;
  final double volume;
  final int workingSets;
  final List<PrRecord> prs;
  final int xpSession;
  final int xpBonus;
  final int levelBefore;
  final int levelAfter;
  final List<RankChange> rankChanges;

  /// Every rank that moved up in this workout, RR-only gains included (rank changes are only the ones that
  /// changed division or tier): lifts, then muscles, regions and the overall rank, in that order. Drives the
  /// Finish animation sequence.
  final List<RankChange> rankGains;
  final int overrideSets;
  final List<GuardrailFlag> flags;
  final List<AchievementDef> achievements;
  final List<String> questsCompleted;
  final bool? healthSaved;

  /// The Watch recorded this workout and saves it to Apple Health itself.
  final bool healthByWatch;

  /// Average RPE of the working sets that have one (null when none was logged).
  final double? avgEffort;

  /// % of this session's working sets within ±5 % of the suggestion (null without suggestions).
  final double? disciplinePct;

  /// The day streak before and after this workout; today counts once it is finished.
  final int streakBefore;
  final int streakAfter;

  bool get streakGrew => streakAfter > streakBefore;

  /// Streak bonus XP (in [xpBonus]): the day's first workout on a streak.
  final int xpStreak;

  /// Credits this workout paid (the after-workout count-up step and its breakdown).
  final List<PaidCredit> credits;
  int get creditsTotal => credits.fold(0, (a, c) => a + c.amount);

  /// Extra XP from a running XP boost (already in [xpSession]).
  final int xpBoost;

  /// Extra XP from the equipped special Spotter's perk (already in [xpSession]), and which perk paid it.
  final int xpPerk;

  /// Extra XP from the gear Spotter wears (already in [xpSession]).
  final int xpGear;
  final MascotPerk? perk;

  /// Bonus XP for clean overrides (already in [xpSession]).
  final int xpOverride;

  /// XP the ego-lifting penalty withheld or took (already out of [xpSession]), and the credits it took.
  final int xpPenalty;
  final int creditsPenalty;

  /// Sets that were too heavy (override below the extended range), and the ego meter before and after this workout.
  final int egoSets;
  final int penaltyBefore;
  final int penaltyAfter;
  PenaltyTier get penaltyTier => PenaltyTier.of(penaltyAfter);

  /// Lifetime XP before this workout: where the level bar starts from.
  final int? xpBefore;

  int get xpTotal => xpSession + xpBonus;

  List<RankChange> get rankUps => rankChanges.where((r) => r.isRankUp).toList();

  /// The overall rank went up a division or tier: worth the full-screen rank-up.
  RankChange? get overallRankUp => rankChanges.where((r) => r.scope == RankChangeScope.overall && r.isRankUp).firstOrNull;
  List<RankChange> get rankDowns => rankChanges.where((r) => !r.up).toList();
}

/// Everything that happens when a session is finished.
class FinishService {
  FinishService(this._db)
      : _history = HistoryRepository(_db),
        _gami = GamificationRepository(_db),
        _freezes = EgoFreezeRepository(_db),
        _bodyweights = BodyWeightRepository(_db),
        _store = StoreRepository(_db);

  final AppDatabase _db;
  final StoreRepository _store;
  final HistoryRepository _history;
  final GamificationRepository _gami;
  final EgoFreezeRepository _freezes;
  final BodyWeightRepository _bodyweights;

  static const _guardrail = Guardrail();
  static const _xp = XpRules();
  static const _quests = QuestEngine();

  /// Another finished session whose time overlaps [start]–[end].
  Future<bool> _overlapsFinished(int sessionId, DateTime start, DateTime end) async {
    final others = await (_db.select(_db.sessions)..where((t) => t.status.equals('finished') & t.id.isNotValue(sessionId) & t.endedAt.isNotNull())).get();
    return others.any((o) => o.startedAt.isBefore(end) && o.endedAt!.isAfter(start));
  }

  /// Drops sets that were never completed and exercises left without sets.
  Future<void> _prune(int sessionId) async {
    final exRows = await (_db.select(_db.sessionExercises)..where((t) => t.sessionId.equals(sessionId))).get();
    for (final e in exRows) {
      await (_db.delete(_db.workoutSets)..where((t) => t.sessionExerciseId.equals(e.id) & t.completed.equals(false))).go();
      final left = await (_db.select(_db.workoutSets)..where((t) => t.sessionExerciseId.equals(e.id))).get();
      if (left.isEmpty) await (_db.delete(_db.sessionExercises)..where((t) => t.id.equals(e.id))).go();
    }
  }

  Future<RankSummary> _ranks(TrainingHistory history, List<StrengthStandard> standards, Map<String, ExerciseInfo> catalog, DateTime now, Set<String> excluded) async =>
      RanksRepository.compute(
        history: history,
        standards: standards,
        catalog: catalog,
        bodyweights: RanksRepository.timeline(await _bodyweights.all()),
        now: now,
        excluded: excluded,
        myExerciseIds: {for (final r in await _db.select(_db.routineExercises).get()) r.exerciseId},
        displayNames: RanksRepository.displayNamesFor(catalog, [for (final r in await _db.select(_db.routineExercises).get()) (exerciseId: r.exerciseId, displayName: r.displayName)]),
      );

  /// The lifetime stats achievements are checked against (ranks, Health sleep, routines included).
  Future<AchievementStats> _achievementStats({
    required TrainingHistory history,
    required RankSummary ranks,
    required int totalXp,
    required int prCount,
    required DateTime now,
  }) async =>
      buildAchievementStats(
        history: history,
        longestStreakDays: await _longestStreak(history, now),
        totalXp: totalXp,
        prCount: prCount,
        ranks: ranks,
        sleepMinutesByDay: sleepByDayRows(await _db.select(_db.dailyMetrics).get()),
        routineIds: {for (final r in await _db.select(_db.routines).get()) r.id},
      );

  /// Unlocks achievements earned by sessions that didn't go through [finish] (the Liftoff import).
  /// Awards no XP.
  Future<List<AchievementDef>> reevaluateAchievements({
    required DateTime now,
    required Map<String, ExerciseInfo> catalog,
    required SettingsModel settings,
  }) async {
    final standards = await RanksRepository.standardsFor(catalog, chosen: _patterns(settings));
    final defs = await GamificationRepository.loadAchievementDefs();
    final bwLoaded = RanksRepository.bodyweightLoadedIds(standards, catalog);
    final bodyweight = (await _bodyweights.latest())?.kg ?? 0;
    final excluded = await RankExclusions(_db).load();
    final history = await _history.load(catalog);
    final ranks = await _ranks(history, standards, catalog, now, excluded);
    final stats = await _achievementStats(
      history: history,
      ranks: ranks,
      totalXp: await _gami.totalXp(),
      prCount: findPrs(history, bodyweightLoaded: bwLoaded, bodyweight: bodyweight).length,
      now: now,
    );
    final unlocked = const AchievementEvaluator().newlyUnlocked(defs, stats, await _gami.unlockedKeys());
    if (unlocked.isNotEmpty) await _gami.unlock(unlocked.map((d) => d.key), now);
    return unlocked;
  }

  static Map<String, MovementPattern> _patterns(SettingsModel settings) => {
        for (final e in settings.exercisePatterns.entries) if (MovementPattern.fromName(e.value) != null) e.key: MovementPattern.fromName(e.value)!,
      };

  Future<SessionSummary> finish({
    required int sessionId,
    required DateTime now,
    required Map<String, ExerciseInfo> catalog,
    required SettingsModel settings,
    HealthDataSource? health,
    bool healthByWatch = false,
    DateTime? endedAt,
  }) async {
    // [now] is the real present (ranks, streak and freezes are worked out as of now); [endedAt] is when the workout ended, which is earlier for
    // a workout logged afterwards: it dates the record and its XP.
    final end = endedAt ?? now;
    final standards = await RanksRepository.standardsFor(catalog, chosen: _patterns(settings));
    final defs = await GamificationRepository.loadAchievementDefs();
    final bwLoaded = RanksRepository.bodyweightLoadedIds(standards, catalog);
    final bodyweight = (await _bodyweights.latest())?.kg ?? 0;
    final excluded = await RankExclusions(_db).load();

    final before = await _history.load(catalog);
    final xpBefore = await _gami.totalXp();

    await _db.transaction(() async {
      await _prune(sessionId);
      await (_db.update(_db.sessions)..where((t) => t.id.equals(sessionId)))
          .write(SessionsCompanion(status: const Value('finished'), endedAt: Value(end)));
    });

    final after = await _history.load(catalog);
    final session = after.sessions.firstWhere((s) => s.id == sessionId);
    // Safety net for the rank rule: every exercise with a completed working set in this workout counts
    // (unless switched off by hand), whichever path logged the set.
    for (final e in session.exercises) {
      if (e.workingSets.any((s) => s.reps > 0)) await RankExclusions(_db).autoEnable(e.exerciseId);
    }
    final excludedNow = await RankExclusions(_db).load();

    // PRs in this session.
    final prs = findPrs(after, bodyweightLoaded: bwLoaded, bodyweight: bodyweight)
        .where((p) => p.sessionId == sessionId)
        .toList();

    // Session XP. A record for a workout that is already in the log (another finished session covering the same time) earns nothing:
    // XP is per workout, and a duplicate must not pay twice.
    final duplicate = await _overlapsFinished(sessionId, session.startedAt, end);
    final logged = session.source == 'logged';
    final live = !logged && !duplicate;

    // The ego-lifting meter (ego_penalty.dart): sets that were too heavy add points that accumulate, clean workouts take them off.
    // It moves first, so a workout's own ego sets already cost it.
    final egoSets = session.workingSets.where((x) => x.isEgoSet).length;
    final penaltyBefore = await _store.egoPenalty();
    // Ego sets always count in a live workout; relief needs a full one (enough working sets), so short workouts can't farm it.
    final penaltyAfter = live && (egoSets > 0 || session.workingSets.length >= CreditRules.minWorkingSets)
        ? penaltyBefore.after(sessionId, egoSets: egoSets, cleanOverrides: session.workingSets.where((x) => x.isCleanOverride).length)
        : penaltyBefore;
    if (penaltyAfter.points != penaltyBefore.points || penaltyAfter.sessions.length != penaltyBefore.sessions.length) {
      await _store.saveEgoPenalty(penaltyAfter);
    }
    final penalty = live ? penaltyAfter.tier : PenaltyTier.none;

    final xpRaw = duplicate ? 0 : _xp.forSession(sets: session.workingSets, prCount: prs.length);
    // Under the penalty, part of the set and record XP is withheld.
    final xpCut = (xpRaw * (1 - penalty.xpFactor)).round();
    final xpBase = xpRaw - xpCut;
    await _gami.addXp(at: end, amount: xpBase, reason: 'session', sessionId: sessionId);
    // Clean overrides (heavier than the suggestion, still in range) are real gains: bonus XP, never cut. Live workouts only.
    final xpOverride = live ? _xp.cleanOverrideBonus(session.workingSets) : 0;
    await _gami.addXp(at: end, amount: xpOverride, reason: 'override', sessionId: sessionId);
    // At the top of the meter each ego set also takes XP and credits.
    final xpDeducted = penalty.deducts ? egoSets * EgoPenaltyRules.xpPerEgoSet : 0;
    await _gami.addXp(at: end, amount: -xpDeducted, reason: 'penalty:ego', sessionId: sessionId);
    final creditsDeducted = penalty.deducts && egoSets > 0
        ? await CreditsRepository(_db).penalize(
            amount: egoSets * EgoPenaltyRules.creditsPerEgoSet,
            at: now,
            sessionId: sessionId,
            note: '$egoSets ego set${egoSets == 1 ? '' : 's'} in ${session.name}',
          )
        : 0;
    // An XP boost from the store (XP and level only: ranks, credits and streaks never read XP). Live workouts only.
    final boost = logged || duplicate ? null : await _store.activeBoost(now);
    final xpBoost = boostBonusXp(xpBase, boost, now);
    if (xpBoost > 0) await _gami.addXp(at: end, amount: xpBoost, reason: 'boost', sessionId: sessionId);
    if (boost != null && session.workingSets.length >= CreditRules.minWorkingSets) await _store.useBoostWorkout(boost);
    // A special Spotter's XP perk (live workouts with enough sets only).
    final skin = await _store.equippedSkin();
    final perk = StoreCatalog.perkOf(skin);
    final xpPerk = logged || duplicate || session.workingSets.length < CreditRules.minWorkingSets ? 0 : perkBonusXp(perk, xpBase, prCount: prs.length);
    if (xpPerk > 0) await _gami.addXp(at: end, amount: xpPerk, reason: 'perk:${perk!.name}', sessionId: sessionId);
    // Spotter's gear: a small XP bonus on the same terms.
    final gear = await _store.equippedGear();
    final xpGear = logged || duplicate || session.workingSets.length < CreditRules.minWorkingSets ? 0 : gearBonusXp(gear, xpBase);
    if (xpGear > 0) await _gami.addXp(at: end, amount: xpGear, reason: 'gear', sessionId: sessionId);
    final xpSession = xpBase + xpOverride - xpDeducted + xpBoost + xpPerk + xpGear;
    var bonus = 0;

    // Quests.
    final week = weekStart(session.startedAt);
    final questsDone = <String>[];
    final questIds = <int, String>{};
    final sleepRows = await _db.select(_db.dailyMetrics).get();
    final sleep = sleepByDayRows(sleepRows);
    var nights = 0;
    for (var i = 0; i < 7; i++) {
      final m = sleep[dayKey(addDays(week, i))];
      if (m != null && m >= 420) nights++;
    }
    final allPrs = findPrs(after, bodyweightLoaded: bwLoaded, bodyweight: bodyweight);
    final activity = weekActivity(after, session.startedAt, prs: allPrs, sleepNights: nights);
    // Today's daily tasks (credits): what the day's workouts, this one included, have done (the same reading Home makes).
    final today = dateOnly(session.startedAt);
    final dailyDone = dailyTasksDoneOn(after, today, prs: allPrs).toList();
    for (final q in await _gami.quests(session.startedAt)) {
      if (q.row.completedAt != null) continue;
      if (_quests.progress(q.def, activity) >= q.def.target) {
        // Done: its XP and credits are claimed by hand (Home, Quests).
        await _gami.completeQuest(q.row.id, now);
        questsDone.add(q.def.title);
        questIds[q.row.id] = q.def.title;
      }
    }

    // Ego flags → freezes.
    final flags = <GuardrailFlag>[];
    final freezes = latestFreezes(await _freezes.all());
    for (final e in session.exercises) {
      final existing = freezes[e.exerciseId];
      if (existing != null && existing.until.isAfter(now)) continue;
      final result = _guardrail.evaluate(
        after.logsFor(e.exerciseId),
        since: existing?.startedAt,
        bodyweight: bwLoaded.contains(e.exerciseId) ? bodyweight : 0,
      );
      if (!result.flagged) continue;
      final top = e.workingSets.map((s) => s.weight).fold<double>(double.negativeInfinity, (m, w) => w > m ? w : m);
      final base = e.suggestedWeight ?? top;
      final until = _guardrail.freezeUntil(now);
      await _freezes.add(exerciseId: e.exerciseId, start: now, until: until, baseWeight: base, reason: result.message);
      flags.add(GuardrailFlag(exerciseName: e.name, message: result.message, freezeUntil: until));
    }
    final overrideSets = session.workingSets.where((s) => s.isOverride).length;

    // Rank changes.
    final ranksAfter = await _ranks(after, standards, catalog, now, excludedNow);
    final ranksBefore = await _ranks(before, standards, catalog, now, excluded);
    final rankChanges = rankChangesBetween(ranksBefore, ranksAfter);

    // Achievements.
    final stats = await _achievementStats(history: after, ranks: ranksAfter, totalXp: xpBefore + xpSession + bonus, prCount: allPrs.length, now: now);
    final unlocked = await _gami.unlockedKeys();
    final newAchievements = const AchievementEvaluator().newlyUnlocked(defs, stats, unlocked);
    if (newAchievements.isNotEmpty) await _gami.unlock(newAchievements.map((d) => d.key), now);

    // The day streak: today is earned by finishing this workout (an empty one earns nothing).
    final offset = StreakOffset.decode(await _db.getSetting(StreakOffset.settingKey));
    // The same days that count on Home and Profile: lifting sessions and imported cardio, each calendar day once.
    final streaks = StreakService(_db);
    final importedStarts = await streaks.importedStarts();
    final shieldDays = await _store.shieldDays();
    DayStreak streakOf(TrainingHistory h) =>
        const DayStreakCalculator().compute(workoutStarts: [...streakWorkoutStarts(h), ...importedStarts], now: now, offset: offset, shieldDays: shieldDays);
    final streakAfterState = streakOf(after);
    final streakBefore = streakOf(before).days, streakAfter = streakAfterState.days;

    // Ego lifting costs this workout's bonus credits only when it holds a set that was too heavy (an override below the rep range).
    // A correct override (heavier, still in range) never does, nor does a guardrail freeze drawn from earlier sessions: it only holds the weight.
    final egoFlagged = session.workingSets.any((x) => x.isEgoSet);
    // Streak bonus XP: the first live workout of the day on a streak earns more the longer the streak (once a day).
    final counts = !logged && !duplicate && session.workingSets.length >= CreditRules.minWorkingSets;
    var xpStreak = 0;
    if (counts) {
      final reason = streakBonusReason(dayKey(dateOnly(session.startedAt)));
      final already = await (_db.select(_db.xpEvents)..where((t) => t.reason.equals(reason))).get();
      if (already.isEmpty) {
        xpStreak = streakBonusXp(streakAfter) * (perk == MascotPerk.blessing ? 2 : 1);
        await _gami.addXp(at: end, amount: xpStreak, reason: reason, sessionId: sessionId);
        bonus += xpStreak;
      }
    }
    await (_db.update(_db.sessions)..where((t) => t.id.equals(sessionId))).write(SessionsCompanion(xpEarned: Value(xpSession + bonus)));
    // Today's tasks this workout did: ready to claim on Home (a past-logged or duplicate workout does none). Overrides never block them.
    if (counts && dailyDone.isNotEmpty) await DailyTaskLog(_db).markDone(today, dailyDone);

    // Credits (the store): what this workout paid, each source event once.
    final credits = await CreditsRepository(_db).award(
      applyGearCredits(gear, applyPerkCredits(perk, const CreditCalculator().forWorkout(await _workoutFacts(
        session: session,
        before: before,
        after: after,
        importedStarts: importedStarts,
        logged: logged,
        duplicate: duplicate,
        egoFlagged: egoFlagged,
        prs: prs,
        rankChanges: rankChanges,
        streakBefore: streakBefore,
        streakAfter: streakAfterState,
        achievements: newAchievements,
        challenges: questIds,
        dailyDone: dailyDone,
        levelBefore: levelFor(xpBefore).level,
        levelAfter: levelFor(xpBefore + xpSession + bonus).level,
      )), sessionId: sessionId), sessionId: sessionId),
      at: now,
      sessionId: sessionId,
    );

    // Apple Health.
    bool? saved;
    if (health != null) {
      try {
        saved = await health.writeStrengthWorkout(start: session.startedAt, end: end, title: session.name);
        if (saved) {
          await (_db.update(_db.sessions)..where((t) => t.id.equals(sessionId)))
              .write(const SessionsCompanion(healthSynced: Value(true)));
        }
      } catch (e) {
        debugPrint('Health write failed: $e');
        saved = false;
      }
    }

    return SessionSummary(
      sessionId: sessionId,
      name: session.name,
      duration: end.difference(session.startedAt),
      volume: session.volume,
      workingSets: session.workingSets.length,
      prs: prs,
      xpSession: xpSession,
      xpBonus: bonus,
      levelBefore: levelFor(xpBefore).level,
      levelAfter: levelFor(xpBefore + xpSession + bonus).level,
      rankChanges: rankChanges,
      rankGains: rankGains(ranksBefore, ranksAfter),
      xpBefore: xpBefore,
      overrideSets: overrideSets,
      flags: flags,
      achievements: newAchievements,
      questsCompleted: questsDone,
      healthSaved: saved,
      healthByWatch: healthByWatch,
      disciplinePct: _guardrail.disciplinePct(session.workingSets),
      avgEffort: () {
        final r = [for (final x in session.workingSets) if (x.rpe != null) x.rpe!];
        return r.isEmpty ? null : r.reduce((a, b) => a + b) / r.length;
      }(),
      streakBefore: streakBefore,
      streakAfter: streakAfter,
      xpStreak: xpStreak,
      credits: credits,
      xpBoost: xpBoost,
      xpPerk: xpPerk,
      xpGear: xpGear,
      perk: xpPerk > 0 ? perk : null,
      xpOverride: xpOverride,
      xpPenalty: xpCut + xpDeducted,
      creditsPenalty: creditsDeducted,
      egoSets: egoSets,
      penaltyBefore: penaltyBefore.points,
      penaltyAfter: penaltyAfter.points,
    );
  }

  /// The facts the credit rules look at, from what [finish] worked out.
  Future<WorkoutFacts> _workoutFacts({
    required HistSession session,
    required TrainingHistory before,
    required TrainingHistory after,
    required List<DateTime> importedStarts,
    required bool logged,
    required bool duplicate,
    required bool egoFlagged,
    required List<PrRecord> prs,
    required List<RankChange> rankChanges,
    required int streakBefore,
    required DayStreak streakAfter,
    required List<AchievementDef> achievements,
    required Map<int, String> challenges,
    required List<DailyTaskKind> dailyDone,
    required int levelBefore,
    required int levelAfter,
  }) async {
    final day = dateOnly(session.startedAt);
    final week = weekStart(day);
    final weekEnd = addDays(week, 7);
    bool inWeek(DateTime t) => !t.isBefore(week) && t.isBefore(weekEnd);
    final liftStarts = streakWorkoutStarts(after);
    final thisWeek = liftStarts.where(inWeek).length + importedStarts.where(inWeek).length;
    final previous = [...streakWorkoutStarts(before), ...importedStarts].where((t) => t.isBefore(session.startedAt)).map(dateOnly).toList()..sort();
    final ex = <String, String>{for (final e in session.exercises) e.exerciseId: e.name};
    final allStarts = [...liftStarts, ...importedStarts];
    final target = await _store.weeklyTarget();
    final month = DateTime(day.year, day.month);
    final monthKey = '${day.year}-${day.month.toString().padLeft(2, '0')}';
    // Ego sets: the finish reward only. A workout logged afterwards: the base reward only (no "today" bonuses).
    final baseOnly = logged || egoFlagged;
    return WorkoutFacts(
      sessionId: session.id,
      name: session.name,
      workingSets: session.workingSets.length,
      loggedAfterwards: baseOnly,
      duplicate: duplicate,
      prExerciseIds: {for (final p in prs) p.exerciseId}.toList(),
      exerciseNames: ex,
      rankSteps: [
        for (final r in rankChanges)
          if (r.isRankUp && r.scope != RankChangeScope.region)
            RankStep(
              scope: switch (r.scope) { RankChangeScope.exercise => RankScope.exercise, RankChangeScope.muscle => RankScope.muscle, _ => RankScope.overall },
              id: r.scope == RankChangeScope.exercise ? (ex.entries.where((e) => e.value == r.name).firstOrNull?.key ?? r.name) : r.name,
              name: r.name,
              tierIndex: r.toScore.tier.index,
              division: r.toScore.divisionIndex,
              newTier: r.fromScore!.tier != r.toScore.tier,
              label: r.to,
            ),
      ],
      streakRunStart: streakAfter.runStart == null ? null : dayKey(streakAfter.runStart!),
      streakBefore: streakBefore,
      streakAfter: streakAfter.days,
      workoutsThisWeek: thisWeek,
      weeklyTargetWorkouts: target,
      weekKey: dayKey(week),
      targetWeeksInARow: targetWeeksInARow(allStarts, week: week, target: target),
      workoutsThisMonth: allStarts.where((t) => !t.isBefore(month) && t.isBefore(DateTime(day.year, day.month + 1))).length,
      monthKey: monthKey,
      levelBefore: baseOnly ? 0 : levelBefore,
      levelAfter: levelAfter,
      daysSincePrevious: previous.isEmpty ? null : day.difference(previous.last).inDays,
      achievementKeys: [for (final a in achievements) a.key],
      achievementTitles: {for (final a in achievements) a.key: a.title},
      challengeIds: challenges.keys.toList(),
      challengeTitles: challenges,
      dayKey: baseOnly ? '' : dayKey(day),
      dailyTasksDone: dailyDone,
    );
  }

  /// Minimum gain (in points; 1 point = 100 RR) worth animating: half an RR.
  static const _minGain = 0.005;

  /// Every rank that rose between [before] and [after] (including a first placement), lifts first, then muscles,
  /// regions, and the overall rank last. Order within a group: biggest gain first.
  static List<RankChange> rankGains(RankSummary before, RankSummary after) {
    bool rose(RankScore? from, RankScore to) => from == null || to.value - from.value > _minGain;
    List<RankChange> sorted(List<RankChange> l) => l..sort((a, b) => (b.toScore.value - (b.fromScore?.value ?? 0)).compareTo(a.toScore.value - (a.fromScore?.value ?? 0)));
    final beforeEx = {for (final r in before.exercises) r.exerciseId: r.score};
    final lifts = sorted([
      for (final r in after.exercises)
        if (rose(beforeEx[r.exerciseId], r.score))
          RankChange(name: r.name, fromScore: beforeEx[r.exerciseId], toScore: r.score, scope: RankChangeScope.exercise),
    ]);
    final muscles = sorted([
      for (final m in after.muscles.values)
        if (rose(before.muscles[m.muscle]?.score, m.score))
          RankChange(name: m.muscle.label, fromScore: before.muscles[m.muscle]?.score, toScore: m.score, scope: RankChangeScope.muscle),
    ]);
    final regions = sorted([
      for (final r in after.regions.values)
        if (r.score != null && rose(before.regions[r.region]?.score, r.score!))
          RankChange(name: r.region.label, fromScore: before.regions[r.region]?.score, toScore: r.score!, scope: RankChangeScope.region),
    ]);
    final overall = after.overall;
    return [
      ...lifts,
      ...muscles,
      ...regions,
      if (overall != null && rose(before.overall, overall)) RankChange(name: 'Overall', fromScore: before.overall, toScore: overall, scope: RankChangeScope.overall),
    ];
  }

  /// Every rank that changed label between [before] and [after] (the economy simulation replays history with it too).
  static List<RankChange> rankChangesBetween(RankSummary before, RankSummary after) {
    final out = <RankChange>[];
    final beforeEx = {for (final r in before.exercises) r.exerciseId: r.score};
    for (final r in after.exercises) {
      final prev = beforeEx[r.exerciseId];
      if (prev == null || prev.label != r.score.label) {
        out.add(RankChange(name: r.name, fromScore: prev, toScore: r.score, scope: RankChangeScope.exercise));
      }
    }
    for (final m in after.muscles.values) {
      final prev = before.muscles[m.muscle]?.score;
      if (prev == null || prev.label != m.score.label) {
        out.add(RankChange(name: m.muscle.label, fromScore: prev, toScore: m.score, scope: RankChangeScope.muscle));
      }
    }
    for (final r in after.regions.values) {
      final now = r.score;
      if (now == null) continue;
      final prev = before.regions[r.region]?.score;
      if (prev == null || prev.label != now.label) {
        out.add(RankChange(name: r.region.label, fromScore: prev, toScore: now, scope: RankChangeScope.region));
      }
    }
    final o = after.overall, p = before.overall;
    if (o != null && (p == null || p.label != o.label)) {
      out.add(RankChange(name: 'Overall', fromScore: p, toScore: o, scope: RankChangeScope.overall));
    }
    return out;
  }

  /// Longest day streak (the carried-over Liftoff streak included), for streak achievements.
  Future<int> _longestStreak(TrainingHistory history, DateTime now) async => (await StreakService(_db).compute(history, now))
      .longestDays;

}
