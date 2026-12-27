import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/domain/dates.dart';
import '../../../core/motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../gamification/domain/streaks.dart' show StreakDayMark;
import '../../gamification/presentation/fire_streak.dart';
import '../../gamification/presentation/flames/flame.dart';
import '../../gamification/presentation/streak_week.dart';
import '../../ranks/presentation/rank_sequence_screen.dart';
import '../../ranks/presentation/rank_up_screen.dart';
import '../data/finish_service.dart';
import '../../companion/domain/companion.dart';
import '../../companion/presentation/spotter_reaction.dart';
import '../domain/after_workout.dart';

String routeForStep(AfterStep s) => switch (s) {
      AfterStep.congrats => Routes.summary,
      AfterStep.rank => Routes.rankSequence,
      AfterStep.streak => Routes.streak,
      AfterStep.rewards => Routes.creditsEarned,
    };

/// Goes to the step after [from], or Home after the last one.
void advanceAfterWorkout(BuildContext context, SessionSummary? s, AfterStep from) {
  final next = s == null ? null : stepAfter(s, from);
  if (next == null) {
    context.go(Routes.home);
  } else {
    context.pushReplacement(routeForStep(next));
  }
}

/// "Skip" at the top right of every after-workout screen: straight to Home.
class AfterSkipButton extends StatelessWidget {
  const AfterSkipButton({super.key});

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerRight,
        heightFactor: 1, // one row tall, also when laid over a screen in a Stack
        child: TextButton(key: const ValueKey('after-skip'), onPressed: () => context.go(Routes.home), child: const Text('Skip')),
      );
}

/// Screen 2: the full-screen rank-up when there is one ([rankMoment]), then the overall rank and each lift one by one. Nothing advances by itself: Continue appears when the animations are done.
class RankStepScreen extends ConsumerStatefulWidget {
  const RankStepScreen({super.key});

  @override
  ConsumerState<RankStepScreen> createState() => _RankStepScreenState();
}

class _RankStepScreenState extends ConsumerState<RankStepScreen> {
  late final SessionSummary? _summary = ref.read(lastSummaryProvider);
  late final List<RankChange> _moment = _summary == null ? const [] : rankMoment(_summary);
  late bool _showRankUp = _moment.isNotEmpty;

  @override
  Widget build(BuildContext context) => ColoredBox(color: AppColors.background, child: Swap(id: _showRankUp, fill: true, duration: Motion.medium, child: _step(context)));

  Widget _step(BuildContext context) {
    final summary = _summary;
    final up = summary?.overallRankUp;
    if (_showRankUp) {
      final hero = _moment.first;
      return RankUpScreen(
        changes: _moment,
        onDone: () => setState(() => _showRankUp = false),
        // Spotter has his say once the new badge is there: nothing covers the moment itself.
        top: _spotterBar(CompanionEvent.afterRankUp, {'rank': hero.scope == RankChangeScope.overall ? hero.to : '${hero.name} ${hero.to}'}, rankColor: tierColors[hero.toScore.tier.index]),
      );
    }
    final liftUp = summary?.rankUps.where((r) => r.scope == RankChangeScope.exercise).firstOrNull;
    final gains = summary?.rankGains ?? const <RankChange>[];
    final overall = gains.where((g) => g.scope == RankChangeScope.overall);
    final lifts = gains.where((g) => g.scope == RankChangeScope.exercise);
    return Stack(children: [
      RankSequenceScreen(
        title: 'RANK PROGRESS',
        // Spotter's line (two lines beside a 52 pt mascot) and Skip sit above the title.
        topInset: 84,
        // The overall rank leads; after its rank-up screen it stands there with its new badge while the lifts follow.
        overall: up,
        gains: [if (up == null) ...overall, ...lifts],
        onDone: () => advanceAfterWorkout(context, summary, AfterStep.rank),
      ),
      // Spotter on the left; Skip top right, on the same line as on the other after-workout screens.
      // Positioned, so it is only as tall as its line: the bubble would fill the screen otherwise.
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: liftUp != null && _moment.isEmpty
          ? _spotterBar(CompanionEvent.afterRankUp, {'rank': '${liftUp.name} ${liftUp.to}'}, rankColor: tierColors[liftUp.toScore.tier.index])
          : _spotterBar(CompanionEvent.afterCongrats, {'sets': '${summary?.workingSets ?? 0}'}),
      ),
    ]);
  }

  /// Spotter and Skip along the top of a rank screen.
  Widget _spotterBar(CompanionEvent e, Map<String, String> values, {Color? rankColor}) => SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 16, 0),
            child: Row(children: [
              Expanded(child: SpotterReaction(key: ValueKey('spotter-rank-${e.name}'), event: e, values: values, size: 52, maxLines: 2, rankColor: rankColor)),
              const AfterSkipButton(),
            ]),
          ),
      );
}

