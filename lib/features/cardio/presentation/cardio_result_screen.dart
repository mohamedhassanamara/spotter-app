import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/domain/dates.dart';
import '../../../core/motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../gamification/domain/streaks.dart' show StreakDayMark, streakWorkoutStarts;
import '../../gamification/presentation/fire_streak.dart';
import '../../gamification/presentation/streak_week.dart';
import '../../workout/presentation/calculating_results.dart';
import '../data/cardio_history_providers.dart';
import '../data/cardio_message_provider.dart';
import '../data/cardio_providers.dart';
import '../data/cardio_rewards.dart';
import '../data/cardio_session_repository.dart';
import '../data/cardio_zones.dart';
import '../domain/adaptation.dart';
import '../domain/max_hr.dart';
import '../domain/session_results.dart';
import '../domain/session_text.dart';
import 'after/complete_widgets.dart';
import 'after/emoji_rating.dart';
import 'engine_orb.dart';
import 'engine_rank_up_screen.dart';

enum _Step { complete, rating, engine, goal, streak }

/// Everything the after-session screens show, gathered while the "Calculating" loader plays.
class _AfterData {
  const _AfterData({required this.record, required this.outcome, required this.samples, required this.zoneLow, required this.zoneHigh, required this.zoneLabel, required this.streak});
  final CardioRecord record;
  final RewardsOutcome outcome;
  final List<HrSample> samples;
  final int zoneLow;
  final int zoneHigh;
  final String zoneLabel;
  final ({int before, int after}) streak;
}

/// The after-session flow, same structure as lifting's: Calculating → Session complete (check ring, time-in-zone ring, heart-rate
/// graph, counting numbers) → How did it feel (emoji; it decides the adaptation) → Engine (heat gauge, rank-up) → Goal (if this was
/// the goal event) → Streak (if it grew) → Home. Skip (top right) goes straight to Home and keeps the plan unchanged when nothing
/// was rated. Reduce Motion: every animation is shown in its finished state.
class CardioResultScreen extends ConsumerStatefulWidget {
  const CardioResultScreen({super.key, required this.id});
  final int id;

  @override
  ConsumerState<CardioResultScreen> createState() => _CardioResultScreenState();
}

class _CardioResultScreenState extends ConsumerState<CardioResultScreen> {
  _AfterData? _data;
  List<_Step> _steps = const [];
  var _i = 0;
  var _loading = false;

  Future<void> _load() async {
    _loading = true;
    final repo = ref.read(cardioSessionRepositoryProvider);
    final minimum = Future<void>.delayed(motion(context, CalculatingResults.minimum));
    final rec = await repo.byId(widget.id);
    if (rec == null) return;
    await ref.read(messageLibraryProvider.future); // the coaching text is ready before the rating step
    final outcome = await ref.read(cardioRewardsProvider).process(widget.id);
    final end = rec.row.endedAt ?? rec.row.startedAt;
    final samples = await ref.read(cardioHealthSourceProvider).heartRateSamples(rec.row.startedAt, end);
    final snap = await ref.read(cardioSnapshotProvider.future);
    final zones = zonesFor(snap, ref.read(currentCardioSettingsProvider), rec.modality);
    final z = mainZone(rec.planned);
    final history = await ref.read(historyProvider.future);
    final others = [
      ...streakWorkoutStarts(history),
      for (final r in ref.read(finishedCardioRecordsProvider).value ?? const <CardioRecord>[])
        if (r.row.id != widget.id && (r.row.completionPct ?? 0) >= 50) r.row.startedAt,
    ];
    final streak = (rec.row.completionPct ?? 0) >= 50
        ? cardioStreakChange(otherStarts: others, sessionStart: rec.row.startedAt, now: ref.read(clockProvider)(), offset: ref.read(streakOffsetProvider).value)
        : (before: 0, after: 0);
    await minimum;
    if (!mounted) return;
    setState(() {
      _data = _AfterData(record: rec, outcome: outcome, samples: samples, zoneLow: zones.zone(z).low, zoneHigh: zones.zone(z).high, zoneLabel: zoneWord(z), streak: streak);
      _steps = [
        _Step.complete,
        _Step.rating,
        if (outcome.engineAfter != null) _Step.engine,
        if (rec.planned.isGoalEvent) _Step.goal,
        if (streak.after > streak.before) _Step.streak,
      ];
    });
  }

