import '../../../core/domain/units.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/ui.dart';
import '../../../app_providers.dart';
import '../../../core/domain/dates.dart';
import '../../../core/domain/history.dart';
import '../../../core/domain/muscles.dart';
import '../../gamification/domain/streaks.dart' show StreakDayMark;
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../readiness/domain/readiness.dart';
import '../domain/ranks.dart';
import '../domain/body_regions.dart';
import '../domain/bodyweight_what_if.dart';
import '../../cardio/presentation/cardio_screen.dart' show CardioBody;
import 'anatomy_graph.dart';
import '../../recovery/domain/recovery.dart';
import 'muscle_sheet.dart';
import 'rank_badge.dart';
import 'rank_evolution.dart';

/// Progress tab. Deep-linkable: `/progress?tab=ranks`, `/progress?back=1&mode=volume&group=chest`.
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key, this.initialTab = 0, this.back = false, this.mode = BodyGraphMode.ranks, this.openGroup});

  final int initialTab;
  final bool back;
  final BodyGraphMode mode;

  /// Opens this muscle's sheet on arrival.
  final Muscle? openGroup;

  static const tabs = ['body', 'lifts', 'history', 'cardio'];

  factory ProgressScreen.fromQuery(Map<String, String> q) => ProgressScreen(
        initialTab: tabs.indexOf(q['tab'] ?? 'body').clamp(0, 3), // (Ranks are on the body now: an old link to them lands there.)
        back: q['back'] == '1',
        mode: BodyGraphMode.fromName(q['mode']),
        openGroup: q['group'] == null ? null : Muscle.fromKey(q['group']!),
      );

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: ProgressScreen.tabs.length, vsync: this, initialIndex: widget.initialTab);

  @override
  void didUpdateWidget(covariant ProgressScreen old) {
    super.didUpdateWidget(old);
    // A link into a Progress that is already open turns to its page.
    if (old.initialTab != widget.initialTab) _tabs.animateTo(widget.initialTab);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: AppBar(
          title: const Text('Progress'),
          bottom: TabBar(
            controller: _tabs,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            indicatorPadding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
            labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            tabs: const [Tab(text: 'Body'), Tab(text: 'Lifts'), Tab(text: 'History'), Tab(text: 'Cardio')],
          ),
        ),
        body: TabBarView(controller: _tabs, children: [
          KeptPage(child: _BodyTab(mode: widget.mode, openGroup: widget.openGroup)),
          const KeptPage(child: _LiftsTab()),
          const KeptPage(child: _HistoryTab()),
          const KeptPage(child: CardioBody()),
        ]),
    );
  }
}

/// Label of the division after [s], or null at the very top.
String? nextDivisionLabel(RankScore s) => s.nextLabel;

class _BodyweightCard extends ConsumerWidget {
  const _BodyweightCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppCard(
        onTap: () => enterBodyweight(context, ref),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: PlainRow(
          leading: Icon(Icons.monitor_weight_outlined, color: AppColors.warning, size: 28),
          leadingWidth: 44,
          title: 'Add your bodyweight',
          detail: 'Ranks compare what you lift to what you weigh.',
          onTap: () => enterBodyweight(context, ref),
        ),
      );
}

Future<void> enterBodyweight(BuildContext context, WidgetRef ref) async {
  final current = ref.read(latestBodyWeightProvider).value?.kg;
  final kg = await promptWeight(context, title: 'Bodyweight', initial: current);
  if (kg == null || kg < 30 || kg > 300) return;
  await ref.read(bodyWeightRepositoryProvider).addManual(kg);
}

// ---------------------------------------------------------------------------
// Body
// ---------------------------------------------------------------------------

class _BodyTab extends ConsumerStatefulWidget {
  const _BodyTab({this.mode = BodyGraphMode.ranks, this.openGroup});
  final BodyGraphMode mode;
  final Muscle? openGroup;

  @override
  ConsumerState<_BodyTab> createState() => _BodyTabState();
}

class _BodyTabState extends ConsumerState<_BodyTab> {
  late BodyGraphMode _mode = widget.mode;
  Muscle? _selected;
  bool _selectedBack = false;
  bool _openedDeepLink = false;

