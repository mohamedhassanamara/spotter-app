import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/platform/platform_words.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../gamification/domain/achievement_tracks.dart';
import '../../gamification/presentation/achievement_badge.dart';
import '../../store/data/reward_providers.dart' show achievementTracksProvider;
import '../../store/presentation/credits_step_screen.dart';
import '../../workout/presentation/after_workout_screens.dart';
import '../../workout/presentation/finish_splash.dart';
import '../data/cardio_live.dart';
import '../data/cardio_plan.dart';
import '../data/cardio_rewards.dart';
import '../data/engine_moment.dart';
import '../data/imported_providers.dart';
import '../data/imported_session_repository.dart';
import '../domain/effort_score.dart';
import '../domain/engine_rank.dart';
import 'after/emoji_rating.dart';
import 'engine_rank_up_screen.dart';
import 'imported_widgets.dart';
import 'run_widgets.dart';

enum _Stage { splash, result, engine, streak, rewards }

/// The two words that slam down after a session. A plan or a week completed is named; a session cut short gets no praise it did not earn.
(String, String) cardioHeadline(ImportedRecord r, PlanStep? plan) {
  if (plan?.planComplete ?? false) return ('PLAN', 'COMPLETE!');
  if (plan?.weekComplete ?? false) return ('WEEK ${plan!.week}', 'DONE!');
  if ((r.row.completionPct ?? 100) < 80) return ('SESSION', 'SAVED');
  const lines = [('HEART', 'EARNED!'), ('ENGINE', 'FED!'), ('MILES', 'MADE!'), ('STRONG', 'FINISH!')];
  return lines[r.id.abs() % lines.length];
}

/// After a cardio session: the splash, what was done and what it meant for the plan, then what it won (the Engine, the streak, XP and
/// credits), one screen after the other like after a workout.
class CardioResultScreen extends ConsumerStatefulWidget {
  const CardioResultScreen({super.key, required this.id});
  final int id;

  @override
  ConsumerState<CardioResultScreen> createState() => _CardioResultScreenState();
}

class _CardioResultScreenState extends ConsumerState<CardioResultScreen> {
  CardioSummary? _summary;
  var _known = false;
  _Stage? _stage;
  (EngineRank, EngineRank)? _rankUp;

  /// The VO2 max of a session often reaches Health while its result is being looked at.
  static const _looksAgain = [Duration(seconds: 4), Duration(seconds: 12), Duration(seconds: 30), Duration(seconds: 60)];
  final _timers = <Timer>[];

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  void _found((EngineRank, EngineRank) up) {
    ref.read(pendingEngineRankUpProvider.notifier).set(up);
    setState(() => _rankUp = up);
  }

  Future<void> _lookAgain() async {
    if (_rankUp != null || _stage == null || _stage!.index > _Stage.result.index) return;
    try {
      final up = (await ref.read(engineMomentProvider).check()).up;
      // Later than its place in the show: Cardio shows it.
      if (up != null && mounted && _rankUp == null && _stage!.index <= _Stage.result.index) _found(up);
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    ref.read(cardioRunnerProvider).summaryOf(widget.id).then((s) {
      if (!mounted) return;
      setState(() {
        _summary = s;
        _known = true;
      });
      if (s?.rankUp case final up?) {
        _found(up);
      } else {
        _timers.addAll([for (final d in _looksAgain) Timer(d, _lookAgain)]);
      }
    });
  }

  List<_Stage> get _stages {
    final s = _summary;
    return [
      _Stage.splash,
      _Stage.result,
      if (_rankUp != null) _Stage.engine,
      if (s != null && s.streakAfter > s.streakBefore) _Stage.streak,
      if (s != null && (s.xp > 0 || s.credits.isNotEmpty) && s.levelBefore > 0) _Stage.rewards,
    ];
  }

  void _next() {
    final all = _stages, i = all.indexOf(_stage!) + 1;
    if (i < all.length) {
      if (all[i] == _Stage.engine) unawaited(ref.read(engineMomentProvider).shown(_rankUp!.$2));
      return setState(() => _stage = all[i]);
    }
    ref.read(pendingEngineRankUpProvider.notifier).set(null);
    context.go(Routes.cardio);
  }

  @override
  Widget build(BuildContext context) {
    final rec = ref.watch(importedSessionsProvider).value?.where((r) => r.id == widget.id).firstOrNull;
    // The headline needs to know what the session did for the plan; the watch may still be sending the heart rate.
    if (rec == null || (!_known && _stage == null)) {
      return Scaffold(
        body: Center(
          child: FadeUp(
            delay: const Duration(milliseconds: 500),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(rec?.row.origin == 'watch' ? 'Getting your heart rate from the ${PlatformWords.watchShort}…' : 'Adding it up…', key: const ValueKey('result-waiting'), style: AppType.body.copyWith(color: AppColors.textSecondary)),
            ]),
          ),
        ),
      );
    }
    _stage ??= reduceMotion(context) ? _Stage.result : _Stage.splash;
    final s = _summary;
    return PopScope(
      canPop: false,
      child: AnimatedSwitcher(
        duration: motion(context, const Duration(milliseconds: 300)),
        child: KeyedSubtree(
          key: ValueKey(_stage),
          child: switch (_stage!) {
            _Stage.splash => FinishSplash(headline: cardioHeadline(rec, s?.plan), line: '${durationText(rec.row.durationSec)} on the clock', record: s?.plan?.planComplete ?? false, onDone: _next),
            _Stage.result => _Result(rec: rec, summary: s, last: _stages.last == _Stage.result, onDone: _next),
            _Stage.engine => EngineRankUpScreen(onDone: _next),
            _Stage.streak => StreakStepScreen(days: (s!.streakBefore, s.streakAfter), onDone: _next),
            _Stage.rewards => CreditsStepScreen(
                earned: EarnedRewards(xp: s!.xp, xpBefore: s.xpBefore, levelBefore: s.levelBefore, levelAfter: s.levelAfter, credits: s.credits, xpNote: rec.zoneSeconds.isEmpty ? '${s.xp} from your minutes' : '${s.xp} from your minutes in each zone'),
                onDone: _next,
              ),
          },
        ),
      ),
    );
  }
}

