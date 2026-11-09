import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/ui.dart';
import '../../../router.dart';
import '../data/cardio_history_providers.dart';
import '../data/cardio_providers.dart';
import '../data/cardio_settings.dart';
import '../data/live_heart_rate.dart';
import '../data/live_session_controller.dart';
import '../domain/live_session.dart';
import '../domain/live_status.dart';
import '../domain/plan_models.dart';
import '../domain/session_results.dart';
import '../domain/session_text.dart';
import '../domain/zones.dart';
import 'live_display_menu.dart';
import 'live_layout.dart';
import 'live_session_widgets.dart';

/// The session on the phone: readable at arm's length on a machine or a treadmill stand, and never scrolling. Everything is sized from the
/// space that is there ([LiveMetrics]): the heart rate from Apple Health (the Watch's own Workout app writes it) as a big number with its zone,
/// the zone gauge with the target range, one line of instruction, the current step as a thin ring with a big countdown, the whole session as a
/// timeline, live stats, the machine level, and big controls. With no heart rate it collapses to one quiet line and goes by feel and the timer.
/// Portrait is one column; landscape two (heart rate on the left, step and controls on the right). The rotation is the person's choice
/// (Display menu) and applies to this screen only. Spotter does not touch the Watch.
class LiveSessionScreen extends ConsumerStatefulWidget {
  const LiveSessionScreen({super.key});

  @override
  ConsumerState<LiveSessionScreen> createState() => _LiveSessionScreenState();
}

/// Only this screen may rotate: the rest of the app is portrait (main.dart).
void applyLiveOrientation(LiveOrientation o) =>
    SystemChrome.setPreferredOrientations(switch (o) {
      LiveOrientation.portrait => const [DeviceOrientation.portraitUp],
      LiveOrientation.landscape => const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ],
      LiveOrientation.auto => const [
        DeviceOrientation.portraitUp,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ],
    });

void restorePortrait() =>
    SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);

