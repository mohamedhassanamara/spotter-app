import 'package:flutter/material.dart';

import '../../ranks/presentation/anatomy_graph.dart' show ExerciseMuscleThumb;
import '../../../core/content.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/smooth.dart';
import '../domain/exercise_info.dart';
import '../domain/v2/library_meta.dart';

IconData equipmentIcon(String? equipment) => switch (equipment?.toLowerCase()) {
      'barbell' || 'e-z curl bar' => Icons.fitness_center_rounded,
      'dumbbell' || 'kettlebells' => Icons.fitness_center_rounded,
      'cable' => Icons.cable_rounded,
      'machine' => Icons.precision_manufacturing_rounded,
      'bands' => Icons.gesture_rounded,
      'body only' => Icons.accessibility_new_rounded,
      _ => Icons.sports_gymnastics_rounded,
    };

/// Square, static exercise thumbnail in the 3D-render style only: the library's bundled still (never downloaded), else
/// (custom exercises, rejected GIFs) a generated silhouette with the exercise's main muscles lit. Never a photo of a real
/// person, never a YouTube image, never animated.
class ExerciseThumb extends StatelessWidget {
  const ExerciseThumb({super.key, required this.exercise, this.size = 56, this.radius = 12});
  final ExerciseInfo exercise;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final generated = ExerciseMuscleThumb(key: ValueKey('thumb-generated-${exercise.id}'), targets: exercise.targets, size: size);
    final item = exercise.isCustom || !Content.gymVisualLicensed ? null : LibraryMeta.of(exercise.id);
    final Widget body = item == null || !item.hasThumb
        ? generated
        : Container(
            key: ValueKey('thumb-gif-${exercise.id}'),
            width: size,
            height: size,
            color: Colors.white,
            child: Image.asset(
              LibraryMeta.thumbAsset(item),
              fit: BoxFit.cover,
              cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round().clamp(1, 360),
              gaplessPlayback: true,
              frameBuilder: fadeInFrame,
              errorBuilder: (_, _, _) => generated,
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
