import '../../../core/domain/units.dart';
import 'package:flutter/material.dart';
import '../../../core/ui/ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/domain/gym.dart';
import '../../../core/domain/muscles.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../coach/domain/suggestion_engine.dart';
import '../../history/presentation/exercise_history_screen.dart';
import '../../ranks/data/rank_exclusions.dart';
import '../../ranks/domain/bodyweight_what_if.dart';
import '../../ranks/domain/ranks.dart';
import '../../ranks/presentation/anatomy_graph.dart';
import '../../ranks/presentation/muscle_sheet.dart';
import '../../ranks/presentation/rank_badge.dart';
import '../../ranks/presentation/rank_target_line.dart';
import '../../tutorials/presentation/exercise_demo.dart';
import '../../tutorials/three/lifts.dart';
import '../domain/exercise_info.dart';
import '../domain/v2/library_meta.dart';
import '../domain/load_kinds.dart';
import '../domain/log_guide.dart';

/// The tabs of the exercise page.
enum ExerciseTab { about, rank, stats, history }

class ExerciseDetailScreen extends ConsumerWidget {
  const ExerciseDetailScreen({super.key, required this.exerciseId, this.initialTab = ExerciseTab.about});

  final String exerciseId;
  final ExerciseTab initialTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(catalogProvider);
    return AsyncBody<Map<String, ExerciseInfo>>(
      value: catalog,
      loading: const Scaffold(body: Center(child: CircularProgressIndicator())),
      builder: (all) {
        final info = all[exerciseId];
        if (info == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              icon: Icons.help_outline_rounded,
              title: 'Exercise not found',
              message: 'It may have been deleted.',
            ),
          );
        }
        return _DetailView(info: info, initialTab: initialTab);
      },
    );
  }
}


class _DetailView extends ConsumerStatefulWidget {
  const _DetailView({required this.info, required this.initialTab});
  final ExerciseInfo info;
  final ExerciseTab initialTab;

  @override
  ConsumerState<_DetailView> createState() => _DetailViewState();
}

class _DetailViewState extends ConsumerState<_DetailView> {
  ExerciseInfo get info => widget.info;