  /// The "What if" bodyweight (kg) while the projection is on; null = real ranks. Never stored.
  double? _whatIf;

  /// How long the callout shows before the sheet opens over it: long enough to see it land, short enough not to wait for.
  static const calloutDelay = Duration(milliseconds: 220);

  @override
  void didUpdateWidget(covariant _BodyTab old) {
    super.didUpdateWidget(old);
    // A deep link (Home recovery card) into an already-open Progress tab switches the mode.
    if (old.mode != widget.mode) _mode = widget.mode;
  }

  Future<void> _open(Muscle g, RankSummary summary, Map<Muscle, GroupVolume> volume, {bool back = false, bool callout = true}) async {
    setState(() {
      _selected = g;
      _selectedBack = back;
    });
    if (callout) {
      await Future<void>.delayed(calloutDelay);
      if (!mounted || _selected != g) return;
    }
    await showMuscleSheet(context, group: g, mode: _mode, summary: summary, volume: volume[g], recovery: ref.read(recoveryProvider)?.of(g));
    if (mounted) setState(() => _selected = null);
  }

  @override
  Widget build(BuildContext context) {
    final ranks = ref.watch(ranksProvider);
    final bw = ref.watch(latestBodyWeightProvider);
    final volume = ref.watch(groupVolumeProvider);
    final recovery = ref.watch(recoveryProvider);
    final currentBw = ref.watch(currentBodyweightProvider);
    return AsyncBody(
      value: ranks,
      builder: (real) {
        final whatIf = _mode == BodyGraphMode.ranks ? _whatIf : null;
        final summary = whatIf == null ? real : real.atBodyweight(whatIf);
        final scores = {for (final g in Muscle.values) g: summary.muscles[g]?.score};
        final deepLink = widget.openGroup;
        if (deepLink != null && !_openedDeepLink) {
          _openedDeepLink = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _open(deepLink, summary, volume, back: muscleOnBack(deepLink), callout: false);
          });
        }
        final r = recovery?.of(_selected ?? Muscle.biceps);
        final callout = _selected == null
            ? null
            : MuscleCallout(
                muscle: _selected!,
                score: scores[_selected!],
                trailing: switch (_mode) {
                  BodyGraphMode.ranks => scores[_selected!]?.label ?? 'Unranked',
                  BodyGraphMode.recovery => r == null ? null : '${r.pct.round()}%',
                  BodyGraphMode.volume => '${volume[_selected!]?.recentSets ?? 0} sets',
                },
              );
        return ListView(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + MediaQuery.paddingOf(context).bottom),
          children: [
            Reveal(child: bw.hasValue && bw.value == null ? const Padding(padding: EdgeInsets.only(bottom: 12), child: _BodyweightCard()) : null),
            _BodyRankHeader(score: summary.overall),
            const SizedBox(height: 20),
            SSegmented<BodyGraphMode>(
              segments: [for (final m in BodyGraphMode.values) SSegment(m, m.label, key: ValueKey('mode-${m.name}'))],
              selected: _mode,
              onChanged: (v) => setState(() {
                _mode = v;
                _selected = null;
              }),
            ),
            const SizedBox(height: 14),
            AnatomyGraph(
              mode: _mode,
              scores: scores,
              volume: volume,
              recovery: recovery,
              selected: _selected,
              selectedOnBack: _selectedBack,
              callout: callout,
              onTap: (g, back) => _open(g, summary, volume, back: back),
            ),
            const SizedBox(height: 14),
            // The legend cross-fades with the map.
            SizedBox(
              width: double.infinity,
              child: Swap(
                id: _mode,
                duration: Motion.medium,
                alignment: Alignment.topCenter,
                child: switch (_mode) {
                  BodyGraphMode.ranks => _TierLegend(tiers: {for (final s in scores.values) ?s?.tier}),
                  BodyGraphMode.volume => const _VolumeLegend(),
                  BodyGraphMode.recovery => const _RecoveryLegend(),
                },
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Swap(id: _mode, alignment: Alignment.topCenter, child: Text(
                switch (_mode) {
                  BodyGraphMode.ranks => 'Tap a muscle to see what moves it up',
                  BodyGraphMode.volume => 'Your last 7 days next to your usual week',
                  BodyGraphMode.recovery => 'An estimate from your recent sets. Tap a muscle.',
                },
                textAlign: TextAlign.center,
                style: AppType.bodyS.copyWith(fontSize: 12, color: AppColors.textTertiary),
              )),
            ),
            // The "What if" control belongs to the Rank mode: it opens and closes with it, and grows into its panel.
            SExpand(
              open: _mode == BodyGraphMode.ranks && currentBw > 0 && real.exercises.isNotEmpty,
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: AnimatedSize(
                  duration: motion(context, Motion.medium),
                  curve: Motion.standard,
                  alignment: Alignment.topCenter,
                  child: _WhatIfPanel(
                    current: currentBw,
                    value: whatIf,
                    onChanged: (kg) => setState(() => _whatIf = kg),
                  ),
                ),
              ),
            ),
            // The regions under the map; each opens to its muscles.
            Reveal(
              duration: Motion.medium,
              child: _mode != BodyGraphMode.ranks
                  ? null
                  : Column(children: [
                      const SizedBox(height: 12),
                      Rows(children: [
                        for (final region in BodyRegion.values)
                          _RegionRow(
                            key: ValueKey('row-${region.name}'),
                            region: summary.regions[region]!,
                            summary: summary,
                            onMuscle: (m) => _open(m, summary, volume, back: muscleOnBack(m), callout: false),
                          ),
                      ]),
                      const SectionLabel('Over time'),
                      const RankEvolutionCard(),
                    ]),
            ),
          ],
        );
      },
    );
  }
}

