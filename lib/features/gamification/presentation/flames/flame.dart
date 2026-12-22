import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../../core/theme/flame_palette.dart';
import '../../../../core/ui/ui.dart';
import 'lottie_flame.dart';
import 'shader_flame.dart';

/// The three candidates for the streak fire (Settings → Debug → Animation lab).
enum FlameStyle {
  realistic('A', 'Realistic', 'Shader: flowing noise, bright core, embers'),
  stylized('B', 'Stylized', 'Four flat tones, big soft curves, soft glow'),
  emoji('C', 'Noto emoji', 'Google\'s animated emoji (CC BY 4.0), recolored');

  const FlameStyle(this.letter, this.title, this.how);
  final String letter, title, how;
}

/// The life of one fire: it ignites, flares whenever [flare] is called and settles into burning. Shared by the flame and by everything it
/// throws light on ([FlameLight]). Time starts at a random moment and only grows, and everything that moves is noise, so what you see
/// never repeats.
class FlameController extends ChangeNotifier {
  FlameController({bool lit = true, int? seed})
      : time = math.Random(seed).nextDouble() * 200,
        _ignite = lit ? 1 : 0,
        _lit = lit;

  /// Seconds of fire so far.
  double time;
  double _ignite, _flare = 0, _heat = 0;
  bool _lit;

  /// 0 out, 1 burning (a little above 1 while it catches).
  double get ignite => _ignite;

  /// 1 the moment it flares, back to 0 in about a second.
  double get flare => _flare;

  /// How bright the fire is right now, for the light it casts: it flickers.
  double get glow => _ignite.clamp(0.0, 1.0) * (0.72 + 0.5 * _flare + 0.28 * (noise1(time * 2.3) - 0.5) + 0.16 * (noise1(time * 7.1 + 40) - 0.5));

  bool get lit => _lit;

  /// Lights the fire (from nothing, or from however far it is).
  void light() => _lit = true;

  void putOut() => _lit = false;

  /// The number ticked: a gust.
  void surge([double strength = 1]) => _heat = math.max(_heat, strength);

  /// Shown as it is with no motion at all: burning calmly.
  void still() {
    time = 12.4;
    _ignite = _lit ? 1 : 0;
    _flare = _heat = 0;
    notifyListeners();
  }

  void step(double dt) {
    // A flare makes the whole fire run faster for a moment; it never jumps.
    time += dt * (1 + 0.8 * _flare);
    final target = _lit ? 1.0 : 0.0;
    _ignite += (target - _ignite) * (1 - math.exp(-dt * (_lit ? 5.0 : 7.0)));
    if ((target - _ignite).abs() < 0.002) _ignite = target;
    // Up in about 80 ms, down over a second.
    _flare += (_heat - _flare) * (1 - math.exp(-dt * (_heat > _flare ? 26 : 3.2)));
    _heat = _heat < 0.01 ? 0 : _heat * math.exp(-dt * 3.4);
    if (_heat == 0 && _flare < 0.002) _flare = 0;
    notifyListeners();
  }
}

/// Smooth random values along a line, 0 to 1: the same [x] always gives the same value, and it never repeats.
double noise1(double x) {
  final i = x.floor();
  final f = x - i;
  double h(int n) {
    final v = math.sin(n * 127.1 + 11.7) * 43758.5453;
    return v - v.floorToDouble();
  }

  return h(i) + (h(i + 1) - h(i)) * f * f * (3 - 2 * f);
}

/// A burning flame [height] tall (and as wide as [aspect] times that). It draws its own glow and embers a little outside its box.
/// Give it a [controller] to light things around it, or change [flares] to make it flare. Under Reduce Motion it is a still flame.
class StreakFlame extends StatefulWidget {
  const StreakFlame({super.key, required this.style, required this.height, this.controller, this.flares = 0, this.ignites = false, this.embers = true, this.burnFor});
  final FlameStyle style;
  final double height;
  final FlameController? controller;

  /// Change it and the fire flares.
  final int flares;

  /// Starts out and catches fire when it first appears.
  final bool ignites;
  final bool embers;

  /// Burns this long whenever it comes into view or flares, then calms to a still flame and costs nothing. Null: for as long as it is shown.
  final Duration? burnFor;

  static const aspect = 0.86;

  @override
  State<StreakFlame> createState() => _StreakFlameState();
}

class _StreakFlameState extends State<StreakFlame> with SingleTickerProviderStateMixin {
  late FlameController _own = widget.controller ?? FlameController(lit: !widget.ignites);
  late final Ticker _ticker = createTicker(_tick);
  final _pool = ParticlePool(capacity: 90);
  final _rnd = math.Random();
  Duration _last = Duration.zero;
  double _due = 0;

  /// Seconds of burning so far, against [StreakFlame.burnFor].
  double _burned = 0;
  late double _lastFlare = 0;

