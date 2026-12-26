import '../../../core/domain/units.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/domain/muscles.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../domain/ranks.dart';
import 'rank_badge.dart';

/// Every tier of the ladder with its badges (all divisions), what each one asks for at your bodyweight, where you
/// sit now, and where each muscle sits.
class LadderScreen extends ConsumerStatefulWidget {
  const LadderScreen({super.key});

  /// The reference lifts the requirements are quoted for.
  static const referenceStandards = ['bench_press', 'back_squat', 'deadlift'];

  @override
  ConsumerState<LadderScreen> createState() => _LadderScreenState();
}

class _LadderScreenState extends ConsumerState<LadderScreen> {
  String? _lift;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final summary = ref.watch(ranksProvider).value;
    final standards = ref.watch(standardsProvider).value ?? const <StrengthStandard>[];
    final bw = ref.watch(latestBodyWeightProvider).value?.kg ?? 0;
    final overall = summary?.overall;
    final lifts = [
      for (final id in LadderScreen.referenceStandards)
        if (standards.any((s) => s.id == id)) standards.firstWhere((s) => s.id == id),
    ];
    final lift = lifts.where((s) => s.id == _lift).firstOrNull ?? lifts.firstOrNull;
    final mine = lift == null ? null : _best(lift, summary?.exercises ?? const []);
    final here = lift == null || mine == null || bw <= 0 ? null : lift.scoreForRatio(mine / lift.normalizer(bw));
    return Scaffold(
      appBar: AppBar(title: const Text('The ladder')),
      body: ListView(
        key: const ValueKey('ladder-list'),
        padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
        children: [
          Row(children: [
            // Progress's badge lands here.
            Hero(tag: rankLadderHero, flightShuttleBuilder: rankBadgeFlight, child: RankBadge(score: overall, size: BadgeSize.medium, width: 84)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(overall?.label ?? 'Unranked', key: const ValueKey('ladder-you-are-here'), style: AppType.displayL.copyWith(color: overall == null ? t.textSecondary : t.text)),
                const SizedBox(height: 4),
                Text('Your best lifts of the last 90 days, next to your bodyweight.', style: AppType.bodyS.copyWith(color: t.textSecondary)),
              ]),
            ),
          ]),
          const SizedBox(height: 20),
          if (bw <= 0)
            Text('Add your bodyweight to see what each rank takes.', style: AppType.body.copyWith(color: t.textSecondary))
          else if (lift != null) ...[
            SSegmented<String>(
              segments: [for (final s in lifts) SSegment(s.id, s.name, key: ValueKey('ladder-lift-${s.id}'))],
              selected: lift.id,
              onChanged: (id) => setState(() => _lift = id),
            ),
            const SizedBox(height: 14),
            Text(
              'What each rank takes at ${formatKg(bw)} $unitLabel, lifted once.${mine == null ? '' : ' Yours: ${formatKg(mine.roundToDouble())} $unitLabel.'}',
              style: AppType.bodyS.copyWith(color: t.textSecondary),
            ),
            const SizedBox(height: 4),
          ],
          for (final tier in Tier.values.reversed) _Rung(tier: tier, standard: bw <= 0 ? null : lift, bodyweight: bw, here: here),
          const SectionLabel('Your muscles'),
          if (summary == null || summary.muscles.isEmpty)
            Text('No muscle is ranked yet.', style: AppType.body.copyWith(color: t.textSecondary))
          else
            for (final m in ([...summary.muscles.values]..sort((a, b) => b.score.value.compareTo(a.score.value))))
              _MuscleOnLadder(key: ValueKey('ladder-muscle-${m.muscle.name}'), muscle: m.muscle, score: m.score),
        ],
      ),
    );
  }

  /// My best one-rep max on a standard's lifts, null when there is none.
  double? _best(StrengthStandard s, List<ExerciseRank> exercises) {
    final mine = [for (final e in exercises) if (e.standard.id == s.id) e.bestE1rm];
    return mine.isEmpty ? null : mine.reduce((a, b) => a > b ? a : b);
  }
}

