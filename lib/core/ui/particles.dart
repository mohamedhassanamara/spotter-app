import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../motion.dart';

/// The shapes a particle can have: cells of one small texture, so a whole system is a single draw call.
enum ParticleShape {
  /// A hot dot with a soft falloff.
  spark,

  /// A dot with a hard edge.
  dot,

  /// A piece of paper that tumbles (it is drawn at the width it shows while turning).
  confetti,

  /// A coin that spins: a disc with a rim, as wide as it shows while turning.
  coin,

  /// A short stroke along its flight: a spark thrown hard.
  streak,
}

/// How a kind of particle is born and how it moves. Every pair is a range: each particle picks its own value, so no two are alike.
class ParticleSpec {
  const ParticleSpec({
    this.shape = ParticleShape.spark,
    required this.colors,
    this.size = const (2, 5),
    this.life = const (0.6, 1.4),
    this.speed = const (60, 200),
    this.angle = const (-math.pi, math.pi),
    this.spin = const (0, 0),
    this.gravity = 0,
    this.drag = 0,
    this.turbulence = 0,
    this.shrink = 0.6,
    this.cool = false,
  });

  final ParticleShape shape;

  /// One of these per particle; with [cool], a particle goes through all of them during its life (an ember dying).
  final List<Color> colors;
  final bool cool;

  /// Diameter in logical pixels, life in seconds, speed in pixels a second, direction in radians (0 right, -π/2 up), radians a second.
  final (double, double) size, life, speed, angle, spin;

  /// Pixels per second², down.
  final double gravity;

  /// How quickly the air stops it: 0 never, 3 within about a second.
  final double drag;

  /// Sideways wandering, in pixels per second².
  final double turbulence;

  /// How much of its size it loses by the end of its life.
  final double shrink;
}

/// A fixed pool of particles: nothing is allocated while it runs. Used for sparks, embers and confetti alike. The owner calls [step] once
/// a frame and paints with [paint] (one draw call however many there are). When the pool is full the oldest place is reused.
class ParticlePool {
  ParticlePool({int capacity = 160, int? seed})
      : _n = capacity,
        _rnd = math.Random(seed),
        _d = Float32List(capacity * _w),
        _spec = List.filled(capacity, null),
        _transforms = Float32List(capacity * 4),
        _rects = Float32List(capacity * 4),
        _colors = Int32List(capacity);

  static const _w = 12;
  static const _x = 0, _y = 1, _vx = 2, _vy = 3, _age = 4, _life = 5, _size = 6, _rot = 7, _spin = 8, _color = 9, _phase = 10, _flip = 11;

  final int _n;
  final math.Random _rnd;
  final Float32List _d;
  final List<ParticleSpec?> _spec;
  final Float32List _transforms, _rects;
  final Int32List _colors;
  int _next = 0, _alive = 0;

  int get alive => _alive;
  bool get isEmpty => _alive == 0;

  double _in((double, double) r) => r.$1 + (r.$2 - r.$1) * _rnd.nextDouble();

  /// Throws [count] particles from around [at] ([spread]: how far from it they may start).
  void emit(ParticleSpec s, Offset at, {int count = 1, Size spread = Size.zero, double scale = 1}) {
    for (var k = 0; k < count; k++) {
      final i = _next;
      _next = (_next + 1) % _n;
      if (_spec[i] == null) _alive++;
      _spec[i] = s;
      final o = i * _w, a = _in(s.angle), v = _in(s.speed) * scale;
      _d[o + _x] = at.dx + (_rnd.nextDouble() - 0.5) * spread.width;
      _d[o + _y] = at.dy + (_rnd.nextDouble() - 0.5) * spread.height;
      _d[o + _vx] = math.cos(a) * v;
      _d[o + _vy] = math.sin(a) * v;
      _d[o + _age] = 0;
      _d[o + _life] = _in(s.life);
      _d[o + _size] = _in(s.size) * scale;
      _d[o + _rot] = _rnd.nextDouble() * math.pi * 2;
      _d[o + _spin] = _in(s.spin) * (_rnd.nextBool() ? 1 : -1);
      _d[o + _color] = _rnd.nextInt(s.colors.length).toDouble();
      _d[o + _phase] = _rnd.nextDouble() * 100;
      _d[o + _flip] = _rnd.nextDouble() * math.pi * 2;
    }
  }

