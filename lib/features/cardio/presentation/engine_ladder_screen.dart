import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/ui.dart' show Pressable;
import '../../../core/widgets/common.dart';
import '../../ranks/presentation/badge_viewer.dart';
import '../data/cardio_engine_providers.dart';
import '../data/cardio_providers.dart';
import '../data/cardio_snapshot.dart';
import '../domain/engine_rank.dart';
import '../domain/vo2_norms.dart';
import 'engine_orb.dart';

/// The Engine's ladder, built like the one of the lifts: every tier with its three levels, the VO2 max each one takes at your age, and where you are.
class EngineLadderScreen extends ConsumerWidget {
  const EngineLadderScreen({super.key, this.hero = ''});

  /// The orb that flies here from the screen before.
  final String hero;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rank = ref.watch(engineRankProvider), peak = ref.watch(enginePeakProvider), snap = ref.watch(cardioSnapshotProvider).value;
    final orb = EngineOrb(rank: rank ?? engineSteps.first, size: 96, gauge: false);
    void open(EngineRank step) => _open(context, step, rank, snap);
    return Scaffold(
      appBar: AppBar(title: const Text('The Engine ladder')),
      body: ListView(
        key: const ValueKey('engine-ladder-list'),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Row(children: [
            Pressable(
              semanticLabel: 'Open your Engine large',
              onTap: rank == null ? null : () => open(rank),
              child: Opacity(opacity: rank == null ? 0.4 : 1, child: hero.isEmpty ? orb : Hero(tag: hero, child: orb)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                'Seven tiers, Spark to Supernova, three levels each; Supernova has only one. Your VO2 max against others of your age and sex decides. Tap one to see it large.',
                style: AppType.bodyS.copyWith(color: AppColors.textSecondary),
              ),
            ),
          ]),
          if (snap != null && (snap.age == null || snap.sex == null))
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text('Add your age and sex in Settings → Cardio to see the VO2 max each step takes.', key: const ValueKey('engine-ladder-needs'), style: AppType.bodyS.copyWith(color: AppColors.ink(AppColors.warning, on: AppColors.background))),
            ),
          const SizedBox(height: 14),
          for (final t in EngineTier.values.reversed) ...[
            _TierCard(tier: t, rank: rank, snap: snap, onOpen: open),
            const SizedBox(height: 10),
          ],
          const SectionLabel('Where you sit'),
          if (rank == null)
            Text('Your Engine needs a VO2 max reading, your age and your sex.', style: AppType.bodyS.copyWith(color: AppColors.textSecondary))
          else ...[
            _OnLadder(label: 'Now', rank: rank),
            if (peak != null) _OnLadder(label: 'Your best', rank: peak),
          ],
        ],
      ),
    );
  }

  void _open(BuildContext context, EngineRank at, EngineRank? rank, CardioSnapshot? snap) => showLadderViewer(
        context,
        at: at.tier.index * 3 + (at.level ?? 1) - 1,
        steps: [
          for (final (i, s) in engineSteps.indexed)
            LadderStep(
              label: s.name,
              color: AppColors.ink(engineColor(s.tier), on: AppColors.background),
              // The higher the step, the larger its star.
              art: (room) => EngineOrb(rank: s, gauge: false, size: (room.maxHeight * 0.58).clamp(140.0, room.maxWidth - 48) * (0.8 + 0.2 * i / (engineSteps.length - 1))),
              here: rank?.name == s.name,
              state: rank == null
                  ? null
                  : rank.name == s.name
                      ? 'You are here · ${rank.heat.round()}°'
                      : rank.position >= s.position
                          ? 'Already passed'
                          : 'Still ahead of you',
              asks: [
                if (_vo2(s, snap) case final v?) ('VO2 max', v),
                if (s.position > 0) ('are behind you there', _ahead(s)),
              ],
            ),
        ],
      );
}

/// The VO2 max [step] takes at this age and sex; null when they are not known. Rounded up, so reaching the number is reaching the step.
String? _vo2(EngineRank step, CardioSnapshot? snap) {
  final age = snap?.age, sex = snap?.sex;
  if (age == null || sex == null) return null;
  if (step.position == 0) return 'Any';
  return ((vo2AtPercentile(percentile: enginePercentileFrom(step), age: age, sex: sex) * 10 - 1e-6).ceil() / 10).toStringAsFixed(1);
}

/// How many of the same age and sex have a lower VO2 max.
String _ahead(EngineRank step) => step.position == 0 ? '–' : '${enginePercentileFrom(step).round()}%';

class _TierCard extends StatelessWidget {
  const _TierCard({required this.tier, required this.rank, required this.snap, required this.onOpen});
  final EngineTier tier;
  final EngineRank? rank;
  final CardioSnapshot? snap;
  final void Function(EngineRank step) onOpen;

