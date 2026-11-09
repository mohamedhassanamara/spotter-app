import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../data/watch_providers.dart';
import '../domain/watch_mirror.dart';

/// A workout running on the Watch, mirrored live (read only): routine, current exercise, the sets as they are logged, the rest countdown,
/// heart rate and elapsed time. Nothing here controls the Watch.
class WatchLiveScreen extends ConsumerStatefulWidget {
  const WatchLiveScreen({super.key});

  @override
  ConsumerState<WatchLiveScreen> createState() => _WatchLiveScreenState();
}

class _WatchLiveScreenState extends ConsumerState<WatchLiveScreen> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => mounted ? setState(() {}) : null);
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  static String _clock(int s) => '${(s ~/ 3600) > 0 ? '${s ~/ 3600}:' : ''}${((s % 3600) ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(mirrorProvider);
    final now = ref.watch(clockProvider)();
    final s = view.state;
    if (s == null) {
      return Scaffold(appBar: AppBar(title: const Text('Live from your Watch')), body: const Center(child: Text('No workout is running on your Watch.', key: ValueKey('watch-live-none'))));
    }
    final elapsed = s.live && s.phase == 'running' ? s.elapsed + now.difference(s.receivedAt).inSeconds : s.elapsed;
    final restLeft = s.rest == null ? 0 : s.rest!.endsAt.difference(now).inSeconds;
    final stale = view.staleAt(now);
    final byExercise = <int, List<MirrorSet>>{};
    for (final x in s.sets) {
      (byExercise[x.exercise] ??= []).add(x);
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Live from your Watch'),
        leading: IconButton(key: const ValueKey('watch-live-close'), icon: const Icon(Icons.keyboard_arrow_down_rounded), onPressed: () => context.canPop() ? context.pop() : context.go(Routes.home)),
      ),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          GameCard(
            accent: AppColors.primary,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.watch_rounded, size: 18, color: AppColors.primary),
                const SizedBox(width: 6),
                Text(s.over ? 'Finished on your Watch' : s.phase == 'paused' ? 'Paused on your Watch' : 'Running on your Watch', key: const ValueKey('watch-live-phase'), style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
              const SizedBox(height: 8),
              Text(s.title, key: const ValueKey('watch-live-title'), style: AppType.titleL),
              const SizedBox(height: 8),
              Row(children: [
                _Stat(key: const ValueKey('watch-live-elapsed'), label: 'Time', value: _clock(elapsed)),
                const SizedBox(width: 12),
                _Stat(key: const ValueKey('watch-live-hr'), label: 'Heart rate', value: s.hr == null ? '–' : '${s.hr!.round()}'),
              ]),
            ]),
          ),
          if (stale)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text('Reconnecting… the Watch keeps recording and will catch the phone up.', key: const ValueKey('watch-live-stale'), style: const TextStyle(color: AppColors.warning, fontSize: 13)),
            ),
          if (s.over)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(s.phase == 'discarded' ? 'The workout was discarded on the Watch.' : 'Saved on the Watch. Your results arrive here in a moment.', key: const ValueKey('watch-live-over'), style: const TextStyle(color: AppColors.textSecondary)),
            ),
          if (s.live && s.step != null) ...[
            const SectionHeader('Now'),
            AppCard(
              key: const ValueKey('watch-live-cardio'),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.step!.name, key: const ValueKey('watch-live-step'), style: AppType.titleL),
                const SizedBox(height: 4),
                Text(_clock(math.max(0, s.step!.left - now.difference(s.receivedAt).inSeconds * (s.phase == 'running' ? 1 : 0))), key: const ValueKey('watch-live-left'), style: AppType.number.copyWith(fontSize: 40)),
                const SizedBox(height: 6),
                SProgressBar(value: s.step!.total == 0 ? 0 : 1 - (s.step!.left / s.step!.total).clamp(0.0, 1.0), color: AppColors.zone(s.step!.zone.clamp(1, 5))),
                const SizedBox(height: 8),
                Text(s.step!.low == null ? 'By effort' : 'Target ${s.step!.low}–${s.step!.high} bpm', key: const ValueKey('watch-live-target'), style: const TextStyle(color: AppColors.textSecondary)),
                if (s.step!.next != null) Text('Next: ${s.step!.next}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              ]),
            ),
          ] else if (s.live && s.exerciseName.isNotEmpty) ...[
            const SectionHeader('Now'),
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.exerciseName, key: const ValueKey('watch-live-exercise'), style: AppType.title),
                Text('Exercise ${s.exerciseIndex + 1} of ${s.exerciseCount} · Set ${s.setNumber} of ${s.setsTotal}', style: const TextStyle(color: AppColors.textSecondary)),
                if (restLeft > 0) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Rest ${_clock(restLeft)}', key: const ValueKey('watch-live-rest'), style: const TextStyle(color: AppColors.accent, fontWeight: FontWeight.w700))),
              ]),
            ),
          ],
          if (byExercise.isNotEmpty) ...[
            const SectionHeader('Logged'),
            AppCard(
              key: const ValueKey('watch-live-sets'),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final e in byExercise.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Wrap(spacing: 8, runSpacing: 4, children: [
                      for (final x in e.value)
                        Chip(label: Text('${x.warmup ? 'W ' : ''}${_kg(x.weight)} × ${x.reps}${x.effort == null ? '' : ' · ${x.effort == 0 ? 'F' : x.effort == 3 ? '3+' : x.effort}'}')),
                    ]),
                  ),
              ]),
            ),
          ],
          const SizedBox(height: 16),
          const Text('Read only: the Watch is running this workout.', style: TextStyle(color: AppColors.textTertiary, fontSize: 12)),
          if (s.over) TextButton(key: const ValueKey('watch-live-dismiss'), onPressed: () { ref.read(mirrorProvider.notifier).clear(); context.go(Routes.home); }, child: const Text('Close')),
        ]),
      ),
    );
  }

  static String _kg(double w) => w == w.roundToDouble() ? '${w.round()}' : w.toStringAsFixed(1);
}

class _Stat extends StatelessWidget {
  const _Stat({super.key, required this.label, required this.value});
  final String label, value;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
          decoration: BoxDecoration(color: context.tokens.raised, borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, style: AppType.number.copyWith(fontSize: 24)),
            Text(label, style: AppType.caption.copyWith(color: context.tokens.textSecondary)),
          ]),
        ),
      );
}