class _LiveSessionScreenState extends ConsumerState<LiveSessionScreen>
    with SingleTickerProviderStateMixin {
  /// The checkmark burst on the step ring when a step ends.
  late final AnimationController _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  var _showStatic = false;

  @override
  void initState() {
    super.initState();
    if (ref.read(liveSessionProvider) != null) {
      applyLiveOrientation(ref.read(currentCardioSettingsProvider).orientation);
    }
  }

  @override
  void dispose() {
    restorePortrait();
    _burst.dispose();
    super.dispose();
  }

  void _stepFinished() {
    if (ref.read(currentCardioSettingsProvider).cueHaptics) {
      HapticFeedback.mediumImpact();
    }
    if (reduceMotion(context)) {
      // Reduce Motion: the checkmark simply appears for a moment.
      setState(() => _showStatic = true);
      Future<void>.delayed(const Duration(milliseconds: 900), () {
        if (mounted) setState(() => _showStatic = false);
      });
    } else {
      _burst.forward(from: 0);
    }
  }

  Widget _check() => AnimatedBuilder(
    animation: _burst,
    builder: (context, _) {
      final v = _burst.value;
      final visible = _showStatic || (v > 0 && v < 1);
      if (!visible) return const SizedBox.shrink();
      final scale = _showStatic
          ? 1.0
          : (v < 0.35
                ? 0.4 + 1.0 * (v / 0.35)
                : 1.4 - 0.4 * ((v - 0.35) / 0.65));
      final opacity = _showStatic ? 1.0 : (v < 0.6 ? 1.0 : 1 - (v - 0.6) / 0.4);
      return Opacity(
        opacity: opacity.clamp(0.0, 1.0),
        child: Transform.scale(
          scale: scale,
          child: Container(
            key: const ValueKey('live-step-check'),
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary,
            ),
            child: const Icon(
              Icons.check_rounded,
              color: AppColors.onPrimary,
              size: 40,
            ),
          ),
        ),
      );
    },
  );

  void _minimize() {
    restorePortrait();
    context.canPop() ? context.pop() : context.go(Routes.cardio);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int?>(liveSessionProvider.select((l) => l?.step.index), (
      prev,
      next,
    ) {
      if (prev != null && next != null && next != prev) _stepFinished();
    });
    ref.listen<LiveOrientation>(
      currentCardioSettingsProvider.select((s) => s.orientation),
      (prev, next) {
        if (ref.read(liveSessionProvider) != null) applyLiveOrientation(next);
      },
    );
    final live = ref.watch(liveSessionProvider);
    final settings = ref.watch(currentCardioSettingsProvider);
    final ctrl = ref.read(liveSessionProvider.notifier);
    if (live == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Session')),
        body: SEmptyState(
          icon: Icons.directions_run_rounded,
          title: 'No session running',
          action: SButton(
            label: 'Back to Cardio',
            expand: false,
            onPressed: () => context.go(Routes.cardio),
          ),
        ),
      );
    }
    final t = context.tokens;
    final hr = ref.watch(liveHeartRateProvider);
    final step = live.step;
    final s = step.step;
    final done = live.finished;
    final big = settings.bigText;
    final hasLevels = modalityHasLevels(live.session.modality);
    final table = ref.watch(levelTableProvider);
    final suggestion = hasLevels
        ? table.suggestLevel(
            live.session.modality,
            mainZone(live.session),
            live.zones,
          )
        : null;
    final status = liveStatus(
      step: s,
      zones: live.zones,
      bpm: hr.bpm,
      hasLevels: hasLevels,
      ladderStep: live.session.ladderStep,
    );
    final z = live.zones.zone(s.zone);
    final bpmZone = hr.latest == null
        ? null
        : zoneNumberFor(live.zones, hr.latest!.bpm);
    // Live stats from the readings seen so far: the share of the time in the target zone, and the average.
    final stats = computeResult(
      session: live.session,
      zones: live.zones,
      samples: ref.read(liveHeartRateProvider.notifier).samples,
      start: live.startedAt,
      elapsedSeconds: live.elapsed.toDouble(),
    );
    // The ring and the timeline glide to where the step will be one second from now, so they move continuously and agree with the timer.
    final progress = s.seconds == 0
        ? 0.0
        : (done ? 1.0 : (step.secondsIn + (live.paused ? 0 : 1)) / s.seconds)
              .clamp(0.0, 1.0);
    final ringColor = s.byEffort ? AppColors.zone(5) : AppColors.zone(s.zone);
    final hasHr = hr.latest != null;
    final showLevel = hasLevels && !done;

    final parts = _Parts(
      live: live,
      hr: hr,
      hasHr: hasHr,
      bpmZone: bpmZone,
      big: big,
      overlay: settings.hrOverlay,
      zone: z,
      step: step,
      done: done,
      progress: progress,
      ringColor: ringColor,
      statusText: done ? 'Planned time is up' : status.text,
      statusColor: done ? t.mint : hintColor(status.hint),
      statusIcon: done ? Icons.check_circle_rounded : hintIcon(status.hint),
      suggestionLevel: suggestion?.level.round(),
      showLevel: showLevel,
      stats: stats,
      check: _check(),
      onLongPressHr: () => ref
          .read(cardioSettingsControllerProvider)
          .setHrOverlay(!settings.hrOverlay),
      onLevel: (delta) => ctrl.setLevel((live.level ?? 5) + delta),
      onPause: live.paused ? ctrl.resume : ctrl.pause,
      onSkip: ctrl.skipStep,
      onFinish: () => _finish(context, ref, early: !done),
    );

    return Scaffold(
      body: SafeArea(
        // The layout is sized for the text as designed; a very large system text size must not push things off the screen.
        child: MediaQuery.withClampedTextScaling(
          minScaleFactor: 1,
          maxScaleFactor: 1.15,
          child: Column(
            children: [
              _header(live),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, c) {
                    final margin = t.screenMargin;
                    final landscape = c.maxWidth > c.maxHeight;
                    final target = LiveMetrics.compute(
                      width: c.maxWidth - 2 * margin,
                      height: c.maxHeight - 12,
                      landscape: landscape,
                      hasHr: hasHr,
                      hasLevel: showLevel,
                      big: big,
                    );
                    return Padding(
                      padding: EdgeInsets.fromLTRB(margin, 4, margin, 8),
                      // Keyed by the layout: a rotation restarts the sizes instead of gliding from the other layout's.
                      child: TweenAnimationBuilder<LiveMetrics>(
                        key: ValueKey(landscape),
                        tween: LiveMetricsTween(end: target),
                        duration: motion(context, Motion.medium),
                        curve: Motion.enter,
                        builder: (context, m, _) {
                          final body = landscape
                              ? parts.landscape(context, m, target)
                              : parts.portrait(context, m, target);
                          final sized = SizedBox(
                            width: target.width,
                            height: target.height,
                            child: body,
                          );
                          // Last resort: nothing fits (huge accessibility text): the whole screen shrinks a little.
                          return target.scale < 1
                              ? FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.topCenter,
                                  child: sized,
                                )
                              : sized;
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The header: the minimize chevron, the full session name on up to two lines, and the Display menu.
  Widget _header(LiveSession live) {
    return SizedBox(
      height: 52,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            // Minimize: the session keeps running and the live workout bar shows it above the tab bar.
            SIconButton(
              key: const ValueKey('live-minimize'),
              icon: Icons.keyboard_arrow_down_rounded,
              label: 'Minimize session',
              filled: false,
              size: 44,
              onPressed: _minimize,
            ),
            Expanded(
              child: Text(
                sessionHeadline(live.session),
                key: const ValueKey('live-title'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppType.title.copyWith(fontSize: 15, height: 1.15),
              ),
            ),
            SIconButton(
              key: const ValueKey('live-menu'),
              icon: Icons.more_horiz_rounded,
              label: 'Display menu',
              filled: false,
              size: 44,
              onPressed: () => showLiveDisplayMenu(context),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _finish(
    BuildContext context,
    WidgetRef ref, {
    required bool early,
  }) async {
    final ctrl = ref.read(liveSessionProvider.notifier);
    if (early) {
      // Full-width stacked buttons with complete labels (a little shorter in landscape, where the height is scarce).
      final compact = MediaQuery.sizeOf(context).height < 500;
      final choice = await showAppDialog<String>(
        context: context,
        builder: (ctx) => AppDialog(
          stacked: true,
          title: 'End this session?',
          message: 'What you did so far is saved. You can rate how it went.',
          actions: [
            SButton(
              key: const ValueKey('live-end-confirm'),
              label: 'End and rate',
              compact: compact,
              onPressed: () => Navigator.pop(ctx, 'end'),
            ),
            SButton(
              key: const ValueKey('live-keep-going'),
              label: 'Keep going',
              variant: SButtonVariant.secondary,
              background: context.tokens.track,
              compact: compact,
              onPressed: () => Navigator.pop(ctx),
            ),
            SButton(
              key: const ValueKey('live-discard'),
              label: 'Discard session',
              variant: SButtonVariant.destructive,
              background: context.tokens.track,
              compact: compact,
              onPressed: () => Navigator.pop(ctx, 'discard'),
            ),
          ],
        ),
      );
      if (choice == 'discard') {
        if (!context.mounted) return;
        final sure = await showAppDialog<bool>(
          context: context,
          builder: (ctx) => AppDialog(
            stacked: true,
            title: 'Discard this session?',
            message: 'It will not be saved, and this cannot be undone.',
            actions: [
              SButton(
                key: const ValueKey('live-discard-confirm'),
                label: 'Discard session',
                variant: SButtonVariant.destructive,
                background: context.tokens.track,
                compact: compact,
                onPressed: () => Navigator.pop(ctx, true),
              ),
              SButton(
                key: const ValueKey('live-discard-cancel'),
                label: 'Keep going',
                variant: SButtonVariant.secondary,
                background: context.tokens.track,
                compact: compact,
                onPressed: () => Navigator.pop(ctx, false),
              ),
            ],
          ),
        );
        if (sure != true) return;
        restorePortrait();
        await ctrl.discard();
        if (context.mounted) context.go(Routes.cardio);
        return;
      }
      if (choice != 'end') return;
    }
    restorePortrait();
    final id = await ctrl.finish();
    if (context.mounted) context.pushReplacement(Routes.cardioResult(id));
  }
}

/// What the layouts show (portrait: one column; landscape: two), with every size taken from the [LiveMetrics].
class _Parts {
  const _Parts({
    required this.live,
    required this.hr,
    required this.hasHr,
    required this.bpmZone,
    required this.big,
    required this.overlay,
    required this.zone,
    required this.step,
    required this.done,
    required this.progress,
    required this.ringColor,
    required this.statusText,
    required this.statusColor,
    required this.statusIcon,
    required this.suggestionLevel,
    required this.showLevel,
    required this.stats,
    required this.check,
    required this.onLongPressHr,
    required this.onLevel,
    required this.onPause,
    required this.onSkip,
    required this.onFinish,
  });

  final LiveSession live;
  final LiveHrState hr;
  final bool hasHr;
  final int? bpmZone;
  final bool big, overlay, done, showLevel;
  final HrZone zone;
  final LiveStep step;
  final double progress;
  final Color ringColor;
  final String statusText;
  final Color statusColor;
  final IconData statusIcon;
  final int? suggestionLevel;
  final SessionResult stats;
  final Widget check;
  final VoidCallback onLongPressHr;
  final void Function(double delta) onLevel;
  final VoidCallback onPause;
  final VoidCallback onSkip;
  final VoidCallback onFinish;

  SessionStep get _s => step.step;

  Widget portrait(BuildContext context, LiveMetrics m, LiveMetrics end) {
    Widget gap() => SizedBox(height: m.gap);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _hero(context, m),
        gap(),
        _gauge(),
        gap(),
        _pill(m),
        gap(),
        _stepBlock(context, m, end),
        gap(),
        _timelineBlock(context, m),
        gap(),
        _stats(m, end),
        if (showLevel) ...[gap(), _level(context, m, end)],
        const Spacer(),
        _controls(m),
      ],
    );
  }

  Widget landscape(BuildContext context, LiveMetrics m, LiveMetrics end) {
    Widget gap() => SizedBox(height: m.gap);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _hero(context, m),
              gap(),
              _gauge(),
              gap(),
              _pill(m),
              gap(),
              _stats(m, end),
              if (showLevel) ...[gap(), _level(context, m, end)],
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _stepBlock(context, m, end),
              gap(),
              _timelineBlock(context, m),
              const Spacer(),
              _controls(m),
            ],
          ),
        ),
      ],
    );
  }

  /// The heart rate: a hero with the number, or one quiet line while there is none (it expands with an animation when a reading arrives).
  Widget _hero(BuildContext context, LiveMetrics m) {
    return Stack(
      children: [
        FixedHeight(
          height: m.hrH,
          child: AnimatedSwitcher(
            duration: motion(context, Motion.medium),
            switchInCurve: Motion.enter,
            switchOutCurve: Motion.exit,
            child: hasHr
                ? HrHero(
                    key: const ValueKey('hero'),
                    bpm: hr.bpm,
                    lastBpm: hr.latest?.bpm,
                    zone: bpmZone,
                    stale: hr.stale,
                    age: hr.age,
                    fontSize: m.hrFont,
                    big: big,
                    onLongPress: onLongPressHr,
                  )
                : HrWaitingRow(
                    key: const ValueKey('waiting'),
                    noWorkoutHint: hr.noWorkoutHint,
                  ),
          ),
        ),
        if (overlay)
          Align(
            alignment: Alignment.topLeft,
            child: HrDebugOverlay(
              count: hr.count,
              lastDelay: hr.lastDelay,
              stats: hr.delay,
            ),
          ),
      ],
    );
  }

  Widget _gauge() => ZoneGauge(
    zones: live.zones,
    targetZone: _s.byEffort ? null : _s.zone,
    bpm: hr.bpm,
  );

  /// The instruction as a pill in the color of what to do.
  Widget _pill(LiveMetrics m) => SizedBox(
    height: m.pill,
    child: StatusPill(
      text: statusText,
      color: statusColor,
      icon: statusIcon,
      height: m.pill,
      big: big,
    ),
  );

  /// The step: the ring (name inside, countdown) and the step line under it (the target; with "Level 7 suggested" when space is tight).
  Widget _stepBlock(BuildContext context, LiveMetrics m, LiveMetrics end) {
    final t = context.tokens;
    final s = _s;
    final merged = end.levelCompact && showLevel && suggestionLevel != null;
    final targetText = s.byEffort
        ? (s.kind == StepKind.work
              ? 'All-out. Effort, not heart rate.'
              : 'Easy spin: recover fully')
        : 'Target: ${zoneWord(s.zone)} · ${zone.low}–${zone.high} bpm';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: m.ring,
          child: Center(
            child: StepRing(
              name: done ? 'Done!' : stepName(s),
              stepIndex: step.index,
              secondsLeft: done ? 0 : step.secondsLeft,
              progress: progress,
              color: ringColor,
              size: m.ring,
              checkOverlay: check,
            ),
          ),
        ),
        const SizedBox(height: 2),
        FixedHeight(
          height: m.target,
          child: done
              ? const SizedBox.shrink()
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        targetText,
                        key: const ValueKey('live-target'),
                        style: AppType.bodyS.copyWith(
                          color: t.textSecondary,
                          fontSize: big ? 16 : 14,
                        ),
                      ),
                      if (merged)
                        Text(
                          '  ·  Level $suggestionLevel suggested',
                          key: const ValueKey('live-suggestion'),
                          style: AppType.bodyS.copyWith(
                            color: t.mint,
                            fontSize: big ? 16 : 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  /// The whole session as labeled segments, and under it what comes next and how much is left.
  Widget _timelineBlock(BuildContext context, LiveMetrics m) {
    final t = context.tokens;
    final next = step.next;
    final nextText = done || next == null
        ? (done ? '' : 'Last step')
        : 'Next: ${stepName(next)} ${next.byEffort ? '' : mmss(next.seconds)}';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        StepTimeline(
          steps: live.session.steps,
          currentIndex: step.index,
          fraction: progress,
          height: m.timeline,
        ),
        const SizedBox(height: 4),
        FixedHeight(
          height: m.next,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  nextText,
                  key: const ValueKey('live-next'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.bodyS.copyWith(color: t.textSecondary),
                ),
              ),
              Text(
                '${mmss(step.totalLeft)} left in total${live.paused ? ' · paused' : ''}',
                key: const ValueKey('live-total-left'),
                maxLines: 1,
                style: AppType.bodyS.copyWith(color: t.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _stats(LiveMetrics m, LiveMetrics end) => FixedHeight(
    height: m.stats,
    child: LiveStatsRow(
      elapsed: live.elapsed,
      inZonePct: stats.timeInZonePct,
      avgHr: stats.avgHr,
      compact: end.statsCompact,
    ),
  );

  Widget _level(BuildContext context, LiveMetrics m, LiveMetrics end) =>
      FixedHeight(
        height: m.level,
        child: SizedBox(
          height: m.level,
          child: LevelRow(
            level: live.level,
            suggestedLevel: suggestionLevel,
            compact: end.levelCompact,
            onMinus: () => onLevel(-1),
            onPlus: () => onLevel(1),
          ),
        ),
      );

  Widget _controls(LiveMetrics m) {
    final compact = m.button < 50;
    return SizedBox(
      height: m.button,
      child: Row(
        children: [
          if (!done) ...[
            Expanded(
              child: SButton(
                key: const ValueKey('live-pause'),
                variant: SButtonVariant.secondary,
                compact: compact,
                onPressed: onPause,
                label: live.paused ? 'Resume' : 'Pause',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SButton(
                key: const ValueKey('live-skip'),
                variant: SButtonVariant.secondary,
                compact: compact,
                onPressed: onSkip,
                label: 'Skip',
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: SButton(
              key: const ValueKey('live-finish'),
              compact: compact,
              onPressed: onFinish,
              label: done ? 'See results' : 'End',
            ),
          ),
        ],
      ),
    );
  }
}
