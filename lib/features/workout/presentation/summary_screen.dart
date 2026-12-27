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
import '../../ranks/presentation/rank_badge.dart';
import '../domain/after_workout.dart';
import 'after_workout_screens.dart';
import 'finish_splash.dart';
import '../../store/presentation/ego_meter.dart';
import '../data/finish_service.dart';
import '../../companion/application/workout_spotter.dart';
import '../../companion/domain/companion.dart';
import '../../companion/presentation/spotter_reaction.dart';
import '../../../core/platform/platform_words.dart';

/// Celebration after finishing a workout: first the full-screen moment ([FinishSplash]), then the numbers land one by one, the records,
/// discipline and guardrail notes. (Ranks, the streak and what it paid have their own screens after this one.)
class SummaryScreen extends ConsumerStatefulWidget {
  const SummaryScreen({super.key});

  @override
  ConsumerState<SummaryScreen> createState() => _SummaryScreenState();
}

class _SummaryScreenState extends ConsumerState<SummaryScreen> {
  bool _splash = true;

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(lastSummaryProvider);
    final splash = s != null && _splash && !reduceMotion(context);
    // Its own ground under the cross-fade, so nothing shines through.
    return ColoredBox(color: AppColors.background, child: Swap(
      id: splash,
      fill: true,
      duration: Motion.medium,
      child: splash ? FinishSplash(summary: s, onDone: () => setState(() => _splash = false)) : _page(context, s),
    ));
  }

  Widget _page(BuildContext context, SessionSummary? s) {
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
      SpotterReaction(
        key: const ValueKey('spotter-summary'),
        size: 104,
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
      _Hero(s: s),
      _StatTiles(s: s),
      if (s.prs.isNotEmpty) _PrSection(prs: s.prs),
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
  Widget build(BuildContext context) => Column(children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('WORKOUT COMPLETE', textAlign: TextAlign.center, style: AppType.displayL.copyWith(fontFamily: 'Oxanium', fontWeight: FontWeight.w800, letterSpacing: 1, fontSize: 32)),
        ),
        const SizedBox(height: 4),
        Text(s.name, textAlign: TextAlign.center, style: AppType.body.copyWith(color: AppColors.textSecondary)),
        const SizedBox(height: 6),
      ]);
}

/// The numbers of the workout, each struck onto the screen in its own colour, one after the other.
class _StatTiles extends StatelessWidget {
  const _StatTiles({required this.s});
  final SessionSummary s;

  @override
  Widget build(BuildContext context) {
    Widget tile(int i, String key, IconData icon, String label, Color color, Widget value) => Expanded(
          child: Strike(
            delay: Duration(milliseconds: 160 + 130 * i),
            from: 1.5,
            color: color,
            radius: 1,
            sparks: 0,
            onImpact: Haptics.tap,
            child: Container(
              key: ValueKey(key),
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                color: Color.alphaBlend(color.withValues(alpha: 0.13), AppColors.surface),
                borderRadius: BorderRadius.circular(Radii.card),
                border: Border.all(color: color.withValues(alpha: 0.6), width: 1.5),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(icon, size: 17, color: AppColors.ink(color)),
                  const SizedBox(width: 6),
                  Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyS.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink(color)))),
                ]),
                const SizedBox(height: 6),
                FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: value),
              ]),
            ),
          ),
        );
    final style = AppType.displayL.copyWith(fontSize: 30, color: AppColors.textPrimary);
    Widget count(num v, {String Function(double)? format}) => CountUpText(v, from: 0, format: format, duration: const Duration(milliseconds: 1100), style: style);
    // 2 × 2, so large values (1h 04m, 12,640 kg) keep their size on narrow phones.
    return Column(children: [
      Row(children: [
        tile(0, 'stat-duration', Icons.timer_rounded, 'Duration', AppColors.primary, Text(formatDuration(s.duration), style: style)),
        const SizedBox(width: 10),
        tile(1, 'stat-volume', Icons.fitness_center_rounded, 'Volume', AppColors.xp, count(s.volume, format: formatVolume)),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        tile(2, 'stat-effort', Icons.bolt_rounded, 'Effort', AppColors.danger, Text(s.avgEffort == null ? '—' : 'RPE ${s.avgEffort!.toStringAsFixed(1)}', style: style)),
        const SizedBox(width: 10),
        tile(3, 'stat-prs', Icons.emoji_events_rounded, 'Records', AppColors.warning, count(s.prs.length)),
      ]),
    ]);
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