  @override
  Widget build(BuildContext context) {
    final here = rank?.tier == tier, apex = tier == EngineTier.supernova, color = AppColors.ink(engineColor(tier));
    final steps = [for (final s in engineSteps) if (s.tier == tier) s];
    final known = _vo2(steps.first, snap) != null;
    TableRow row(String name, String Function(EngineRank) value, {bool head = false}) => TableRow(children: [
          Padding(padding: EdgeInsets.symmetric(vertical: head ? 0 : 6), child: Text(name, style: AppType.bodyS)),
          for (final s in steps)
            _cell(value(s), color, head: head, mine: !head && rank?.name == s.name),
        ]);
    return GameCard(
      key: ValueKey('engine-tier-${tier.name}'),
      accent: here ? engineColor(tier) : null,
      glow: here,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(tier.label.toUpperCase(), style: AppType.title.copyWith(color: color)),
          const SizedBox(width: 10),
          Expanded(
            child: !here
                ? const SizedBox()
                : Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Container(
                        key: const ValueKey('engine-you-are-here'),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: engineColor(tier), borderRadius: BorderRadius.circular(Radii.chip)),
                        child: Text('YOU ARE HERE · ${rank!.name} · ${rank!.heat.round()}°', style: AppType.label.copyWith(fontSize: 11, color: AppColors.onPrimary)),
                      ),
                    ),
                  ),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          for (final s in steps)
            Expanded(
              child: Pressable(
                key: ValueKey('engine-step-${s.ordinal}'),
                semanticLabel: '${s.name}, open it large',
                onTap: () => onOpen(s),
                child: Column(children: [
                  // Larger with every tier.
                  EngineOrb(rank: s, size: apex ? 150 : 82 + 4.0 * tier.index, gauge: false, animate: false),
                  const SizedBox(height: 4),
                  if (!apex) Text(s.name, style: AppType.caption.copyWith(fontWeight: FontWeight.w700, color: rank?.name == s.name ? color : AppColors.textSecondary)),
                ]),
              ),
            ),
        ]),
        const SizedBox(height: 14),
        Text(known ? 'At your age and sex (VO2 max in ml/kg/min)' : 'Of people your age and sex', style: AppType.bodyS.copyWith(color: AppColors.textSecondary)),
        const SizedBox(height: 8),
        Table(
          columnWidths: {0: const FlexColumnWidth(1.2), for (var c = 1; c <= steps.length; c++) c: const FlexColumnWidth(1)},
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: [
            if (!apex) row('', (s) => s.levelLabel, head: true),
            if (known) row('VO2 max', (s) => _vo2(s, snap)!),
            row('Ahead of', _ahead),
          ],
        ),
        if (here && snap?.vo2Max != null) ...[
          const SizedBox(height: 6),
          Text('You: ${snap!.vo2Max!.toStringAsFixed(1)}', style: AppType.bodyS.copyWith(color: AppColors.textSecondary, fontFeatures: AppType.tabular)),
        ],
      ]),
    );
  }

  /// The level I am in is lit.
  Widget _cell(String text, Color color, {required bool head, required bool mine}) => head
      ? Text(text, textAlign: TextAlign.center, style: AppType.label.copyWith(fontSize: 11, color: AppColors.textSecondary))
      : Container(
          margin: const EdgeInsets.all(2),
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: mine ? color.withValues(alpha: 0.25) : null,
            border: mine ? Border.all(color: color, width: 1.5) : null,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(text, textAlign: TextAlign.center, style: AppType.bodyS.copyWith(fontFeatures: AppType.tabular, fontWeight: mine ? FontWeight.w800 : null)),
        );
}

class _OnLadder extends StatelessWidget {
  const _OnLadder({required this.label, required this.rank});
  final String label;
  final EngineRank rank;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          SizedBox(width: 84, child: Text(label, style: AppType.body)),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) => SizedBox(
                height: 18,
                child: Stack(clipBehavior: Clip.none, children: [
                  Row(children: [
                    for (final t in EngineTier.values) Expanded(child: Container(height: 8, margin: const EdgeInsets.only(top: 5, right: 1), color: engineColor(t).withValues(alpha: 0.45))),
                  ]),
                  Positioned(
                    left: (rank.position / 21).clamp(0.0, 1.0) * c.maxWidth - 6,
                    top: 1,
                    child: Container(
                      width: 12,
                      height: 16,
                      decoration: BoxDecoration(color: engineColor(rank.tier), borderRadius: BorderRadius.circular(4), border: Border.all(color: Colors.white, width: 2)),
                    ),
                  ),
                ]),
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(width: 92, child: Text(rank.name, textAlign: TextAlign.right, style: AppType.bodyS.copyWith(color: AppColors.ink(engineColor(rank.tier), on: AppColors.background), fontWeight: FontWeight.w800))),
        ]),
      );
}
