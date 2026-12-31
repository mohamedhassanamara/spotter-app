
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/ui.dart';
import '../../../app_providers.dart';
import '../../../core/domain/dates.dart';
import '../../../core/domain/history.dart';
import '../../../core/domain/muscles.dart';
import '../../../core/motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/controls.dart';
import '../../../core/ui/delight.dart';
import '../../gamification/domain/streaks.dart' show StreakDayMark;
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../readiness/domain/readiness.dart';
import '../domain/lift_trend.dart';
import '../domain/ranks.dart';
import '../domain/body_regions.dart';
import '../domain/bodyweight_what_if.dart';
import '../../coach/domain/suggestion_engine.dart' show formatKg;
import 'anatomy_graph.dart';
import '../../recovery/domain/recovery.dart';
import 'lifts_tab.dart';
import 'muscle_sheet.dart';
import 'ranks_tab.dart';
import 'region_rows.dart';
import 'volume_rows.dart';
import 'week_bars.dart';
import '../../../core/platform/platform_words.dart';

/// Progress tab. Deep-linkable: `/progress?tab=ranks`, `/progress?back=1&mode=volume&group=chest`.
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key, this.initialTab, this.back = false, this.mode = BodyGraphMode.ranks, this.openGroup});

  /// The tab a link asked for; null: Body at first, and wherever the reader was afterwards.
  final int? initialTab;
  final bool back;
  final BodyGraphMode mode;

  /// Opens this muscle's sheet on arrival.
  final Muscle? openGroup;

  static const tabs = ['body', 'ranks', 'lifts', 'history'];

  factory ProgressScreen.fromQuery(Map<String, String> q) => ProgressScreen(
        initialTab: q['tab'] == null ? null : tabs.indexOf(q['tab']!).clamp(0, 3),
        back: q['back'] == '1',
        mode: BodyGraphMode.fromName(q['mode']),
        openGroup: q['group'] == null ? null : Muscle.fromKey(q['group']!),
      );

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this, initialIndex: widget.initialTab ?? 0);

  @override
  void didUpdateWidget(ProgressScreen old) {
    super.didUpdateWidget(old);
    // A link into Progress while it is already open goes to its tab too.
    final tab = widget.initialTab;
    if (tab != null && (tab != old.initialTab || widget.mode != old.mode || widget.openGroup != old.openGroup)) _tabs.animateTo(tab);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Progress'),
          bottom: TabBar(
            controller: _tabs,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            indicatorPadding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
            // Four tabs always fit: at large text sizes each label shrinks a little instead of being cut.
            labelPadding: const EdgeInsets.symmetric(horizontal: 6),
            labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            tabs: [for (final t in const ['Body', 'Ranks', 'Lifts', 'History']) Tab(child: FittedBox(fit: BoxFit.scaleDown, child: Text(t)))],
          ),
        ),
        body: TabBarView(controller: _tabs, children: [
          KeptPage(child: _BodyTab(mode: widget.mode, openGroup: widget.openGroup)),
          const KeptPage(child: RanksTab()),
          const KeptPage(child: LiftsTab()),
          const KeptPage(child: _HistoryTab()),
        ]),
      );
}

