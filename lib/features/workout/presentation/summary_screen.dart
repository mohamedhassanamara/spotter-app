import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app_providers.dart';
import '../../../core/sounds.dart';
import '../../../core/domain/muscles.dart';
import '../../../core/domain/units.dart';
import '../../../core/platform/platform_words.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/game_ui.dart';
import '../../../router.dart';
import '../../companion/application/workout_spotter.dart';
import '../../companion/domain/companion.dart';
import '../../companion/presentation/spotter_reaction.dart';
import '../../gamification/domain/stats.dart';
import '../../gamification/domain/xp.dart' show levelFor;
import '../../ranks/presentation/anatomy_graph.dart';
import '../../recovery/presentation/recovery_card.dart' show muscleNames;
import '../../store/presentation/ego_meter.dart';
import '../../store/presentation/store_widgets.dart' show CoinIcon;
import '../data/finish_service.dart';
import '../domain/after_workout.dart';
import 'after_workout_screens.dart';

/// What the finished workout worked, 0–1 per muscle (the most trained one is 1).
final summaryHeatProvider = Provider<Map<Muscle, double>>((ref) {
  final id = ref.watch(lastSummaryProvider)?.sessionId;
  final session = ref.watch(historyProvider).value?.sessions.where((s) => s.id == id).firstOrNull;
  final catalog = ref.watch(catalogProvider).value;
  if (session == null || catalog == null) return const {};
  final sum = <Muscle, double>{};
  for (final e in session.exercises) {
    final sets = e.loggedSets.where((s) => !s.isWarmup).length;
    final targets = catalog[e.exerciseId]?.targets;
    if (targets == null) continue;
    for (final m in targets.weights.entries) {
      sum[m.key] = (sum[m.key] ?? 0) + m.value * sets;
    }
  }
  final top = sum.values.fold(0.0, (a, b) => a > b ? a : b);
  return top == 0 ? const {} : {for (final e in sum.entries) e.key: e.value / top};
});

/// The first screen after Finish: the body heats up where it worked, three numbers, then one line for each thing that changed.
class SummaryScreen extends ConsumerWidget {
  const SummaryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final s = ref.watch(lastSummaryProvider);
    if (s == null) {
      return Scaffold(
        appBar: AppBar(),
        body: EmptyState(
          icon: Icons.check_circle_outline,
          title: 'Nothing to show',
          message: 'Finish a workout to see it here.',
          action: SButton(label: 'Back to Today', expand: false, onPressed: () => context.go(Routes.home)),
        ),
      );
    }
    final last = stepAfter(s, AfterStep.congrats) == null;
    final heat = ref.watch(summaryHeatProvider);
    final worked = [for (final e in heat.entries) if (e.value >= 0.45) e.key];
    final lines = <Widget>[
      for (final (i, p) in s.prs.indexed) _Record(p: p, index: i),
      _Xp(s: s),
      if (s.creditsTotal > 0) _Credits(s: s),
      for (final a in s.achievements) _Row(leading: Icon(Icons.military_tech_rounded, color: AppColors.warning, size: 28), title: a.title, detail: 'New achievement. Its reward is waiting under You.'),
      for (final q in s.questsCompleted) _Row(leading: Icon(Icons.flag_rounded, color: AppColors.accent, size: 28), title: q, detail: 'Challenge done. Collect the reward on Today.'),
      if (s.overrideSets > 0)
        _Row(
          leading: Icon(Icons.trending_up_rounded, color: t.textSecondary, size: 28),
          title: '${s.overrideSets} set${s.overrideSets == 1 ? '' : 's'} heavier than I said',
          detail: s.xpOverride > 0 ? 'Clean ones earn extra: +${s.xpOverride} XP.' : 'Too heavy for the reps does not count for ranks or records.',
        ),
      if (s.egoSets > 0 || s.penaltyAfter != s.penaltyBefore)
        Padding(
          key: const ValueKey('summary-ego-penalty'),
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: EgoMeterResult(egoSets: s.egoSets, before: s.penaltyBefore, after: s.penaltyAfter, xpLost: s.xpPenalty, creditsLost: s.creditsPenalty),
        ),
      for (final f in s.flags)
        _Row(
          leading: Icon(Icons.lock_rounded, color: AppColors.danger, size: 28),
          title: '${f.exerciseName}: no increases for now',
          detail: [f.message, if (f.freezeUntil != null) 'Until ${DateFormat('EEEE d MMMM').format(f.freezeUntil!)}.'].join(' '),
        ),
      if (s.rankDowns.isNotEmpty)
        _Row(
          leading: Icon(Icons.south_east_rounded, color: t.textTertiary, size: 28),
          title: 'Slipped: ${s.rankDowns.map((r) => '${r.name} to ${r.to}').join(', ')}',
          detail: 'A rank follows your best set of the last 90 days.',
        ),
      if (s.healthSaved == true) _Row(leading: Icon(Icons.favorite_rounded, color: AppColors.danger, size: 28), title: 'Saved to ${PlatformWords.health}'),
      if (s.healthSaved == false) _Row(leading: Icon(Icons.favorite_border_rounded, color: t.textTertiary, size: 28), title: 'Not saved to ${PlatformWords.health}', detail: 'Allow it in Settings and the next one will be.'),
    ];