  Future<void> _delete(BuildContext context) async {
    final ok = await confirm(
      context,
      title: 'Delete exercise?',
      message: 'Delete "${info.name}"? This cannot be undone.',
      action: 'Delete',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    final deleted = await ref.read(exerciseRepositoryProvider).deleteCustomIfUnused(info.id);
    if (!context.mounted) return;
    if (deleted) {
      context.pop();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This exercise is used in a routine or a logged session, so it can’t be deleted.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final freeze = ref.watch(activeFreezesProvider)[info.id];
    final now = ref.watch(clockProvider)();
    return DefaultTabController(
      length: ExerciseTab.values.length,
      initialIndex: widget.initialTab.index,
      child: Scaffold(
        appBar: AppBar(
          actions: [
            IconButton(
              iconSize: 28,
              tooltip: info.isFavorite ? 'Remove favorite' : 'Add favorite',
              onPressed: () => ref.read(exerciseRepositoryProvider).setFavorite(info.id, !info.isFavorite),
              // The star bumps as it turns on or off.
              icon: Bump(trigger: info.isFavorite, scale: 1.35, child: Icon(info.isFavorite ? Icons.star_rounded : Icons.star_border_rounded, color: info.isFavorite ? AppColors.warning : null)),
            ),
            if (info.isCustom) ...[
              IconButton(tooltip: 'Edit', onPressed: () => context.push(Routes.editExercise(info.id)), icon: const Icon(Icons.edit_rounded)),
              IconButton(tooltip: 'Delete', onPressed: () => _delete(context), icon: const Icon(Icons.delete_outline_rounded)),
            ],
          ],
        ),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Align(alignment: Alignment.centerLeft, child: Text(info.name, key: const ValueKey('exercise-title'), style: Theme.of(context).textTheme.headlineSmall)),
          ),
          Reveal(child: freeze == null ? null :
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: AppCard(
                borderColor: AppColors.danger,
                child: Row(children: [
                  Icon(Icons.lock_rounded, color: AppColors.danger, size: 30),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        'Weight on hold, ${FreezeState(until: freeze.until, baseWeight: freeze.baseWeight).daysLeft(now)} more days',
                        style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.danger),
                      ),
                      const SizedBox(height: 4),
                      Text(freeze.reason, style: TextStyle(color: AppColors.textSecondary)),
                    ]),
                  ),
                ]),
              ),
            )),
          const TabBar(padding: EdgeInsets.symmetric(horizontal: 12), indicatorPadding: EdgeInsets.symmetric(horizontal: 2, vertical: 6), tabs: [
            Tab(key: ValueKey('tab-about'), text: 'About'),
            Tab(key: ValueKey('tab-rank'), text: 'Rank'),
            Tab(key: ValueKey('tab-stats'), text: 'Stats'),
            Tab(key: ValueKey('tab-history'), text: 'History'),
          ]),
          Expanded(
            child: TabBarView(children: [
              _AboutTab(info: info),
              _RankTab(info: info),
              ExerciseStatsTab(exerciseId: info.id),
              ExerciseSessionsTab(exerciseId: info.id),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// About
// ---------------------------------------------------------------------------

class _AboutTab extends ConsumerWidget {
  const _AboutTab({required this.info});
  final ExerciseInfo info;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final primary = info.targets.primary.toList()..sort((a, b) => info.targets.weightFor(b).compareTo(info.targets.weightFor(a)));
    final secondary = info.targets.secondary.toList()..sort((a, b) => info.targets.weightFor(b).compareTo(info.targets.weightFor(a)));
    final equipment = equipmentTiles(info);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
      children: [
        // 1 · The demo. The library's thumbnail grows into it (the flight shows the thumbnail, not the animated GIF).
        Hero(
          tag: 'ex-hero-${info.id}',
          flightShuttleBuilder: (_, _, direction, fromContext, toContext) {
            final thumb = (direction == HeroFlightDirection.push ? fromContext : toContext).widget as Hero;
            return thumb.child;
          },
          child: KeyedSubtree(key: const ValueKey('exercise-hero'), child: ExerciseDemo(exerciseId: info.id, targets: info.targets)),
        ),
        const SizedBox(height: 12),
        // 2 · What it trains and what you need, in three lines. A muscle opens its own sheet.
        Rows(children: [
          if (primary.isNotEmpty) _Line(label: 'Works', child: _MuscleChips(muscles: primary, color: ExerciseBodyFigures.primaryColor)),
          if (secondary.isNotEmpty) _Line(label: 'Helps', child: _MuscleChips(muscles: secondary, color: ExerciseBodyFigures.secondaryColor)),
          _Line(
            label: 'You need',
            child: Wrap(spacing: 16, runSpacing: 8, children: [
              for (final t in equipment)
                Row(key: ValueKey('equipment-${t.label}'), mainAxisSize: MainAxisSize.min, children: [
                  Icon(t.icon, size: 20, color: AppColors.textSecondary),
                  const SizedBox(width: 8),
                  Text(t.label, style: AppType.body.copyWith(color: AppColors.textPrimary)),
                ]),
            ]),
          ),
        ]),
        // 3 · How to do it
        const SectionHeader('How to do it'),
        _Steps(info: info),
        PlainRow(
          key: const ValueKey('how-to-log'),
          onTap: () => _openLogGuide(context, ref),
          leading: Icon(Icons.edit_note_rounded, color: AppColors.textSecondary),
          leadingWidth: 44,
          title: 'Which weight to write down',
          detail: 'With the bar or without, one side or both',
        ),
        // The whole body, where the demo is an animation (without one, the demo is that body already).
        if (demoSourceFor(info.id).item != null) ...[
          const SectionHeader('Muscles worked'),
          ExerciseBodyFigures(targets: info.targets),
        ],
      ],
    );
  }

  Future<void> _openLogGuide(BuildContext context, WidgetRef ref) {
    final gym = ref.read(gymEquipmentProvider).value ?? GymEquipment.defaults;
    final guide = logGuideFor(
      name: info.name,
      equipment: info.equipment,
      assisted: isAssisted(info.id),
      override: gym.typeOverrides[info.id] ?? LibraryMeta.of(info.id)?.load,
      barWeight: gym.barWeight,
      bodyweightLoaded: extraBodyweightExerciseIds.contains(info.id),
    );
    return showAppSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(info.name, style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 14),
            Text(guide.headline, key: const ValueKey('log-guide-headline'), style: AppType.title.copyWith(color: AppColors.primary)),
            const SizedBox(height: 8),
            Text(guide.detail, key: const ValueKey('log-guide-detail'), style: const TextStyle(fontSize: 15, height: 1.4)),
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.info_outline_rounded, size: 18, color: AppColors.textSecondary),
              const SizedBox(width: 8),
              Expanded(child: Text(guide.includes, key: const ValueKey('log-guide-includes'), style: TextStyle(color: AppColors.textSecondary, fontSize: 14))),
            ]),
            const SizedBox(height: 10),
            if (guide.unilateral) Text('One side at a time.', style: AppType.bodyS.copyWith(color: AppColors.textSecondary)),
          ]),
        ),
      ),
    );
  }
}

