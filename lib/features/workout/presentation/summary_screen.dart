import 'package:flutter/material.dart';
import '../../watch/data/watch_records.dart';
import '../../watch/presentation/heart_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app_providers.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../gamification/domain/achievement_tracks.dart';
import '../../gamification/domain/stats.dart';
import '../../gamification/presentation/achievement_badge.dart';
import '../../store/data/reward_providers.dart' show achievementTracksProvider;
import '../../gamification/domain/xp.dart' show levelFor;
import '../../ranks/presentation/rank_badge.dart';
import '../domain/after_workout.dart';
import 'after_workout_screens.dart';
import '../../store/presentation/ego_meter.dart';
import '../data/finish_service.dart';
import '../../companion/application/workout_spotter.dart';
import '../../companion/domain/companion.dart';
import '../../companion/presentation/spotter_reaction.dart';
import '../../../core/platform/platform_words.dart';

/// Celebration after finishing a workout: XP counts up, then PRs, rank changes, discipline and
/// guardrail notes, with a staggered entrance.

class SummaryScreen extends ConsumerWidget {
  const SummaryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(lastSummaryProvider);
    if (s == null) {
      return Scaffold(
        appBar: AppBar(),
        body: EmptyState(
          icon: Icons.check_circle_outline,
          title: 'Nothing to show',
          message: 'Finish a workout to see its summary.',
          action: FilledButton(onPressed: () => context.go(Routes.home), child: const Text('Home')),
        ),
      );
    }

    final sections = <Widget>[
      _Hero(s: s),
      SpotterReaction(
        key: const ValueKey('spotter-summary'),
        event: CompanionEvent.workoutFinished,
        fallback: CompanionEvent.afterCongrats,
        situation: CompanionSituation(
          readiness: switch (ref.read(todayReadinessProvider)) { final r? when !r.calibrating => r.band, _ => null },
          wins: s.prs.length + WorkoutSpotter.beatsIn(s.sessionId),
        ),
        values: {
          'sets': '${s.workingSets}',
          // Lines that count these are for two or more: fewer, or not known (sets logged on the Watch), leaves such a line out.
          'prs': s.prs.length > 1 ? '${s.prs.length}' : '',
          'beats': WorkoutSpotter.beatsIn(s.sessionId) > 1 ? '${WorkoutSpotter.beatsIn(s.sessionId)}' : '',
          'minutes': '${s.duration.inMinutes}',
        },
      ),
      _XpCard(s: s),
      if (s.prs.isNotEmpty) _PrSection(prs: s.prs),
      _StatsRow(s: s),
      if (s.rankDowns.isNotEmpty) _RankSection(s: s),
      if (s.flags.isNotEmpty || s.overrideSets > 0 || s.egoSets > 0 || s.penaltyAfter != s.penaltyBefore) _GuardrailSection(s: s),
      if (s.achievements.isNotEmpty || s.questsCompleted.isNotEmpty) _UnlocksSection(s: s),
      HeartCard(sessionId: s.sessionId),
      _HealthLine(saved: s.healthSaved, sessionId: s.sessionId, byWatch: s.healthByWatch),
    ];