/// The Body map's "What if" mode: a bodyweight slider (current ±10%, 0.5 kg steps) that re-scores the current best lifts.
class _WhatIfPanel extends StatelessWidget {
  const _WhatIfPanel({required this.current, required this.value, required this.onChanged});
  final double current;
  final double? value;
  final ValueChanged<double?> onChanged;

  @override
  Widget build(BuildContext context) {
    final v = value;
    if (v == null) {
      return Center(
        child: TextButton.icon(
          key: const ValueKey('what-if-button'),
          icon: const Icon(Icons.tune_rounded, size: 18),
          label: const Text('What if I weighed something else?'),
          onPressed: () {
            final r = whatIfSliderRange(current);
            onChanged(((current * 2).round() / 2).clamp(r.min, r.max));
          },
        ),
      );
    }
    final r = whatIfSliderRange(current);
    return AppCard(
      key: const ValueKey('what-if-panel'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: RollingText(
              'If you weighed ${formatKg(v)} $unitLabel',
              textKey: const ValueKey('what-if-banner'),
              style: AppType.title.copyWith(fontSize: 15, color: AppColors.primary),
            ),
          ),
          TextButton(key: const ValueKey('what-if-reset'), onPressed: () => onChanged(null), child: const Text('Reset')),
        ]),
        Slider(
          key: const ValueKey('what-if-slider'),
          min: r.min,
          max: r.max,
          divisions: ((r.max - r.min) * 2).round(),
          value: v.clamp(r.min, r.max),
          label: '${formatKg(v)} $unitLabel',
          onChanged: (x) => onChanged((x * 2).round() / 2),
        ),
        Text(
          'With your best lifts of today. Nothing is saved.',
          style: AppType.bodyS.copyWith(fontSize: 12, color: AppColors.textTertiary),
        ),
      ]),
    );
  }
}

/// A small still badge that cross-fades to the next one when the rank it shows changes (the "What if" slider, a new weigh-in).
class _LiveBadge extends StatelessWidget {
  const _LiveBadge({required this.score, required this.width});
  final RankScore? score;
  final double width;

  @override
  Widget build(BuildContext context) => Swap(
        id: score?.label ?? 'unranked',
        sized: false,
        alignment: Alignment.center,
        child: RankBadge(score: score, size: BadgeSize.small, width: width, animate: false),
      );
}

/// The rank of the whole body: the emblem, its name in large type, and how far it is to the next one. Opens the ladder.
class _BodyRankHeader extends StatelessWidget {
  const _BodyRankHeader({required this.score});
  final RankScore? score;