  /// Moves everything on by [dt] seconds.
  void step(double dt) {
    if (_alive == 0 || dt <= 0) return;
    for (var i = 0; i < _n; i++) {
      final s = _spec[i];
      if (s == null) continue;
      final o = i * _w;
      final age = _d[o + _age] += dt;
      if (age >= _d[o + _life]) {
        _spec[i] = null;
        _alive--;
        continue;
      }
      final keep = math.exp(-s.drag * dt);
      final p = _d[o + _phase];
      final wander = s.turbulence == 0 ? 0.0 : (math.sin(age * 5.3 + p) + math.sin(age * 8.9 + p * 1.7)) * 0.5 * s.turbulence;
      _d[o + _vx] = _d[o + _vx] * keep + wander * dt;
      _d[o + _vy] = _d[o + _vy] * keep + s.gravity * dt;
      _d[o + _x] += _d[o + _vx] * dt;
      _d[o + _y] += _d[o + _vy] * dt;
      _d[o + _rot] += _d[o + _spin] * dt;
      _d[o + _flip] += _d[o + _spin] * 1.7 * dt;
    }
  }

  void clear() {
    _spec.fillRange(0, _n, null);
    _alive = 0;
  }

  static const _cell = 32.0;

  /// The width of a tumbling piece of paper: full, three quarters, half, a quarter.
  static const _turns = 4;

  /// One row: spark, dot, the paper at each of its [_turns], the coin at each of them, the stroke.
  static final ui.Image _atlas = () {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    const r = _cell / 2;
    c.drawCircle(
      const Offset(r, r),
      r,
      Paint()
        ..shader = ui.Gradient.radial(const Offset(r, r), r, [
          Colors.white,
          Colors.white.withValues(alpha: 0.9),
          Colors.white.withValues(alpha: 0.22),
          Colors.white.withValues(alpha: 0),
        ], const [0, 0.22, 0.5, 1]),
    );
    c.drawCircle(const Offset(_cell + r, r), r - 1, Paint()..color = Colors.white);
    for (var i = 0; i < _turns; i++) {
      final w = (_cell - 4) * (i + 1) / _turns;
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(_cell * (2 + i) + r, r), width: w, height: _cell * 0.62), const Radius.circular(3)), Paint()..color = Colors.white);
    }
    for (var i = 0; i < _turns; i++) {
      final w = (_cell - 2) * (i + 1) / _turns, at = Offset(_cell * (2 + _turns + i) + r, r);
      final face = Rect.fromCenter(center: at, width: w, height: _cell - 2);
      c.drawOval(face, Paint()..color = Colors.white);
      // The rim: the face inside it is a shade darker, with a glint on the left.
      c.drawOval(Rect.fromCenter(center: at, width: w * 0.72, height: (_cell - 2) * 0.72), Paint()..color = Color.lerp(Colors.white, Colors.black, 0.18)!);
      c.drawOval(Rect.fromCenter(center: at - Offset(w * 0.14, _cell * 0.16), width: w * 0.22, height: _cell * 0.2), Paint()..color = Colors.white);
    }
    c.drawPath(
      Path()
        ..moveTo(_cell * (2 + 2 * _turns) + 1, r)
        ..quadraticBezierTo(_cell * (2 + 2 * _turns) + 22, r - 7, _cell * (3 + 2 * _turns) - 1, r)
        ..quadraticBezierTo(_cell * (2 + 2 * _turns) + 22, r + 7, _cell * (2 + 2 * _turns) + 1, r)
        ..close(),
      Paint()..color = Colors.white,
    );
    return rec.endRecording().toImageSync((_cell * (3 + 2 * _turns)).toInt(), _cell.toInt());
  }();

  void paint(Canvas canvas, {double opacity = 1}) {
    if (_alive == 0) return;
    var n = 0;
    for (var i = 0; i < _n; i++) {
      final s = _spec[i];
      if (s == null) continue;
      final o = i * _w, t = (_d[o + _age] / _d[o + _life]).clamp(0.0, 1.0);
      final grown = math.min(1.0, _d[o + _age] / 0.06);
      // (A spark's bright part is about half of its cell.)
      final px = _d[o + _size] * (1 - s.shrink * t) * grown * (s.shape == ParticleShape.spark ? 2 : 1);
      final scale = px / _cell;
      final cell = switch (s.shape) {
        ParticleShape.spark => 0,
        ParticleShape.dot => 1,
        ParticleShape.confetti => 2 + (math.cos(_d[o + _flip]).abs() * (_turns - 0.01)).floor(),
        ParticleShape.coin => 2 + _turns + (math.cos(_d[o + _flip]).abs() * (_turns - 0.01)).floor(),
        ParticleShape.streak => 2 + 2 * _turns,
      };
      // Coins stay upright, strokes point where they fly, the rest turns freely.
      final rot = switch (s.shape) {
        ParticleShape.coin => 0.0,
        ParticleShape.streak => math.atan2(_d[o + _vy], _d[o + _vx]),
        _ => _d[o + _rot],
      };
      final cos = math.cos(rot) * scale, sin = math.sin(rot) * scale;
      const half = _cell / 2;
      final k = n * 4;
      _transforms[k] = cos;
      _transforms[k + 1] = sin;
      _transforms[k + 2] = _d[o + _x] - cos * half + sin * half;
      _transforms[k + 3] = _d[o + _y] - sin * half - cos * half;
      _rects[k] = cell * _cell;
      _rects[k + 1] = 0;
      _rects[k + 2] = (cell + 1) * _cell;
      _rects[k + 3] = _cell;
      Color c;
      if (s.cool) {
        final f = t * (s.colors.length - 1);
        final a = f.floor();
        c = Color.lerp(s.colors[a], s.colors[math.min(a + 1, s.colors.length - 1)], f - a)!;
      } else {
        c = s.colors[_d[o + _color].toInt()];
      }
      // Alive for most of its life, gone gently at the end.
      final fade = t < 0.6 ? 1.0 : 1 - (t - 0.6) / 0.4;
      _colors[n] = c.withValues(alpha: c.a * fade * opacity).toARGB32();
      n++;
    }
    canvas.drawRawAtlas(
      _atlas,
      Float32List.sublistView(_transforms, 0, n * 4),
      Float32List.sublistView(_rects, 0, n * 4),
      Int32List.sublistView(_colors, 0, n),
      BlendMode.modulate,
      null,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }
}