class _Result extends ConsumerWidget {
  const _Result({required this.rec, required this.summary, required this.last, required this.onDone});
  final ImportedRecord rec;
  final CardioSummary? summary;
  final bool last;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final row = rec.row, plan = summary?.plan, t = context.tokens;
    final style = AppType.displayL.copyWith(fontSize: 30, color: t.text);
    final tiles = <(String, IconData, String, Color, String)>[
      ('result-time', Icons.timer_rounded, 'Time', AppColors.primary, clockText(row.durationSec)),
      ('result-heart', Icons.favorite_rounded, 'Average', AppColors.danger, row.avgHr == null ? '–' : '${row.avgHr!.round()} bpm'),
      if (row.inZonePct != null) ('result-in-zone', Icons.track_changes_rounded, 'On target', AppColors.xp, '${row.inZonePct!.round()}%'),
      if ((row.distanceM ?? 0) >= 100) ('result-distance', Icons.straighten_rounded, 'Distance', AppColors.accent, '${(row.distanceM! / 1000).toStringAsFixed(2)} km')
      else if (row.kcal != null) ('result-kcal', Icons.local_fire_department_rounded, 'Active calories', AppColors.streak, '${row.kcal!.round()}'),
    ];
    return Scaffold(
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: BigButton(key: const ValueKey('result-continue'), label: last ? 'Done' : 'Continue', icon: last ? Icons.check_rounded : Icons.arrow_forward_rounded, onPressed: onDone),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 20, 16, 24), children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(cutShort(rec) ? 'SESSION SAVED' : 'CARDIO COMPLETE', style: AppType.displayL.copyWith(fontFamily: 'Oxanium', fontWeight: FontWeight.w800, letterSpacing: 1, fontSize: 32))),
          const SizedBox(height: 4),
          Text(rec.title, key: const ValueKey('result-title'), textAlign: TextAlign.center, style: AppType.body.copyWith(color: t.textSecondary)),
          const SizedBox(height: 18),
          for (var i = 0; i < tiles.length; i += 2) ...[
            Row(children: [
              for (var k = i; k < i + 2 && k < tiles.length; k++) ...[
                if (k > i) const SizedBox(width: 10),
                Expanded(
                  child: Strike(
                    delay: Duration(milliseconds: 160 + 130 * k),
                    from: 1.5,
                    color: tiles[k].$4,
                    radius: 1,
                    sparks: 0,
                    onImpact: Haptics.tap,
                    child: SCard(
                      key: ValueKey(tiles[k].$1),
                      accent: tiles[k].$4,
                      glow: true,
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Icon(tiles[k].$2, size: 17, color: AppColors.ink(tiles[k].$4)),
                          const SizedBox(width: 6),
                          Expanded(child: Text(tiles[k].$3, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyS.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink(tiles[k].$4)))),
                        ]),
                        const SizedBox(height: 6),
                        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(tiles[k].$5, style: style)),
                      ]),
                    ),
                  ),
                ),
              ],
            ]),
            const SizedBox(height: 10),
          ],
          if (rec.effort case final effort?) ...[
            FadeUp(delay: const Duration(milliseconds: 600), child: _EffortCard(effort: effort, measured: effortFromHeart(rec.zoneSeconds, row.durationSec))),
            const SizedBox(height: 10),
          ],
          if (plan != null) ...[
            const SizedBox(height: 2),
            FadeUp(delay: const Duration(milliseconds: 700), child: _PlanCard(plan: plan, rec: rec)),
          ],
          if (rec.zoneSeconds.isNotEmpty) ...[
            const SectionTitle('Time in each zone'),
            const SizedBox(height: 10),
            SCard(key: const ValueKey('result-zones'), child: ZoneBreakdown(zoneSeconds: rec.zoneSeconds)),
          ],
          if (summary?.achievements.isNotEmpty ?? false) ...[
            const SectionTitle('Achievements'),
            const SizedBox(height: 10),
            for (final (i, a) in summary!.achievements.indexed)
              Builder(builder: (context) {
                final track = (ref.watch(achievementTracksProvider) ?? const <AchievementTrack>[]).where((x) => x.type == a.type).firstOrNull;
                final stage = track == null ? 0 : track.steps.indexWhere((x) => x.def.key == a.key) + 1;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Shine(
                    delay: Duration(milliseconds: 900 + 180 * i),
                    child: SCard(
                      key: ValueKey('result-achievement-${a.key}'),
                      accent: AppColors.xp,
                      padding: const EdgeInsets.all(12),
                      child: Row(children: [
                        track == null || stage == 0 ? Icon(Icons.military_tech_rounded, size: 40, color: AppColors.xp) : AchievementBadge(track: track, stage: stage, size: 56),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(a.title, style: AppType.title),
                            Text('Claim its credits on Profile', style: AppType.bodyS.copyWith(color: t.textSecondary)),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                );
              }),
          ],
          const SectionTitle('How did it feel?'),
          const SizedBox(height: 10),
          SCard(
            key: const ValueKey('result-rating'),
            child: Column(children: [
              EmojiRating(selected: rec.rating, onSelect: (r) => ref.read(importedSessionRepositoryProvider).setRating(rec.id, r)),
              if (plan != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Next week is planned with it.', style: AppType.caption.copyWith(color: t.textSecondary))),
            ]),
          ),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(row.healthSynced ? Icons.check_circle_rounded : Icons.favorite_outline_rounded, size: 16, color: row.healthSynced ? AppColors.primary : t.textTertiary),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                row.healthSynced ? 'Saved to ${PlatformWords.health}' : 'Not in ${PlatformWords.health} yet',
                key: ValueKey(row.healthSynced ? 'result-health-yes' : 'result-health-no'),
                style: AppType.bodyS.copyWith(color: t.textSecondary),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// How hard it was, as Health gets it, and what that is based on.
class _EffortCard extends StatelessWidget {
  const _EffortCard({required this.effort, required this.measured});
  final int effort;
  final bool measured;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SCard(
      key: const ValueKey('result-effort'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('Effort', style: AppType.title)),
          Text('$effort of 10 · ${effortWord(effort)}', key: const ValueKey('result-effort-value'), style: AppType.title.copyWith(color: AppColors.ink(AppColors.streak))),
        ]),
        const SizedBox(height: 12),
        SProgressBar(value: effort / 10, height: 10, color: AppColors.streak),
        const SizedBox(height: 10),
        Text(measured ? 'From your time in each heart rate zone.' : 'From the plan, because there was too little heart rate.', style: AppType.bodyS.copyWith(color: t.textSecondary)),
      ]),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan, required this.rec});
  final PlanStep plan;
  final ImportedRecord rec;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens, counted = (rec.row.completionPct ?? 0) >= doneFromPct;
    return SCard(
      key: const ValueKey('result-plan'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(plan.planComplete ? 'Your plan is complete' : 'Week ${plan.week} of ${plan.weeks}', style: AppType.title)),
          Text('${plan.weekDone} of ${plan.weekPlanned}', key: const ValueKey('result-week'), style: AppType.title.copyWith(color: AppColors.ink(AppColors.primary))),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          for (var i = 0; i < plan.weekPlanned; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: i == plan.weekDone - 1 && counted
                  ? DrawIn(duration: Motion.emphasized, builder: (_, v) => SProgressBar(value: v, height: 10, animate: false))
                  : SProgressBar(value: i < plan.weekDone ? 1 : 0, height: 10),
            ),
          ],
        ]),
        const SizedBox(height: 12),
        Text(
          !counted
              ? 'Less than half was done, so it stays open this week.'
              : plan.planComplete
                  ? '${plan.done} of ${plan.planned} sessions. Time for the next goal.'
                  : plan.weekComplete
                      ? 'Every session of the week. ${plan.done} of ${plan.planned} in the plan.'
                      : '${plan.done} of ${plan.planned} sessions in the plan.',
          key: const ValueKey('result-plan-line'),
          style: AppType.bodyS.copyWith(color: t.textSecondary),
        ),
      ]),
    );
  }
}