  @override
  Widget build(BuildContext context) {
    final s = score;
    final t = context.tokens;
    final next = s?.nextLabel;
    return Pressable(
      key: const ValueKey('open-ladder'),
      onTap: () => context.push(Routes.ladder),
      scale: 0.985,
      child: Row(
        key: const ValueKey('body-rank-header'),
        children: [
          Tilt(child: Swap(id: s?.label ?? 'unranked', sized: false, alignment: Alignment.center, child: RankBadge(score: s, size: BadgeSize.medium, width: 84))),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              RollingText(s?.label ?? 'Unranked', style: AppType.displayL.copyWith(color: s == null ? t.textSecondary : t.text)),
              const SizedBox(height: 8),
              if (s != null) RrBar(progress: s.divisionProgress, color: tierColor(s.tier), tier: s.tier),
              const SizedBox(height: 6),
              Text(
                s == null
                    ? 'Log a few lifts to place your body on the ladder.'
                    : next == null
                        ? '${s.rr} points, top of the ladder'
                        : '${s.rr} of 100 to $next',
                style: AppType.bodyS.copyWith(color: t.textSecondary, fontFeatures: AppType.tabular),
              ),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, size: 22, color: t.textTertiary),
        ],
      ),
    );
  }
}

class _RecoveryLegend extends StatelessWidget {
  const _RecoveryLegend();

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 16,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        children: [
          for (final (b, range) in [(RecoveryBand.ready, '90% and up'), (RecoveryBand.recovering, '60 to 89%'), (RecoveryBand.fatigued, 'under 60%')])
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 14, height: 14, decoration: BoxDecoration(color: recoveryColor(b), borderRadius: BorderRadius.circular(4))),
              const SizedBox(width: 6),
              Text('${b.label} $range', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ]),
        ],
      );
}

class _VolumeLegend extends StatelessWidget {
  const _VolumeLegend();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 14,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        for (final l in [VolumeLevel.under, VolumeLevel.low, VolumeLevel.onTrack, VolumeLevel.high, VolumeLevel.new_, VolumeLevel.none])
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 12, height: 12, decoration: BoxDecoration(color: volumeColor(l), shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Text(volumeLabel(l), style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ]),
      ],
    );
  }
}

class _TierLegend extends StatelessWidget {
  const _TierLegend({required this.tiers});

  /// The tiers on this body: the others have nothing to explain.
  final Set<Tier> tiers;

  @override
  Widget build(BuildContext context) {
    Widget chip(String label, Color c, {Gradient? gradient}) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 14, height: 14, decoration: BoxDecoration(color: gradient == null ? c : null, gradient: gradient, borderRadius: BorderRadius.circular(4))),
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ],
        );
    return Wrap(
      key: const ValueKey('tier-legend'),
      spacing: 14,
      runSpacing: 10,
      alignment: WrapAlignment.center,
      children: [
        for (final t in Tier.values) if (tiers.contains(t)) chip(t.label, tierColor(t), gradient: LinearGradient(colors: [tierMuscles[t.index].$1, tierMuscles[t.index].$2])),
        chip('Unranked', AppColors.unranked),
      ],
    );
  }
}


// ---------------------------------------------------------------------------

/// A body region: its badge, rank and how far to the next one; opens to its muscles.
class _RegionRow extends StatefulWidget {
  const _RegionRow({super.key, required this.region, required this.summary, required this.onMuscle});
  final RegionRank region;
  final RankSummary summary;
  final ValueChanged<Muscle> onMuscle;

  @override
  State<_RegionRow> createState() => _RegionRowState();
}

class _RegionRowState extends State<_RegionRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final r = widget.region;
    final s = r.score;
    final t = context.tokens;
    return Column(
      children: [
        PlainRow(
          key: ValueKey('region-${r.region.name}'),
          onTap: () => setState(() => _open = !_open),
          leading: _LiveBadge(score: s, width: 44),
          leadingWidth: 60,
          title: r.region.label,
          below: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              RollingText(s?.label ?? 'Not ranked yet', style: AppType.bodyS.copyWith(color: t.textSecondary)),
              if (s != null) ...[const SizedBox(height: 8), RrBar(progress: s.divisionProgress, color: tierColor(s.tier), tier: s.tier, height: 6)],
            ]),
          ),
          trailing: TurnChevron(open: _open, color: t.textTertiary),
        ),
        SExpand(
          open: _open,
          child: Padding(
            padding: const EdgeInsets.only(left: 12, bottom: 12),
            child: Column(children: [
              for (final m in r.region.muscles) _MuscleRow(muscle: m, summary: widget.summary, onTap: () => widget.onMuscle(m)),
            ]),
          ),
        ),
      ],
    );
  }
}

