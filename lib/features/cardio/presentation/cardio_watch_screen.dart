import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../data/cardio_providers.dart';
import '../data/cardio_session_repository.dart';
import '../data/cardio_zones.dart';
import '../data/cardio_history_providers.dart';
import '../data/watch_session_actions.dart';
import '../domain/live_session.dart';
import '../domain/plan_models.dart';
import '../domain/watch_workout.dart';

/// "Start it on your Watch": the session was sent to the Watch's Workout app. This screen lists the workout (steps and heart-rate ranges),
/// says how to start it, offers an optional follow-along timer, and takes the results from Apple Health when the Watch workout is done.
/// The Watch is the source of truth: nothing here starts, controls or syncs the running workout.
class CardioWatchScreen extends ConsumerStatefulWidget {
  const CardioWatchScreen({super.key, required this.id});
  final int id;

  @override
  ConsumerState<CardioWatchScreen> createState() => _CardioWatchScreenState();
}

enum _Phase { instructions, looking, waiting }

class _CardioWatchScreenState extends ConsumerState<CardioWatchScreen> {
  CardioRecord? _rec;
  _Phase _phase = _Phase.instructions;
  Timer? _poll;
  var _followFrom = const <DateTime?>[null];
  var _tick = 0;
  Timer? _followTimer;

  @override
  void initState() {
    super.initState();
    ref.read(cardioSessionRepositoryProvider).byId(widget.id).then((r) {
      if (!mounted) return;
      if (r == null || r.finished) {
        context.go(Routes.cardio);
        return;
      }
      setState(() => _rec = r);
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    _followTimer?.cancel();
    super.dispose();
  }

  void _startFollow() {
    setState(() => _followFrom = [ref.read(clockProvider)()]);
    _followTimer?.cancel();
    _followTimer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => _tick++));
  }

  Future<void> _done() async {
    final rec = _rec;
    if (rec == null) return;
    setState(() => _phase = _Phase.looking);
    final ok = await _tryFinish(rec);
    if (ok || !mounted) return;
    setState(() => _phase = _Phase.waiting);
    // The Watch writes its workout to Health when it ends and Health syncs to the phone a little later: keep looking.
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 10), (_) async {
      if (_phase == _Phase.waiting && await _tryFinish(rec)) _poll?.cancel();
    });
  }

  Future<bool> _tryFinish(CardioRecord rec) async {
    final actions = ref.read(watchSessionActionsProvider);
    final w = await actions.findWorkout(rec);
    if (w == null) return false;
    final zones = await actions.zonesOf(rec);
    final id = await actions.finishWith(rec, w, zones);
    if (mounted) context.pushReplacement(Routes.cardioResult(id));
    return true;
  }

  Future<void> _withoutData() async {
    final rec = _rec!;
    final actions = ref.read(watchSessionActionsProvider);
    final id = await actions.finishWithoutData(rec, await actions.zonesOf(rec));
    if (mounted) context.pushReplacement(Routes.cardioResult(id));
  }

  Future<void> _cancel() async {
    final sure = await showAppDialog<bool>(
      context: context,
      builder: (ctx) => AppDialog(
        stacked: true,
        title: 'Cancel this session?',
        message: 'It will be removed from your Watch and not saved.',
        actions: [
          SButton(key: const ValueKey('watch-cancel-confirm'), label: 'Cancel session', variant: SButtonVariant.destructive, background: ctx.tokens.track, onPressed: () => Navigator.pop(ctx, true)),
          SButton(key: const ValueKey('watch-cancel-keep'), label: 'Keep it', variant: SButtonVariant.secondary, background: ctx.tokens.track, onPressed: () => Navigator.pop(ctx, false)),
        ],
      ),
    );
    if (sure != true || _rec == null) return;
    await ref.read(watchSessionActionsProvider).discard(_rec!);
    if (mounted) context.go(Routes.cardio);
  }

  @override
  Widget build(BuildContext context) {
    final rec = _rec;
    final snap = ref.watch(cardioSnapshotProvider).value;
    final settings = ref.watch(currentCardioSettingsProvider);
    if (rec == null || snap == null) return Scaffold(appBar: AppBar(title: const Text('On your Watch')), body: const Center(child: CircularProgressIndicator()));
    final zones = zonesFor(snap, settings, rec.modality);
    final workout = ref.read(watchSessionActionsProvider).workoutFor(rec, zones);
    final busy = _phase == _Phase.looking;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Start it on your Watch'),
        leading: IconButton(key: const ValueKey('watch-close'), icon: const Icon(Icons.close_rounded), tooltip: 'Close (the session stays on your Watch)', onPressed: () => context.go(Routes.cardio)),
      ),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.all(16), children: [
              GameCard(
                accent: AppColors.primary,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Icon(Icons.check_circle_rounded, color: AppColors.primary, size: 20),
                    const SizedBox(width: 8),
                    const Text('Sent to your Watch', style: TextStyle(fontWeight: FontWeight.w700)),
                  ]),
                  const SizedBox(height: 8),
                  Text(workout.name, key: const ValueKey('watch-name'), style: AppType.titleL),
                  const SizedBox(height: 2),
                  Text(
                    '${rec.modality.label} · ${rec.planned.minutes} min${rec.intensity == null ? '' : ' · ${rec.intensity!.label}'}',
                    key: const ValueKey('watch-summary'),
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ]),
              ),
              const SectionHeader('How to start'),
              const _Numbered(1, 'Open the Workout app on your Apple Watch.'),
              _Numbered(2, 'Find the custom workout "${workout.name}" and tap it.'),
              const _Numbered(3, 'Tap Start. The Watch runs the steps, timers, heart-rate alerts and haptics.'),
              const _Numbered(4, 'When you finish, come back here and tap "I\'m done".'),
              const SectionHeader('The workout'),
              _StepList(workout: workout),
              const SectionHeader('Follow along (optional)'),
              _FollowAlong(session: rec.planned, from: _followFrom.first, now: ref.read(clockProvider)(), tick: _tick, onStart: _startFollow),
              const SizedBox(height: 16),
              const Text(
                'Your Watch is the source of truth. Spotter does not connect to the workout while it runs; when you are done it reads the finished workout from Apple Health.',
                key: ValueKey('watch-truth'),
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
              if (_phase == _Phase.waiting) ...[
                const SizedBox(height: 16),
                AppCard(
                  key: const ValueKey('watch-waiting'),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Waiting for your Watch workout', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    const Text('It is not in Apple Health yet. Finish and save the workout on the Watch; it can take a minute to reach the iPhone. Spotter keeps looking.', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                    const SizedBox(height: 8),
                    TextButton(key: const ValueKey('watch-without-data'), onPressed: _withoutData, child: const Text('Finish without heart-rate data')),
                  ]),
                ),
              ],
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SButton(key: const ValueKey('watch-done'), label: _phase == _Phase.waiting ? 'Check again' : "I'm done", expand: true, busy: busy, onPressed: busy ? null : _done),
              TextButton(key: const ValueKey('watch-cancel'), onPressed: _cancel, child: const Text('Cancel session', style: TextStyle(color: AppColors.danger))),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Numbered extends StatelessWidget {
  const _Numbered(this.n, this.text);
  final int n;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.primary)),
            child: Text('$n', style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: 13)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, key: ValueKey('watch-instruction-$n'))),
        ]),
      );
}

