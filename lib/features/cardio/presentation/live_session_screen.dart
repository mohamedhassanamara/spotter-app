import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/ui.dart';
import '../../../router.dart';
import '../data/cardio_history_providers.dart';
import '../data/cardio_providers.dart';
import '../data/live_heart_rate.dart';
import '../data/live_session_controller.dart';
import '../domain/live_status.dart';
import '../domain/plan_models.dart';
import '../domain/session_results.dart';
import '../domain/session_text.dart';
import 'live_session_widgets.dart';

/// The session on the phone: readable at arm's length on a machine or a treadmill stand. The heart rate from Apple Health (the Watch's own
/// Workout app writes it) as a huge number with its zone, the zone gauge with the target range, one line of instruction, the current step
/// as a ring with a big countdown, the whole session as a timeline, live stats, the machine level, and big controls. With no fresh heart rate
/// it goes by feel and the timer. Spotter does not touch the Watch.
class LiveSessionScreen extends ConsumerStatefulWidget {
  const LiveSessionScreen({super.key});

  @override
  ConsumerState<LiveSessionScreen> createState() => _LiveSessionScreenState();
}

class _LiveSessionScreenState extends ConsumerState<LiveSessionScreen> with SingleTickerProviderStateMixin {
  /// The checkmark burst on the step ring when a step ends.
  late final AnimationController _burst = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  var _showStatic = false;

  @override
  void dispose() {
    _burst.dispose();
    super.dispose();
  }