/// One muscle: thumbnail with the muscle highlighted, badge, division and RR.
class _MuscleRow extends StatelessWidget {
  const _MuscleRow({required this.muscle, required this.summary, required this.onTap});
  final Muscle muscle;
  final RankSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final rank = summary.muscles[muscle];
    final s = rank?.score;
    final color = s == null ? AppColors.unranked : tierColor(s.tier);
    final hints = summary.unrankedHints[muscle] ?? const [];
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          MuscleThumbnail(muscle: muscle, color: s == null ? AppColors.textTertiary : color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(muscle.label, style: AppType.body.copyWith(fontWeight: FontWeight.w700))),
                RollingText(s?.labelWithPoints ?? 'Not ranked yet', align: TextAlign.end,
                    style: AppType.bodyS.copyWith(fontFamily: AppType.display, fontWeight: FontWeight.w700, color: color)),
              ]),
              const SizedBox(height: 4),
              if (s != null)
                RrBar(progress: s.divisionProgress, color: color, tier: s.tier, height: 6)
              else
                Text(
                  hints.isEmpty ? 'None of your exercises trains it directly' : 'Try ${hints.take(2).map((h) => h.name).join(' or ')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.bodyS.copyWith(fontSize: 12, color: AppColors.textSecondary),
                ),
            ]),
          ),
          const SizedBox(width: 8),
          _LiveBadge(score: s, width: 34),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Lifts
// ---------------------------------------------------------------------------

class _LiftsTab extends ConsumerWidget {
  const _LiftsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(catalogProvider).value ?? const {};
    final bwIds = ref.watch(bodyweightLoadedIdsProvider).value ?? const <String>{};
    final bw = ref.watch(latestBodyWeightProvider).value?.kg ?? 0;
    final ranks = {for (final r in ref.watch(ranksProvider).value?.exercises ?? const <ExerciseRank>[]) r.exerciseId: r};
    final t = context.tokens;
    return AsyncBody(
      value: ref.watch(historyProvider),
      builder: (history) {
        final items = <_LiftItem>[];
        history.logsByExercise.forEach((id, logs) {
          final withSets = logs.where((l) => l.hasWorkingSets).toList();
          if (withSets.isEmpty) return;
          final load = bwIds.contains(id) ? bw : 0.0;
          final points = [for (final l in withSets) l.bestE1rm(bodyweight: load, validOnly: true)];
          items.add(_LiftItem(
            id: id,
            name: catalog[id]?.name ?? id,
            last: withSets.last.date,
            sessions: withSets.length,
            points: points,
          ));
        });
        items.sort((a, b) => b.last.compareTo(a.last));
        if (items.isEmpty) {
          return const EmptyState(
            icon: Icons.show_chart_rounded,
            title: 'No lifts yet',
            message: 'Finish a workout and every exercise gets its rank and its curve here.',
          );
        }
        final today = dateOnly(ref.watch(clockProvider)());
        return ListView.separated(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + MediaQuery.paddingOf(context).bottom),
          itemCount: items.length,
          separatorBuilder: (_, _) => Divider(height: 0.5, thickness: 0.5, color: t.hairline),
          itemBuilder: (context, i) {
            final it = items[i];
            final best = it.points.fold<double>(0, math.max);
            final rank = ranks[it.id];
            return Entrance(
              index: i,
              child: PlainRow(
                key: ValueKey('lift-rank-${it.id}'),
                onTap: () => context.push(Routes.exerciseHistory(it.id)),
                leading: RankBadge(score: rank?.score, size: BadgeSize.small, width: 42, animate: false),
                title: it.name,
                detail: '${rank?.score.label ?? 'Not ranked'}, ${_ago(it.last, today)}',
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  // The trend draws itself when the row first appears.
                  SizedBox(
                    width: 52,
                    height: 30,
                    child: DrawIn(
                      delay: Duration(milliseconds: 30 * i.clamp(0, 8)),
                      builder: (_, v) => CustomPaint(painter: SparklinePainter(it.points.length > 12 ? it.points.sublist(it.points.length - 12) : it.points, progress: v)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  // The most you could lift once, next to the line it belongs to.
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 52),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
                      Text(best <= 0 ? '–' : formatKg(best.roundToDouble()), style: AppType.number.copyWith(fontSize: 24, color: t.text)),
                      Text('$unitLabel max', style: AppType.caption.copyWith(color: t.textTertiary)),
                    ]),
                  ),
                ]),
              ),
            );
          },
        );
      },
    );
  }
}

