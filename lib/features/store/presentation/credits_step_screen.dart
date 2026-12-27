import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/game_ui.dart';
import '../../gamification/domain/level_borders.dart';
import '../../gamification/domain/xp.dart' show LevelInfo, levelFor;
import '../../gamification/presentation/level_frame.dart';
import '../../workout/data/finish_service.dart';
import '../../workout/domain/after_workout.dart';
import '../../workout/presentation/after_workout_screens.dart';
import '../data/credits_repository.dart' show PaidCredit;
import '../data/store_providers.dart';
import '../domain/credit_rules.dart';
import 'coin_flight.dart';
import 'store_widgets.dart';

/// What the last screen shows: of a workout, or of a cardio session.
class EarnedRewards {
  const EarnedRewards({required this.xp, required this.xpBefore, required this.levelBefore, required this.levelAfter, required this.credits, required this.xpNote});
  EarnedRewards.workout(SessionSummary s)
      : xp = s.xpTotal,
        xpBefore = s.xpBefore,
        levelBefore = s.levelBefore,
        levelAfter = s.levelAfter,
        credits = s.credits,
        xpNote = xpBreakdown(s);
  final int xp, levelBefore, levelAfter;
  final int? xpBefore;
  final List<PaidCredit> credits;
  final String xpNote;
  int get creditsTotal => credits.fold(0, (a, c) => a + c.amount);
}

/// The last screen after Finish: what the workout paid. First the XP runs into the level (a new level breaks the bar, and its number and
/// border are struck onto the screen), then the coins fly from the list of what they were for into the total, which counts them as they land.
/// Continue is there from the start; a tap anywhere shows the end at once.
class CreditsStepScreen extends ConsumerStatefulWidget {
  const CreditsStepScreen({super.key, this.earned, this.onDone});

  /// Given by a cardio session; otherwise it is the workout just finished.
  final EarnedRewards? earned;
  final VoidCallback? onDone;

  @override
  ConsumerState<CreditsStepScreen> createState() => _CreditsStepScreenState();
}