  @override
  void initState() {
    super.initState();
    if (widget.ignites) _own.light();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(StreakFlame old) {
    super.didUpdateWidget(old);
    if (widget.controller != null && widget.controller != _own) {
      if (old.controller == null) _own.dispose();
      _own = widget.controller!;
    }
    if (widget.flares != old.flares) {
      _own.surge();
      _burned = 0;
      _sync();
    }
  }

  void _sync() {
    // (Asked for so that coming back to a tab lights it again.)
    final shown = TickerMode.valuesOf(context).enabled;
    if (shown) _burned = 0;
    final still = reduceMotion(context);
    if (still) {
      if (_ticker.isActive) _ticker.stop();
      _pool.clear();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _own.still();
      });
    } else if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration now) {
    // (A long pause, such as the app coming back, is not caught up on.)
    final dt = math.min((now - _last).inMicroseconds / 1e6, 0.05);
    _last = now;
    var pace = 1.0;
    if (widget.burnFor case final limit?) {
      _burned += dt;
      // The last second and a half gets slower and slower: it settles, it doesn't freeze.
      final left = (limit.inMicroseconds / 1e6 - _burned) / 1.5;
      pace = Curves.easeOut.transform(left.clamp(0.0, 1.0));
      if (left <= 0) _ticker.stop();
    }
    if (widget.embers && pace == 1) _throwEmbers(dt);
    _pool.step(dt);
    _own.step(dt * pace);
  }

  void _throwEmbers(double dt) {
    final h = widget.height, big = h >= 80;
    final base = Offset(h * StreakFlame.aspect / 2, h * 0.62);
    // A few now and then while it burns; a handful at once when it flares. Small flames throw next to nothing.
    _due += dt * _own.ignite * (big ? 7 : 1.1) * (1 + 6 * _own.flare);
    while (_due > 1) {
      _due -= 0.6 + _rnd.nextDouble() * 0.8;
      _pool.emit(_kind, base, spread: Size(h * 0.30, h * 0.36), scale: h / 300);
    }
    if (_own.flare > 0.5 && _lastFlare <= 0.5) _pool.emit(_kind, base, count: big ? 34 : 5, spread: Size(h * 0.34, h * 0.3), scale: h / 300 * 1.25);
    _lastFlare = _own.flare;
  }

  ParticleSpec get _kind => widget.style == FlameStyle.realistic ? _ember : _flatSpark;

  /// For the flat flames: round sparks with a clean edge, fewer tones.
  static const _flatSpark = ParticleSpec(
    shape: ParticleShape.dot,
    colors: [FlamePalette.hot, FlamePalette.mid, FlamePalette.deep],
    cool: true,
    size: (3, 9),
    life: (0.7, 1.7),
    speed: (80, 240),
    angle: (-math.pi / 2 - 0.5, -math.pi / 2 + 0.5),
    gravity: -40,
    drag: 0.8,
    turbulence: 300,
    shrink: 0.9,
  );

  static const _ember = ParticleSpec(
    colors: FlamePalette.embers,
    cool: true,
    size: (2.2, 7),
    life: (0.7, 2.1),
    speed: (70, 260),
    angle: (-math.pi / 2 - 0.55, -math.pi / 2 + 0.55),
    gravity: -46,
    drag: 0.9,
    turbulence: 420,
    shrink: 0.75,
  );

  @override
  void dispose() {
    _ticker.dispose();
    if (widget.controller == null) _own.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = Size(widget.height * StreakFlame.aspect, widget.height);
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          // Flat flames have their sparks behind them; embers fly in front of the realistic one.
          painter: widget.style == FlameStyle.realistic ? null : _EmberPainter(_pool, _own),
          foregroundPainter: widget.style == FlameStyle.realistic ? _EmberPainter(_pool, _own) : null,
          child: SizedBox.fromSize(
            size: size,
            child: switch (widget.style) {
              FlameStyle.realistic => ShaderFlame(fire: _own, height: widget.height),
              FlameStyle.stylized => ShaderFlame(fire: _own, height: widget.height, flat: true),
              FlameStyle.emoji => LottieFlame(fire: _own),
            },
          ),
        ),
      ),
    );
  }
}

class _EmberPainter extends CustomPainter {
  _EmberPainter(this.pool, FlameController fire) : super(repaint: fire);
  final ParticlePool pool;

  @override
  void paint(Canvas canvas, Size size) => pool.paint(canvas);

  @override
  bool shouldRepaint(_EmberPainter old) => old.pool != pool;
}

/// The light of a fire on whatever is around it: a warm, flickering glow over [child], strongest near [center] (in fractions of the child,
/// which may lie outside it) and gone at [reach] logical pixels. It warms light text and edges more than dark surfaces.
class FlameLight extends StatelessWidget {
  const FlameLight({super.key, required this.fire, required this.child, this.center = Alignment.bottomCenter, this.reach = 240, this.strength = 1, this.radius = 0, this.text = false});
  final FlameController fire;
  final Widget child;

  /// The child has no surface of its own (text, an icon): only what it draws catches the light.
  final bool text;
  final Alignment center;
  final double reach, strength;

  /// Corner radius of the thing being lit.
  final double radius;

  @override
  Widget build(BuildContext context) => text
      ? AnimatedBuilder(
          animation: fire,
          child: child,
          builder: (_, child) => ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (r) => _light((fire.glow * strength * 0.7).clamp(0.0, 0.9), center.withinRect(r)),
            child: child,
          ),
        )
      : CustomPaint(foregroundPainter: _LightPainter(this), child: child);

  Shader _light(double alpha, Offset at) => RadialGradient(
        colors: [FlamePalette.light.withValues(alpha: alpha), FlamePalette.light.withValues(alpha: alpha * 0.35), FlamePalette.light.withValues(alpha: 0)],
        stops: const [0, 0.45, 1],
      ).createShader(Rect.fromCircle(center: at, radius: reach));
}

class _LightPainter extends CustomPainter {
  _LightPainter(this.w) : super(repaint: w.fire);
  final FlameLight w;

  @override
  void paint(Canvas canvas, Size size) {
    final a = (w.fire.glow * w.strength).clamp(0.0, 1.3);
    if (a < 0.01) return;
    final at = w.center.alongSize(size);
    final box = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(w.radius));
    Paint light(double alpha, BlendMode mode) => Paint()
      ..blendMode = mode
      ..shader = w._light(alpha, at);
    canvas.drawRRect(box, light(0.16 * a, BlendMode.plus));
    canvas.drawRRect(box, light(math.min(0.55 * a, 1), BlendMode.overlay));
  }

  @override
  bool shouldRepaint(_LightPainter old) => old.w != w;
}
