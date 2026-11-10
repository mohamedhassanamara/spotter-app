import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../data/cardio_history_providers.dart';
import '../data/cardio_providers.dart';
import '../data/cardio_session_actions.dart';
import '../data/cardio_session_repository.dart';
import '../data/cardio_zones.dart';
import '../domain/live_session.dart';
import '../domain/custom_workout.dart';

/// The phone-only follow-along: the session's steps and a timer, for when the Watch is not at hand. There is no heart rate here (the Watch
/// is what measures it); the session counts as done as planned.
class CardioFollowScreen extends ConsumerStatefulWidget {
  const CardioFollowScreen({super.key, required this.id});
  final int id;

  @override
  ConsumerState<CardioFollowScreen> createState() => _CardioFollowScreenState();
}

class _CardioFollowScreenState extends ConsumerState<CardioFollowScreen> {
  CardioRecord? _rec;
  DateTime? _from;
  Timer? _timer;
  var _tick = 0;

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
    _timer?.cancel();
    super.dispose();
  }

  void _start() {
    setState(() => _from = ref.read(clockProvider)());
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => _tick++));
  }

  Future<void> _done() async {
    final id = await ref.read(cardioFollowActionsProvider).finish(_rec!);
    if (mounted) context.pushReplacement(Routes.cardioResult(id));
  }

  Future<void> _cancel() async {
    final sure = await showAppDialog<bool>(
      context: context,
      builder: (ctx) => AppDialog(
        stacked: true,
        title: 'Cancel this session?',
        message: 'It will not be saved.',
        actions: [
          SButton(key: const ValueKey('follow-cancel-confirm'), label: 'Cancel session', variant: SButtonVariant.destructive, background: ctx.tokens.track, onPressed: () => Navigator.pop(ctx, true)),
          SButton(key: const ValueKey('follow-cancel-keep'), label: 'Keep it', variant: SButtonVariant.secondary, background: ctx.tokens.track, onPressed: () => Navigator.pop(ctx, false)),
        ],
      ),
    );
    if (sure != true || _rec == null) return;
    await ref.read(cardioFollowActionsProvider).discard(_rec!);
    if (mounted) context.go(Routes.cardio);
  }

  @override
  Widget build(BuildContext context) {
    final rec = _rec;
    final snap = ref.watch(cardioSnapshotProvider).value;
    final settings = ref.watch(currentCardioSettingsProvider);
    if (rec == null || snap == null) return Scaffold(appBar: AppBar(title: const Text('Follow along')), body: const Center(child: CircularProgressIndicator()));
    final zones = zonesFor(snap, settings, rec.modality);
    final workout = buildCustomWorkout(rec.planned, zones, rangeBias: rec.rangeBias);
    final elapsed = _from == null ? 0 : DateTime.now().difference(_from!).inSeconds;
    final st = liveStepAt(rec.planned, elapsed);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Follow along'),
        leading: IconButton(key: const ValueKey('follow-close'), icon: const Icon(Icons.close_rounded), onPressed: () => context.go(Routes.cardio)),
      ),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.all(16), children: [
              GameCard(
                accent: AppColors.warning,
                child: Row(children: [
                  const Icon(Icons.info_outline_rounded, color: AppColors.warning, size: 20),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('Phone only: no heart rate', key: ValueKey('follow-label'), style: TextStyle(fontWeight: FontWeight.w700))),
                ]),
              ),
              const SizedBox(height: 12),
              Text(workout.name, key: const ValueKey('follow-name'), style: AppType.titleL),
              Text('${rec.modality.label} · ${rec.planned.minutes} min${rec.intensity == null ? '' : ' · ${rec.intensity!.label}'}', style: const TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: 16),
              if (_from == null)
                SButton(key: const ValueKey('follow-start'), label: 'Start timer', expand: true, onPressed: _start)
              else
                AppCard(
                  key: const ValueKey('follow-timer'),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(st.finished ? 'Planned time is up' : st.step.label, key: const ValueKey('follow-step'), style: AppType.titleL),
                    const SizedBox(height: 4),
                    Text(st.finished ? 'Tap "I\'m done" to save it.' : _clock(st.secondsLeft), key: const ValueKey('follow-left'), style: AppType.titleL.copyWith(fontFeatures: AppType.tabular)),
                    if (st.next != null && !st.finished) Padding(padding: const EdgeInsets.only(top: 4), child: Text('Next: ${st.next!.label}', style: const TextStyle(color: AppColors.textSecondary))),
                  ]),
                ),
              const SectionHeader('The steps'),
              AppCard(
                key: const ValueKey('follow-steps'),
                child: Column(children: [
                  for (final s in workout.flat.take(40))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(children: [
                        Container(width: 4, height: 24, decoration: BoxDecoration(color: AppColors.zone(s.zone.clamp(1, 5)), borderRadius: BorderRadius.circular(2))),
                        const SizedBox(width: 10),
                        Expanded(child: Text(s.label)),
                        Text('${_dur(s.seconds)} · ${s.range}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                      ]),
                    ),
                ]),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SButton(key: const ValueKey('follow-done'), label: "I'm done", expand: true, onPressed: _done),
              TextButton(key: const ValueKey('follow-cancel'), onPressed: _cancel, child: const Text('Cancel session', style: TextStyle(color: AppColors.danger))),
            ]),
          ),
        ]),
      ),
    );
  }

  static String _clock(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  static String _dur(int s) => s >= 60 && s % 60 == 0 ? '${s ~/ 60} min' : s >= 60 ? '${(s / 60).toStringAsFixed(1)} min' : '$s s';
}
