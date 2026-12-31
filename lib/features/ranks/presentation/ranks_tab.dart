import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/domain/muscles.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/game_ui.dart';
import '../../../router.dart';
import '../../coach/domain/suggestion_engine.dart' show formatKg;
import 'anatomy_graph.dart';
import '../domain/rank_history.dart';
import '../domain/rank_progress.dart';
import '../domain/ranks.dart';
import 'balance_chart.dart';
import 'muscle_sheet.dart';
import 'progress_screen.dart' show BodyweightCard;
import 'rank_badge.dart';
import 'rank_evolution.dart';
import 'rank_target_line.dart';
import 'rank_toggle.dart';
import 'region_rows.dart';

/// Progress → Ranks, in the order of the questions people have: where am I and how did I get here, what is the next rank-up, what holds
/// me back, and then every lift.
class RanksTab extends ConsumerStatefulWidget {
  const RanksTab({super.key});

  @override
  ConsumerState<RanksTab> createState() => _RanksTabState();
}

class _RanksTabState extends ConsumerState<RanksTab> {
  final ValueNotifier<BodyRegion?> _region = ValueNotifier(null);

  /// Choosing which lifts count: the switches replace the trend lines, and the lifts that don't count are listed.
  bool _choosing = false;

  @override
  void dispose() {
    _region.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bw = ref.watch(latestBodyWeightProvider);
    // Off exercises you have logged (everything not in a routine is off by default, so the whole library isn't listed).
    final logged = ref.watch(historyProvider).value?.exerciseIds ?? const <String>{};
    final hidden = {
      for (final id in ref.watch(rankExclusionsProvider).value ?? const <String>{})
        if (logged.contains(id)) id,
    };
    final catalog = ref.watch(catalogProvider).value ?? const {};
    final evolution = ref.watch(rankEvolutionProvider).value ?? const <RankPoint>[];
    final now = ref.watch(clockProvider)();
    final past = rankDaysAgo(evolution, now);
    return AsyncBody(
      value: ref.watch(ranksProvider),
      builder: (summary) {
        final lifts = [...summary.exercises]..sort((a, b) => b.score.value.compareTo(a.score.value));
        final next = closestRankUps(lifts);
        final balance = balanceText(summary);
        void open(Muscle m) => showMuscleSheet(context, group: m, mode: BodyGraphMode.ranks, summary: summary, volume: null);
        void choose(bool on) => setState(() => _choosing = on);
        return PresenceBuilder<ExerciseRank>(
          items: lifts,
          idOf: (r) => r.exerciseId,
          builder: (context, counted) => PresenceBuilder<ExerciseRank>(
            items: _choosing ? summary.hidden : const [],
            idOf: (r) => r.exerciseId,
            builder: (context, off) => ListView(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 24 + MediaQuery.paddingOf(context).bottom),
              children: [
                Reveal(child: bw.hasValue && bw.value == null ? const Padding(padding: EdgeInsets.only(bottom: 12), child: BodyweightCard()) : null),
                // Kept while the page is scrolled away: the chosen region and range are still there on the way back.
                KeptPage(child: RankEvolutionCard(summary: summary)),
                if (next.isNotEmpty) ...[
                  const SectionLabel('Closest rank-ups'),
                  GameCard(
                    key: const ValueKey('next-rank-ups'),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    child: SmoothColumn(children: [
                      for (final (i, n) in next.indexed)
                        Column(key: ValueKey('next-${n.rank.exerciseId}'), children: [
                          if (i > 0) Divider(height: 1, thickness: 1, color: AppColors.outline),
                          _NextRow(next: n),
                        ]),
                    ]),
                  ),
                ],
                const SectionLabel('Balance'),
                GameCard(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
                  child: Column(children: [
                    if (summary.overall != null) ...[
                      BalanceChart(summary: summary, past: past, onRegion: (r) => _region.value = _region.value == r ? null : r),
                      const SizedBox(height: 10),
                      if (past != null) BalanceLegend(color: tierColor(summary.overall!.tier)),
                      const SizedBox(height: 10),
                      if (balance != null)
                        Text(balance, key: const ValueKey('balance-text'), textAlign: TextAlign.center, style: AppType.bodyS.copyWith(color: AppColors.textSecondary, height: 1.35)),
                      const SizedBox(height: 10),
                      Divider(height: 1, thickness: 1, color: AppColors.outline),
                    ],
                    RegionRows(summary: summary, onMuscle: open, past: past, open: _region),
                  ]),
                ),
                SectionLabel(
                  'Lifts · best set, last 90 days',
                  padding: const EdgeInsets.fromLTRB(4, 14, 0, 2),
                  trailing: lifts.isEmpty && hidden.isEmpty
                      ? null
                      : TextButton(key: const ValueKey('choose-lifts'), onPressed: () => choose(!_choosing), child: Text(_choosing ? 'Done' : 'What counts')),
                ),
                Reveal(
                  child: !_choosing
                      ? null
                      : Padding(
                          padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                          child: Text('Switch off a lift to leave it out of your ranks. Its records stay.', style: AppType.bodyS.copyWith(color: AppColors.textSecondary)),
                        ),
                ),
                if (lifts.isEmpty)
                  GameCard(child: Text('No ranked exercises yet. Every exercise in your routines and Liftoff history has a standard.', style: AppType.bodyS.copyWith(color: AppColors.textSecondary))),
                for (final (i, p) in counted.indexed) ...[
                  if (i == 0 || counted[i - 1].item.score.tier != p.item.score.tier) _TierHeader(tier: p.item.score.tier, count: lifts.where((l) => l.score.tier == p.item.score.tier).length),
                  PresenceItem(
                    key: ValueKey('lift-${p.item.exerciseId}'),
                    presence: p,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _LiftRow(rank: p.item, choosing: _choosing, trend: weeklyScores(evolution, p.item.exerciseId, now), before: past?.exercises[p.item.exerciseId]),
                    ),
                  ),
                ],
                Reveal(
                  child: _choosing || hidden.isEmpty
                      ? null
                      : Center(
                          child: TextButton(
                            key: const ValueKey('show-hidden-lifts'),
                            onPressed: () => choose(true),
                            child: Text('${hidden.length} lift${hidden.length == 1 ? '' : 's'} not counted · Show'),
                          ),
                        ),
                ),
                Reveal(child: hidden.isEmpty || !_choosing ? null : SectionLabel('Hidden from ranks (${hidden.length})')),
                for (final p in off)
                  PresenceItem(key: ValueKey('off-${p.item.exerciseId}'), presence: p, child: Padding(padding: const EdgeInsets.only(bottom: 8), child: _LiftRow(rank: p.item, counted: false, choosing: true))),
                if (_choosing)
                  // Hidden exercises with nothing logged in the last 90 days.
                  for (final id in hidden)
                    if (!summary.hidden.any((r) => r.exerciseId == id))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: AppCard(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: ListTile(title: Text(catalog[id]?.name ?? id), subtitle: const Text('Records kept · not counted'), trailing: RankToggle(exerciseId: id)),
                        ),
                      ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// "CHAMPION · 8": the lifts below are all in this tier.
class _TierHeader extends StatelessWidget {
  const _TierHeader({required this.tier, required this.count});
  final Tier tier;
  final int count;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
        child: Row(children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(gradient: tierGradient(tier), borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 8),
          Text(tier.label, style: AppType.bodyS.copyWith(fontFamily: AppType.display, fontWeight: FontWeight.w700, color: tierColor(tier))),
          const SizedBox(width: 6),
          Text('$count', style: AppType.bodyS.copyWith(color: AppColors.textTertiary)),
        ]),
      );
}

/// A lift about to rank up: the badge it has, the one it is after, and the set that gets it there.
class _NextRow extends ConsumerWidget {
  const _NextRow({required this.next});
  final NextRankUp next;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = next.rank;
    final color = tierColor(r.score.tier), to = tierColor(next.next.tier);
    final line = rankTargetLineFor(
      ref,
      exerciseId: r.exerciseId,
      standard: r.standard,
      bodyweight: ref.watch(currentBodyweightProvider),
      targetE1rm: next.targetE1rm,
      nextLabel: next.nextLabel,
    );
    // "6 × 72.5 kg → Gold 2": the set is what to do, the rank is said by the badge.
    final set = line != null && line.contains(' → ') ? line.split(' → ').first : null;
    return InkWell(
      onTap: () => context.push(Routes.exercise(r.exerciseId)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(children: [
          RankBadge(score: r.score, size: BadgeSize.small, width: 36, animate: false),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.title.copyWith(fontSize: 16)),
              const SizedBox(height: 3),
              Text.rich(
                TextSpan(children: [
                  if (set != null) ...[
                    TextSpan(text: set, style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                    const TextSpan(text: ' gets you '),
                  ] else
                    TextSpan(text: '+${formatKg(double.parse(next.kg.toStringAsFixed(1)))} kg e1RM to '),
                  TextSpan(text: next.nextLabel, style: TextStyle(fontWeight: FontWeight.w700, color: to)),
                ]),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppType.bodyS.copyWith(color: AppColors.textSecondary, fontFeatures: AppType.tabular),
              ),
              const SizedBox(height: 7),
              RrBar(progress: r.score.divisionProgress, color: color, tier: r.score.tier, height: 6),
            ]),
          ),
          const SizedBox(width: 12),
          RankBadge(score: next.next, size: BadgeSize.small, width: 36, animate: false),
        ]),
      ),
    );
  }
}