    return Scaffold(
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: BigButton(
            key: const ValueKey('after-continue'),
            label: stepAfter(s, AfterStep.congrats) == null ? 'Done' : 'Continue',
            icon: stepAfter(s, AfterStep.congrats) == null ? Icons.check_rounded : Icons.arrow_forward_rounded,
            onPressed: () => advanceAfterWorkout(context, s, AfterStep.congrats),
          ),
        ),
      ),
      body: Stack(
        children: [
          // Subtle radial glow behind the hero.
          Positioned(
            top: -120,
            left: -60,
            right: -60,
            child: IgnorePointer(
              child: Container(
                height: 420,
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    colors: [AppColors.primary.withValues(alpha: 0.18), AppColors.background.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                if (stepAfter(s, AfterStep.congrats) != null) const AfterSkipButton(),
                for (var i = 0; i < sections.length; i++)
                  _Stagger(
                    index: i,
                    child: Padding(padding: const EdgeInsets.only(bottom: 12), child: sections[i]),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Fade + slide-up entrance, 70 ms apart (capped so the whole cascade stays under ~900 ms).
class _Stagger extends StatelessWidget {
  const _Stagger({required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final delay = (index * 70).clamp(0, 560);
    final total = delay + 320;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: motion(context, Duration(milliseconds: total)),
      builder: (context, v, child) {
        final t = Curves.easeOutCubic.transform(((v * total - delay) / 320).clamp(0.0, 1.0));
        return Opacity(opacity: t, child: Transform.translate(offset: Offset(0, (1 - t) * 18), child: child));
      },
      child: child,
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.s});
  final SessionSummary s;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // The seal is struck: one success beat on the frame it lands (the records, if any, get theirs a moment later).
        Strike(
          delay: const Duration(milliseconds: 120),
          radius: 84,
          sparks: 18,
          power: BurstPower.medium,
          onImpact: Haptics.success,
          child: Icon(Icons.verified_rounded, color: AppColors.primary, size: 56),
        ),
        const SizedBox(height: 8),
        Text('WORKOUT COMPLETE', textAlign: TextAlign.center, style: AppType.displayL.copyWith(letterSpacing: 1.5, fontSize: 30)),
        const SizedBox(height: 4),
        Text(s.name, textAlign: TextAlign.center, style: AppType.body.copyWith(color: AppColors.textSecondary)),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _XpCard extends StatelessWidget {
  const _XpCard({required this.s});
  final SessionSummary s;

  @override
  Widget build(BuildContext context) {
    return GameCard(
      accent: AppColors.xp,
      glow: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CountUp(value: s.xpTotal, duration: const Duration(milliseconds: 900), prefix: '+', suffix: ' XP', style: AppType.displayXL.copyWith(color: AppColors.xp)),
                const SizedBox(height: 4),
                Text(
                  [
                    '${s.xpSession - s.xpPerk - s.xpGear - s.xpOverride + s.xpPenalty} from sets and PRs',
                    if (s.xpOverride > 0) '${s.xpOverride} clean overrides',
                    if (s.xpPenalty > 0) '−${s.xpPenalty} ego penalty',
                    if (s.creditsPenalty > 0) '−${s.creditsPenalty} credits ego penalty',
                    if (s.xpPerk > 0) '${s.xpPerk} ${s.perk?.label ?? 'Spotter'}',
                    if (s.xpGear > 0) '${s.xpGear} gear',
                    if (s.xpStreak > 0) '${s.xpStreak} streak bonus (${s.streakAfter} days)',
                    if (s.xpBonus - s.xpStreak > 0) '${s.xpBonus - s.xpStreak} bonus',
                  ].join(' · '),
                  style: AppType.bodyS.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
        if (s.levelAfter > s.levelBefore) ...[const SizedBox(height: 14), _LevelUp(s: s)],
      ]),
    );
  }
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
                child: Text(_broke ? 'LEVEL UP' : 'LEVEL ${widget.s.levelBefore}', style: AppType.label.copyWith(fontWeight: FontWeight.w800, letterSpacing: 1.2, color: AppColors.xp)),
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

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.s});
  final SessionSummary s;

  @override
  Widget build(BuildContext context) {
    Widget stat(String label, String value, {Color? color, required String key, num? count, String Function(double)? format}) => Expanded(
          key: ValueKey(key),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label.toUpperCase(), style: AppType.label.copyWith(fontSize: 10, color: AppColors.textSecondary)),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                // Numbers count up to their value (same text at the end).
                child: count == null
                    ? Text(value, style: AppType.number.copyWith(color: color ?? AppColors.textPrimary))
                    : CountUpText(count, from: 0, format: format, duration: const Duration(milliseconds: 900), style: AppType.number.copyWith(color: color ?? AppColors.textPrimary)),
              ),
            ],
          ),
        );
    return GameCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 2 × 2 so large values (1h 04m, 12,640 kg) never collide on narrow phones.
          Row(children: [
            stat('Duration', formatDuration(s.duration), key: 'stat-duration'),
            stat('Effort', s.avgEffort == null ? '—' : 'RPE ${s.avgEffort!.toStringAsFixed(1)}', key: 'stat-effort'),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            stat('Volume', formatVolume(s.volume), key: 'stat-volume', count: s.volume, format: formatVolume),
            stat('PRs', '${s.prs.length}', key: 'stat-prs', color: s.prs.isEmpty ? null : AppColors.warning, count: s.prs.length),
          ]),
        ],
      ),
    );
  }
}