/// Confetti (or sparks) thrown over [child] each time [trigger] changes. Nothing ticks once the last piece is gone; nothing at all under
/// Reduce Motion.
class ParticleBurst extends StatefulWidget {
  const ParticleBurst({super.key, required this.child, required this.trigger, required this.spec, this.count = 60, this.origin = Alignment.center, this.spread = Size.zero});
  final Widget child;
  final Object? trigger;
  final ParticleSpec spec;
  final int count;
  final Alignment origin;
  final Size spread;

  @override
  State<ParticleBurst> createState() => _ParticleBurstState();
}

class _ParticleBurstState extends State<ParticleBurst> with SingleTickerProviderStateMixin {
  late final ParticlePool _pool = ParticlePool(capacity: widget.count * 2);
  late final _ticker = createTicker(_tick);
  final _frame = ValueNotifier(0);
  Duration _last = Duration.zero;
  bool _due = false;

  @override
  void didUpdateWidget(ParticleBurst old) {
    super.didUpdateWidget(old);
    if (widget.trigger == null || widget.trigger == old.trigger || reduceMotion(context)) return;
    // Thrown on the next tick: the size is not known while building.
    _due = true;
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration now) {
    if (_due) {
      _due = false;
      final box = context.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize) _pool.emit(widget.spec, widget.origin.alongSize(box.size), count: widget.count, spread: widget.spread);
    }
    _pool.step(math.min((now - _last).inMicroseconds / 1e6, 0.05));
    _last = now;
    if (_pool.isEmpty) _ticker.stop();
    _frame.value++;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(foregroundPainter: _PoolPainter(_pool, _frame), child: widget.child);
}

class _PoolPainter extends CustomPainter {
  _PoolPainter(this.pool, Listenable frame) : super(repaint: frame);
  final ParticlePool pool;

  @override
  void paint(Canvas canvas, Size size) => pool.paint(canvas);

  @override
  bool shouldRepaint(_PoolPainter old) => old.pool != pool;
}