/// "today", "yesterday", "5 days ago", "12 Aug".
String _ago(DateTime day, DateTime today) {
  final n = dateOnly(today).difference(dateOnly(day)).inHours ~/ 24;
  return switch (n) { <= 0 => 'today', 1 => 'yesterday', < 14 => '$n days ago', _ => DateFormat(day.year == today.year ? 'd MMM' : 'd MMM yyyy').format(day) };
}

class _LiftItem {
  const _LiftItem({required this.id, required this.name, required this.last, required this.sessions, required this.points});
  final String id;
  final String name;
  final DateTime last;
  final int sessions;
  final List<double> points;
}

/// Minimal trend line.
class SparklinePainter extends CustomPainter {
  SparklinePainter(this.values, {this._color, this.progress = 1});
  final List<double> values;
  final Color? _color;
  Color get color => _color ?? AppColors.action;

  /// 0 → 1: how much of the line is drawn (left to right); the end dot appears with the last stretch.
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final v = values.where((x) => x > 0).toList();
    if (v.length < 2) {
      if (v.length == 1) {
        canvas.drawCircle(Offset(size.width / 2, size.height / 2), 3, Paint()..color = color);
      }
      return;
    }
    final lo = v.reduce(math.min), hi = v.reduce(math.max);
    final span = (hi - lo) < 1e-6 ? 1.0 : hi - lo;
    // Room on the right for the end dot and its halo.
    final w = size.width - 5;
    final pts = [for (var i = 0; i < v.length; i++) Offset(w * i / (v.length - 1), size.height - 4 - (size.height - 8) * (v[i] - lo) / span)];
    // A soft curve through the points (control points at mid-x: it never overshoots a value).
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final mid = (pts[i].dx + pts[i + 1].dx) / 2;
      path.cubicTo(mid, pts[i].dy, mid, pts[i + 1].dy, pts[i + 1].dx, pts[i + 1].dy);
    }
    var drawn = path;
    var headX = w;
    if (progress < 1) {
      final metric = path.computeMetrics().first;
      drawn = metric.extractPath(0, metric.length * progress);
      headX = metric.getTangentForOffset(metric.length * progress)?.position.dx ?? w;
    }
    // The area under the line fades out; the line itself brightens toward today.
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, 0, headX, size.height));
    canvas.drawPath(
      Path.from(path)
        ..lineTo(w, size.height)
        ..lineTo(0, size.height)
        ..close(),
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [color.withValues(alpha: 0.22), color.withValues(alpha: 0)]).createShader(Offset.zero & size),
    );
    canvas.restore();
    canvas.drawPath(
      drawn,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..shader = LinearGradient(colors: [color.withValues(alpha: 0.45), color]).createShader(Offset.zero & size),
    );
    if (progress > 0.9) {
      final k = ((progress - 0.9) / 0.1).clamp(0.0, 1.0);
      canvas.drawCircle(pts.last, 6 * k, Paint()..color = color.withValues(alpha: 0.22));
      canvas.drawCircle(pts.last, 3 * k, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant SparklinePainter old) => old.values != values || old.color != color || old.progress != progress;
}

// ---------------------------------------------------------------------------
// History calendar
// ---------------------------------------------------------------------------

class _HistoryTab extends ConsumerStatefulWidget {
  const _HistoryTab();