class _PrSection extends StatelessWidget {
  const _PrSection({required this.prs});
  final List<PrRecord> prs;

  @override
  Widget build(BuildContext context) {
    final gold = AppColors.warning;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionLabel('Personal records', padding: EdgeInsets.fromLTRB(4, 8, 4, 10)),
        for (final (i, p) in prs.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            // One after the other: the medal is struck (the first with the two beats of a record), then light runs over the card.
            child: Shine(
            delay: Duration(milliseconds: 640 + 180 * i),
            child: GameCard(
              accent: gold,
              glow: true,
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                Strike(
                  delay: Duration(milliseconds: 420 + 180 * i),
                  color: gold,
                  power: BurstPower.medium,
                  radius: 58,
                  sparks: 16,
                  onImpact: i == 0 ? Haptics.celebrate : Haptics.tap,
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(color: gold.withValues(alpha: 0.16), shape: BoxShape.circle),
                    child: Icon(Icons.emoji_events_rounded, color: gold, size: 28),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.name, style: AppType.title),
                    Text(
                      'e1RM ${p.e1rm.toStringAsFixed(1)} kg · was ${p.previous.toStringAsFixed(1)}',
                      style: AppType.bodyS.copyWith(color: AppColors.textSecondary, fontFeatures: AppType.tabular),
                    ),
                  ]),
                ),
                Text('+50 XP', style: AppType.bodyS.copyWith(fontFamily: AppType.display, fontWeight: FontWeight.w800, color: AppColors.xp)),
              ]),
            ),
            ),
          ),
      ],
    );
  }
}

class _RankSection extends StatelessWidget {
  const _RankSection({required this.s});
  final SessionSummary s;

  @override
  Widget build(BuildContext context) {
    final ups = s.rankChanges.where((r) => r.up).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ups.isNotEmpty) ...[
          const SectionLabel('Rank changes', padding: EdgeInsets.fromLTRB(4, 8, 4, 10)),
          GameCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(children: [
              for (final r in ups)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(children: [
                    RankBadge(score: r.toScore, size: BadgeSize.small, width: 44, animate: false),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(r.name, style: AppType.title.copyWith(fontSize: 16)),
                        Text(r.from == null ? 'Placed: ${r.to}' : '${r.from} → ${r.to}',
                            style: AppType.bodyS.copyWith(color: tierColors[r.toScore.tier.index])),
                      ]),
                    ),
                    Icon(Icons.trending_up_rounded, color: AppColors.primary),
                  ]),
                ),
            ]),
          ),
        ],
        // Rank-downs: one quiet line, no animation.
        if (s.rankDowns.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8, left: 4, right: 4),
            child: Text(
              'Slipped: ${s.rankDowns.map((r) => '${r.name} ${r.to}').join(', ')}. '
              'Ranks use your best e1RM of the last 90 days.',
              style: AppType.bodyS.copyWith(fontSize: 13, color: AppColors.textTertiary),
            ),
          ),
      ],
    );
  }
}

class _GuardrailSection extends StatelessWidget {
  const _GuardrailSection({required this.s});
  final SessionSummary s;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionLabel('Honest lifting', padding: EdgeInsets.fromLTRB(4, 8, 4, 10)),
        if (s.overrideSets > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GuardrailBanner(
              tone: GuardrailTone.override,
              title: '${s.overrideSets} override set${s.overrideSets == 1 ? '' : 's'} today',
              details: [
                if (s.xpOverride > 0) 'Clean overrides (heavier, still in your rep range) earned +${s.xpOverride} bonus XP.',
                'One rep under your range is fine. Lower than that with a heavier weight is ego lifting: it doesn\'t count for ranks or PRs and adds to the ego penalty.',
              ].join('\n'),
            ),
          ),
        if (s.egoSets > 0 || s.penaltyAfter != s.penaltyBefore)
          Padding(
            key: const ValueKey('summary-ego-penalty'),
            padding: const EdgeInsets.only(bottom: 8),
            child: EgoMeterResult(
              egoSets: s.egoSets,
              before: s.penaltyBefore,
              after: s.penaltyAfter,
              xpLost: s.xpPenalty,
              creditsLost: s.creditsPenalty,
            ),
          ),
        for (final f in s.flags)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GuardrailBanner(
              tone: GuardrailTone.egoFlag,
              title: '${f.exerciseName}: progression frozen',
              details: [
                f.message,
                if (f.freezeUntil != null) 'Frozen until ${DateFormat('EEE d MMM').format(f.freezeUntil!)}.',
              ].join('\n'),
            ),
          ),
      ],
    );
  }
}

