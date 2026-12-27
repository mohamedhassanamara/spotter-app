import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../motion.dart';
import '../theme/app_theme.dart';

/// A skeleton block with a subtle shimmer, shown instead of a spinner while data loads. All of them share one light that crosses the screen,
/// so a page of them moves as one. Static under Reduce Motion.
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({super.key, this.height = 16, this.width, this.radius = 10});
  final double height;
  final double? width;
  final double radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox> with SingleTickerProviderStateMixin {
  final _frame = ValueNotifier(0);
  late final Ticker _ticker = createTicker((_) => _frame.value++);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = reduceMotion(context);
    if (!still && !_ticker.isActive) _ticker.start();
    if (still && _ticker.isActive) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: widget.width,
        height: widget.height,
        child: CustomPaint(
          size: Size.infinite,
          painter: _ShimmerPainter(this, base: AppColors.surface, light: AppColors.surfaceHigh, wide: MediaQuery.sizeOf(context).width, still: reduceMotion(context), repaint: _frame),
        ),
      );
}

class _ShimmerPainter extends CustomPainter {
  _ShimmerPainter(this.box, {required this.base, required this.light, required this.wide, required this.still, super.repaint});
  final _SkeletonBoxState box;
  final Color base, light;
  final double wide;
  final bool still;

  static const _period = 1500;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(box.widget.radius));
    final paint = Paint()..color = base;
    final at = box.context.findRenderObject();
    if (!still && at is RenderBox) {
      // The frame's own time: the same for every box drawn in it. The light leans, so rows further down get it a little later.
      final t = (SchedulerBinding.instance.currentSystemFrameTimeStamp.inMilliseconds % _period) / _period;
      // (In the middle of a transition a box can have no finite position: count it as the corner.)
      final place = at.localToGlobal(Offset.zero), o = place.isFinite ? place : Offset.zero;
      final x = -wide * 0.5 + wide * 2.2 * t - o.dx - o.dy * 0.18;
      paint.shader = LinearGradient(colors: [base, Color.lerp(base, light, 0.9)!, base]).createShader(Rect.fromLTWH(x - wide * 0.3, 0, wide * 0.6, size.height));
    }
    canvas.drawRRect(r, paint);
  }

  @override
  bool shouldRepaint(_ShimmerPainter old) => old.base != base || old.light != light || old.still != still;
}

/// A card-shaped skeleton: a few lines in a card.
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key, this.height = 120});
  final double height;

  @override
  Widget build(BuildContext context) => SkeletonBox(height: height, radius: Radii.card);
}