String _dur(int s) => s >= 60 && s % 60 == 0 ? '${s ~/ 60} min' : s >= 60 ? '${(s / 60).toStringAsFixed(1)} min' : '$s s';

class _StepList extends StatelessWidget {
  const _StepList({required this.workout});
  final WatchWorkout workout;

  @override
  Widget build(BuildContext context) {
    Widget row(WatchStep s, {String? lead}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Container(width: 4, height: 28, decoration: BoxDecoration(color: AppColors.zone(s.zone.clamp(1, 5)), borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 10),
            Expanded(child: Text('${lead ?? ''}${s.label}', style: const TextStyle(fontWeight: FontWeight.w600))),
            Text('${_dur(s.seconds)} · ${s.range}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          ]),
        );
    return AppCard(
      key: const ValueKey('watch-steps'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (workout.warmup != null) row(workout.warmup!),
        for (final b in workout.blocks) ...[
          if (b.reps > 1) Padding(padding: const EdgeInsets.only(top: 6, bottom: 2), child: Text('${b.reps} ×', style: const TextStyle(color: AppColors.textTertiary, fontWeight: FontWeight.w700, fontSize: 12))),
          for (final s in b.steps) row(s),
        ],
        if (workout.cooldown != null) row(workout.cooldown!),
        const Divider(height: 18),
        Text('Total ${_dur(workout.seconds)}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
      ]),
    );
  }
}

/// A small, optional timer for people who want the step names on the phone too. The person starts it; it does not talk to the Watch.
class _FollowAlong extends StatelessWidget {
  const _FollowAlong({required this.session, required this.from, required this.now, required this.tick, required this.onStart});
  final PlannedSession session;
  final DateTime? from;
  final DateTime now;
  final int tick;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    if (from == null) {
      return AppCard(
        child: Row(children: [
          const Expanded(child: Text('Start this timer together with the Watch if you like to see the step on the phone.', style: TextStyle(color: AppColors.textSecondary, fontSize: 13))),
          const SizedBox(width: 8),
          SizedBox(width: 128, child: SButton(key: const ValueKey('watch-follow-start'), label: 'Start timer', variant: SButtonVariant.secondary, compact: true, expand: true, onPressed: onStart)),
        ]),
      );
    }
    // The clock only advances with the 1 s ticker; elapsed is measured from the start tap.
    final elapsed = DateTime.now().difference(from!).inSeconds;
    final st = liveStepAt(session, elapsed);
    return AppCard(
      key: const ValueKey('watch-follow'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(st.finished ? 'Planned time is up' : st.step.label, key: const ValueKey('watch-follow-step'), style: AppType.title),
        const SizedBox(height: 4),
        Text(st.finished ? 'Finish on your Watch.' : '${_clock(st.secondsLeft)} left in this step', key: const ValueKey('watch-follow-left')),
        if (st.next != null && !st.finished) Padding(padding: const EdgeInsets.only(top: 4), child: Text('Next: ${st.next!.label}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 13))),
      ]),
    );
  }

  static String _clock(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}
