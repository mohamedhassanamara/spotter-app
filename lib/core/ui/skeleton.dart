import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../motion.dart';
import '../theme/app_theme.dart';

/// A skeleton block with a subtle shimmer, shown instead of a spinner while data loads. Static under Reduce Motion.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.height = 16, this.width, this.radius = 10});
  final double height;
  final double? width;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(radius)),
    );
    if (reduceMotion(context)) return box;
    return box
        .animate(onPlay: (c) => c.repeat())
        .shimmer(duration: const Duration(milliseconds: 1400), color: AppColors.surfaceHigh.withValues(alpha: 0.9), angle: 0.3);
  }
}

/// A card-shaped skeleton: a few lines in a card.
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key, this.height = 120});
  final double height;

  @override
  Widget build(BuildContext context) => SkeletonBox(height: height, radius: Radii.card);
}
