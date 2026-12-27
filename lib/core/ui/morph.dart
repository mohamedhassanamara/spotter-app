import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../motion.dart';
import '../theme/app_theme.dart';

/// Where a [MorphTransition] page comes from and goes back to: the card that was tapped, or the bar the page shrinks into.
class MorphPlace {
  /// Put on the thing the page shrinks into when it is closed (the live workout bar).
  final GlobalKey home = GlobalKey();

  Rect? _tapped;
  DateTime? _at;

  /// Call when the page is about to open from the widget of [context]: the page grows out of it.
  void from(BuildContext context) {
    final o = context.findRenderObject();
    if (o is! RenderBox || !o.attached || !o.hasSize) return;
    _tapped = o.localToGlobal(Offset.zero) & o.size;
    _at = DateTime.now();
  }

  /// The place tapped just now (once), else the bar.
  Rect? _takeOrigin() {
    final r = _tapped, at = _at;
    _tapped = _at = null;
    if (r != null && at != null && DateTime.now().difference(at) < const Duration(seconds: 2)) return r;
    return _homeRect();
  }

  Rect? _homeRect() {
    final o = home.currentContext?.findRenderObject();
    if (o is! RenderBox || !o.attached || !o.hasSize || o.size.height < 20) return null;
    return o.localToGlobal(Offset.zero) & o.size;
  }
}

/// A page that grows out of a card (or bar) and shrinks back into it: one surface whose edges move, with the page fading in on it.
/// The page itself is laid out at full size the whole time, so nothing inside it reflows and it can be used while it is still growing.
/// Without a place to come from it rises from the bottom edge. Under Reduce Motion it is simply there.
class MorphTransition extends StatefulWidget {
  const MorphTransition({super.key, required this.animation, required this.place, required this.child});
  final Animation<double> animation;
  final MorphPlace place;
  final Widget child;

  @override
  State<MorphTransition> createState() => _MorphTransitionState();
}

class _MorphTransitionState extends State<MorphTransition> {
  late Rect? _origin = widget.place._takeOrigin();

  @override
  void initState() {
    super.initState();
    widget.animation.addStatusListener(_onStatus);
  }

  @override
  void didUpdateWidget(MorphTransition old) {
    super.didUpdateWidget(old);
    if (old.animation != widget.animation) {
      old.animation.removeStatusListener(_onStatus);
      widget.animation.addStatusListener(_onStatus);
    }
  }

  void _onStatus(AnimationStatus s) {
    // Closing: into the bar when there is one (a workout still running), else down and out.
    if (s == AnimationStatus.reverse) _origin = widget.place._homeRect();
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_onStatus);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return LayoutBuilder(builder: (context, box) {
      final full = Offset.zero & box.biggest;
      return AnimatedBuilder(
        animation: widget.animation,
        child: SizedBox(width: full.width, height: full.height, child: RepaintBoundary(child: widget.child)),
        builder: (context, child) {
          final a = reduceMotion(context) ? 1.0 : widget.animation.value;
          final closing = widget.animation.status == AnimationStatus.reverse;
          final k = (closing ? Motion.even : Motion.springSheet).transform(a.clamp(0.0, 1.0));
          final origin = _origin ?? full.translate(0, full.height);
          final morph = _origin != null;
          final r = a >= 1 ? full : Rect.lerp(origin, full, k)!;
          // The page is on the surface from the first third on; closing, it is gone before the surface reaches the bar.
          final page = !morph || a >= 1 ? 1.0 : ((k - 0.08) / 0.35).clamp(0.0, 1.0);
          return Stack(children: [
            Positioned.fromRect(
              rect: r,
              child: ClipRRect(
                clipBehavior: a >= 1 ? Clip.none : Clip.antiAlias,
                borderRadius: BorderRadius.circular(morph ? Radii.card + (math.min(Radii.card, 8) * (1 - k)) : 0),
                child: ColoredBox(
                  // Close to the bar (or card) the surface itself fades, so what is under it shows through instead of popping in.
                  color: Color.lerp(t.raised, t.background, page)!.withValues(alpha: morph ? (k / 0.2).clamp(0.0, 1.0) : 1),
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    minWidth: full.width,
                    maxWidth: full.width,
                    minHeight: full.height,
                    maxHeight: full.height,
                    child: Opacity(opacity: page, child: child),
                  ),
                ),
              ),
            ),
          ]);
        },
      );
    });
  }
}