    return Scaffold(
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: BigButton(key: const ValueKey('after-continue'), label: last ? 'Done' : 'Continue', onPressed: () => advanceAfterWorkout(context, s, AfterStep.congrats)),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Row(children: [
              Expanded(
                child: SpotterReaction(
                  key: const ValueKey('spotter-summary'),
                  event: CompanionEvent.workoutFinished,
                  fallback: CompanionEvent.afterCongrats,
                  size: 60,
                  maxLines: 2,
                  situation: CompanionSituation(
                    readiness: switch (ref.read(todayReadinessProvider)) { final r? when !r.calibrating => r.band, _ => null },
                    wins: s.prs.length + WorkoutSpotter.beatsIn(s.sessionId),
                  ),
                  values: {'sets': '${s.workingSets}', 'prs': '${s.prs.length}', 'beats': '${WorkoutSpotter.beatsIn(s.sessionId)}', 'minutes': '${s.duration.inMinutes}'},
                ),
              ),
              if (!last) const AfterSkipButton(),
            ]),
            const SizedBox(height: 14),
            _Up(
              index: 0,
              child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('${s.name}, done', style: AppType.displayXL.copyWith(color: t.text))),
            ),
            const SizedBox(height: 16),
            _Up(index: 1, child: _Numbers(s: s)),
            const SizedBox(height: 24),
            if (heat.isNotEmpty) ...[
              _Ring(child: HeatFigures(heat: heat, height: 280)),
              const SizedBox(height: 10),
              Text(_sentence(muscleNames(worked)), textAlign: TextAlign.center, style: AppType.bodyS.copyWith(color: t.textSecondary)),
              const SizedBox(height: 20),
            ],
            for (final (i, l) in lines.indexed)
              _Up(index: 3 + i, child: DecoratedBox(decoration: BoxDecoration(border: Border(top: BorderSide(color: t.hairline))), child: l)),
          ],
        ),
      ),
    );
  }

  static String _sentence(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

/// The bar comes down: the finish is heard once, as the muscles light up.
class _Ring extends StatefulWidget {
  const _Ring({required this.child});
  final Widget child;

  @override
  State<_Ring> createState() => _RingState();
}

class _RingState extends State<_Ring> {
  @override
  void initState() {
    super.initState();
    Sounds.done();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Rises into place, one after the other (the whole cascade stays under a second).
class _Up extends StatelessWidget {
  const _Up({required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) => FadeUp(delay: reduceMotion(context) ? Duration.zero : Duration(milliseconds: (index * 80).clamp(0, 640)), child: child);
}

class _Numbers extends StatelessWidget {
  const _Numbers({required this.s});
  final SessionSummary s;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    Widget stat(String key, String label, Widget value) => Expanded(
          key: ValueKey(key),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: value),
            Text(label, style: AppType.bodyS.copyWith(color: t.textSecondary)),
          ]),
        );
    final style = AppType.displayL.copyWith(fontSize: 34, color: t.text);
    const time = Duration(milliseconds: 900);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      stat('stat-sets', 'sets', CountUpText(s.workingSets, from: 0, duration: time, style: style)),
      const SizedBox(width: 12),
      stat('stat-duration', 'time', Text(formatDuration(s.duration), style: style)),
      const SizedBox(width: 12),
      stat('stat-volume', 'lifted', CountUpText(s.volume, from: 0, format: formatVolume, duration: time, style: style)),
    ]);
  }
}