class _CreditsStepScreenState extends ConsumerState<CreditsStepScreen> with TickerProviderStateMixin {
  late final AnimationController _xp = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900));

  /// The coins fly from the list into the total, and the number follows the ones that landed.
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1250));
  final _area = GlobalKey(), _coin = GlobalKey(), _list = GlobalKey();
  bool _started = false;

  /// Where the bar reaches the end of the old level, when there is a new one.
  static const _starts = 0.16, _breaks = 0.62;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final last = ref.read(lastSummaryProvider);
    final s = widget.earned ?? (last == null ? null : EarnedRewards.workout(last));
    if (reduceMotion(context)) {
      _xp.value = 1;
      _c.value = 1;
    } else if ((s?.xp ?? 0) > 0) {
      _c.value = 0;
      _xp.forward().whenComplete(() {
        if (mounted && _c.value == 0) _c.forward();
      });
    } else {
      _xp.value = 1;
      _c.forward();
    }
  }

  void _skip() {
    if (_xp.value < 1) _xp.value = 1;
    if (_c.value < 1) _c.value = 1;
  }

  @override
  void dispose() {
    _xp.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final summary = widget.earned == null ? ref.watch(lastSummaryProvider) : null;
    final s = widget.earned ?? (summary == null ? null : EarnedRewards.workout(summary));
    final still = reduceMotion(context);
    return Scaffold(
      key: const ValueKey('credits-step'),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: _skip,
        child: CustomPaint(
          key: _area,
          foregroundPainter: still ? null : CoinFlightPainter(progress: _c, count: _coins, size: 26, from: () => centerOf(_list, _area), to: () => centerOf(_coin, _area)),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const AfterSkipButton(),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) => SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: box.maxHeight),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Text('YOUR PROGRESS', textAlign: TextAlign.center, style: AppType.displayL.copyWith(letterSpacing: 4, fontSize: 24)),
                          if (s != null && s.xp > 0) ...[const SizedBox(height: 14), _level(context, s)],
                          if (s != null && s.creditsTotal > 0) ...[const SizedBox(height: 24), ..._credits(context, s, still)],
                          const SizedBox(height: 8),
                        ]),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                BigButton(
                  key: const ValueKey('after-continue'),
                  label: summary == null || stepAfter(summary, AfterStep.rewards) == null ? 'Done' : 'Continue',
                  icon: Icons.check_rounded,
                  onPressed: widget.onDone ?? () => advanceAfterWorkout(context, summary, AfterStep.rewards),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _level(BuildContext context, EarnedRewards s) {
    // Where the bar stood before this workout and where it stands now. (The live total can still be the old one on the first frames.)
    final known = s.xpBefore;
    final now = known == null ? ref.watch(levelProvider) : levelFor(known + s.xp);
    final before = levelFor(known ?? now.totalXp - s.xp);
    final up = s.levelAfter > s.levelBefore;
    final a = before.level == s.levelBefore ? before.progress : 0.0;
    final b = now.level == s.levelAfter ? now.progress : 0.0;
    return AnimatedBuilder(
      animation: _xp,
      builder: (context, _) {
        final v = _xp.value;
        final broke = up && v >= _breaks;
        final level = up && !broke ? s.levelBefore : s.levelAfter;
        final p = gainPhases((!up ? (v - _starts) / (0.9 - _starts) : broke ? (v - _breaks) / (1 - _breaks) : (v - _starts) / (_breaks - _starts)).clamp(0.0, 1.0));
        double at(double t) => !up ? a + (b - a) * t : broke ? b * t : a + (1 - a) * t;
        final earned = Curves.easeOutCubic.transform(((v - 0.05) / 0.8).clamp(0.0, 1.0));
        return Column(children: [
          Burst(
            trigger: broke && v < 1 ? true : null,
            power: BurstPower.big,
            color: AppColors.xp,
            radius: 170,
            edge: 62,
            sparks: 48,
            onImpact: Haptics.celebrate,
            child: Bump(
              trigger: broke,
              scale: 1.3,
              child: LevelFrame(level: level, size: 168, childSize: 108, child: LevelBadge(level: level, size: 108, label: true)),
            ),
          ),
          if (!up) const SizedBox(height: 6) else SizedBox(
            height: 34,
            child: up && broke
                ? Strike(sparks: 0, radius: 1, child: Text('LEVEL UP!', style: TextStyle(fontFamily: 'Oxanium', fontSize: 28, height: 1.1, fontWeight: FontWeight.w800, letterSpacing: 2, color: AppColors.ink(AppColors.xp))))
                : null,
          ),
          Text(
            '+${(s.xp * earned).round()} XP',
            key: const ValueKey('reward-xp'),
            style: AppType.displayXL.copyWith(color: AppColors.ink(AppColors.xp), fontFeatures: AppType.tabular),
          ),
          const SizedBox(height: 10),
          SProgressBar(value: at(p.fill), ghost: at(p.ahead), color: AppColors.xp, height: 12, animate: false),
          const SizedBox(height: 8),
          Text(up && !broke ? ' ' : _ahead(s, now, up), textAlign: TextAlign.center, style: AppType.bodyS.copyWith(fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
          const SizedBox(height: 4),
          Text(s.xpNote, textAlign: TextAlign.center, style: AppType.caption.copyWith(color: AppColors.textSecondary)),
        ]);
      },
    );
  }

  /// A border won with the new level, or else what is left to the next one.
  static String _ahead(EarnedRewards s, LevelInfo now, bool up) {
    final border = LevelBorder.forLevel(s.levelAfter);
    if (up && border.minLevel > s.levelBefore) return 'New level border: ${border.name}';
    return '${now.xpForNext - now.xpIntoLevel} XP to level ${now.level + 1}';
  }

  List<Widget> _credits(BuildContext context, EarnedRewards s, bool still) {
    final t = context.tokens;
    final balance = ref.watch(creditsBalanceProvider).value;
    return [
      Center(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final landed = CoinFlightPainter.landed(_c.value);
            // The coin swells a little with every one it takes in.
            final gulp = landed > 0 && landed < 1 ? 1 + 0.09 * math.sin(landed * _coins * math.pi).abs() : 1.0;
            return Row(mainAxisSize: MainAxisSize.min, children: [
              Burst(
                trigger: landed >= 1 && !still ? true : null,
                color: AppColors.credit,
                power: BurstPower.medium,
                radius: 84,
                sparks: 20,
                onImpact: Haptics.success,
                child: Transform.scale(scale: gulp, child: KeyedSubtree(key: _coin, child: const CoinIcon(size: 36))),
              ),
              const SizedBox(width: 10),
              Text(
                '+${formatCredits((s.creditsTotal * landed).round())}',
                key: const ValueKey('credits-step-total'),
                style: AppType.displayXL.copyWith(color: AppColors.ink(AppColors.credit), fontFeatures: AppType.tabular),
              ),
            ]);
          },
        ),
      ),
      if (balance != null) Text('Balance ${formatCredits(balance)}', textAlign: TextAlign.center, style: AppType.bodyS.copyWith(color: t.textSecondary)),
      const SizedBox(height: 12),
      SCard(
        key: _list,
        child: Column(children: [
          for (final (i, l) in s.credits.indexed)
            FadeUp(
              delay: still ? Duration.zero : Duration(milliseconds: 80 + 70 * i),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l.reason.label, style: AppType.body.copyWith(fontWeight: FontWeight.w600)),
                      if (l.note.isNotEmpty) Text(creditNoteText(l.reason.name, l.note), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.caption.copyWith(color: t.textSecondary)),
                    ]),
                  ),
                  CreditAmount(l.amount, coin: 14),
                ]),
              ),
            ),
        ]),
      ),
    ];
  }

  static const _coins = 9;
}

/// Where the XP of a workout came from, in one line.
String xpBreakdown(SessionSummary s) => [
      '${s.xpSession - s.xpPerk - s.xpGear - s.xpOverride + s.xpPenalty} from sets and PRs',
      if (s.xpOverride > 0) '${s.xpOverride} clean overrides',
      if (s.xpPenalty > 0) '−${s.xpPenalty} ego penalty',
      if (s.creditsPenalty > 0) '−${s.creditsPenalty} credits ego penalty',
      if (s.xpPerk > 0) '${s.xpPerk} ${s.perk?.label ?? 'Spotter'}',
      if (s.xpGear > 0) '${s.xpGear} gear',
      if (s.xpStreak > 0) '${s.xpStreak} streak bonus (${s.streakAfter} days)',
      if (s.xpBonus - s.xpStreak > 0) '${s.xpBonus - s.xpStreak} bonus',
    ].join(' · ');