  void _stepFinished() {
    if (ref.read(currentCardioSettingsProvider).cueHaptics) HapticFeedback.mediumImpact();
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
          final scale = _showStatic ? 1.0 : (v < 0.35 ? 0.4 + 1.0 * (v / 0.35) : 1.4 - 0.4 * ((v - 0.35) / 0.65));
          final opacity = _showStatic ? 1.0 : (v < 0.6 ? 1.0 : 1 - (v - 0.6) / 0.4);
          return Opacity(
            opacity: opacity.clamp(0.0, 1.0),
            child: Transform.scale(
              scale: scale,
              child: Container(
                key: const ValueKey('live-step-check'),
                width: 64,
                height: 64,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.primary),
                child: const Icon(Icons.check_rounded, color: AppColors.onPrimary, size: 40),
              ),
            ),
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    ref.listen<int?>(liveSessionProvider.select((l) => l?.step.index), (prev, next) {
      if (prev != null && next != null && next != prev) _stepFinished();
    });
    final live = ref.watch(liveSessionProvider);
    final settings = ref.watch(currentCardioSettingsProvider);
    final ctrl = ref.read(liveSessionProvider.notifier);
    if (live == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Session')),
        body: SEmptyState(icon: Icons.directions_run_rounded, title: 'No session running', action: SButton(label: 'Back to Cardio', expand: false, onPressed: () => context.go(Routes.cardio))),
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
    final suggestion = hasLevels ? table.suggestLevel(live.session.modality, mainZone(live.session), live.zones) : null;
    final status = liveStatus(step: s, zones: live.zones, bpm: hr.bpm, hasLevels: hasLevels, ladderStep: live.session.ladderStep);
    final z = live.zones.zone(s.zone);
    final bpmZone = hr.latest == null ? null : zoneNumberFor(live.zones, hr.latest!.bpm);
    // Live stats from the readings seen so far: the share of the time in the target zone, and the average.
    final stats = computeResult(
      session: live.session,
      zones: live.zones,
      samples: ref.read(liveHeartRateProvider.notifier).samples,
      start: live.startedAt,
      elapsedSeconds: live.elapsed.toDouble(),
    );
    final stepFraction = s.seconds == 0 ? 0.0 : step.secondsIn / s.seconds;
    final ringColor = s.byEffort ? AppColors.zone(5) : AppColors.zone(s.zone);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        // Minimize: the session keeps running and the live workout bar shows it above the tab bar.
        leading: SIconButton(
          key: const ValueKey('live-minimize'),
          icon: Icons.keyboard_arrow_down_rounded,
          label: 'Minimize session',
          filled: false,
          size: 44,
          onPressed: () => context.canPop() ? context.pop() : context.go(Routes.cardio),
        ),
        title: Text(sessionTitle(live.session), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.title.copyWith(fontSize: 17)),
        actions: [
          SIconButton(
            key: const ValueKey('live-bigtext'),
            icon: Icons.text_increase_rounded,
            label: big ? 'Normal text size' : 'Big text',
            filled: false,
            color: big ? t.mint : t.textSecondary,
            onPressed: () => ref.read(cardioSettingsControllerProvider).setBigText(!big),
          ),
          SIconButton(
            key: const ValueKey('live-sound'),
            icon: settings.cueSound ? Icons.volume_up_rounded : Icons.volume_off_rounded,
            label: 'Sound cues',
            filled: false,
            color: settings.cueSound ? t.text : t.textSecondary,
            onPressed: () => ref.read(cardioSettingsControllerProvider).setCueSound(!settings.cueSound),
          ),
          SIconButton(
            key: const ValueKey('live-haptics'),
            icon: settings.cueHaptics ? Icons.vibration_rounded : Icons.phone_android_rounded,
            label: 'Haptics',
            filled: false,
            color: settings.cueHaptics ? t.text : t.textSecondary,
            onPressed: () => ref.read(cardioSettingsControllerProvider).setCueHaptics(!settings.cueHaptics),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: LayoutBuilder(builder: (context, c) {
              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(t.screenMargin, 4, t.screenMargin, 8),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: c.maxHeight - 12),
                  child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    // Heart rate hero (long-press: the debug overlay with the Health sync delay).
                    Stack(alignment: Alignment.topRight, children: [
                      Center(
                        child: HrHero(
                          bpm: hr.bpm,
                          lastBpm: hr.latest?.bpm,
                          zone: bpmZone,
                          stale: hr.stale,
                          age: hr.age,
                          big: big,
                          onLongPress: () => ref.read(cardioSettingsControllerProvider).setHrOverlay(!settings.hrOverlay),
                        ),
                      ),
                      if (settings.hrOverlay) Align(alignment: Alignment.topLeft, child: HrDebugOverlay(count: hr.count, lastDelay: hr.lastDelay, stats: hr.delay)),
                    ]),
                    if (hr.noWorkoutHint)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('Start a workout on your Watch to see live heart rate.', key: const ValueKey('live-hr-hint'), textAlign: TextAlign.center, style: AppType.bodyS.copyWith(color: t.textSecondary)),
                      ),
                    const SizedBox(height: 6),
                    ZoneGauge(zones: live.zones, targetZone: s.byEffort ? null : s.zone, bpm: hr.bpm),
                    // The instruction, in the color of what to do.
                    AnimatedContainer(
                      duration: motion(context, Motion.medium),
                      curve: Motion.enter,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(color: hintColor(status.hint).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(Radii.control)),
                      child: AnimatedDefaultTextStyle(
                        duration: motion(context, Motion.medium),
                        textAlign: TextAlign.center,
                        style: AppType.title.copyWith(fontSize: big ? 24 : 19, color: hintColor(status.hint)),
                        child: Text(done ? 'Planned time is up' : status.text, key: const ValueKey('live-guidance'), textAlign: TextAlign.center),
                      ),
                    ),
                    // The current step: name, ring, countdown.
                    Center(
                      child: StepRing(
                        name: done ? 'Done!' : stepName(s),
                        stepIndex: step.index,
                        secondsLeft: done ? 0 : step.secondsLeft,
                        fraction: done ? 1 : stepFraction,
                        color: ringColor,
                        big: big,
                        checkOverlay: _check(),
                      ),
                    ),
                    if (!done)
                      Text(
                        s.byEffort ? (s.kind == StepKind.work ? 'All-out. Effort, not heart rate.' : 'Easy spin: recover fully') : 'Target: ${zoneWord(s.zone)} · ${z.low}–${z.high} bpm',
                        key: const ValueKey('live-target'),
                        textAlign: TextAlign.center,
                        style: AppType.body.copyWith(color: t.textSecondary),
                      ),
                    // The whole session.
                    const SizedBox(height: 6),
                    StepTimeline(steps: live.session.steps, currentIndex: step.index, fraction: stepFraction),
                    Row(children: [
                      Expanded(
                        child: Text(
                          done || step.next == null ? (done ? '' : 'Last step') : 'Next: ${stepName(step.next!)} ${step.next!.byEffort ? '' : mmss(step.next!.seconds)}',
                          key: const ValueKey('live-next'),
                          style: AppType.bodyS.copyWith(color: t.textSecondary),
                        ),
                      ),
                      Text('${mmss(step.totalLeft)} left in total${live.paused ? ' · paused' : ''}', key: const ValueKey('live-total-left'), style: AppType.bodyS.copyWith(color: t.textSecondary)),
                    ]),
                    const SizedBox(height: 6),
                    LiveStatsRow(elapsed: live.elapsed, inZonePct: stats.timeInZonePct, avgHr: stats.avgHr),
                    if (hasLevels && !done) ...[
                      const SizedBox(height: 6),
                      SCard(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        child: Row(children: [
                          SIconButton(key: const ValueKey('live-level-minus'), icon: Icons.remove_rounded, label: 'Level down', onPressed: () => ctrl.setLevel((live.level ?? 5) - 1)),
                          Expanded(
                            child: Column(children: [
                              Text(live.level == null ? 'Level' : 'Level ${live.level!.round()}', key: const ValueKey('live-level'), style: AppType.title.copyWith(fontSize: 20)),
                              if (suggestion != null) Text('Suggested: Level ${suggestion.level.round()}', key: const ValueKey('live-suggestion'), style: AppType.caption.copyWith(color: t.mint)),
                              if (suggestion != null) Text(suggestion.text, textAlign: TextAlign.center, maxLines: 2, style: AppType.caption.copyWith(color: t.textSecondary, fontSize: 11)),
                            ]),
                          ),
                          SIconButton(key: const ValueKey('live-level-plus'), icon: Icons.add_rounded, label: 'Level up', onPressed: () => ctrl.setLevel((live.level ?? 5) + 1)),
                        ]),
                      ),
                    ],
                  ]),
                ),
              );
            }),
          ),
          // Controls: big and always in reach.
          Padding(
            padding: EdgeInsets.fromLTRB(t.screenMargin, 4, t.screenMargin, 12),
            child: Row(children: [
              if (!done) ...[
                Expanded(
                  child: SButton(
                    key: const ValueKey('live-pause'),
                    variant: SButtonVariant.secondary,
                    onPressed: live.paused ? ctrl.resume : ctrl.pause,
                    label: live.paused ? 'Resume' : 'Pause',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SButton(
                    key: const ValueKey('live-skip'),
                    variant: SButtonVariant.secondary,
                    onPressed: ctrl.skipStep,
                    label: 'Skip',
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                flex: done ? 1 : 1,
                child: SButton(
                  key: const ValueKey('live-finish'),
                  onPressed: () => _finish(context, ref, early: !done),
                  label: done ? 'See results' : 'End',
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Future<void> _finish(BuildContext context, WidgetRef ref, {required bool early}) async {
    final ctrl = ref.read(liveSessionProvider.notifier);
    if (early) {
      final choice = await showAppDialog<String>(
        context: context,
        builder: (ctx) => AppDialog(
          title: 'End this session?',
          message: 'What you did so far is saved. You can rate how it went.',
          actions: [
            SButton(key: const ValueKey('live-discard'), label: 'Discard', variant: SButtonVariant.destructive, compact: true, onPressed: () => Navigator.pop(ctx, 'discard')),
            SButton(label: 'Keep going', variant: SButtonVariant.secondary, compact: true, onPressed: () => Navigator.pop(ctx)),
            SButton(key: const ValueKey('live-end-confirm'), label: 'End and save', compact: true, onPressed: () => Navigator.pop(ctx, 'end')),
          ],
        ),
      );
      if (choice == 'discard') {
        await ctrl.discard();
        if (context.mounted) context.go(Routes.cardio);
        return;
      }
      if (choice != 'end') return;
    }
    final id = await ctrl.finish();
    if (context.mounted) context.pushReplacement(Routes.cardioResult(id));
  }
}