/// One lift: badge, rank, the set it comes from, and its last twelve weeks (or, while choosing, its switch).
class _LiftRow extends StatelessWidget {
  const _LiftRow({required this.rank, required this.choosing, this.counted = true, this.trend = const [], this.before});
  final ExerciseRank rank;
  final bool counted, choosing;
  final List<double> trend;
  final RankScore? before;

  @override
  Widget build(BuildContext context) {
    final r = rank, color = tierColor(rank.score.tier);
    return AnimatedOpacity(
      duration: motion(context, Motion.quick),
      key: ValueKey('lift-rank-${r.exerciseId}'),
      opacity: counted ? 1 : 0.55,
      child: GameCard(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        onTap: () => context.push(Routes.exercise(r.exerciseId)),
        child: Row(children: [
          RankBadge(score: r.score, size: BadgeSize.small, width: 40, animate: false),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.title.copyWith(fontSize: 16)),
              const SizedBox(height: 2),
              Text(r.score.labelWithRr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyS.copyWith(fontFamily: AppType.display, fontWeight: FontWeight.w700, color: color)),
              const SizedBox(height: 2),
              Text(liftLine(r).split(' · ').first, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.caption.copyWith(fontSize: 13, color: AppColors.textSecondary, fontFeatures: AppType.tabular)),
            ]),
          ),
          const SizedBox(width: 10),
          Swap(
            id: choosing,
            alignment: Alignment.centerRight,
            child: choosing
                ? RankToggle(exerciseId: r.exerciseId)
                : Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
                    if (trend.length >= 2)
                      SizedBox(width: 72, height: 30, child: DrawIn(builder: (_, t) => CustomPaint(painter: SparklinePainter([for (final v in trend) v + 0.01], color: color, progress: t)))),
                    const SizedBox(height: 4),
                    if (before != null)
                      RrChange(r.score.value - before!.value)
                    else
                      Text('New', style: AppType.caption.copyWith(fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                  ]),
          ),
        ]),
      ),
    );
  }
}