/// A label and what it stands for, side by side.
class _Line extends StatelessWidget {
  const _Line({required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          SizedBox(width: 84, child: Text(label, style: AppType.body.copyWith(color: AppColors.textSecondary))),
          Expanded(child: child),
        ]),
      );
}

class _MuscleChips extends ConsumerWidget {
  const _MuscleChips({required this.muscles, required this.color});
  final List<Muscle> muscles;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Wrap(spacing: 8, children: [
        for (final m in muscles)
          Pressable(
            key: ValueKey('muscle-tile-${m.key}'),
            semanticLabel: m.label,
            onTap: () async {
              final summary = await ref.read(ranksProvider.future);
              if (!context.mounted) return;
              await showMuscleSheet(context, group: m, mode: BodyGraphMode.ranks, summary: summary, volume: null);
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Center(
                widthFactor: 1,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(color: AppColors.surfaceHigh, borderRadius: BorderRadius.circular(Radii.pill)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                    const SizedBox(width: 8),
                    Text(m.label, style: AppType.bodyS.copyWith(fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                  ]),
                ),
              ),
            ),
          ),
      ]);
}

class _Steps extends StatelessWidget {
  const _Steps({required this.info});
  final ExerciseInfo info;

  @override
  Widget build(BuildContext context) {
    // Our own words where we have our own demo: the two then say the same thing.
    final steps = Lift.of(info.id)?.steps ?? info.instructions;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (steps.isEmpty)
          Text('No steps for this exercise.', style: TextStyle(color: AppColors.textSecondary)),
        for (var i = 0; i < steps.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 32, child: Text('${i + 1}', style: AppType.number.copyWith(fontSize: 24, height: 1.0, color: AppColors.textTertiary))),
              Expanded(child: Text(steps[i], style: AppType.body.copyWith(height: 1.4))),
            ]),
          ),
        if (info.notes != null && info.notes!.isNotEmpty) ...[
          const SectionHeader('Notes'),
          Text(info.notes!, style: const TextStyle(fontSize: 15, height: 1.4)),
        ],
      ],
    );
  }
}


// ---------------------------------------------------------------------------
// Rank
// ---------------------------------------------------------------------------