  @override
  ConsumerState<_HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends ConsumerState<_HistoryTab> {
  late DateTime _month;
  DateTime? _selected;

  @override
  void initState() {
    super.initState();
    final now = ref.read(clockProvider)();
    _month = DateTime(now.year, now.month);
  }

  /// +1 after "next month", -1 after "previous": the new month slides in from that side.
  int _direction = 1;

  void _shift(int months) => setState(() {
        _direction = months >= 0 ? 1 : -1;
        _month = DateTime(_month.year, _month.month + months);
        _selected = null;
      });

  @override
  Widget build(BuildContext context) {
    final today = dateOnly(ref.watch(clockProvider)());
    final marks = ref.watch(streakMarksProvider);
    return AsyncBody(
      value: ref.watch(historyProvider),
      builder: (history) {
        final byDay = <DateTime, List<HistSession>>{};
        for (final s in history.sessions) {
          (byDay[dateOnly(s.startedAt)] ??= []).add(s);
        }
        final monthEnd = DateTime(_month.year, _month.month + 1, 0);
        final rows = <DateTime>[];
        for (var w = weekStart(_month); !w.isAfter(monthEnd); w = addDays(w, 7)) {
          rows.add(w);
        }
        final selected = _selected;
        final listed = selected != null
            ? (byDay[selected] ?? const <HistSession>[])
            : history.sessions
                .where((s) => s.startedAt.year == _month.year && s.startedAt.month == _month.month)
                .toList()
                .reversed
                .toList();
        final monthCount =
            history.sessions.where((s) => s.startedAt.year == _month.year && s.startedAt.month == _month.month).length;

        return ListView(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + MediaQuery.paddingOf(context).bottom),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(iconSize: 30, onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left_rounded)),
                      Expanded(
                        child: Column(
                          children: [
                            RollingText(DateFormat('MMMM yyyy').format(_month), align: TextAlign.center,
                                style: AppType.titleL),
                            RollingText(align: TextAlign.center, '$monthCount workout${monthCount == 1 ? '' : 's'}',
                                style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                          ],
                        ),
                      ),
                      IconButton(iconSize: 30, onPressed: () => _shift(1), icon: const Icon(Icons.chevron_right_rounded)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                        Expanded(
                          child: Center(
                            child: Text(d, style: TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w700)),
                          ),
                        ),
                      const SizedBox(width: 28),
                    ],
                  ),
                  const SizedBox(height: 4),
                  // A new month slides in from the side it was asked from, while the old one fades.
                  AnimatedSize(
                    duration: motion(context, Motion.medium),
                    curve: Motion.standard,
                    alignment: Alignment.topCenter,
                    child: AnimatedSwitcher(
                    duration: motion(context, Motion.medium),
                    switchInCurve: Motion.enter,
                    switchOutCurve: Motion.exit,
                    layoutBuilder: (current, previous) => Stack(alignment: Alignment.topCenter, children: [...previous, ?current]),
                    transitionBuilder: (child, a) => FadeTransition(
                      opacity: a,
                      child: SlideTransition(
                        position: Tween<Offset>(begin: Offset(child.key == ValueKey(_month) ? 0.08 * _direction : -0.08 * _direction, 0), end: Offset.zero).animate(a),
                        child: child,
                      ),
                    ),
                    child: Column(key: ValueKey(_month), mainAxisSize: MainAxisSize.min, children: [
                  for (final w in rows)
                    Row(
                      children: [
                        for (var i = 0; i < 7; i++)
                          Expanded(
                            child: _DayCell(
                              day: addDays(w, i),
                              inMonth: addDays(w, i).month == _month.month,
                              isToday: addDays(w, i) == today,
                              isSelected: addDays(w, i) == selected,
                              sessions: byDay[addDays(w, i)] ?? const [],
                              mark: marks[addDays(w, i)],
                              onTap: () => setState(() => _selected = addDays(w, i) == selected ? null : addDays(w, i)),
                            ),
                          ),
                        SizedBox(
                          width: 28,
                          // Sessions that week (display only; there's no weekly goal).
                          child: Center(
                            child: Text(
                              switch ([for (var i = 0; i < 7; i++) ...?byDay[addDays(w, i)]].length) { 0 => '', final n => '$n' },
                              style: AppType.bodyS.copyWith(fontSize: 12, color: AppColors.textTertiary),
                            ),
                          ),
                        ),
                      ],
                    ),
                    ]),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const StreakLegend(),
                ],
              ),
            ),
            SectionHeader(
              selected == null ? 'This month' : DateFormat('EEEE d MMMM').format(selected),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Reveal(axis: Axis.horizontal, child: selected != null && selected.isAfter(today) ? null :
                  IconButton(
                    key: const ValueKey('history-log-past'),
                    tooltip: 'Log a workout on this day',
                    icon: const Icon(Icons.add_circle_outline_rounded),
                    onPressed: () => context.push(Routes.logPast(selected ?? today)),
                  )),
                Reveal(axis: Axis.horizontal, child: selected == null ? null : TextButton(onPressed: () => setState(() => _selected = null), child: const Text('Show month', softWrap: false))),
              ]),
            ),
            // Picking a day filters the month: what stays slides together, what doesn't leaves. Another month is another list.
            Swap(
              id: _month,
              alignment: Alignment.topCenter,
              child: SmoothColumn(children: [
                if (listed.isEmpty) Padding(key: const ValueKey('no-sessions'), padding: const EdgeInsets.only(bottom: 10), child: SizedBox(width: double.infinity, child: Text(selected == null ? 'Nothing logged this month.' : 'Nothing logged on this day.', style: AppType.body.copyWith(color: AppColors.textSecondary)))),
                for (final s in listed) Padding(key: ValueKey('session-${s.id}'), padding: EdgeInsets.zero, child: _SessionTile(session: s)),
              ]),
            ),
          ],
        );
      },
    );
  }
}