  void _next() {
    if (_i + 1 >= _steps.length) {
      context.go(Routes.home);
    } else {
      setState(() => _i++);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loading) {
      _loading = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
    final data = _data;
    if (data == null) return const CalculatingResults();
    final step = _steps[_i];
    return Scaffold(
      key: ValueKey('after-${step.name}'),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Align(alignment: Alignment.centerRight, child: TextButton(key: const ValueKey('after-skip'), onPressed: () => context.go(Routes.home), child: const Text('Skip'))),
            Expanded(
              child: switch (step) {
                _Step.complete => _CompleteStep(data: data, onDone: _next),
                _Step.rating => _RatingStep(data: data, onDone: _next),
                _Step.engine => _EngineStep(data: data, onDone: _next),
                _Step.goal => _GoalStep(data: data, onDone: _next),
                _Step.streak => _StreakStep(data: data, onDone: _next),
              },
            ),
          ]),
        ),
      ),
    );
  }
}

// ── Session complete ─────────────────────────────────────────────────────

class _CompleteStep extends StatefulWidget {
  const _CompleteStep({required this.data, required this.onDone});
  final _AfterData data;
  final VoidCallback onDone;

  @override
  State<_CompleteStep> createState() => _CompleteStepState();
}

class _CompleteStepState extends State<_CompleteStep> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600));
  var _started = false;
  var _buzzed = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// A phase of the show: 0 until [a], 1 from [b].
  double _p(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final still = reduceMotion(context);
    if (!_started) {
      _started = true;
      if (still) {
        _c.value = 1;
      } else {
        _c.forward();
      }
    }
    final d = widget.data;
    final row = d.record.row;
    final secs = (row.endedAt ?? row.startedAt).difference(row.startedAt).inSeconds;
    final pct = row.timeInZonePct ?? row.completionPct ?? 0;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value;
        if (!_buzzed && t >= 0.2 && !still) {
          _buzzed = true;
          HapticFeedback.mediumImpact();
        }
        final summary = still ? 1.0 : _p(t, 0.22, 0.36);
        final ring = _p(t, 0.3, 0.62);
        final graph = _p(t, 0.38, 0.88);
        final numbers = _p(t, 0.4, 0.8);
        final done = t >= 1;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 4),
          Center(child: SizedBox(width: 110, height: 110, child: CustomPaint(key: const ValueKey('complete-check'), painter: CheckRingPainter(still ? 1 : _p(t, 0, 0.2))))),
          const SizedBox(height: 8),
          Center(child: Text(d.record.planned.isGoalEvent ? 'Goal session complete' : 'Session complete', key: const ValueKey('complete-title'), style: AppType.titleL.copyWith(fontSize: 26))),
          Center(child: Text(sessionTitle(d.record.planned), style: const TextStyle(color: AppColors.textSecondary))),
          const SizedBox(height: 14),
          Expanded(
            child: Opacity(
              opacity: summary,
              child: Transform.translate(
                offset: Offset(0, 16 * (1 - summary)),
                child: ListView(physics: const ClampingScrollPhysics(), children: [
                  GameCard(
                    child: Row(children: [
                      SizedBox(
                        width: 120,
                        height: 120,
                        child: Stack(alignment: Alignment.center, children: [
                          CustomPaint(size: const Size(120, 120), painter: ZoneRingPainter(still ? 1 : ring, pct.toDouble())),
                          Text('${countUp(pct, still ? 1 : ring)}%', key: const ValueKey('complete-pct'), style: const TextStyle(fontFamily: 'Oxanium', fontWeight: FontWeight.w800, fontSize: 28)),
                        ]),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          row.timeInZonePct != null ? '${row.timeInZonePct!.round()}% in your ${d.zoneLabel} zone' : '${(row.completionPct ?? 0).round()}% of the session done',
                          key: const ValueKey('complete-ring-label'),
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                        ),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 10),
                  GameCard(
                    key: const ValueKey('complete-graph'),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('HEART RATE', style: AppType.label.copyWith(color: AppColors.textSecondary)),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 120,
                        child: d.samples.isEmpty
                            ? const Center(child: Text('No heart rate was recorded. Wear your Watch next time for this graph.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary, fontSize: 13)))
                            : CustomPaint(
                                size: const Size(double.infinity, 120),
                                painter: HrGraphPainter(samples: d.samples, start: row.startedAt, end: row.endedAt ?? row.startedAt, zoneLow: d.zoneLow, zoneHigh: d.zoneHigh, t: still ? 1 : graph),
                              ),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 10),
                  Row(children: [
                    _Num('Duration', '${countUp(secs ~/ 60, still ? 1 : numbers)} min', const ValueKey('complete-duration')),
                    _Num('Average', row.avgHr == null ? '–' : '${countUp(row.avgHr!, still ? 1 : numbers)} bpm', const ValueKey('complete-avg')),
                    _Num('XP', '+${countUp(d.outcome.xp, still ? 1 : numbers)}', const ValueKey('complete-xp')),
                  ]),
                  if (d.outcome.achievements.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final a in d.outcome.achievements) Chip(key: ValueKey('result-ach-${a.key}'), avatar: const Icon(Icons.military_tech_rounded, size: 18), label: Text(a.title)),
                      ]),
                    ),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (done)
            BigButton(key: const ValueKey('after-continue'), label: 'Continue', icon: Icons.arrow_forward_rounded, onPressed: widget.onDone)
          else
            const SizedBox(height: 60),
        ]);
      },
    );
  }
}

