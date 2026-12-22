import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/haptics.dart';
import '../../../core/theme/flame_palette.dart';
import '../../../core/ui/ui.dart';
import 'flames/flame.dart';

/// How far a streak's fire has grown: 0 for a young one, then a step at each of [days].
abstract final class FireGrowth {
  static const days = [7, 30, 100, 200, 365];

  static int level(int streak) => days.where((d) => streak >= d).length;

  /// The flame's height, as a part of the room it has.
  static double height(int streak) => const [0.62, 0.72, 0.82, 0.88, 0.95, 1.0][level(streak)];

  /// The height of the two flames beside it, as a part of the big one; 0 when it burns alone.
  static double beside(int streak) => const [0.0, 0.0, 0.0, 0.45, 0.58, 0.66][level(streak)];
}

/// The streak's fire as an icon: [size] tall at its largest, a little smaller while the streak is young, and a gray outline without one.
/// It burns for a few seconds whenever it comes into view and flares when the number changes.
class StreakIcon extends StatelessWidget {
  const StreakIcon({super.key, required this.days, required this.size});
  final int days;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: Swap(
          id: days > 0,
          sized: false,
          alignment: Alignment.bottomCenter,
          child: days > 0
              ? Align(
                  alignment: Alignment.bottomCenter,
                  child: FollowValue(
                    value: size * (0.55 + 0.45 * FireGrowth.height(days)),
                    builder: (_, h) => StreakFlame(style: FlameStyle.stylized, height: h, flares: days, burnFor: const Duration(seconds: 5)),
                  ),
                )
              : Center(child: Icon(Icons.local_fire_department_outlined, size: size * 0.9, color: context.tokens.textTertiary)),
        ),
      );
}

/// The streak at the end of a workout: the fire catches, and as the number ticks from [from] to [to] it flares, with the haptic on that
/// frame. When the streak reaches 7, 30, 100, 200 or 365 days it grows there and then. [onDone] fires once, when the show is over.
class FireStreak extends StatefulWidget {
  const FireStreak({super.key, required this.from, required this.to, this.onDone, this.startDelay = Duration.zero, this.height = 320, this.fire, this.skip = false});
  final int from;
  final int to;
  final VoidCallback? onDone;

  /// Waits this long before the flame ignites (the calendar stamp goes first).
  final Duration startDelay;

  /// Height of the flame area.
  final double height;

  /// The fire, when something else is lit by it too; it must start out.
  final FlameController? fire;

  /// Turned on: straight to the end.
  final bool skip;

  static const duration = Duration(milliseconds: 1450);

  /// Where in [duration] the number ticks.
  static const ticksAt = 0.58;

  @override
  State<FireStreak> createState() => _FireStreakState();
}

class _FireStreakState extends State<FireStreak> with SingleTickerProviderStateMixin {
  late final AnimationController _show = AnimationController(vsync: this, duration: FireStreak.duration)..addListener(_follow);
  late final FlameController _fire = widget.fire ?? FlameController(lit: false);
  late final _left = FlameController(lit: false), _right = FlameController(lit: false);
  bool _ticked = false, _over = false, _started = false;
  Timer? _delay;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (reduceMotion(context)) {
      _finish();
    } else if (widget.startDelay == Duration.zero) {
      _start();
    } else {
      _delay = Timer(widget.startDelay, _start);
    }
  }

  @override
  void didUpdateWidget(FireStreak old) {
    super.didUpdateWidget(old);
    if (widget.skip && !old.skip && !_over) _finish();
  }

  void _start() {
    if (!mounted) return;
    _fire.light();
    _left.light();
    _right.light();
    _show.forward();
  }

  void _follow() {
    if (!_ticked && _show.value >= FireStreak.ticksAt) {
      final grew = FireGrowth.level(widget.to) > FireGrowth.level(widget.from);
      setState(() => _ticked = true);
      for (final f in [_fire, _left, _right]) {
        f.surge(grew ? 1.5 : 1);
      }
      Haptics.milestone();
    }
    if (_show.isCompleted) _end();
  }

  /// The end state, with no show.
  void _finish() {
    _delay?.cancel();
    _show.stop();
    _ticked = true;
    _fire.light();
    _left.light();
    _right.light();
    WidgetsBinding.instance.addPostFrameCallback((_) => _end());
  }

  void _end() {
    if (_over || !mounted) return;
    _over = true;
    widget.onDone?.call();
  }

  @override
  void dispose() {
    _delay?.cancel();
    _show.dispose();
    if (widget.fire == null) _fire.dispose();
    _left.dispose();
    _right.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final days = _ticked ? widget.to : widget.from;
    final grew = _ticked && FireGrowth.level(widget.to) > FireGrowth.level(widget.from);
    // (A short streak can still show three flames' room: nothing on the screen moves when it grows.)
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SizedBox(
        key: const ValueKey('streak-celebration'),
        height: widget.height,
        width: double.infinity,
        child: FollowValue(
            value: FireGrowth.height(days),
            duration: Motion.emphasized,
            builder: (_, big) => FollowValue(
              value: FireGrowth.beside(days),
              duration: Motion.emphasized,
              builder: (_, beside) {
                final h = widget.height * big, small = h * beside;
                Widget side(FlameController f, double way) => Transform.translate(offset: Offset(way * h * 0.36, 0), child: StreakFlame(style: FlameStyle.stylized, height: small, controller: f));
                return Stack(alignment: Alignment.bottomCenter, clipBehavior: Clip.none, children: [
                  if (small > 1) ...[side(_left, -1), side(_right, 1)],
                  Burst(
                    trigger: grew ? widget.to : null,
                    power: BurstPower.medium,
                    color: FlamePalette.mid,
                    radius: widget.height * 0.62,
                    sparks: 0,
                    child: StreakFlame(style: FlameStyle.stylized, height: h, controller: _fire),
                  ),
                ]);
              },
            ),
          ),
      ),
      const SizedBox(height: 6),
      Bump(
        trigger: _ticked,
        scale: grew ? 1.3 : 1.18,
        child: FlameLight(
          fire: _fire,
          text: true,
          center: const Alignment(0, -2.4),
          reach: 200,
          child: RollingText(
            '$days-day streak',
            align: TextAlign.center,
            textKey: const ValueKey('streak-celebration-count'),
            style: AppType.displayL.copyWith(color: AppColors.warning, fontSize: 34),
          ),
        ),
      ),
      const SizedBox(height: 4),
      Text('Today counts: workout finished', style: AppType.bodyS.copyWith(color: AppColors.textSecondary)),
    ]);
  }
}