class _RankTab extends ConsumerWidget {
  const _RankTab({required this.info});
  final ExerciseInfo info;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ranks = ref.watch(ranksProvider);
    final summary = ranks.value;
    // Not known yet is not "Unranked".
    final loading = ranks.isLoading && !ranks.hasValue;
    final all = [...?summary?.exercises, ...?summary?.hidden];
    final rank = all.where((r) => r.exerciseId == info.id).firstOrNull;
    final standards = ref.watch(standardsProvider).value ?? const <StrengthStandard>[];
    final standard = standards.where((s) => s.exerciseIds.contains(info.id)).firstOrNull;
    final counts = !(ref.watch(rankExclusionsProvider).value ?? const <String>{}).contains(info.id);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
      children: [
        Swap(id: loading ? 0 : rank == null ? 1 : 2, child: loading
          ? const SkeletonBox(height: 140, radius: Radii.card)
          : rank == null
          ? Padding(
            key: const ValueKey('rank-empty'),
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              const RankBadge(score: null, size: BadgeSize.small, width: 52, animate: false),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Not ranked yet', style: AppType.titleL),
                  const SizedBox(height: 4),
                  Text(
                    standard == null
                        ? 'There is nothing to compare this exercise with, so it has no rank. Its sets still count in your history and records.'
                        : 'Log one set to get its rank.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ]),
              ),
            ]),
          )
          : _RankCard(rank: rank)),
        Reveal(child: rank == null ? null : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 20),
          _LadderPosition(score: rank.score),
        ])),
        const SizedBox(height: 20),
        Material(
          type: MaterialType.transparency,
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            key: const ValueKey('count-toward-ranks'),
            title: const Text('Counts for your rank'),
            subtitle: const Text('When off, its sets only stay in your history and records.'),
            value: counts,
            onChanged: (on) => RankExclusions(ref.read(databaseProvider)).set(info.id, excluded: !on),
          ),
        ),
      ],
    );
  }
}

class _RankCard extends ConsumerWidget {
  const _RankCard({required this.rank});
  final ExerciseRank rank;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = tierColor(rank.score.tier);
    final nextLabel = rank.score.nextLabel;
    final next = rank.nextThresholdKg;
    return Padding(
      key: const ValueKey('rank-card'),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        RankBadge(score: rank.score, size: BadgeSize.small, width: 88, animate: false),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(rank.score.label, style: AppType.displayL.copyWith(color: AppColors.textPrimary)),
            const SizedBox(height: 8),
            RrBar(progress: rank.score.divisionProgress, color: color, tier: rank.score.tier, height: 8),
            const SizedBox(height: 8),
            Text('From ${formatKg(rank.weight)} $unitLabel × ${rank.reps}, about ${formatKg(rank.bestE1rm.roundToDouble())} $unitLabel for one rep',
                style: AppType.bodyS.copyWith(color: AppColors.textSecondary, fontFeatures: AppType.tabular)),
            if (next != null && nextLabel != null) ...[
              Swap(id: ref.watch(rankTargetModeProvider), child: ref.watch(rankTargetModeProvider) == RankTargetMode.bodyweight
                ? whatIfText(
                  bodyweightTargetLine(rank, bodyweightTargetFor(rank, ref.watch(currentBodyweightProvider)), nextLabel) ?? '',
                  key: const ValueKey('rank-card-target'),
                  style: AppType.bodyS.copyWith(fontSize: 13, color: AppColors.textTertiary, fontFeatures: AppType.tabular),
                )
                : Text(
                  rankTargetLineFor(ref, exerciseId: rank.exerciseId, standard: rank.standard, bodyweight: rank.bodyweight, targetE1rm: next, nextLabel: nextLabel) ?? '',
                  key: const ValueKey('rank-card-target'),
                  style: AppType.bodyS.copyWith(fontSize: 13, color: AppColors.textTertiary, fontFeatures: AppType.tabular),
                )),
              const SizedBox(height: 4),
              const RankTargetModeToggle(),
            ],
          ]),
        ),
      ]),
    );
  }
}

/// The nine tiers as a ladder with the current one lit.
class _LadderPosition extends StatelessWidget {
  const _LadderPosition({required this.score});
  final RankScore score;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        for (final t in Tier.values)
          Expanded(
            child: Column(children: [
              Container(
                key: ValueKey('ladder-${t.name}'),
                height: t == score.tier ? 14 : 8,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  color: t.index <= score.tier.index ? tierColor(t) : AppColors.outline,
                  borderRadius: BorderRadius.circular(4),
                  boxShadow: t == score.tier ? [BoxShadow(color: tierColor(t).withValues(alpha: 0.6), blurRadius: 8)] : null,
                ),
              ),
            ]),
          ),
      ]),
      const SizedBox(height: 10),
      Text(score.tier == Tier.immortal ? 'The top of the ladder.' : '${Tier.values.length - 1 - score.tier.index} ranks above you',
          style: TextStyle(color: AppColors.textSecondary)),
    ]);
  }
}