class _Num extends StatelessWidget {
  const _Num(this.label, this.value, this.k);
  final String label;
  final String value;
  final Key k;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          Text(value, key: k, style: const TextStyle(fontFamily: 'Oxanium', fontWeight: FontWeight.w800, fontSize: 20)),
          Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
        ]),
      );
}

// ── Rating ───────────────────────────────────────────────────────────────

class _RatingStep extends ConsumerStatefulWidget {
  const _RatingStep({required this.data, required this.onDone});
  final _AfterData data;
  final VoidCallback onDone;

  @override
  ConsumerState<_RatingStep> createState() => _RatingStepState();
}

class _RatingStepState extends ConsumerState<_RatingStep> {
  SessionRating? _rating;
  String? _msg;

  Future<void> _rate(SessionRating r) async {
    setState(() => _rating = r);
    await ref.read(cardioSessionRepositoryProvider).setRating(widget.data.record.row.id, r);
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final finished = ref.watch(finishedCardioProvider);
    final fresh = ref.watch(finishedCardioRecordsProvider).value?.where((x) => x.row.id == d.record.row.id).firstOrNull ?? d.record;
    final rated = _rating != null && fresh.rating == _rating;
    final decision = decideAfterSession(finished);
    if (rated && _msg == null) _msg = ref.read(cardioMessagesProvider).forResult(decision, fresh.row, fresh);
    return ListView(children: [
      const SizedBox(height: 12),
      Text('How did it feel?', key: const ValueKey('rating-title'), textAlign: TextAlign.center, style: AppType.titleL.copyWith(fontSize: 26)),
      const SizedBox(height: 4),
      const Text('This sets what comes next in your plan.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
      const SizedBox(height: 18),
      EmojiRating(selected: _rating, onSelect: _rate),
      const SizedBox(height: 18),
      if (rated)
        GameCard(
          key: const ValueKey('result-adaptation'),
          accent: AppColors.warning,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_msg ?? decision.reason, key: const ValueKey('result-message'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 6),
            if ((_msg ?? decision.reason) != decision.reason) Text(decision.reason, key: const ValueKey('result-reason'), style: const TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 6),
            Text('${decision.action.label}${decision.ladderDelta == 0 ? '' : decision.ladderDelta > 0 ? ' (+1 step)' : ' (−1 step)'}', key: const ValueKey('result-action'), style: const TextStyle(fontSize: 12, color: AppColors.textTertiary)),
          ]),
        )
      else
        const Text('Tap how it felt. Skip leaves your plan as it is.', key: ValueKey('rating-hint'), textAlign: TextAlign.center, style: TextStyle(color: AppColors.textTertiary, fontSize: 13)),
      const SizedBox(height: 18),
      if (rated) BigButton(key: const ValueKey('after-continue'), label: 'Continue', icon: Icons.arrow_forward_rounded, onPressed: widget.onDone),
    ]);
  }
}

// ── Engine ───────────────────────────────────────────────────────────────

class _EngineStep extends StatefulWidget {
  const _EngineStep({required this.data, required this.onDone});
  final _AfterData data;
  final VoidCallback onDone;

  @override
  State<_EngineStep> createState() => _EngineStepState();
}

class _EngineStepState extends State<_EngineStep> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));
  var _started = false;
  var _over = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _finished() async {
    final o = widget.data.outcome;
    if (o.rankUp != null && mounted) {
      final container = ProviderScope.containerOf(context);
      container.read(pendingEngineRankUpProvider.notifier).set(o.rankUp);
      await GoRouter.of(context).push(Routes.cardioRankUp);
    }
    if (mounted) setState(() => _over = true);
  }

  @override
  Widget build(BuildContext context) {
    final still = reduceMotion(context);
    final o = widget.data.outcome;
    final after = o.engineAfter!;
    final before = o.engineBefore ?? after;
    if (!_started) {
      _started = true;
      _c.addStatusListener((s) {
        if (s == AnimationStatus.completed) _finished();
      });
      if (still) {
        _c.value = 1;
        WidgetsBinding.instance.addPostFrameCallback((_) => _finished());
      } else {
        _c.forward();
      }
    }
    // The gauge fills from where it was to where it is; when nothing moved it fills from empty (your current heat).
    final moved = after.position > before.position + 1e-9;
    final sameLevel = before.ordinal == after.ordinal;
    final from = moved && sameLevel ? before.heat : 0.0;
    final gain = ((after.position - before.position) * 100).round().clamp(0, 300);
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final k = Curves.easeOutCubic.transform(_c.value);
        final heat = from + (after.heat - from) * k;
        return Column(children: [
          const Spacer(),
          Text('ENGINE', style: AppType.label.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 8),
          SizedBox(
            width: 260,
            height: 260,
            child: CustomPaint(key: const ValueKey('engine-step-orb'), painter: EngineOrbPainter(tier: after.tier, level: after.level, heat: heat, t: 0.25)),
          ),
          const SizedBox(height: 8),
          Text('${after.name} · ${heat.round()}° / 100°', key: const ValueKey('engine-step-label'), style: AppType.titleL),
          const SizedBox(height: 4),
          Text(
            moved ? '+$gain° from your recent work' : 'Your Engine holds steady. Easy sessions keep it growing.',
            key: const ValueKey('engine-step-gain'),
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          const Spacer(),
          if (_over) BigButton(key: const ValueKey('after-continue'), label: 'Continue', icon: Icons.arrow_forward_rounded, onPressed: widget.onDone) else const SizedBox(height: 60),
        ]);
      },
    );
  }
}