Color _sessionColor(HistSession s) {
  final band = ReadinessBand.fromName(s.readinessBand);
  return band == null ? AppColors.accent : bandColor(band);
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.inMonth,
    required this.isToday,
    required this.isSelected,
    required this.sessions,
    required this.mark,
    required this.onTap,
  });

  final DateTime day;
  final bool inMonth;
  final bool isToday;
  final bool isSelected;
  final List<HistSession> sessions;

  /// Workout day (dumbbell) or a rest day that kept the streak alive (moon); null: plain.
  final StreakDayMark? mark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: AnimatedContainer(
        duration: motion(context, Motion.fast),
        height: 50,
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.surfaceTop : AppColors.surfaceTop.withValues(alpha: 0),
          borderRadius: BorderRadius.circular(12),
          border: isToday ? Border.all(color: AppColors.action, width: 1.6) : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${day.day}',
              style: TextStyle(
                fontWeight: sessions.isEmpty ? FontWeight.w500 : FontWeight.w900,
                color: inMonth ? AppColors.textPrimary : AppColors.textSecondary.withValues(alpha: 0.4),
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 14,
              child: sessions.isNotEmpty || mark == StreakDayMark.workout
                  ? Icon(workoutDayIcon,
                      key: ValueKey('cal-workout-${dayKey(day)}'),
                      size: 14,
                      color: sessions.isEmpty ? AppColors.primary : _sessionColor(sessions.first))
                  : mark == StreakDayMark.rest
                      ? Icon(restDayIcon, key: ValueKey('cal-rest-${dayKey(day)}'), size: 13, color: restDayColor.withValues(alpha: inMonth ? 1 : 0.4))
                      : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile({required this.session});
  final HistSession session;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final t = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: t.hairline, width: 0.5))),
      child: PlainRow(
        onTap: () => context.push(Routes.session(s.id)),
        // The day, as in the calendar above.
        leading: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${s.startedAt.day}', style: AppType.number.copyWith(color: _sessionColor(s))),
          Text(DateFormat('EEE').format(s.startedAt), style: AppType.caption.copyWith(color: t.textTertiary)),
        ]),
        title: s.name,
        detail: '${formatDuration(s.duration)}, ${s.workingSets.length} set${s.workingSets.length == 1 ? '' : 's'}, ${formatVolume(s.volume)}',
        trailing: s.hasBadOverrides ? Icon(Icons.warning_amber_rounded, color: AppColors.warning, size: 20) : null,
        chevron: true,
      ),
    );
  }
}
