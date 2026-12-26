import 'package:flutter/material.dart';

import '../../../core/ui/ui.dart';
import '../../library/domain/exercise_info.dart';
import '../../library/presentation/exercise_thumb.dart';
import '../data/session_repository.dart';

/// Whether every working set (and follow-up) of the exercise is ticked.
bool exerciseDone(ActiveExercise e) {
  final sets = e.sets.where((s) => !s.isWarmup).toList();
  return sets.isNotEmpty && sets.every((s) => s.completed);
}

/// The compact strip at the top of the logger: one small thumbnail per exercise, ringed in mint when it is the current one,
/// with a check when done, dimmed while upcoming. A tap jumps to that exercise.
class ExerciseNavigator extends StatefulWidget {
  const ExerciseNavigator({super.key, required this.exercises, required this.catalog, required this.currentIndex, required this.onTap});
  final List<ActiveExercise> exercises;
  final Map<String, ExerciseInfo> catalog;
  final int currentIndex;
  final ValueChanged<int> onTap;

  static const double height = 60;
  static const double _item = 44;
  static const double _gap = 10;

  @override
  State<ExerciseNavigator> createState() => _ExerciseNavigatorState();
}

class _ExerciseNavigatorState extends State<ExerciseNavigator> {
  final _scroll = ScrollController();

  /// Where the ring of the current exercise sits, per exercise.
  final Map<int, GlobalKey> _places = {};

  @override
  void didUpdateWidget(ExerciseNavigator old) {
    super.didUpdateWidget(old);
    if (old.currentIndex != widget.currentIndex) _follow();
  }

  /// Keeps the current exercise in view.
  void _follow() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final x = widget.currentIndex * (ExerciseNavigator._item + ExerciseNavigator._gap) - (_scroll.position.viewportDimension - ExerciseNavigator._item) / 2;
      final target = x.clamp(0.0, _scroll.position.maxScrollExtent);
      if (reduceMotion(context)) {
        _scroll.jumpTo(target);
      } else {
        _scroll.animateTo(target, duration: Motion.medium, curve: Motion.enter);
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SizedBox(
      key: const ValueKey('exercise-navigator'),
      height: ExerciseNavigator.height,
      child: SingleChildScrollView(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.only(left: t.screenMargin, right: t.screenMargin - ExerciseNavigator._gap, top: 8, bottom: 8),
        // One mint ring for the strip: it slides to the exercise you move on to.
        child: SlidingMarks(
          duration: Motion.medium,
          marks: [
            SlidingMark(
              target: widget.currentIndex < widget.exercises.length ? _placeOf(widget.exercises[widget.currentIndex]) : null,
              over: true,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: t.action, width: 2)),
            ),
          ],
          child: SizedBox(
            height: ExerciseNavigator._item,
            child: SmoothColumn(axis: Axis.horizontal, children: [for (final i in Iterable<int>.generate(widget.exercises.length)) _item(context, i)]),
          ),
        ),
      ),
    );
  }

  GlobalKey _placeOf(ActiveExercise e) => _places.putIfAbsent(e.row.id, GlobalKey.new);

  Widget _item(BuildContext context, int i) {
    final t = context.tokens;
    final e = widget.exercises[i];
    final info = widget.catalog[e.row.exerciseId];
    final done = exerciseDone(e);
    final current = i == widget.currentIndex;
    final name = e.row.displayName ?? info?.name ?? e.row.exerciseId;
    return Padding(
      key: ValueKey('nav-item-${e.row.id}'),
      padding: const EdgeInsets.only(right: ExerciseNavigator._gap),
      child: Pressable(
        key: ValueKey('exercise-nav-${e.row.id}'),
        onTap: () => widget.onTap(i),
        haptic: true,
        semanticLabel: 'Exercise ${i + 1} of ${widget.exercises.length}: $name${done ? ', done' : current ? ', current' : ''}',
        child: AnimatedOpacity(
          duration: motion(context, Motion.quick),
          opacity: done || current ? 1 : 0.5,
          child: SizedBox(
            key: _placeOf(e),
            width: ExerciseNavigator._item,
            height: ExerciseNavigator._item,
            child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
              AnimatedContainer(
                duration: motion(context, Motion.quick),
                width: ExerciseNavigator._item,
                height: ExerciseNavigator._item,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: t.mint.withValues(alpha: done && !current ? 0.5 : 0), width: 2)),
                child: ClipOval(
                  child: info == null
                      ? ColoredBox(color: t.raised, child: Icon(Icons.fitness_center_rounded, size: 18, color: t.textSecondary))
                      : Swap(id: info.id, sized: false, child: ExerciseThumb(exercise: info, size: 36, radius: 18)),
                ),
              ),
              // The check pops in when the last set of the exercise is ticked.
              Positioned(
                right: -2,
                bottom: -2,
                child: AnimatedScale(
                  scale: done ? 1 : 0,
                  duration: motion(context, done ? Motion.springDuration : Motion.fast),
                  curve: done ? Motion.springSoft : Motion.exit,
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(color: t.mint, shape: BoxShape.circle, border: Border.all(color: t.background, width: 2)),
                    child: Icon(Icons.check_rounded, size: 12, color: t.onMint),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