/// One thing that changed: a sign, what it is, one sentence, a value.
class _Row extends StatelessWidget {
  const _Row({required this.leading, required this.title, this.detail, this.trailing, this.below, this.onTap});
  final Widget leading;
  final String title;
  final String? detail;
  final Widget? trailing, below;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(children: [
        SizedBox(width: 44, child: Align(alignment: Alignment.centerLeft, child: leading)),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppType.title.copyWith(color: t.text)),
            if (detail != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(detail!, style: AppType.bodyS.copyWith(color: t.textSecondary))),
            ?below,
          ]),
        ),
        if (trailing != null) Padding(padding: const EdgeInsets.only(left: 12), child: trailing),
      ]),
    );
    return onTap == null ? row : Pressable(onTap: onTap, child: row);
  }
}

class _Record extends StatelessWidget {
  const _Record({required this.p, required this.index});
  final PrRecord p;
  final int index;

  @override
  Widget build(BuildContext context) {
    final gold = AppColors.warning;
    return Shine(
      delay: Duration(milliseconds: 640 + 180 * index),
      child: _Row(
        // Struck one after the other, the first with the two beats of a record.
        leading: Strike(
          delay: Duration(milliseconds: 420 + 180 * index),
          color: gold,
          power: BurstPower.medium,
          radius: 50,
          sparks: 14,
          onImpact: index == 0 ? Haptics.celebrate : Haptics.tap,
          child: Icon(Icons.emoji_events_rounded, color: gold, size: 30),
        ),
        title: p.name,
        detail: 'New best',
        trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('${formatKg1(p.e1rm)} $unitLabel', style: AppType.number.copyWith(color: gold)),
          Text('one-rep max, was ${formatKg1(p.previous)}', style: AppType.caption.copyWith(color: context.tokens.textSecondary)),
        ]),
      ),
    );
  }
}

class _Xp extends StatefulWidget {
  const _Xp({required this.s});
  final SessionSummary s;

  @override
  State<_Xp> createState() => _XpState();
}

class _XpState extends State<_Xp> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.s, t = context.tokens;
    final parts = [
      '${s.xpSession - s.xpPerk - s.xpGear - s.xpOverride + s.xpPenalty} from sets and records',
      if (s.xpOverride > 0) '${s.xpOverride} for clean heavier sets',
      if (s.xpPerk > 0) '${s.xpPerk} from ${s.perk?.label ?? 'Spotter'}',
      if (s.xpGear > 0) '${s.xpGear} from gear',
      if (s.xpStreak > 0) '${s.xpStreak} for your ${s.streakAfter}-day streak',
      if (s.xpBonus - s.xpStreak > 0) '${s.xpBonus - s.xpStreak} bonus',
      if (s.xpPenalty > 0) '−${s.xpPenalty} for sets that were too heavy',
      if (s.creditsPenalty > 0) '−${s.creditsPenalty} credits for sets that were too heavy',
    ];
    return _Row(
      leading: Icon(Icons.bolt_rounded, color: AppColors.xp, size: 30),
      title: 'Experience',
      onTap: () => setState(() => _open = !_open),
      trailing: CountUp(value: s.xpTotal, duration: const Duration(milliseconds: 900), prefix: '+', suffix: ' XP', style: AppType.number.copyWith(color: AppColors.xp)),
      below: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SExpand(open: _open || s.xpPenalty > 0, alignment: Alignment.topLeft, child: Padding(padding: const EdgeInsets.only(top: 2), child: Text(parts.join('\n'), style: AppType.bodyS.copyWith(color: t.textSecondary)))),
        if (s.levelAfter > s.levelBefore) Padding(padding: const EdgeInsets.only(top: 12), child: _LevelUp(s: s)),
      ]),
    );
  }
}

