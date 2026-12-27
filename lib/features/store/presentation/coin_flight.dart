import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/ui/ui.dart';
import 'store_widgets.dart';

/// Coins on their way from one place to another: they leave one after the other, spin, swing out on their own arcs and speed up into the
/// target. The same flight for a purchase (balance → item), a workout's credits (list → total) and a claim (reward → balance).
class CoinFlightPainter extends CustomPainter {
  CoinFlightPainter({required this.progress, required this.from, required this.to, this.count = 10, this.size = 24}) : super(repaint: progress);

  /// 0 → 1: the first coin leaves → the last one lands. They land between [firstLands] and 1.
  final Animation<double> progress;

  /// Null while a place isn't laid out yet: nothing is drawn.
  final Offset? Function() from, to;
  final int count;
  final double size;

  static const firstLands = 0.56;

  /// How many of [count] coins have landed at [v], as a fraction: what a number that follows them should show.
  static double landed(double v) => ((v - firstLands) / (1 - firstLands)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size canvasSize) {
    final v = progress.value;
    if (v <= 0 || v >= 1) return;
    final a = from(), b = to();
    if (a == null || b == null) return;
    final coin = CoinPainter(AppColors.credit);
    final way = b - a, dist = math.max(way.distance, 1.0);
    final side = Offset(-way.dy, way.dx) / dist;
    for (var i = 0; i < count; i++) {
      final starts = count == 1 ? 0.0 : (1 - firstLands) * i / (count - 1);
      final t = (v - starts) / firstLands;
      if (t <= 0 || t >= 1) continue;
      final rnd = math.Random(i * 31 + 5);
      final e = t * t * (0.35 + 0.65 * t); // a push off, then it falls into the target
      final swing = (i.isEven ? 1 : -1) * dist * (0.10 + 0.20 * rnd.nextDouble());
      final p = a + way * e + side * (math.sin(math.pi * math.pow(t, 0.8)) * swing);
      final s = size * (0.75 + 0.35 * rnd.nextDouble()) * (0.55 + 0.45 * math.sin(math.pi * math.min(t * 1.15 + 0.12, 1)));
      final turn = math.cos(t * math.pi * (2.4 + rnd.nextDouble() * 2) + i);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.scale(math.max(turn.abs(), 0.14), 1);
      canvas.translate(-s / 2, -s / 2);
      coin.paint(canvas, Size.square(s));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(CoinFlightPainter old) => old.progress != progress || old.count != count;
}

/// The center of what [key] marks, in the coordinates of [inside].
Offset? centerOf(GlobalKey key, GlobalKey inside) => _centerIn(key.currentContext, inside);

Offset? _centerIn(BuildContext? what, GlobalKey inside) {
  final a = what?.findRenderObject(), b = inside.currentContext?.findRenderObject();
  if (a is! RenderBox || b is! RenderBox || !a.hasSize || !b.hasSize) return null;
  return b.globalToLocal(a.localToGlobal(a.size.center(Offset.zero)));
}

/// Claimed credits on their way to Home's balance: the chip holds them back ([held]) until the coins arrive.
abstract final class CoinsToBalance {
  /// The credits chips there are right now, the newest last. There can be two: a theme preview shows a whole Home of its own.
  static final _chips = <BuildContext>[];

  /// The chip on the page in front, if any.
  static BuildContext? get chip => _chips.where((c) => c.mounted && TickerMode.valuesOf(c).enabled).lastOrNull;

  static final held = ValueNotifier<int>(0);

  /// Grows by one each time coins land in the chip.
  static final landed = ValueNotifier<int>(0);

  /// True when the chip is on the screen in front, so coins have somewhere to go.
  static bool reachable() {
    final c = chip;
    if (c == null || reduceMotion(c)) return false;
    final box = c.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return false;
    final y = box.localToGlobal(Offset.zero).dy;
    return y >= 0 && y < MediaQuery.sizeOf(c).height;
  }

  static void launch(Offset from) {
    final c = chip;
    final overlay = c == null ? null : Overlay.maybeOf(c, rootOverlay: true);
    if (overlay == null) return land();
    late final OverlayEntry entry;
    entry = OverlayEntry(builder: (_) => _Flight(from: from, onDone: () {
      entry.remove();
      entry.dispose();
      land();
    }));
    overlay.insert(entry);
  }

  static void land() {
    if (held.value == 0) return;
    held.value = 0;
    landed.value++;
    Haptics.tap();
  }
}

/// Around a credits chip: coins on their way to the balance land here.
class CoinTarget extends StatefulWidget {
  const CoinTarget({super.key, required this.child});
  final Widget child;

  @override
  State<CoinTarget> createState() => _CoinTargetState();
}

class _CoinTargetState extends State<CoinTarget> {
  @override
  void initState() {
    super.initState();
    CoinsToBalance._chips.add(context);
  }

  @override
  void dispose() {
    CoinsToBalance._chips.remove(context);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _Flight extends StatefulWidget {
  const _Flight({required this.from, required this.onDone});
  final Offset from;
  final VoidCallback onDone;

  @override
  State<_Flight> createState() => _FlightState();
}

class _FlightState extends State<_Flight> with SingleTickerProviderStateMixin {
  final _area = GlobalKey();
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 620))
    ..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: CustomPaint(
          key: _area,
          size: Size.infinite,
          painter: CoinFlightPainter(progress: _c, count: 7, size: 20, from: () => widget.from, to: () => _centerIn(CoinsToBalance.chip, _area)),
        ),
      );
}