/// One tier of the ladder: its emblem, and what each of its three steps takes on the chosen lift. The step you stand on is lit.
class _Rung extends StatelessWidget {
  const _Rung({required this.tier, required this.standard, required this.bodyweight, required this.here});
  final Tier tier;
  final StrengthStandard? standard;
  final double bodyweight;
  final RankScore? here;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final color = tierColor(tier);
    final mine = here?.tier == tier;
    final starts = tier.isApex ? [RankScore.apexPoints] : [for (var d = 0; d < 3; d++) tier.index * 3.0 + d];
    final s = standard;
    return AnimatedDecoration(
      key: ValueKey('ladder-tier-${tier.name}'),
      duration: motion(context, Motion.medium),
      decoration: BoxDecoration(
        color: color.withValues(alpha: mine ? 0.10 : 0),
        borderRadius: BorderRadius.circular(mine ? 16 : 0),
        border: Border(bottom: BorderSide(color: t.hairline.withValues(alpha: mine ? 0 : t.hairline.a), width: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          SizedBox(width: 60, child: Center(child: RankBadge(score: RankScore(starts.last), size: BadgeSize.small, width: 46, animate: false))),
          const SizedBox(width: 8),
          SizedBox(width: 86, child: Text(tier.label, style: AppType.title.copyWith(color: t.text))),
          if (s != null)
            for (final p in starts)
              Expanded(
                child: _Step(
                  key: ValueKey('ladder-step-${tier.name}-${p.round()}'),
                  value: '${(s.ratioForPoints(p) * s.normalizer(bodyweight) / (Units.lb ? Units.kgPerLb : 1)).round()}',
                  color: color,
                  mine: mine && (tier.isApex || (here!.value + 1e-9 >= p && here!.value < p + 1)),
                ),
              ),
          const SizedBox(width: 8),
        ]),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({super.key, required this.value, required this.color, required this.mine});
  final String value;
  final Color color;
  final bool mine;

  @override
  Widget build(BuildContext context) => Semantics(
        label: mine ? 'You are here' : null,
        child: Center(
          child: Container(
            constraints: const BoxConstraints(minWidth: 48),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
            decoration: BoxDecoration(color: mine ? color : null, borderRadius: BorderRadius.circular(8)),
            child: RollingText(value, align: TextAlign.center, style: AppType.number.copyWith(fontSize: 20, color: mine ? AppColors.black : context.tokens.textSecondary)),
          ),
        ),
      );
}

class _MuscleOnLadder extends StatelessWidget {
  const _MuscleOnLadder({super.key, required this.muscle, required this.score});
  final Muscle muscle;
  final RankScore score;

  @override
  Widget build(BuildContext context) {
    const top = RankScore.apexPoints + 2;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        SizedBox(width: 110, child: Text(muscle.label, style: AppType.body)),
        Expanded(
          child: LayoutBuilder(builder: (context, c) {
            final w = c.maxWidth;
            return SizedBox(
              height: 18,
              child: Stack(clipBehavior: Clip.none, children: [
                Row(children: [
                  for (final t in Tier.values)
                    Expanded(
                      flex: t == Tier.immortal ? 2 : 3,
                      child: Container(height: 8, margin: const EdgeInsets.only(top: 5, right: 1), color: tierColor(t).withValues(alpha: 0.45)),
                    ),
                ]),
                Positioned(
                  left: (score.value / top).clamp(0.0, 1.0) * w - 6,
                  top: 1,
                  child: Container(
                    width: 12,
                    height: 16,
                    decoration: BoxDecoration(color: tierColor(score.tier), borderRadius: BorderRadius.circular(4), border: Border.all(color: AppColors.textPrimary, width: 2)),
                  ),
                ),
              ]),
            );
          }),
        ),
        const SizedBox(width: 10),
        SizedBox(width: 92, child: Text(score.label, textAlign: TextAlign.right, style: AppType.bodyS.copyWith(color: tierColor(score.tier), fontWeight: FontWeight.w800))),
      ]),
    );
  }
}