class _Credits extends StatefulWidget {
  const _Credits({required this.s});
  final SessionSummary s;

  @override
  State<_Credits> createState() => _CreditsState();
}

class _CreditsState extends State<_Credits> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => _Row(
        leading: const CoinIcon(size: 28),
        title: 'Credits',
        onTap: () => setState(() => _open = !_open),
        trailing: CountUp(key: const ValueKey('summary-credits'), value: widget.s.creditsTotal, duration: const Duration(milliseconds: 900), prefix: '+', suffix: '', style: AppType.number.copyWith(color: AppColors.ink(AppColors.credit))),
        below: SExpand(
          open: _open,
          alignment: Alignment.topLeft,
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text([for (final c in widget.s.credits) '${c.amount}  ${c.note}'].join('\n'), style: AppType.bodyS.copyWith(color: context.tokens.textSecondary)),
          ),
        ),
      );
}

/// A new level: the bar stands where it was, the XP won shows faintly up to its end, then the bar runs there and breaks into sparks; on
/// that frame the number turns over and the haptic lands, and the bar starts again on the new level.
class _LevelUp extends ConsumerStatefulWidget {
  const _LevelUp({required this.s});
  final SessionSummary s;

  @override
  ConsumerState<_LevelUp> createState() => _LevelUpState();
}

class _LevelUpState extends ConsumerState<_LevelUp> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2000));
  static const _starts = 0.2, _breaks = 0.62;
  bool _started = false, _broke = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (reduceMotion(context)) {
      _c.value = 1;
      _broke = true;
      return;
    }
    _c.addListener(() {
      if (!_broke && _c.value >= _breaks) setState(() => _broke = true);
    });
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Where the bar stood before this workout and where it stands now. (The live total can still be the old one on the first frames.)
    final known = widget.s.xpBefore;
    final now = known == null ? ref.watch(levelProvider) : levelFor(known + widget.s.xpTotal);
    final before = levelFor(known ?? now.totalXp - widget.s.xpTotal);
    final from = before.level == widget.s.levelBefore ? before.progress : 0.0;
    final to = now.level == widget.s.levelAfter ? now.progress : 0.0;
    return Semantics(
      label: 'Level up: level ${widget.s.levelAfter}',
      child: ExcludeSemantics(
        child: Row(children: [
          Bump(
            trigger: _broke,
            scale: 1.35,
            child: Burst(
              trigger: _broke && _c.isAnimating ? true : null,
              power: BurstPower.medium,
              color: AppColors.xp,
              radius: 74,
              sparks: 20,
              onImpact: Haptics.milestone,
              child: Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.xp, shape: BoxShape.circle, boxShadow: [BoxShadow(color: AppColors.xp.withValues(alpha: 0.5), blurRadius: 14)]),
                child: RollingText('${_broke ? widget.s.levelAfter : widget.s.levelBefore}', align: TextAlign.center, style: AppType.number.copyWith(fontSize: 20, color: AppColors.onPrimary)),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Swap(
                id: _broke,
                sized: false,
                child: Text(_broke ? 'Level up' : 'Level ${widget.s.levelBefore}', style: AppType.label.copyWith(color: AppColors.xp)),
              ),
              const SizedBox(height: 6),
              AnimatedBuilder(
                animation: _c,
                builder: (_, _) {
                  final v = _c.value;
                  final old = v < _breaks;
                  final p = gainPhases((old ? (v - _starts) / (_breaks - _starts) : (v - _breaks) / (1 - _breaks)).clamp(0.0, 1.0));
                  double at(double t) => old ? from + (1 - from) * t : to * t;
                  return SProgressBar(value: at(p.fill), ghost: at(p.ahead), color: AppColors.xp, height: 8, animate: false);
                },
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

