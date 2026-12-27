import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/haptics.dart';
import '../../../core/motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/ui.dart';
import '../../companion/application/companion_controller.dart';
import '../../companion/rig/mascot_pose.dart';
import '../../companion/rig/mascot_view.dart';

/// Between Finish and the summary: a ring fills around Spotter while the workout is saved and its results are worked out.
/// It never ends before [work] does, and a tap ends the show as soon as the work allows. Under Reduce Motion there is no
/// show: only the wait for [work].
class CalculatingResults extends ConsumerStatefulWidget {
  const CalculatingResults({super.key, required this.sets, required this.work, required this.onDone});
  final int sets;

  /// The saving itself. When it fails, whoever started it takes this screen away.
  final Future<void> work;
  final VoidCallback onDone;

  @override
  ConsumerState<CalculatingResults> createState() => _CalculatingResultsState();
}

class _CalculatingResultsState extends ConsumerState<CalculatingResults> with SingleTickerProviderStateMixin {
  /// Where the ring waits when saving takes longer than the show.
  static const _hold = 0.94;
  late final AnimationController _c = AnimationController(vsync: this);
  final _skip = Completer<void>();
  bool _started = false, _complete = false;
  int _step = 0;

  late final List<String> _steps = [
    'Counting ${widget.sets} ${widget.sets == 1 ? 'set' : 'sets'}',
    'Looking for new records',
    'Updating your ranks',
    'Adding up your XP',
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _c.addListener(_onTick);
    unawaited(_run(still: reduceMotion(context)));
  }

  void _onTick() {
    final step = (_c.value / _hold * _steps.length).floor().clamp(0, _steps.length);
    if (step == _step) return;
    setState(() => _step = step);
    if (step < _steps.length) Haptics.select();
  }

  Future<void> _run({required bool still}) async {
    try {
      if (!still) {
        final show = _c.animateTo(_hold, duration: const Duration(milliseconds: 1500), curve: Curves.easeInOut);
        await Future.any([show.orCancel, _skip.future]);
      }
      await widget.work;
      if (!mounted) return;
      if (!still && !_skip.isCompleted) {
        await _c.animateTo(1, duration: Motion.quick, curve: Motion.enter).orCancel;
        if (!mounted) return;
        setState(() => _complete = true);
        Haptics.success();
        // No pause here: the summary's own first moment follows.
        await Future.any([Future<void>.delayed(Motion.quick), _skip.future]);
      }
      if (mounted) widget.onDone();
    } on TickerCanceled {
      // The screen went away.
    } catch (_) {
      // Saving failed: the workout screen says so and comes back.
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final companion = ref.watch(currentCompanionSettingsProvider);
    return Scaffold(
      body: Semantics(
        button: true,
        liveRegion: true,
        label: 'Calculating your results. Tap to skip.',
        excludeSemantics: true,
        child: GestureDetector(
          key: const ValueKey('calculating-results'),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (!_skip.isCompleted) _skip.complete();
          },
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Burst(
                    trigger: _complete,
                    radius: 150,
                    edge: 100,
                    sparks: 16,
                    child: AnimatedBuilder(
                      animation: _c,
                      builder: (_, child) => SRing(value: _c.value, size: 200, stroke: 10, animate: false, child: child),
                      child: companion.enabled
                          ? MascotView(concept: companion.character, state: _complete ? MascotState.hyped : MascotState.thinking, size: 128)
                          : Icon(_complete ? Icons.check_rounded : Icons.fitness_center_rounded, size: 64, color: AppColors.primary),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(_complete ? 'Results are in' : 'Calculating your results', textAlign: TextAlign.center, style: AppType.titleL),
                  const SizedBox(height: 20),
                  IntrinsicWidth(
                    child: Column(children: [
                      for (final (i, text) in _steps.indexed) _StepLine(text: text, done: i < _step, current: i == _step),
                    ]),
                  ),
                  const SizedBox(height: 24),
                  Text('Tap to skip', style: AppType.caption.copyWith(color: AppColors.textSecondary)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StepLine extends StatelessWidget {
  const _StepLine({required this.text, required this.done, required this.current});
  final String text;
  final bool done, current;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
        duration: motion(context, Motion.medium),
        opacity: done || current ? 1 : 0.35,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            AnimatedSwitcher(
              duration: motion(context, Motion.quick),
              transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
              child: Icon(
                done ? Icons.check_circle_rounded : Icons.circle_outlined,
                key: ValueKey(done),
                size: 20,
                color: done ? AppColors.primary : AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(child: Text(text, style: AppType.body.copyWith(color: done || current ? AppColors.textPrimary : AppColors.textSecondary))),
          ]),
        ),
      );
}
