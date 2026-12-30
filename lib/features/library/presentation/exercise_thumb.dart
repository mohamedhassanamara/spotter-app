import 'package:flutter/material.dart';

import '../../ranks/presentation/anatomy_graph.dart' show ExerciseMuscleThumb;
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/smooth.dart';
import '../domain/exercise_info.dart';
import '../domain/v2/library_meta.dart';

/// Square, static exercise picture: our own drawing of one position, else (exercises people add themselves) a silhouette with the
/// exercise's main muscles lit. Always bundled, never a photo of a real person, never animated.
class ExerciseThumb extends StatelessWidget {
  const ExerciseThumb({super.key, required this.exercise, this.size = 56, this.radius = 12});
  final ExerciseInfo exercise;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final generated = ExerciseMuscleThumb(key: ValueKey('thumb-generated-${exercise.id}'), targets: exercise.targets, size: size);
    final Widget body = !LibraryMeta.hasPicture(exercise.id)
        ? generated
        : ColoredBox(
            key: ValueKey('thumb-picture-${exercise.id}'),
            color: AppColors.surfaceHigh,
            child: Padding(
              padding: EdgeInsets.all(size * 0.04),
              child: Image.asset(
                LibraryMeta.smallAsset(exercise.id),
                fit: BoxFit.contain,
                cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round().clamp(1, 200),
                gaplessPlayback: true,
                excludeFromSemantics: true,
                frameBuilder: fadeInFrame,
                errorBuilder: (_, _, _) => generated,
              ),
            ),
          );
    return ClipRRect(borderRadius: BorderRadius.circular(radius), child: SizedBox(width: size, height: size, child: body));
  }
}

/// A routine at a glance: the thumbnails of its first exercises in a row of overlapping rounded tiles, then "+3" for the rest.
/// Decorative (the names are next to it): hidden from VoiceOver.
class ExerciseThumbStrip extends StatelessWidget {
  const ExerciseThumbStrip({super.key, required this.exercises, this.size = 40, this.max = 5});
  final List<ExerciseInfo> exercises;
  final double size;
  final int max;

  @override
  Widget build(BuildContext context) {
    if (exercises.isEmpty) return const SizedBox.shrink();
    final t = context.tokens;
    final shown = exercises.take(max).toList();
    final more = exercises.length - shown.length;
    final step = size * 0.78;
    Widget tile(Widget child) => Container(
          width: size,
          height: size,
          // A ring in the card's color separates each tile from the one it overlaps.
          decoration: BoxDecoration(color: t.card, borderRadius: BorderRadius.circular(size * 0.3)),
          padding: const EdgeInsets.all(2),
          child: child,
        );
    return ExcludeSemantics(
      child: SizedBox(
        height: size,
        width: step * (shown.length + (more > 0 ? 1 : 0) - 1) + size,
        child: Stack(children: [
          for (final (i, e) in shown.indexed)
            Positioned(left: step * i, child: tile(ExerciseThumb(exercise: e, size: size - 4, radius: size * 0.26))),
          if (more > 0)
            Positioned(
              left: step * shown.length,
              child: tile(DecoratedBox(
                decoration: BoxDecoration(color: t.track, borderRadius: BorderRadius.circular(size * 0.26)),
                child: Center(child: Text('+$more', style: AppType.caption.copyWith(color: t.textSecondary, fontWeight: FontWeight.w700))),
              )),
            ),
        ]),
      ),
    );
  }
}