/// Screen 3: the streak. Order: the week calendar appears → today's dumbbell stamp lands (haptic) → the flame flares → the number
/// ticks up → Continue appears when the show is over (about two seconds in; a tap anywhere gets there at once).
class StreakStepScreen extends ConsumerStatefulWidget {
  const StreakStepScreen({super.key, this.days, this.onDone});

  /// The streak before and after, and what follows: given by a cardio session. Otherwise both come from the workout just finished.
  final (int, int)? days;
  final VoidCallback? onDone;

  @override
  ConsumerState<StreakStepScreen> createState() => _StreakStepScreenState();
}

class _StreakStepScreenState extends ConsumerState<StreakStepScreen> with SingleTickerProviderStateMixin {
  /// The calendar's part of the show: fade-in, the stamp falling, its landing. The flame ignites right after.
  static const _calendarShow = Duration(milliseconds: 750);

  /// Out until the flame's turn; it also lights the calendar above it.
  final _fire = FlameController(lit: false);
  bool _skipped = false;

  /// A tap anywhere: straight to the end.
  void _skip() {
    if (_over || _skipped) return;
    _stamp.value = 1;
    setState(() => _skipped = true);
  }

  late final AnimationController _stamp = AnimationController(vsync: this, duration: _calendarShow);
  bool _over = false;
  bool _started = false;

  @override
  void dispose() {
    _stamp.dispose();
    _fire.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.days == null ? ref.watch(lastSummaryProvider) : null;
    final days = widget.days ?? (s == null ? null : (s.streakBefore, s.streakAfter));
    final still = reduceMotion(context);
    if (!_started) {
      _started = true;
      if (still) {
        _stamp.value = 1;
      } else {
        _stamp.forward();
      }
    }
    final today = dateOnly(ref.watch(clockProvider)());
    // The workout that was just finished is today's mark, whether or not the history has caught up yet.
    final marks = {...ref.watch(streakMarksProvider), today: StreakDayMark.workout};
    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: _skip,
        child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: SpotterReaction(
                  key: const ValueKey('spotter-streak'),
                  event: CompanionEvent.afterStreak,
                  values: {if (days != null) 'streak': '${days.$2}'},
                  size: 52,
                  maxLines: 2,
                ),
              ),
              const AfterSkipButton(),
            ]),
            const Spacer(),
            Text('STREAK', textAlign: TextAlign.center, style: AppType.displayL.copyWith(letterSpacing: 4, fontSize: 24)),
            const SizedBox(height: 14),
            FlameLight(fire: _fire, center: const Alignment(0, 2.6), reach: 260, radius: Radii.card, child: StreakWeek(marks: marks, today: today, stamp: _stamp)),
            const SizedBox(height: 8),
            if (days != null)
              FireStreak(
                from: days.$1,
                to: days.$2,
                height: 220,
                fire: _fire,
                skip: _skipped,
                startDelay: still ? Duration.zero : const Duration(milliseconds: 650),
                onDone: () => setState(() => _over = true),
              ),
            const Spacer(),
            // The button's place is kept from the start: it fades in when the show is over, nothing jumps.
            SizedBox(
              height: 58,
              child: _over
                  ? FadeUp(child: BigButton(key: const ValueKey('after-continue'), label: 'Continue', icon: Icons.arrow_forward_rounded, onPressed: widget.onDone ?? () => advanceAfterWorkout(context, s, AfterStep.streak)))
                  : null,
            ),
          ]),
        ),
      ),
      ),
    );
  }
}