// ── Goal ─────────────────────────────────────────────────────────────────

class _GoalStep extends StatelessWidget {
  const _GoalStep({required this.data, required this.onDone});
  final _AfterData data;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final record = data.record;
    final goal = (record.planned.title ?? 'Goal event').replaceFirst('Goal event: your ', '');
    final secs = (record.row.endedAt ?? record.row.startedAt).difference(record.row.startedAt).inSeconds;
    final time = '${secs ~/ 3600 > 0 ? '${secs ~/ 3600}:' : ''}${((secs % 3600) ~/ 60).toString().padLeft(secs ~/ 3600 > 0 ? 2 : 1, '0')}:${(secs % 60).toString().padLeft(2, '0')}';
    return Column(children: [
      const Spacer(),
      GameCard(
        key: const ValueKey('goal-celebration'),
        accent: AppColors.warning,
        glow: true,
        child: Column(children: [
          const Icon(Icons.emoji_events_rounded, size: 64, color: AppColors.warning),
          const SizedBox(height: 8),
          Text('$goal complete', key: const ValueKey('goal-title'), textAlign: TextAlign.center, style: AppType.titleL.copyWith(fontSize: 30)),
          const SizedBox(height: 4),
          Text(time, key: const ValueKey('goal-time'), style: const TextStyle(fontFamily: 'Oxanium', fontSize: 44, fontWeight: FontWeight.w800)),
          if (record.row.avgHr != null) Text('Average heart rate ${record.row.avgHr!.round()} bpm', key: const ValueKey('goal-hr'), style: const TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 8),
          const Chip(key: ValueKey('goal-achievement'), avatar: Icon(Icons.military_tech_rounded, size: 18), label: Text('Goal completed')),
        ]),
      ),
      const Spacer(),
      BigButton(key: const ValueKey('after-continue'), label: 'Continue', icon: Icons.arrow_forward_rounded, onPressed: onDone),
    ]);
  }
}

// ── Streak ───────────────────────────────────────────────────────────────

class _StreakStep extends ConsumerStatefulWidget {
  const _StreakStep({required this.data, required this.onDone});
  final _AfterData data;
  final VoidCallback onDone;

  @override
  ConsumerState<_StreakStep> createState() => _StreakStepState();
}

class _StreakStepState extends ConsumerState<_StreakStep> with SingleTickerProviderStateMixin {
  static const _calendarShow = Duration(milliseconds: 1300);
  late final AnimationController _stamp = AnimationController(vsync: this, duration: _calendarShow);
  var _over = false;
  var _started = false;

  @override
  void dispose() {
    _stamp.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = reduceMotion(context);
    if (!_started) {
      _started = true;
      if (still) {
        _stamp.value = 1;
      } else {
        _stamp.forward();
      }
    }
    final today = dateOnly(ref.watch(clockProvider)());
    final marks = {...ref.watch(streakMarksProvider), today: StreakDayMark.workout};
    final s = widget.data.streak;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Spacer(),
      Text('STREAK', textAlign: TextAlign.center, style: AppType.displayL.copyWith(letterSpacing: 4, fontSize: 24)),
      const SizedBox(height: 14),
      StreakWeek(marks: marks, today: today, stamp: _stamp),
      const SizedBox(height: 8),
      FireStreak(from: s.before, to: s.after, height: 220, startDelay: still ? Duration.zero : _calendarShow, onDone: () => setState(() => _over = true)),
      const Spacer(),
      if (_over) BigButton(key: const ValueKey('after-continue'), label: 'Continue', icon: Icons.arrow_forward_rounded, onPressed: widget.onDone) else const SizedBox(height: 60),
    ]);
  }
}

