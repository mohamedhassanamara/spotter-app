import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/ui.dart';
import '../../../router.dart';
import '../data/cardio_history_providers.dart';
import '../data/cardio_providers.dart';
import '../data/live_session_controller.dart';
import '../data/watch_session_controller.dart';
import '../domain/watch_messages.dart';
import 'watch_status_card.dart';
import '../domain/live_session.dart';
import '../domain/modality.dart';
import '../domain/plan_models.dart';
import '../domain/session_text.dart';

String _mmss(int s) => '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

/// The phone guide: the current step, its timer, the target in bpm, live heart rate when available, what is next. Works
/// with timers alone (no Watch, no heart rate).
class LiveSessionScreen extends ConsumerStatefulWidget {
  const LiveSessionScreen({super.key});

  @override
  ConsumerState<LiveSessionScreen> createState() => _LiveSessionScreenState();
}

class _LiveSessionScreenState extends ConsumerState<LiveSessionScreen> with SingleTickerProviderStateMixin {
  /// The checkmark burst on the step indicator when a step ends.
  late final AnimationController _burst = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  var _showStatic = false;
  var _ending = false;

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

  @override
  Widget build(BuildContext context) {
    ref.listen<int?>(liveSessionProvider.select((l) => l?.step.index), (prev, next) {
      if (prev != null && next != null && next != prev) _stepFinished();
    });
    // The session ended on the Watch: the phone runs its after-workout flow with the Watch's data.
    ref.listen<bool>(watchSessionProvider.select((w) => w.endedByWatch), (prev, next) {
      if (next && !_ending) _finish(context, ref, early: false, byWatch: true);
    });
    final live = ref.watch(liveSessionProvider);
    final settings = ref.watch(currentCardioSettingsProvider);
    final ctrl = ref.read(liveSessionProvider.notifier);
    if (live == null) {
      return Scaffold(appBar: AppBar(title: const Text('Session')), body: Center(child: FilledButton(onPressed: () => context.go(Routes.cardio), child: const Text('Back to Cardio'))));
    }
    final step = live.step;
    final s = step.step;
    final hr = ref.watch(bestHrProvider);
    final watchInfo = ref.watch(watchSessionProvider);
    final bpm = hr != null && hr.fresh ? hr.bpm : null;
    final g = guidance(step: s, zones: live.zones, bpm: bpm, ladderStep: live.session.ladderStep);
    final byEffort = s.byEffort;
    final z = live.zones.zone(s.zone);
    final table = ref.watch(levelTableProvider);
    final hasLevels = [CardioModality.bike, CardioModality.stairMachine, CardioModality.elliptical].contains(live.session.modality);
    final suggestion = hasLevels ? table.suggestLevel(live.session.modality, mainZone(live.session), live.zones) : null;
    final hintColor = switch (g.hint) { HrHint.inRange => AppColors.primary, HrHint.tooHigh => AppColors.danger, HrHint.tooLow => AppColors.warning, HrHint.none => AppColors.textSecondary };
    final done = live.finished;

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
        title: Text(sessionTitle(live.session), maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(key: const ValueKey('live-sound'), tooltip: 'Sound cues', icon: Icon(settings.cueSound ? Icons.volume_up_rounded : Icons.volume_off_rounded), onPressed: () => ref.read(cardioSettingsControllerProvider).setCueSound(!settings.cueSound)),
          IconButton(key: const ValueKey('live-haptics'), tooltip: 'Haptics', icon: Icon(settings.cueHaptics ? Icons.vibration_rounded : Icons.phone_android_rounded), onPressed: () => ref.read(cardioSettingsControllerProvider).setCueHaptics(!settings.cueHaptics)),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // The bar advances smoothly between the one-second ticks.
            SProgressBar(
              key: const ValueKey('live-progress'),
              value: live.session.seconds == 0 ? 0.0 : (live.elapsed / live.session.seconds).clamp(0.0, 1.0),
              height: 8,
              semanticLabel: 'Session progress',
            ),
            const SizedBox(height: 6),
            Text('${_mmss(step.totalLeft)} left in total${live.paused ? ' · paused' : ''}', key: const ValueKey('live-total-left'), style: AppType.caption.copyWith(color: AppColors.textSecondary)),
            const WatchStatusCard(),
            const Spacer(),
            // The step indicator: the name, with a checkmark that bursts out of it when the step ends.
            Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
              Text(done ? 'Done!' : stepName(s), key: const ValueKey('live-step-name'), textAlign: TextAlign.center, style: AppType.titleL.copyWith(fontSize: 34)),
              AnimatedBuilder(
                animation: _burst,
                builder: (context, _) {
                  final v = _burst.value;
                  final visible = _showStatic || (v > 0 && v < 1);
                  if (!visible) return const SizedBox.shrink();
                  final scale = _showStatic ? 1.0 : (v < 0.35 ? 0.4 + 1.0 * (v / 0.35) : 1.4 - 0.4 * ((v - 0.35) / 0.65));
                  final opacity = _showStatic ? 1.0 : (v < 0.6 ? 1.0 : 1 - (v - 0.6) / 0.4);
                  return Positioned(
                    right: 0,
                    child: Opacity(
                      opacity: opacity.clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: scale,
                        child: Container(key: const ValueKey('live-step-check'), width: 44, height: 44, decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.primary), child: const Icon(Icons.check_rounded, color: AppColors.onPrimary, size: 30)),
                      ),
                    ),
                  );
                },
              ),
            ]),
            const SizedBox(height: 4),
            Text(done ? '' : _mmss(step.secondsLeft), key: const ValueKey('live-step-timer'), textAlign: TextAlign.center, style: AppType.displayXL.copyWith(fontSize: 88, height: 1)),
            const SizedBox(height: 16),
            if (!done)
              SCard(
                child: Column(children: [
                  // The zone's color hint: a small colored band naming the zone.
                  if (!byEffort)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Pill('Zone ${s.zone}', color: AppColors.zone(s.zone)),
                    ),
                  Text(byEffort ? (s.kind == StepKind.work ? 'All-out. Effort, not heart rate.' : 'Easy spin: recover fully') : '${zoneWord(s.zone)} · ${z.low}–${z.high} bpm', key: const ValueKey('live-target'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                  if (!byEffort) Text(effortCue(s.zone), style: const TextStyle(color: AppColors.textSecondary)),
                  const SizedBox(height: 8),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.favorite_rounded, color: bpm == null ? AppColors.textTertiary : hintColor, size: 20),
                    const SizedBox(width: 6),
                    Text(bpm == null ? 'No heart rate yet' : '${bpm.round()} bpm', key: const ValueKey('live-hr'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
                  ]),
                  if (hr != null && hr.bpm != null) Text(hr.source == HrSource.watch ? 'from your Watch · ${hr.age.inSeconds} s ago${watchInfo.latency.inSeconds >= 3 ? ' (delayed ${watchInfo.latency.inSeconds} s)' : ''}' : '${hr.age.inSeconds} s ago · Health is a little behind, so go by feel too', key: const ValueKey('live-hr-age'), style: const TextStyle(fontSize: 11, color: AppColors.textTertiary)),
                  const SizedBox(height: 6),
                  Text(g.text, key: const ValueKey('live-guidance'), textAlign: TextAlign.center, style: TextStyle(color: hintColor)),
                ]),
              ),
            const SizedBox(height: 10),
            if (!done && step.next != null) Text('Next: ${stepName(step.next!)} ${step.next!.byEffort ? '' : _mmss(step.next!.seconds)}', key: const ValueKey('live-next'), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary)),
            if (hasLevels && !done) ...[
              const SizedBox(height: 10),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                IconButton(key: const ValueKey('live-level-minus'), icon: const Icon(Icons.remove_circle_outline), onPressed: () => ctrl.setLevel((live.level ?? 5) - 1)),
                Column(children: [
                  Text(live.level == null ? 'Level' : 'Level ${live.level!.round()}', key: const ValueKey('live-level'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                  if (suggestion != null) Text(suggestion.text, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                ]),
                IconButton(key: const ValueKey('live-level-plus'), icon: const Icon(Icons.add_circle_outline), onPressed: () => ctrl.setLevel((live.level ?? 5) + 1)),
              ]),
            ],
            const Spacer(),
            Row(children: [
              if (!done)
                Expanded(child: SButton(key: const ValueKey('live-pause'), variant: SButtonVariant.secondary, onPressed: live.paused ? ctrl.resume : ctrl.pause, icon: live.paused ? Icons.play_arrow_rounded : Icons.pause_rounded, label: live.paused ? 'Resume' : 'Pause')),
              if (!done) const SizedBox(width: 12),
              Expanded(
                child: SButton(
                  key: const ValueKey('live-finish'),
                  onPressed: () => _finish(context, ref, early: !done),
                  label: done ? 'See results' : 'End session',
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  Future<void> _finish(BuildContext context, WidgetRef ref, {required bool early, bool byWatch = false}) async {
    if (_ending) return;
    final ctrl = ref.read(liveSessionProvider.notifier);
    final watch = ref.read(watchSessionProvider.notifier);
    if (early) {
      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('End this session?'),
          content: const Text('What you did so far is saved. You can rate how it went.'),
          actions: [
            TextButton(key: const ValueKey('live-discard'), onPressed: () => Navigator.pop(ctx, 'discard'), child: const Text('Discard')),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Keep going')),
            TextButton(key: const ValueKey('live-end-confirm'), onPressed: () => Navigator.pop(ctx, 'end'), child: const Text('End and save')),
          ],
        ),
      );
      if (choice == 'discard') {
        _ending = true;
        await watch.discard();
        await ctrl.discard();
        if (context.mounted) context.go(Routes.cardio);
        return;
      }
      if (choice != 'end') return;
    }
    _ending = true;
    if (byWatch) {
      await watch.waitUntilSaved();
      // The Watch discarded the session: nothing to show here.
      if (ref.read(watchSessionProvider).latest?.phase == WatchPhase.discarded) {
        watch.finishFollowing();
        await ctrl.discard();
        if (context.mounted) context.go(Routes.cardio);
        return;
      }
      watch.finishFollowing();
    } else {
      // Ending here: the Watch ends and saves too (once), and the phone waits a moment for it before reading the data.
      await watch.endAndWait();
    }
    final id = await ctrl.finish();
    if (context.mounted) context.pushReplacement(Routes.cardioResult(id));
  }
}