class _UnlocksSection extends ConsumerWidget {
  const _UnlocksSection({required this.s});
  final SessionSummary s;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracks = ref.watch(achievementTracksProvider) ?? const <AchievementTrack>[];
    // Struck one after the other, after the records.
    final first = 520 + 180 * s.prs.length.clamp(0, 4);
    Widget tile(int i, IconData icon, Color color, String title, String? subtitle, String? trailing, {Widget? art}) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Shine(
            delay: Duration(milliseconds: first + 200 + 180 * i),
            child: GameCard(
            accent: color,
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Strike(delay: Duration(milliseconds: first + 180 * i), color: color, radius: 36, sparks: 10, onImpact: Haptics.tap, child: art ?? Icon(icon, color: color, size: 28)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: AppType.title.copyWith(fontSize: 16)),
                  if (subtitle != null) Text(subtitle, style: AppType.bodyS.copyWith(color: AppColors.textSecondary)),
                ]),
              ),
              if (trailing != null)
                Text(trailing, style: AppType.bodyS.copyWith(fontFamily: AppType.display, fontWeight: FontWeight.w800, color: AppColors.xp)),
            ]),
          ),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (s.achievements.isNotEmpty) ...[
          const SectionLabel('Achievements unlocked', padding: EdgeInsets.fromLTRB(4, 8, 4, 10)),
          for (final (i, a) in s.achievements.indexed) () {
              final track = tracks.where((t) => t.type == a.type).firstOrNull;
              final stage = track == null ? 0 : track.steps.indexWhere((x) => x.def.key == a.key) + 1;
              return tile(i, Icons.military_tech_rounded, AppColors.xp, a.title,
                  track == null || track.stages < 2 ? 'Claim its credits on Profile' : '${track.name} · stage $stage of ${track.stages}', null,
                  art: track == null || stage == 0 ? null : AchievementBadge(track: track, stage: stage, size: 56));
            }(),
        ],
        if (s.questsCompleted.isNotEmpty) ...[
          const SectionLabel('Challenges completed', padding: EdgeInsets.fromLTRB(4, 8, 4, 10)),
          for (final (i, q) in s.questsCompleted.indexed) tile(s.achievements.length + i, Icons.flag_rounded, AppColors.accent, q, 'Ready to claim on Home', null),
        ],
      ],
    );
  }
}

class _HealthLine extends ConsumerWidget {
  const _HealthLine({required this.saved, required this.sessionId, required this.byWatch});
  final bool? saved;
  final int sessionId;
  final bool byWatch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final arrived = byWatch && ref.watch(heartRecordProvider(sessionId)).value != null;
    final ok = saved == true || arrived;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Row(children: [
        Icon(ok ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: ok ? AppColors.danger : AppColors.textSecondary, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            byWatch
                ? (arrived ? 'Recorded by your ${PlatformWords.watch}, with heart rate and calories.' : 'Your ${PlatformWords.watch} is ${PlatformWords.isAndroid ? 'sending its recording for' : 'saving this workout to'} ${PlatformWords.health}.')
                : ok
                ? 'Saved to ${PlatformWords.health} as ${PlatformWords.isAndroid ? 'Strength Training' : 'Traditional Strength Training'}.'
                : 'Not saved to ${PlatformWords.health} (no write permission or Health unavailable).',
            style: AppType.bodyS.copyWith(color: AppColors.textSecondary),
          ),
        ),
      ]),
    );
  }
}