class BodyweightCard extends ConsumerWidget {
  const BodyweightCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppCard(
      borderColor: AppColors.warning,
      onTap: () => enterBodyweight(context, ref),
      child: Row(
        children: [
          Icon(Icons.monitor_weight_outlined, color: AppColors.warning, size: 32),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Bodyweight needed', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                SizedBox(height: 4),
                Text('Ranks compare your e1RM to your bodyweight. No body mass found in ${PlatformWords.health} — tap to enter it.',
                    style: TextStyle(color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> enterBodyweight(BuildContext context, WidgetRef ref) async {
  final current = ref.read(latestBodyWeightProvider).value?.kg;
  final kg = await promptNumber(context, title: 'Bodyweight', initial: current, suffix: 'kg');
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
                  BodyGraphMode.volume => '${setsText(volume[_selected!]?.sets ?? 0)} sets',
                },
              );
        return ListView(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + MediaQuery.paddingOf(context).bottom),
          children: [
            Reveal(child: bw.hasValue && bw.value == null ? const Padding(padding: EdgeInsets.only(bottom: 12), child: BodyweightCard()) : null),
            _BodyRankHeader(score: summary.overall),
            const SizedBox(height: 12),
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
                  BodyGraphMode.ranks => _TierLegend(scores: scores.values),
                  BodyGraphMode.volume => const _VolumeLegend(),
                  BodyGraphMode.recovery => const _RecoveryLegend(),
                },
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Swap(id: _mode, alignment: Alignment.topCenter, child: Text(
                switch (_mode) {
                  BodyGraphMode.ranks => 'Tap a muscle for its rank',
                  BodyGraphMode.volume => 'Working sets, last 7 days vs. your 4-week weekly average',
                  BodyGraphMode.recovery => 'Estimated from your recent sets and effort · tap a muscle',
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
            // Liftoff's list under the map: regions with "X/Y ranked", each muscle with its thumbnail.
            Reveal(
              duration: Motion.medium,
              child: _mode == BodyGraphMode.recovery
                  ? null
                  : _mode == BodyGraphMode.volume
                  ? Padding(padding: const EdgeInsets.only(top: 16), child: VolumeRows(volume: volume, onMuscle: (m) => _open(m, summary, volume, back: muscleOnBack(m), callout: false)))
                  : Column(children: [
                      const SizedBox(height: 16),
                      GameCard(
                        padding: const EdgeInsets.fromLTRB(14, 2, 14, 2),
                        child: RegionRows(summary: summary, onMuscle: (m) => _open(m, summary, volume, back: muscleOnBack(m), callout: false)),
                      ),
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
        child: OutlinedButton.icon(
          key: const ValueKey('what-if-button'),
          icon: const Icon(Icons.tune_rounded, size: 18),
          label: const Text('What if I weighed…'),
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
              'Projection at ${formatKg(v)} kg',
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
          label: '${formatKg(v)} kg',
          onChanged: (x) => onChanged((x * 2).round() / 2),
        ),
        Text(
          'What if you weighed this much with your current best lifts. A projection only: nothing is saved and your real ranks don\'t change.',
          style: AppType.bodyS.copyWith(fontSize: 12, color: AppColors.textTertiary),
        ),
      ]),
    );
  }
}

/// "BODY RANK · Silver II" with the overall badge.
class _BodyRankHeader extends StatelessWidget {
  const _BodyRankHeader({required this.score});
  final RankScore? score;

  @override
  Widget build(BuildContext context) {
    final s = score;
    final color = s == null ? AppColors.textSecondary : tierColor(s.tier);
    return Row(
      key: const ValueKey('body-rank-header'),
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        LiveBadge(score: s, width: 40),
        const SizedBox(width: 10),
        Text('BODY RANK · ', style: AppType.label.copyWith(fontSize: 14, color: AppColors.textSecondary)),
        RollingText(s?.label ?? 'Unranked', style: AppType.title.copyWith(color: color)),
      ],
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
          for (final (b, range) in [(RecoveryBand.ready, '≥ 90%'), (RecoveryBand.recovering, '60–89%'), (RecoveryBand.fatigued, '< 60%')])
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

/// The tiers on the map now, and grey: a colour nobody can see on the body is not explained.
class _TierLegend extends StatelessWidget {
  const _TierLegend({required this.scores});
  final Iterable<RankScore?> scores;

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
        for (final t in Tier.values)
          if (scores.any((s) => s?.tier == t)) chip(t.label, tierColor(t), gradient: tierGradient(t)),
        if (scores.any((s) => s == null)) chip('Unranked', AppColors.unranked),
      ],
    );
  }
}


// ---------------------------------------------------------------------------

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
            AppCard(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 14),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(iconSize: 30, onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left_rounded)),
                      Expanded(
                        child: Column(
                          children: [
                            RollingText(DateFormat('MMMM yyyy').format(_month), align: TextAlign.center,
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                            RollingText(align: TextAlign.center, '$monthCount session${monthCount == 1 ? '' : 's'}',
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
                      SizedBox(width: 28, child: Icon(Icons.flag_rounded, size: 14, color: AppColors.textSecondary)),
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
                              '${[for (var i = 0; i < 7; i++) ...?byDay[addDays(w, i)]].length}',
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
            const SizedBox(height: 10),
            WeekBars(weeks: weekTotals(history, today)),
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
                if (listed.isEmpty) Padding(key: const ValueKey('no-sessions'), padding: const EdgeInsets.only(bottom: 10), child: SizedBox(width: double.infinity, child: AppCard(child: Text('No sessions.', style: TextStyle(color: AppColors.textSecondary))))),
                for (final s in listed) Padding(key: ValueKey('session-${s.id}'), padding: const EdgeInsets.only(bottom: 10), child: _SessionTile(session: s)),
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
          border: isToday ? Border.all(color: AppColors.primary, width: 1.6) : null,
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
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      onTap: () => context.push(Routes.session(s.id)),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 44,
            decoration: BoxDecoration(color: _sessionColor(s), borderRadius: BorderRadius.circular(3)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                const SizedBox(height: 4),
                Text(
                  '${DateFormat('EEE d MMM, HH:mm').format(s.startedAt)} · ${formatDuration(s.duration)} · '
                  '${s.workingSets.length} sets · ${formatVolume(s.volume)}${s.sourceLabel == null ? '' : ' · ${s.sourceLabel}'}',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                ),
              ],
            ),
          ),
          if (s.hasBadOverrides) Icon(Icons.warning_amber_rounded, color: AppColors.warning, size: 20),
          Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
        ],
      ),
    );
  }
}
