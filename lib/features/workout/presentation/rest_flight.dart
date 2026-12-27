import 'package:flutter/material.dart';

import '../../../core/ui/ui.dart';

/// The rest timer grows out of the set that started it: the ring of the check circle lifts off, travels up to the header and becomes the
/// ring of the rest clock. Purely decorative (never hit-tested; the timer is already running), and nothing at all when the set is off
/// screen or under Reduce Motion.
abstract final class RestFlight {
  /// True while a ring is on its way: the clock leaves its own ring's place empty for it.
  static final flying = ValueNotifier<bool>(false);

  static OverlayEntry? _entry;

  static void launch(BuildContext context, {required GlobalKey from, required GlobalKey to}) {
    if (reduceMotion(context)) return;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final start = _rectOf(from);
    if (overlay == null || start == null) return;
    // Set scrolled away: a ring flying in from outside the screen would say nothing.
    if (!(Offset.zero & MediaQuery.sizeOf(context)).contains(start.center)) return;
    _end();
    final color = context.tokens.mint;
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _Ring(
        start: start,
        to: to,
        color: color,
        onDone: () {
          if (_entry == entry) _end();
        },
      ),
    );
    _entry = entry;
    flying.value = true;
    overlay.insert(entry);
  }

  static void _end() {
    _entry?.remove();
    _entry?.dispose();
    _entry = null;
    flying.value = false;
  }

  static Rect? _rectOf(GlobalKey key) {
    final o = key.currentContext?.findRenderObject();
    return o is RenderBox && o.attached && o.hasSize ? o.localToGlobal(Offset.zero) & o.size : null;
  }
}

class _Ring extends StatefulWidget {
  const _Ring({required this.start, required this.to, required this.color, required this.onDone});
  final Rect start;
  final GlobalKey to;
  final Color color;
  final VoidCallback onDone;

  @override
  State<_Ring> createState() => _RingState();
}

class _RingState extends State<_Ring> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 340))
    ..addStatusListener((s) {
      // After this frame: the entry must not be removed while it is being built or ticked.
      if (s == AnimationStatus.completed) WidgetsBinding.instance.addPostFrameCallback((_) => widget.onDone());
    })
    ..forward();
  Rect? _last;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            // The clock is still growing while the ring travels: aim at where it is now.
            final target = _last = RestFlight._rectOf(widget.to) ?? _last;
            return CustomPaint(size: Size.infinite, painter: target == null ? null : _RingFlightPainter(_c.value, widget.start, target, widget.color));
          },
        ),
      );
}

class _RingFlightPainter extends CustomPainter {
  _RingFlightPainter(this.t, this.from, this.to, this.color);
  final double t;
  final Rect from, to;
  final Color color;

  Offset _at(double t) {
    final k = Curves.easeInOutCubic.transform(t.clamp(0.0, 1.0));
    // A gentle arc: it lifts straight up off the circle first, then moves across.
    final bend = Offset(from.center.dx, to.center.dy + (from.center.dy - to.center.dy) * 0.25);
    return Offset.lerp(Offset.lerp(from.center, bend, k), Offset.lerp(bend, to.center, k), k)!;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final k = Curves.easeInOutCubic.transform(t);
    final r = from.width / 2 + (to.width / 2 - from.width / 2) * k;
    // A short tail that thins out behind the ring.
    for (var i = 5; i > 0; i--) {
      canvas.drawCircle(_at(t - i * 0.035), r * (1 - i * 0.12), Paint()..color = color.withValues(alpha: 0.10 * (1 - i / 6)));
    }
    canvas.drawCircle(
      _at(t),
      r - 1.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingFlightPainter old) => old.t != t || old.to != to;
}
