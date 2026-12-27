import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:spotter/core/theme/cosmetic_palette.dart';
import 'package:spotter/core/theme/tokens.dart';

/// Procedural artwork of the store's profile covers (banners) and special avatar borders. No image assets: every piece is painted.
/// The colours live in [CosmeticPalette].

/// Every profile cover, in store order (the last is mythic).
const coverIds = [
  'cover:dawn_peaks',
  'cover:ocean_sunset',
  'cover:winter_night',
  'cover:city_neon',
  'cover:volcano',
  'cover:galaxy',
  'cover:olympus',
  'cover:eclipse',
];

/// Every special border, in store order (the last is mythic).
const borderIds = [
  'border:fire',
  'border:frost',
  'border:circuit',
  'border:solaris',
  'border:star_shine',
  'border:laurel',
  'border:champion',
  'border:void',
];

const _animatedIds = {
  'cover:volcano',
  'cover:galaxy',
  'cover:eclipse',
  'border:fire',
  'border:circuit',
  'border:solaris',
  'border:star_shine',
  'border:void',
};

typedef _P = CosmeticPalette;

const _still = AlwaysStoppedAnimation<double>(0.3);
const _tau = math.pi * 2;

/// A profile cover. Fills the box it is given, scaling and cropping its composition like `BoxFit.cover`.
class CoverArt extends StatefulWidget {
  const CoverArt({super.key, required this.id, this.animate = true});

  final String id;
  final bool animate;

  @override
  State<CoverArt> createState() => _CoverArtState();
}

class _CoverArtState extends _LoopState<CoverArt> {
  @override
  bool get wantsMotion => widget.animate && _animatedIds.contains(widget.id);

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _run
          ? _CoverPainter(widget.id, motion)
          : _StillPainter(widget.id, MediaQuery.devicePixelRatioOf(context), 0, _CoverPainter(widget.id, _still)),
      child: const SizedBox.expand(),
    ),
  );
}

/// A decorative frame around a circular avatar. [size] is the outer box; [child] is clipped to a centered circle of `size * 0.72`.
class SpecialBorder extends StatefulWidget {
  const SpecialBorder({super.key, required this.id, required this.size, required this.child, this.animate = true});

  final String? id;
  final double size;
  final Widget child;
  final bool animate;

  @override
  State<SpecialBorder> createState() => _SpecialBorderState();
}

class _SpecialBorderState extends _LoopState<SpecialBorder> {
  @override
  bool get wantsMotion => widget.animate && _animatedIds.contains(widget.id);

  @override
  Widget build(BuildContext context) {
    final plain = context.tokens.textTertiary;
    final id = widget.id, dpr = MediaQuery.devicePixelRatioOf(context);
    CustomPainter layer({required bool front}) {
      final live = _BorderPainter(id, motion, plain, front: front);
      // The plain ring is one stroke: nothing to save there.
      return _run || !borderIds.contains(id) ? live : _StillPainter('$id-$front', dpr, 0.3, live);
    }

    return RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.size,
        child: CustomPaint(
          painter: layer(front: false),
          foregroundPainter: layer(front: true),
          child: Center(
            child: ClipOval(child: SizedBox.square(dimension: widget.size * 0.72, child: widget.child)),
          ),
        ),
      ),
    );
  }
}

/// One repeating controller, created up front; runs only when the piece moves and the platform allows animation.
abstract class _LoopState<T extends StatefulWidget> extends State<T> with SingleTickerProviderStateMixin<T> {
  late final AnimationController _controller;
  bool _run = false;

  bool get wantsMotion;

  Animation<double> get motion => _run ? _controller : _still;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(seconds: 6));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(T oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    _run = wantsMotion && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (_run && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!_run && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

// ───────────────────────────── stills ─────────────────────────────

/// A piece that stands still, kept as a finished picture. These paintings are full of soft glows, and drawing them again on every
/// frame of a scroll is what makes a list of them stutter.
class _Still {
  ui.Image? image;

  static const _kept = 48;
  static final LinkedHashMap<(String, Size, double), _Still> _all = LinkedHashMap();

  static _Still of(String id, Size size, double dpr) {
    final key = (id, size, dpr);
    final s = _all.remove(key) ?? _Still();
    _all[key] = s;
    // (Not disposed: a piece still on screen may be holding it.)
    if (_all.length > _kept) _all.remove(_all.keys.first);
    return s;
  }

  bool _asked = false;

  void make(CustomPainter painter, Size size, double dpr, double margin) {
    if (_asked) return;
    _asked = true;
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec)
      ..scale(dpr)
      ..translate(margin, margin);
    painter.paint(canvas, size);
    final picture = rec.endRecording();
    picture.toImage(((size.width + margin * 2) * dpr).ceil(), ((size.height + margin * 2) * dpr).ceil()).then((i) {
      image = i;
      _StillPainter._ready.tell();
    }, onError: (Object _) {
      // No picture: it goes on being painted.
    }).whenComplete(picture.dispose);
  }
}

/// Tells the pieces on screen that a picture is ready.
class _StillsReady extends ChangeNotifier {
  void tell() => notifyListeners();
}

/// Draws [painter] from its kept picture once there is one; painted as usual until then.
class _StillPainter extends CustomPainter {
  _StillPainter(this.id, this.dpr, this.bleed, this.painter) : super(repaint: _ready);

  static final _ready = _StillsReady();

  final String id;
  final double dpr;

  /// How far it may reach out of its box, as a part of it.
  final double bleed;
  final CustomPainter painter;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final margin = (size.shortestSide * bleed).ceilToDouble();
    final still = _Still.of(id, size, dpr), image = still.image;
    if (image == null) {
      painter.paint(canvas, size);
      still.make(painter, size, dpr, margin);
      return;
    }
    canvas.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      Offset(-margin, -margin) & Size(image.width / dpr, image.height / dpr),
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(_StillPainter old) => old.id != id || old.dpr != dpr || painter.shouldRepaint(old.painter);
}

// ───────────────────────────── helpers ─────────────────────────────

Color _a(Color c, double a) => c.withValues(alpha: a.clamp(0.0, 1.0));

Paint _blur(Color c, double sigma) => Paint()
  ..color = c
  ..maskFilter = MaskFilter.blur(BlurStyle.normal, sigma);

double _pulse(double t, int k, double ph) => 0.5 + 0.5 * math.sin(_tau * (t * k + ph));

void _vfill(Canvas c, Rect r, List<Color> colors, [List<double>? stops]) => c.drawRect(
  r,
  Paint()
    ..shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: colors,
      stops: stops,
    ).createShader(r),
);

void _glowDisc(Canvas c, Offset o, double r, Color col, double a) => c.drawCircle(
  o,
  r,
  Paint()..shader = RadialGradient(colors: [_a(col, a), _a(col, a * 0.35), _a(col, 0)], stops: const [0, 0.45, 1])
      .createShader(Rect.fromCircle(center: o, radius: r)),
);

/// A four-point sparkle with concave sides.
Path _sparkle(Offset o, double s, [double k = 0.2]) {
  final i = s * k;
  return Path()
    ..moveTo(o.dx, o.dy - s)
    ..quadraticBezierTo(o.dx + i * 0.3, o.dy - i * 0.3, o.dx + s, o.dy)
    ..quadraticBezierTo(o.dx + i * 0.3, o.dy + i * 0.3, o.dx, o.dy + s)
    ..quadraticBezierTo(o.dx - i * 0.3, o.dy + i * 0.3, o.dx - s, o.dy)
    ..quadraticBezierTo(o.dx - i * 0.3, o.dy - i * 0.3, o.dx, o.dy - s)
    ..close();
}

void _drawSparkle(Canvas c, Offset o, double s, Color core, Color glow, [double a = 1]) {
  c.drawCircle(o, s * 0.9, _blur(_a(glow, 0.55 * a), s * 0.5));
  c.drawPath(_sparkle(o, s), Paint()..color = _a(core, a));
}

Offset _polar(Offset c, double r, double a) => c + Offset(math.cos(a) * r, math.sin(a) * r);

// ───────────────────────────── covers ─────────────────────────────

const _w0 = 320.0;
const _h0 = 180.0;
const _frame = Rect.fromLTWH(0, 0, _w0, _h0);

class _CoverPainter extends CustomPainter {
  _CoverPainter(this.id, this.anim) : super(repaint: anim);

  final String id;
  final Animation<double> anim;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = anim.value;
    final s = math.max(size.width / _w0, size.height / _h0);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate((size.width - _w0 * s) / 2, (size.height - _h0 * s) / 2)
      ..scale(s);
    switch (id) {
      case 'cover:dawn_peaks':
        _dawnPeaks(canvas);
      case 'cover:ocean_sunset':
        _oceanSunset(canvas);
      case 'cover:winter_night':
        _winterNight(canvas);
      case 'cover:city_neon':
        _cityNeon(canvas);
      case 'cover:volcano':
        _volcano(canvas, t);
      case 'cover:galaxy':
        _galaxy(canvas, t);
      case 'cover:olympus':
        _olympus(canvas);
      case 'cover:eclipse':
        _eclipse(canvas, t);
      default:
        _vfill(canvas, _frame, const [_P.neutralTop, _P.neutralBottom]);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CoverPainter old) => old.id != id || old.anim != anim;
}

Path _ridge(double base, double amp, int seed, {double step = 18}) {
  final r = math.Random(seed);
  final p = Path()
    ..moveTo(-4, _h0 + 4)
    ..lineTo(-4, base - amp * 0.4);
  var x = -4.0;
  var up = r.nextBool();
  while (x < _w0 + 4) {
    x += step * (0.6 + r.nextDouble() * 0.9);
    final y = up ? base - amp * (0.55 + 0.45 * r.nextDouble()) : base - amp * (0.08 + 0.3 * r.nextDouble());
    p.lineTo(x, y);
    up = !up;
  }
  return p
    ..lineTo(_w0 + 4, _h0 + 4)
    ..close();
}

void _bird(Canvas c, double x, double y, double s, Color col) {
  c.drawPath(
    Path()
      ..moveTo(x - 3 * s, y - 1.4 * s)
      ..quadraticBezierTo(x - 1.4 * s, y - 2.2 * s, x, y)
      ..quadraticBezierTo(x + 1.4 * s, y - 2.2 * s, x + 3 * s, y - 1.4 * s),
    Paint()
      ..color = col
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8 * s
      ..strokeCap = StrokeCap.round,
  );
}

void _dawnPeaks(Canvas c) {
  _vfill(c, _frame, _P.dawnSky, const [0, 0.24, 0.42, 0.56, 0.68]);
  const sun = Offset(214, 76);
  _glowDisc(c, sun, 120, _P.dawnSunGlow, 0.7);
  _glowDisc(c, sun, 40, _P.dawnSun, 0.85);
  c.drawCircle(sun, 16, Paint()..color = _P.dawnSun);
  for (final (x, y, w) in const [(30.0, 48.0, 96.0), (150.0, 60.0, 130.0), (236.0, 38.0, 70.0), (70.0, 70.0, 60.0)]) {
    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, 2.6), const Radius.circular(2)),
      Paint()..color = _a(_P.dawnMist, 0.35),
    );
  }
  for (var i = 0; i < 5; i++) {
    final base = 110.0 + i * 17;
    final amp = 42.0 - i * 5;
    final col = Color.lerp(_P.dawnRidges[i], _P.black, i * 0.06)!;
    final rect = Rect.fromLTRB(0, base - amp, _w0, base + 24);
    c.drawPath(
      _ridge(base, amp, 11 + i * 7, step: 16.0 + i * 5),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(col, _P.dawnSunGlow, 0.32 - i * 0.07)!, col, Color.lerp(col, _P.black, 0.3)!],
        ).createShader(rect),
    );
    if (i < 3) {
      c.drawPath(
        _ridge(base, amp, 11 + i * 7, step: 16.0 + i * 5),
        Paint()
          ..color = _a(_P.dawnSun, 0.45 - i * 0.12)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..strokeJoin = StrokeJoin.round,
      );
    }
    if (i < 4) {
      _vfill(c, Rect.fromLTRB(0, base - 6, _w0, base + 14), [
        _a(_P.dawnMist, 0),
        _a(_P.dawnMist, 0.2 - i * 0.04),
        _a(_P.dawnMist, 0),
      ]);
    }
  }
  final bird = _a(_P.dawnRidges[4], 0.75);
  _bird(c, 120, 44, 1.2, bird);
  _bird(c, 132, 50, 0.9, bird);
  _bird(c, 112, 54, 0.8, bird);
}

void _oceanSunset(Canvas c) {
  const horizon = 112.0;
  _vfill(c, const Rect.fromLTWH(0, 0, _w0, horizon), _P.oceanSky, const [0, 0.32, 0.62, 0.84, 1]);
  const sun = Offset(160, 110);
  _glowDisc(c, sun, 130, _P.oceanSunGlow, 0.55);
  c
    ..save()
    ..clipRect(const Rect.fromLTWH(0, 0, _w0, horizon));
  c.drawCircle(
    sun,
    26,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [_P.oceanSun, _P.oceanGlint, _P.oceanSunGlow],
      ).createShader(Rect.fromCircle(center: sun, radius: 26)),
  );
  c.restore();
  for (final (x, y, w, h) in const [
    (24.0, 44.0, 118.0, 7.0),
    (56.0, 53.0, 70.0, 4.0),
    (186.0, 28.0, 104.0, 8.0),
    (214.0, 39.0, 78.0, 4.5),
    (250.0, 74.0, 66.0, 4.0),
    (6.0, 82.0, 76.0, 3.5),
    (120.0, 88.0, 40.0, 2.5),
  ]) {
    final r = Rect.fromLTWH(x, y, w, h);
    c.drawRRect(
      RRect.fromRectAndRadius(r, Radius.circular(h / 2)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_a(_P.oceanCloudShade, 0.75), _a(_P.oceanCloud, 0.9)],
        ).createShader(r),
    );
  }
  _vfill(c, const Rect.fromLTRB(0, horizon, _w0, _h0), _P.oceanSea, const [0, 0.35, 1]);
  c.drawRect(const Rect.fromLTRB(0, horizon - 1.5, _w0, horizon + 2.5), _blur(_a(_P.oceanGlint, 0.55), 2));
  final rnd = math.Random(5);
  for (var j = 0; j < 18; j++) {
    final y = horizon + 2 + j * 3.4 + j * j * 0.07;
    final w = (56 - j * 2.4) * (0.65 + 0.6 * rnd.nextDouble());
    final x = 160 + (rnd.nextDouble() - 0.5) * (6 + j);
    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, y), width: w, height: 1.4), const Radius.circular(1)),
      Paint()..color = _a(_P.oceanGlint, 0.85 - j * 0.04),
    );
  }
  for (var j = 0; j < 30; j++) {
    final y = horizon + 4 + rnd.nextDouble() * 64;
    final x = rnd.nextDouble() * _w0;
    c.drawRect(Rect.fromCenter(center: Offset(x, y), width: 4 + rnd.nextDouble() * 10, height: 0.8), Paint()..color = _a(_P.oceanCloud, 0.18));
  }
  // a small sailboat on the horizon
  final dark = _P.oceanSea[2];
  c
    ..drawPath(
      Path()
        ..moveTo(236, horizon - 1)
        ..lineTo(252, horizon - 1)
        ..lineTo(249, horizon + 1.5)
        ..lineTo(239, horizon + 1.5)
        ..close(),
      Paint()..color = dark,
    )
    ..drawPath(
      Path()
        ..moveTo(244, horizon - 18)
        ..lineTo(244, horizon - 2)
        ..lineTo(252, horizon - 2)
        ..close(),
      Paint()..color = dark,
    )
    ..drawPath(
      Path()
        ..moveTo(243, horizon - 15)
        ..lineTo(243, horizon - 2)
        ..lineTo(237, horizon - 2)
        ..close(),
      Paint()..color = _a(dark, 0.85),
    );
  final bird = _a(_P.oceanSea[2], 0.7);
  _bird(c, 96, 64, 1.1, bird);
  _bird(c, 108, 70, 0.8, bird);
}

void _pine(Canvas c, double x, double base, double h, Color col, {double snow = 0.9}) {
  const tiers = 4;
  final w = h * 0.5;
  c.drawRect(Rect.fromLTWH(x - h * 0.03, base - h * 0.1, h * 0.06, h * 0.12), Paint()..color = col);
  for (var k = 0; k < tiers; k++) {
    final ty = base - h * 0.08 - h * (k / tiers) * 0.62;
    final tw = w * (1 - k / tiers * 0.62);
    final top = ty - h * 0.4;
    c.drawPath(
      Path()
        ..moveTo(x - tw / 2, ty)
        ..lineTo(x, top)
        ..lineTo(x + tw / 2, ty)
        ..quadraticBezierTo(x, ty - h * 0.05, x - tw / 2, ty)
        ..close(),
      Paint()..color = col,
    );
    if (snow > 0) {
      final sy = top + (ty - top) * 0.42;
      c.drawPath(
        Path()
          ..moveTo(x, top)
          ..lineTo(x + tw * 0.2, sy)
          ..quadraticBezierTo(x + tw * 0.08, sy - 1, x, sy + 0.6)
          ..quadraticBezierTo(x - tw * 0.1, sy - 1, x - tw * 0.2, sy)
          ..close(),
        Paint()..color = _a(_P.winterSnow[0], snow),
      );
      c.drawPath(
        Path()
          ..moveTo(x - tw / 2, ty)
          ..quadraticBezierTo(x - tw * 0.25, ty - 2.2, x, ty - h * 0.05)
          ..quadraticBezierTo(x - tw * 0.2, ty - 0.6, x - tw / 2, ty)
          ..close(),
        Paint()..color = _a(_P.winterSnow[0], snow * 0.8),
      );
    }
  }
}

void _winterNight(Canvas c) {
  _vfill(c, _frame, _P.winterSky, const [0, 0.45, 0.66]);
  final rnd = math.Random(21);
  for (var i = 0; i < 70; i++) {
    final o = Offset(rnd.nextDouble() * _w0, rnd.nextDouble() * 100);
    c.drawCircle(o, 0.35 + rnd.nextDouble() * 0.7, Paint()..color = _a(_P.white, 0.35 + rnd.nextDouble() * 0.6));
  }
  _drawSparkle(c, const Offset(60, 22), 3.5, _P.white, _P.winterMoonGlow);
  _drawSparkle(c, const Offset(150, 14), 2.6, _P.white, _P.winterMoonGlow);
  const moon = Offset(246, 38);
  _glowDisc(c, moon, 60, _P.winterMoonGlow, 0.45);
  c.drawCircle(moon, 15, Paint()..color = _P.winterMoon);
  for (final (dx, dy, r) in const [(-5.0, -4.0, 3.2), (4.0, 3.0, 2.4), (-2.0, 7.0, 1.6), (6.0, -6.0, 1.3)]) {
    c.drawCircle(moon + Offset(dx, dy), r, Paint()..color = _a(_P.winterMoonCrater, 0.7));
  }
  // far snowy hills
  final hills = Path()
    ..moveTo(0, 104)
    ..quadraticBezierTo(50, 84, 110, 100)
    ..quadraticBezierTo(170, 112, 220, 94)
    ..quadraticBezierTo(270, 80, 320, 98)
    ..lineTo(320, 122)
    ..lineTo(0, 122)
    ..close();
  c.drawPath(
    hills,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color.lerp(_P.winterHills[0], _P.winterSnow[1], 0.45)!, _P.winterHills[0], _P.winterHills[1]],
      ).createShader(const Rect.fromLTRB(0, 82, 320, 122)),
  );
  final far = math.Random(4);
  for (var x = 4.0; x < 320; x += 5 + far.nextDouble() * 7) {
    final y = 104 + 7 * math.sin(x / 40) + far.nextDouble() * 4;
    _pine(c, x, y + 14, 10 + far.nextDouble() * 8, _P.winterPineFar, snow: 0.35);
  }
  // frozen lake
  _vfill(c, const Rect.fromLTRB(0, 118, 320, 142), _P.winterLake);
  c.drawRect(const Rect.fromLTRB(238, 119, 254, 141), _blur(_a(_P.winterMoon, 0.45), 4));
  for (var i = 0; i < 6; i++) {
    c.drawLine(
      Offset(232.0 + i * 2.5, 121.0 + i * 3.5),
      Offset(260.0 - i * 2, 121.0 + i * 3.5),
      Paint()
        ..color = _a(_P.white, 0.55 - i * 0.07)
        ..strokeWidth = 0.8,
    );
  }
  c.drawLine(
    const Offset(0, 118.5),
    const Offset(320, 118.5),
    Paint()
      ..color = _a(_P.white, 0.25)
      ..strokeWidth = 0.6,
  );
  // foreground snow
  final ground = Path()
    ..moveTo(0, 140)
    ..quadraticBezierTo(60, 133, 130, 141)
    ..quadraticBezierTo(200, 148, 260, 138)
    ..quadraticBezierTo(300, 133, 320, 137)
    ..lineTo(320, 180)
    ..lineTo(0, 180)
    ..close();
  c.drawPath(ground, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: _P.winterSnow).createShader(const Rect.fromLTRB(0, 132, 320, 180)));
  // the cabin
  const cx = 108.0, cy = 142.0;
  _glowDisc(c, const Offset(cx + 2, cy - 6), 22, _P.winterWindow, 0.45);
  c.drawRect(const Rect.fromLTWH(cx - 12, cy - 13, 24, 13), Paint()..color = _P.winterCabin);
  c.drawRect(const Rect.fromLTWH(cx + 5, cy - 22, 3, 6), Paint()..color = _P.winterCabin);
  c.drawPath(
    Path()
      ..moveTo(cx - 15, cy - 12)
      ..lineTo(cx, cy - 23)
      ..lineTo(cx + 15, cy - 12)
      ..close(),
    Paint()..color = _P.winterSnow[0],
  );
  c.drawLine(
    const Offset(cx - 14, cy - 12),
    const Offset(cx + 14, cy - 12),
    Paint()
      ..color = _a(_P.winterPine, 0.6)
      ..strokeWidth = 1,
  );
  c.drawRect(const Rect.fromLTWH(cx - 1, cy - 9, 5, 5), Paint()..color = _P.winterWindow);
  c.drawRect(const Rect.fromLTWH(cx - 8, cy - 9, 4, 9), Paint()..color = _a(_P.winterPine, 0.8));
  c.drawOval(const Rect.fromLTWH(cx - 30, cy + 2, 50, 8), Paint()..color = _a(_P.winterWindow, 0.12));
  // big pines either side
  for (final (x, b, h) in const [(10.0, 160.0, 78.0), (34.0, 152.0, 60.0), (56.0, 164.0, 70.0), (78.0, 150.0, 40.0)]) {
    _pine(c, x, b, h, _P.winterPine);
  }
  for (final (x, b, h) in const [(312.0, 162.0, 80.0), (288.0, 150.0, 62.0), (268.0, 166.0, 54.0), (196.0, 148.0, 32.0)]) {
    _pine(c, x, b, h, _P.winterPine);
  }
  final flakes = math.Random(8);
  for (var i = 0; i < 40; i++) {
    c.drawCircle(Offset(flakes.nextDouble() * _w0, flakes.nextDouble() * _h0), 0.4 + flakes.nextDouble() * 0.6, Paint()..color = _a(_P.white, 0.5));
  }
}

void _cityNeon(Canvas c) {
  _vfill(c, _frame, _P.citySky, const [0, 0.5, 0.88]);
  final rnd = math.Random(3);
  for (var i = 0; i < 40; i++) {
    c.drawCircle(Offset(rnd.nextDouble() * _w0, rnd.nextDouble() * 70), 0.3 + rnd.nextDouble() * 0.5, Paint()..color = _a(_P.white, 0.2 + rnd.nextDouble() * 0.5));
  }
  const moon = Offset(262, 34);
  _glowDisc(c, moon, 40, _P.cityPink, 0.35);
  c.drawCircle(moon, 12, Paint()..color = _P.cityMoon);
  c.drawCircle(moon + const Offset(5, -3), 10.5, Paint()..color = Color.lerp(_P.citySky[0], _P.citySky[1], 0.35)!);
  _glowDisc(c, const Offset(60, 160), 150, _P.cityPink, 0.5);
  _glowDisc(c, const Offset(270, 150), 130, _P.cityCyan, 0.35);
  _glowDisc(c, const Offset(170, 175), 110, _P.cityViolet, 0.4);
  // far skyline
  var x = -4.0;
  final far = Path();
  while (x < _w0) {
    final w = 12 + rnd.nextDouble() * 18;
    final h = 40 + rnd.nextDouble() * 60;
    far.addRect(Rect.fromLTWH(x, 160 - h, w + 0.5, h + 20));
    if (rnd.nextDouble() < 0.25) far.addRect(Rect.fromLTWH(x + w / 2 - 0.6, 160 - h - 10, 1.2, 10));
    x += w;
  }
  c.drawPath(far, Paint()..color = _P.cityFar);
  for (var i = 0; i < 70; i++) {
    c.drawRect(Rect.fromLTWH(rnd.nextDouble() * _w0, 80 + rnd.nextDouble() * 70, 1.4, 1.8), Paint()..color = _a(_P.cityWindow, 0.25));
  }
  // near skyline with lit windows
  x = -6;
  var n = 0;
  final windowColors = [_P.cityWindow, _P.cityWindow, _P.cityCyan, _P.cityPink];
  while (x < _w0) {
    final w = 20 + rnd.nextDouble() * 24;
    final h = 26 + rnd.nextDouble() * 58;
    final top = 168 - h;
    final r = Rect.fromLTWH(x, top, w, h + 20);
    c.drawRect(r, Paint()..color = _P.cityNear);
    for (var wy = top + 5; wy < 170; wy += 5.5) {
      for (var wx = x + 3; wx < x + w - 3; wx += 4.5) {
        if (rnd.nextDouble() < 0.33) {
          c.drawRect(Rect.fromLTWH(wx, wy, 2.2, 2.8), Paint()..color = _a(windowColors[rnd.nextInt(4)], 0.55 + rnd.nextDouble() * 0.4));
        }
      }
    }
    if (n == 1 || n == 4 || n == 7) {
      final neon = n == 4 ? _P.cityCyan : _P.cityPink;
      final edge = Path()
        ..moveTo(x + 0.5, top + 0.5)
        ..lineTo(x + w - 0.5, top + 0.5);
      c
        ..drawPath(edge, _blur(neon, 2.5)..style = PaintingStyle.stroke..strokeWidth = 3)
        ..drawPath(edge, Paint()..color = _a(_P.white, 0.9)..style = PaintingStyle.stroke..strokeWidth = 0.8);
    }
    if (n == 3) {
      final sign = RRect.fromRectAndRadius(Rect.fromLTWH(x + w / 2 - 3, top + 8, 6, 22), const Radius.circular(2));
      c
        ..drawRRect(sign, _blur(_P.cityPink, 3)..style = PaintingStyle.stroke..strokeWidth = 2.5)
        ..drawRRect(sign, Paint()..color = _P.cityPink..style = PaintingStyle.stroke..strokeWidth = 1);
    }
    if (n == 6) {
      c
        ..drawLine(Offset(x + w / 2, top), Offset(x + w / 2, top - 14), Paint()..color = _P.cityNear..strokeWidth = 1.2)
        ..drawCircle(Offset(x + w / 2, top - 14), 2.4, _blur(_P.cityPink, 2))
        ..drawCircle(Offset(x + w / 2, top - 14), 1, Paint()..color = _P.white);
    }
    x += w + 1 + rnd.nextDouble() * 3;
    n++;
  }
  // the street
  _vfill(c, const Rect.fromLTRB(0, 164, 320, 180), [_a(_P.cityPink, 0.55), _a(_P.cityNear, 0.95)]);
  for (var i = 0; i < 14; i++) {
    final y = 170 + rnd.nextDouble() * 7;
    final sx = rnd.nextDouble() * _w0;
    final col = i.isEven ? _P.cityCyan : _P.cityPink;
    c.drawLine(Offset(sx, y), Offset(sx + 10 + rnd.nextDouble() * 18, y), _blur(col, 1)..strokeWidth = 1.1..strokeCap = StrokeCap.round);
  }
}

void _volcano(Canvas c, double t) {
  _vfill(c, _frame, _P.volcanoSky, const [0, 0.45, 0.9]);
  const crater = Offset(160, 70);
  _glowDisc(c, crater, 150, _P.lavaOrange, 0.4);
  // smoke plume lit from below
  for (var i = 9; i >= 0; i--) {
    final drift = math.sin(_tau * (t + i * 0.1)) * 1.5;
    final o = Offset(160 + i * 10 + i * i * 0.6 + drift, 60 - i * 7.5);
    final r = 9 + i * 3.2;
    c.drawCircle(o, r, _blur(Color.lerp(_P.volcanoSmoke, _P.lavaRed, math.max(0, 0.45 - i * 0.06))!.withValues(alpha: 0.9 - i * 0.04), 4 + i * 0.6));
  }
  final mountain = Path()
    ..moveTo(-6, 182)
    ..lineTo(-6, 166)
    ..quadraticBezierTo(60, 150, 110, 108)
    ..quadraticBezierTo(128, 88, 138, 71)
    ..lineTo(146, 74)
    ..quadraticBezierTo(160, 77, 174, 74)
    ..lineTo(182, 70)
    ..quadraticBezierTo(196, 92, 214, 110)
    ..quadraticBezierTo(262, 152, 326, 162)
    ..lineTo(326, 182)
    ..close();
  c.drawPath(mountain, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: _P.volcanoRock).createShader(const Rect.fromLTRB(0, 70, 320, 180)));
  // sun-lit... lava-lit flanks
  c.drawPath(
    mountain,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, -0.75),
        radius: 0.55,
        colors: [_a(_P.lavaOrange, 0.35), _a(_P.lavaRed, 0.12), _a(_P.lavaRed, 0)],
      ).createShader(const Rect.fromLTRB(40, 60, 280, 180)),
  );
  final flick = 0.85 + 0.15 * _pulse(t, 3, 0.2);
  // lava rivers
  final rivers = [
    Path()
      ..moveTo(150, 75)
      ..cubicTo(138, 100, 124, 124, 112, 140)
      ..cubicTo(102, 154, 92, 168, 84, 184),
    Path()
      ..moveTo(170, 75)
      ..cubicTo(182, 98, 196, 116, 204, 134)
      ..cubicTo(212, 150, 226, 166, 236, 184),
    Path()
      ..moveTo(160, 77)
      ..cubicTo(162, 100, 156, 130, 160, 184),
  ];
  for (final (i, r) in rivers.indexed) {
    final w = i == 2 ? 0.6 : 1.0;
    c
      ..drawPath(r, _blur(_a(_P.lavaRed, 0.9 * flick), 4)..style = PaintingStyle.stroke..strokeWidth = 7 * w)
      ..drawPath(r, Paint()..color = _P.lavaOrange..style = PaintingStyle.stroke..strokeWidth = 2.8 * w..strokeCap = StrokeCap.round)
      ..drawPath(r, Paint()..color = _a(_P.lavaYellow, flick)..style = PaintingStyle.stroke..strokeWidth = 1 * w..strokeCap = StrokeCap.round);
  }
  // crater pool
  c.drawOval(Rect.fromCenter(center: crater + const Offset(0, 3), width: 48, height: 14), _blur(_a(_P.lavaOrange, flick), 5));
  c.drawOval(
    Rect.fromCenter(center: crater + const Offset(0, 3.5), width: 34, height: 6),
    Paint()..shader = const RadialGradient(colors: [_P.lavaYellow, _P.lavaOrange, _P.lavaRed]).createShader(Rect.fromCenter(center: crater, width: 34, height: 10)),
  );
  // foreground ridge
  final front = Path()
    ..moveTo(-4, 182)
    ..lineTo(-4, 160)
    ..quadraticBezierTo(40, 152, 70, 164)
    ..quadraticBezierTo(110, 176, 150, 170)
    ..quadraticBezierTo(220, 160, 260, 170)
    ..quadraticBezierTo(296, 178, 324, 166)
    ..lineTo(324, 182)
    ..close();
  c
    ..drawPath(front, Paint()..color = _P.volcanoRock[1])
    ..drawPath(front, Paint()..color = _a(_P.lavaOrange, 0.35)..style = PaintingStyle.stroke..strokeWidth = 0.8);
  // rising embers
  final rnd = math.Random(17);
  for (var i = 0; i < 46; i++) {
    final ph = rnd.nextDouble();
    final k = 1 + rnd.nextInt(2);
    final u = (t * k + ph) % 1.0;
    final spread = (rnd.nextDouble() - 0.5) * 30;
    final o = Offset(160 + spread + u * 30 * (0.4 + rnd.nextDouble()) + math.sin(u * 7 + ph * 12) * 5, 72 - u * (70 + rnd.nextDouble() * 40));
    final size = (0.6 + rnd.nextDouble() * 1.1) * (1 - u * 0.5);
    final a = (1 - u) * (u < 0.1 ? u * 10 : 1);
    c
      ..drawCircle(o, size * 2.4, _blur(_a(_P.lavaOrange, a * 0.6), 1.6))
      ..drawCircle(o, size, Paint()..color = _a(_P.ember, a));
  }
}

void _galaxy(Canvas c, double t) {
  c.drawRect(
    _frame,
    Paint()..shader = RadialGradient(center: const Alignment(0.1, -0.1), radius: 1.1, colors: _P.galaxySpace, stops: const [0, 0.55, 1]).createShader(_frame),
  );
  c
    ..save()
    ..translate(160, 90)
    ..rotate(-0.32)
    ..drawOval(Rect.fromCenter(center: Offset.zero, width: 460, height: 64), _blur(_a(_P.starBlue, 0.12), 14))
    ..drawOval(Rect.fromCenter(center: Offset.zero, width: 360, height: 26), _blur(_a(_P.white, 0.1), 8))
    ..restore();
  for (final (o, r, col, a) in [
    (const Offset(110, 66), 64.0, _P.nebulaMagenta, 0.55),
    (const Offset(214, 104), 76.0, _P.nebulaBlue, 0.55),
    (const Offset(258, 50), 40.0, _P.nebulaTeal, 0.45),
    (const Offset(150, 112), 34.0, _P.nebulaPink, 0.4),
    (const Offset(60, 120), 38.0, _P.nebulaBlue, 0.35),
  ]) {
    c.drawCircle(o, r, _blur(_a(col, a), r * 0.45));
  }
  c.drawCircle(const Offset(172, 86), 18, _blur(_a(_P.black, 0.45), 9));
  c.drawCircle(const Offset(150, 84), 22, _blur(_a(_P.nebulaPink, 0.25), 6));
  final rnd = math.Random(31);
  for (var i = 0; i < 150; i++) {
    final o = Offset(rnd.nextDouble() * _w0, rnd.nextDouble() * _h0);
    final base = 0.3 + rnd.nextDouble() * 0.7;
    final tw = 0.35 + 0.65 * _pulse(t, 1 + rnd.nextInt(3), rnd.nextDouble());
    c.drawCircle(o, 0.3 + rnd.nextDouble() * 0.7, Paint()..color = _a(i.isEven ? _P.white : _P.starBlue, base * tw));
  }
  for (final (i, (o, s)) in const [
    (Offset(84, 40), 5.0),
    (Offset(236, 32), 4.0),
    (Offset(200, 140), 4.5),
    (Offset(290, 110), 3.0),
    (Offset(130, 150), 3.0),
    (Offset(30, 30), 3.4),
  ].indexed) {
    final p = 0.6 + 0.4 * _pulse(t, 1 + i % 2, i * 0.17);
    _drawSparkle(c, o, s * p * 1.4, _P.white, i.isEven ? _P.nebulaPink : _P.nebulaTeal);
  }
  // ringed planet
  const pc = Offset(42, 148);
  final ring = Rect.fromCenter(center: Offset.zero, width: 72, height: 16);
  c
    ..save()
    ..translate(pc.dx, pc.dy)
    ..rotate(-0.3)
    ..drawArc(ring, math.pi, math.pi, false, Paint()..color = _a(_P.planetRing, 0.7)..style = PaintingStyle.stroke..strokeWidth = 2.2)
    ..restore();
  c.drawCircle(
    pc,
    22,
    Paint()..shader = RadialGradient(center: const Alignment(-0.4, -0.5), colors: _P.planet).createShader(Rect.fromCircle(center: pc, radius: 22)),
  );
  c.drawCircle(pc, 22, Paint()..color = _a(_P.nebulaTeal, 0.6)..style = PaintingStyle.stroke..strokeWidth = 0.8);
  c
    ..save()
    ..translate(pc.dx, pc.dy)
    ..rotate(-0.3)
    ..drawArc(ring, 0, math.pi, false, Paint()..color = _P.planetRing..style = PaintingStyle.stroke..strokeWidth = 2.2)
    ..restore();
}

/// A cartoon cloud: the union of [puffs], lit from the top and shaded underneath.
void _cloudBank(Canvas c, List<(double, double, double)> puffs, {double alpha = 1}) {
  if (puffs.isEmpty) return;
  final path = Path();
  var top = double.infinity, bottom = -double.infinity;
  for (final (x, y, r) in puffs) {
    path.addOval(Rect.fromCircle(center: Offset(x, y), radius: r));
    top = math.min(top, y - r);
    bottom = math.max(bottom, y + r);
  }
  c
    ..drawPath(path.shift(const Offset(0, 3)), _blur(_a(_P.cloudDeep, 0.35 * alpha), 4))
    ..drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_a(_P.cloud, alpha), _a(_P.cloud, alpha), _a(_P.cloudShade, alpha)],
          stops: const [0, 0.35, 0.85],
        ).createShader(Rect.fromLTRB(0, top, _w0, bottom)),
    );
}

/// Rows of overlapping puffs, back to front, for a soft cloud sea.
List<List<(double, double, double)>> _cloudRows(int seed, List<(double, double, double)> rows) {
  final r = math.Random(seed);
  return [
    for (final (y, rMin, rMax) in rows)
      [
        for (var x = -10.0 + r.nextDouble() * 10; x < _w0 + 20; x += rMin * 1.1 + r.nextDouble() * rMin * 0.6)
          (x, y + (r.nextDouble() - 0.5) * 8, rMin + r.nextDouble() * (rMax - rMin)),
      ],
  ];
}

void _olympus(Canvas c) {
  _vfill(c, _frame, _P.olympusSky, const [0, 0.3, 0.62, 0.9]);
  const src = Offset(160, -20);
  _glowDisc(c, const Offset(160, 20), 150, _P.olympusRay, 0.55);
  for (var i = 0; i < 11; i++) {
    final a = math.pi / 2 + (i - 5) * 0.2;
    final p = Path()
      ..moveTo(src.dx, src.dy)
      ..lineTo(src.dx + math.cos(a - 0.045) * 260, src.dy + math.sin(a - 0.045) * 260)
      ..lineTo(src.dx + math.cos(a + 0.045) * 260, src.dy + math.sin(a + 0.045) * 260)
      ..close();
    c.drawPath(p, _blur(_a(_P.olympusRay, i.isEven ? 0.22 : 0.12), 3));
  }
  _cloudBank(c, const [(14.0, 130.0, 18.0), (40.0, 122.0, 14.0), (62.0, 132.0, 12.0)], alpha: 0.75);
  _cloudBank(c, const [(258.0, 132.0, 12.0), (282.0, 122.0, 15.0), (308.0, 130.0, 18.0)], alpha: 0.75);
  _glowDisc(c, const Offset(160, 86), 90, _P.goldLight, 0.55);
  // temple
  const left = 100.0, right = 220.0;
  final goldV = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: const [_P.goldPale, _P.goldMain, _P.goldDark]);
  for (var s = 0; s < 3; s++) {
    final r = Rect.fromLTRB(left - 14 + s * 6, 124 - s * 4.0, right + 14 - s * 6, 128 - s * 4.0);
    c
      ..drawRect(r, Paint()..shader = goldV.createShader(r))
      ..drawLine(r.topLeft, r.topRight, Paint()..color = _a(_P.goldPale, 0.9)..strokeWidth = 0.6);
  }
  const colTop = 72.0, colBottom = 116.0;
  for (var k = 0; k < 6; k++) {
    final cx = left + 8 + k * ((right - left - 16) / 5);
    final r = Rect.fromLTRB(cx - 4.5, colTop, cx + 4.5, colBottom);
    c.drawRect(
      r,
      Paint()
        ..shader = const LinearGradient(colors: [_P.goldDark, _P.goldPale, _P.goldMain, _P.goldDark], stops: [0, 0.3, 0.6, 1]).createShader(r),
    );
    for (final f in const [-2.0, 0.0, 2.0]) {
      c.drawLine(Offset(cx + f, colTop + 3), Offset(cx + f, colBottom - 2), Paint()..color = _a(_P.marbleShadow, 0.35)..strokeWidth = 0.4);
    }
    c
      ..drawRect(Rect.fromLTRB(cx - 6, colTop - 1, cx + 6, colTop + 2.5), Paint()..shader = goldV.createShader(Rect.fromLTRB(cx - 6, colTop - 1, cx + 6, colTop + 2.5)))
      ..drawRect(Rect.fromLTRB(cx - 5.5, colBottom - 2, cx + 5.5, colBottom), Paint()..color = _P.goldMain);
  }
  final beam = Rect.fromLTRB(left - 6, 63, right + 6, 71);
  c
    ..drawRect(beam, Paint()..shader = goldV.createShader(beam))
    ..drawLine(Offset(beam.left, 67), Offset(beam.right, 67), Paint()..color = _a(_P.marbleShadow, 0.5)..strokeWidth = 0.5);
  for (var x = beam.left + 4; x < beam.right - 2; x += 6) {
    c.drawRect(Rect.fromLTWH(x, 67.6, 1.6, 3), Paint()..color = _a(_P.marbleShadow, 0.35));
  }
  final ped = Path()
    ..moveTo(left - 10, 63)
    ..lineTo(160, 42)
    ..lineTo(right + 10, 63)
    ..close();
  c.drawPath(ped, Paint()..shader = goldV.createShader(const Rect.fromLTRB(90, 42, 230, 63)));
  final inner = Path()
    ..moveTo(left + 2, 60.5)
    ..lineTo(160, 47)
    ..lineTo(right - 2, 60.5)
    ..close();
  c.drawPath(inner, Paint()..color = _a(_P.marbleShadow, 0.35));
  c
    ..drawCircle(const Offset(160, 55), 3.2, Paint()..color = _P.goldPale)
    ..drawPath(ped, Paint()..color = _a(_P.goldPale, 0.9)..style = PaintingStyle.stroke..strokeWidth = 0.7);
  _drawSparkle(c, const Offset(160, 38), 5, _P.white, _P.goldLight);
  _drawSparkle(c, const Offset(224, 58), 2.5, _P.white, _P.goldLight);
  _drawSparkle(c, const Offset(98, 74), 2.2, _P.white, _P.goldLight);
  // front cloud sea
  for (final row in _cloudRows(2, const [(146.0, 10.0, 17.0), (162.0, 12.0, 20.0), (180.0, 14.0, 22.0)])) {
    _cloudBank(c, row);
  }
}

void _eclipse(Canvas c, double t) {
  c.drawRect(
    _frame,
    Paint()..shader = RadialGradient(center: const Alignment(0, -0.1), radius: 1.0, colors: _P.eclipseSky, stops: const [0, 0.5, 1]).createShader(_frame),
  );
  c
    ..drawCircle(const Offset(54, 40), 70, _blur(_a(_P.eclipseViolet, 0.35), 30))
    ..drawCircle(const Offset(280, 120), 80, _blur(_a(_P.eclipseMagenta, 0.25), 34));
  final rnd = math.Random(44);
  for (var i = 0; i < 90; i++) {
    final o = Offset(rnd.nextDouble() * _w0, rnd.nextDouble() * 150);
    final tw = 0.4 + 0.6 * _pulse(t, 1 + rnd.nextInt(2), rnd.nextDouble());
    c.drawCircle(o, 0.3 + rnd.nextDouble() * 0.6, Paint()..color = _a(i % 3 == 0 ? _P.corona : _P.white, (0.3 + rnd.nextDouble() * 0.6) * tw));
  }
  const cen = Offset(160, 80);
  const R = 30.0;
  _glowDisc(c, cen, 120, _P.eclipseViolet, 0.6);
  _glowDisc(c, cen, 80, _P.corona, 0.45);
  // corona streamers
  final coronaPaint = Paint()
    ..shader = RadialGradient(
      colors: [_P.coronaHot, _P.corona, _P.goldMain, _a(_P.goldMain, 0)],
      stops: const [0.38, 0.5, 0.68, 1],
    ).createShader(Rect.fromCircle(center: cen, radius: R * 2.7))
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.4);
  final sr = math.Random(9);
  c
    ..save()
    ..translate(cen.dx, cen.dy)
    ..rotate(t * _tau / 36)
    ..translate(-cen.dx, -cen.dy);
  for (var i = 0; i < 36; i++) {
    final a = i / 36 * _tau + (sr.nextDouble() - 0.5) * 0.12;
    final len = R * (0.35 + sr.nextDouble() * 1.25) * (0.85 + 0.25 * _pulse(t, 1 + sr.nextInt(3), sr.nextDouble()));
    final hw = 0.06 + sr.nextDouble() * 0.07;
    final tip = _polar(cen, R + len, a + math.sin(_tau * t + i) * 0.02);
    c.drawPath(
      Path()
        ..moveTo(_polar(cen, R - 1, a - hw).dx, _polar(cen, R - 1, a - hw).dy)
        ..quadraticBezierTo(_polar(cen, R + len * 0.45, a - hw * 0.4).dx, _polar(cen, R + len * 0.45, a - hw * 0.4).dy, tip.dx, tip.dy)
        ..quadraticBezierTo(_polar(cen, R + len * 0.45, a + hw * 0.4).dx, _polar(cen, R + len * 0.45, a + hw * 0.4).dy, _polar(cen, R - 1, a + hw).dx, _polar(cen, R - 1, a + hw).dy)
        ..close(),
      coronaPaint,
    );
  }
  c.restore();
  c
    ..drawCircle(cen, R + 1.5, _blur(_a(_P.coronaHot, 0.9), 3)..style = PaintingStyle.stroke..strokeWidth = 3)
    ..drawCircle(cen, R, Paint()..color = _P.eclipseMoon)
    ..drawCircle(cen, R, Paint()..color = _a(_P.coronaHot, 0.85)..style = PaintingStyle.stroke..strokeWidth = 0.7);
  // diamond ring
  final dia = _polar(cen, R, -0.75);
  final f = 0.75 + 0.25 * _pulse(t, 2, 0);
  c
    ..drawCircle(dia, 9 * f, _blur(_a(_P.coronaHot, 0.8), 5))
    ..drawCircle(dia, 2.2, Paint()..color = _P.white);
  for (final a in const [0.0, math.pi / 2]) {
    final d = Offset(math.cos(a), math.sin(a)) * 16 * f;
    c.drawLine(dia - d, dia + d, Paint()..color = _a(_P.white, 0.85)..strokeWidth = 0.8..strokeCap = StrokeCap.round);
  }
  // gold-rimmed horizon
  final hills = Path()
    ..moveTo(-4, 182)
    ..lineTo(-4, 150)
    ..quadraticBezierTo(40, 136, 86, 152)
    ..quadraticBezierTo(120, 162, 160, 150)
    ..quadraticBezierTo(210, 134, 250, 150)
    ..quadraticBezierTo(290, 162, 324, 146)
    ..lineTo(324, 182)
    ..close();
  c
    ..drawPath(hills, Paint()..color = _P.eclipseHills)
    ..drawPath(hills, _blur(_a(_P.goldMain, 0.5), 2)..style = PaintingStyle.stroke..strokeWidth = 1.6)
    ..drawPath(hills, Paint()..color = _a(_P.goldLight, 0.85)..style = PaintingStyle.stroke..strokeWidth = 0.6);
  for (var i = 0; i < 4; i++) {
    final o = Offset(60.0 + i * 70 + (i.isEven ? 6 : -10), 30.0 + (i * 37) % 60);
    _drawSparkle(c, o, 2.6 * (0.6 + 0.4 * _pulse(t, 1, i * 0.25)), _P.goldPale, _P.goldMain);
  }
}

// ───────────────────────────── borders ─────────────────────────────

class _BorderPainter extends CustomPainter {
  _BorderPainter(this.id, this.anim, this.plain, {required this.front}) : super(repaint: anim);

  final String? id;
  final Animation<double> anim;
  final Color plain;
  final bool front;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final g = _Ring(size);
    final t = anim.value;
    switch (id) {
      case 'border:fire':
        _fire(canvas, g, t, front);
      case 'border:frost':
        _frost(canvas, g, front);
      case 'border:circuit':
        _circuit(canvas, g, t, front);
      case 'border:solaris':
        _solaris(canvas, g, t, front);
      case 'border:star_shine':
        _starShine(canvas, g, t, front);
      case 'border:laurel':
        _laurel(canvas, g, front);
      case 'border:champion':
        _champion(canvas, g, front);
      case 'border:void':
        _void(canvas, g, t, front);
      default:
        if (front) {
          canvas.drawCircle(g.c, g.ra + g.u * 1.5, Paint()..color = plain..style = PaintingStyle.stroke..strokeWidth = g.u * 2.5);
        }
    }
  }

  @override
  bool shouldRepaint(_BorderPainter old) => old.id != id || old.anim != anim || old.plain != plain || old.front != front;
}

/// The geometry of a frame: center, avatar radius, outer radius and a unit (1 at a 140 px box).
class _Ring {
  _Ring(Size s)
    : c = s.center(Offset.zero),
      R = s.shortestSide / 2,
      ra = s.shortestSide * 0.36,
      u = s.shortestSide / 140;

  final Offset c;
  // ignore: non_constant_identifier_names
  final double R, ra, u;

  /// The band between the avatar and the box edge.
  double get band => R - ra;

  Paint ring(double width, List<Color> colors, {double rotation = 0}) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..shader = SweepGradient(colors: colors, transform: GradientRotation(rotation)).createShader(Rect.fromCircle(center: c, radius: R));
}

const _goldSweep = [_P.goldLight, _P.goldMain, _P.goldDark, _P.goldMain, _P.goldPale, _P.goldMain, _P.goldDark, _P.goldMain, _P.goldLight];

void _goldRing(Canvas c, _Ring g, double r, double w) {
  c
    ..drawCircle(g.c, r, g.ring(w, _goldSweep, rotation: -0.6))
    ..drawCircle(g.c, r - w / 2, Paint()..color = _P.goldDeep..style = PaintingStyle.stroke..strokeWidth = g.u * 0.7)
    ..drawCircle(g.c, r + w / 2, Paint()..color = _a(_P.goldPale, 0.9)..style = PaintingStyle.stroke..strokeWidth = g.u * 0.6);
}

void _fire(Canvas c, _Ring g, double t, bool front) {
  if (!front) {
    c.drawCircle(g.c, g.ra + g.u * 4, _blur(_a(_P.fireOrange, 0.7), g.u * 7)..style = PaintingStyle.stroke..strokeWidth = g.u * 10);
    return;
  }
  const n = 16;
  final rnd = math.Random(7);
  final flames = <(double, double, double, double)>[];
  for (var i = 0; i < n * 2; i++) {
    final a = i / (n * 2) * _tau + (rnd.nextDouble() - 0.5) * 0.12;
    final flick = 0.7 + 0.3 * _pulse(t, 2 + rnd.nextInt(3), rnd.nextDouble());
    final rise = math.max(0.4, 0.62 + 0.6 * -math.sin(a)); // taller at the top
    final len = math.min(g.band + g.u * 3, g.band * (i.isOdd ? 0.3 + 0.25 * rnd.nextDouble() : 0.65 + 0.45 * rnd.nextDouble()) * rise * flick + g.u * 3);
    final sway = math.sin(_tau * (t * 2 + i * 0.13)) * 0.4;
    flames.add((a, len, sway, 1.0 + rnd.nextDouble() * 0.3));
  }
  Path tongue(double a, double len, double sway, double wide, double scale) {
    final base = g.ra - g.u * 1.5;
    final hw = math.pi / n * wide * scale;
    final b1 = _polar(g.c, base, a - hw);
    final b2 = _polar(g.c, base, a + hw);
    final radial = Offset(math.cos(a), math.sin(a));
    final tangent = Offset(-math.sin(a), math.cos(a));
    var dir = radial + const Offset(0, -0.55) + tangent * sway;
    dir = dir / dir.distance;
    final root = _polar(g.c, base, a);
    final tip = root + dir * (len * scale + g.u * 1.5);
    final mid = root + dir * len * scale * 0.45;
    return Path()
      ..moveTo(b1.dx, b1.dy)
      ..cubicTo(b1.dx + (b1.dx - root.dx) * 0.8 + dir.dx * len * scale * 0.3, b1.dy + (b1.dy - root.dy) * 0.8 + dir.dy * len * scale * 0.3, mid.dx + (b1.dx - root.dx) * 0.6, mid.dy + (b1.dy - root.dy) * 0.6, tip.dx, tip.dy)
      ..cubicTo(mid.dx + (b2.dx - root.dx) * 0.6, mid.dy + (b2.dy - root.dy) * 0.6, b2.dx + (b2.dx - root.dx) * 0.8 + dir.dx * len * scale * 0.3, b2.dy + (b2.dy - root.dy) * 0.8 + dir.dy * len * scale * 0.3, b2.dx, b2.dy)
      ..close();
  }

  for (final (scale, col) in [(1.0, _P.fireRed), (0.74, _P.fireOrange), (0.46, _P.fireYellow), (0.22, _P.fireCore)]) {
    final paint = Paint()..color = col;
    for (final (a, len, sway, wide) in flames) {
      c.drawPath(tongue(a, len, sway, wide, scale), paint);
    }
  }
  c
    ..drawCircle(g.c, g.ra + g.u, g.ring(g.u * 3.2, const [_P.fireDark, _P.fireRed, _P.fireOrange, _P.fireYellow, _P.fireOrange, _P.fireRed, _P.fireDark], rotation: math.pi / 2))
    ..drawCircle(g.c, g.ra + g.u * 0.2, Paint()..color = _a(_P.fireCore, 0.8)..style = PaintingStyle.stroke..strokeWidth = g.u * 0.7);
  for (var i = 0; i < 8; i++) {
    final ph = i / 8;
    final u = (t * 2 + ph) % 1.0;
    final x = g.c.dx + (i - 3.5) * g.u * 12 + math.sin(_tau * (u + ph)) * g.u * 3;
    final y = g.c.dy - g.ra - u * g.band * 1.1 + g.u * 6;
    c.drawCircle(Offset(x, y), g.u * (1.3 - u), Paint()..color = _a(_P.fireYellow, 1 - u));
  }
}

void _frost(Canvas c, _Ring g, bool front) {
  if (!front) {
    c.drawCircle(g.c, g.ra + g.u * 5, _blur(_a(_P.frostIce, 0.6), g.u * 7)..style = PaintingStyle.stroke..strokeWidth = g.u * 10);
    return;
  }
  final rnd = math.Random(12);
  final shards = <(double, double, double)>[];
  for (var i = 0; i < 16; i++) {
    final a = i / 16 * _tau + (rnd.nextDouble() - 0.5) * 0.25;
    final big = i.isEven;
    final len = g.band * (big ? 0.7 + rnd.nextDouble() * 0.3 : 0.35 + rnd.nextDouble() * 0.25);
    shards.add((a, len, g.u * (big ? 3.6 : 2.4)));
  }
  for (final (a, len, hw) in shards) {
    final base = g.ra + g.u * 1.5;
    final root = _polar(g.c, base, a);
    final tip = _polar(g.c, base + len, a);
    final tangent = Offset(-math.sin(a), math.cos(a));
    final mid = Offset.lerp(root, tip, 0.32)!;
    final l = mid - tangent * hw;
    final r = mid + tangent * hw;
    c
      ..drawPath(Path()..moveTo(root.dx, root.dy)..lineTo(l.dx, l.dy)..lineTo(tip.dx, tip.dy)..close(), Paint()..color = _P.frostWhite)
      ..drawPath(Path()..moveTo(root.dx, root.dy)..lineTo(r.dx, r.dy)..lineTo(tip.dx, tip.dy)..close(), Paint()..color = _P.frostBlue)
      ..drawPath(Path()..moveTo(root.dx, root.dy)..lineTo(mid.dx, mid.dy)..lineTo(tip.dx, tip.dy)..lineTo(l.dx, l.dy)..close(), Paint()..color = _a(_P.frostIce, 0.75))
      ..drawPath(
        Path()..moveTo(root.dx, root.dy)..lineTo(l.dx, l.dy)..lineTo(tip.dx, tip.dy)..lineTo(r.dx, r.dy)..close(),
        Paint()..color = _a(_P.frostDeep, 0.8)..style = PaintingStyle.stroke..strokeWidth = g.u * 0.5..strokeJoin = StrokeJoin.round,
      );
  }
  c
    ..drawCircle(g.c, g.ra + g.u * 1.5, g.ring(g.u * 4.5, const [_P.frostWhite, _P.frostIce, _P.frostBlue, _P.frostIce, _P.frostWhite, _P.frostDeep, _P.frostIce, _P.frostWhite], rotation: -0.4))
    ..drawCircle(g.c, g.ra + g.u * 3.8, Paint()..color = _a(_P.frostWhite, 0.9)..style = PaintingStyle.stroke..strokeWidth = g.u * 0.6)
    ..drawCircle(g.c, g.ra - g.u * 0.5, Paint()..color = _a(_P.frostDeep, 0.8)..style = PaintingStyle.stroke..strokeWidth = g.u * 0.8);
  for (final (a, d) in const [(-2.2, 0.55), (-0.5, 0.75), (0.9, 0.5), (2.6, 0.7), (1.9, 0.9)]) {
    _drawSparkle(c, _polar(g.c, g.ra + g.band * d, a), g.u * 2.6, _P.white, _P.frostIce);
  }
}

void _circuit(Canvas c, _Ring g, double t, bool front) {
  if (!front) {
    c
      ..drawCircle(g.c, g.R - g.u, Paint()..shader = RadialGradient(colors: [_a(_P.circuitBase, 0.95), _a(_P.circuitBase, 0.85), _a(_P.circuitBase, 0)], stops: [g.ra / g.R, 0.85, 1]).createShader(Rect.fromCircle(center: g.c, radius: g.R)))
      ..drawCircle(g.c, g.ra + g.u * 2, _blur(_a(_P.circuitCyan, 0.6), g.u * 5)..style = PaintingStyle.stroke..strokeWidth = g.u * 5);
    return;
  }
  final rnd = math.Random(5);
  final r0 = g.ra + g.u * 4.5;
  for (var i = 0; i < 14; i++) {
    final a0 = i / 14 * _tau + rnd.nextDouble() * 0.15;
    final r1 = r0 + g.u * (3 + rnd.nextDouble() * 5);
    final da = (rnd.nextBool() ? 1 : -1) * (0.12 + rnd.nextDouble() * 0.2);
    final r2 = math.min(g.R - g.u * 4, r1 + g.u * (3 + rnd.nextDouble() * 7));
    final pts = [_polar(g.c, r0, a0), _polar(g.c, r1, a0)];
    final arcPts = 6;
    for (var k = 1; k <= arcPts; k++) {
      pts.add(_polar(g.c, r1, a0 + da * k / arcPts));
    }
    pts.add(_polar(g.c, r2, a0 + da));
    final col = i % 5 == 2 ? _P.circuitPink : _P.circuitCyan;
    final path = Path()..addPolygon(pts, false);
    c
      ..drawPath(path, _blur(_a(col, 0.7), g.u * 1.6)..style = PaintingStyle.stroke..strokeWidth = g.u * 2)
      ..drawPath(path, Paint()..color = col..style = PaintingStyle.stroke..strokeWidth = g.u * 0.9..strokeJoin = StrokeJoin.round);
    final glow = _pulse(t, 1 + i % 3, i / 14);
    final end = pts.last;
    c
      ..drawCircle(end, g.u * (3 + glow * 2), _blur(_a(col, 0.35 + 0.5 * glow), g.u * 2))
      ..drawCircle(end, g.u * 1.9, Paint()..color = _P.circuitBase)
      ..drawCircle(end, g.u * 1.9, Paint()..color = col..style = PaintingStyle.stroke..strokeWidth = g.u * 0.9)
      ..drawCircle(end, g.u * 0.8, Paint()..color = _a(_P.white, 0.4 + 0.6 * glow));
    // a data pulse travelling out along the trace
    final u = (t * 2 + i * 0.37) % 1.0;
    final seg = u * (pts.length - 1);
    final p = Offset.lerp(pts[seg.floor()], pts[math.min(seg.floor() + 1, pts.length - 1)], seg - seg.floor())!;
    c.drawCircle(p, g.u * 1.1, Paint()..color = _P.white);
  }
  c
    ..drawCircle(g.c, g.ra + g.u * 1.2, Paint()..color = _P.circuitCyan..style = PaintingStyle.stroke..strokeWidth = g.u * 2.2)
    ..drawCircle(g.c, g.ra + g.u * 0.3, Paint()..color = _a(_P.white, 0.8)..style = PaintingStyle.stroke..strokeWidth = g.u * 0.5);
  final dash = Paint()
    ..color = _P.circuitTeal
    ..style = PaintingStyle.stroke
    ..strokeWidth = g.u * 1.2;
  final rect = Rect.fromCircle(center: g.c, radius: r0);
  for (var k = 0; k < 24; k++) {
    c.drawArc(rect, k / 24 * _tau + t * _tau / 24, _tau / 24 * 0.55, false, dash);
  }
}

void _solaris(Canvas c, _Ring g, double t, bool front) {
  if (!front) {
    c.drawCircle(
      g.c,
      g.R,
      Paint()..shader = RadialGradient(colors: [_a(_P.solarisOrange, 0.75), _a(_P.solarisOrange, 0.3), _a(_P.solarisOrange, 0)], stops: [g.ra / g.R, 0.82, 1]).createShader(Rect.fromCircle(center: g.c, radius: g.R)),
    );
    const n = 16;
    final rayPaint = Paint()
      ..shader = RadialGradient(colors: const [_P.solarisCore, _P.goldMain, _P.solarisOrange], stops: [g.ra / g.R, 0.8, 1]).createShader(Rect.fromCircle(center: g.c, radius: g.R));
    final rot = t * _tau / n;
    for (var i = 0; i < n * 2; i++) {
      final long = i.isEven;
      final a = i / (n * 2) * _tau + rot;
      final hw = math.pi / n * (long ? 0.42 : 0.3);
      final tipR = long ? g.R - g.u * 1.5 : g.ra + g.band * 0.62;
      final base = g.ra + g.u * 2;
      final b1 = _polar(g.c, base, a - hw);
      final b2 = _polar(g.c, base, a + hw);
      final tip = _polar(g.c, tipR, a);
      c.drawPath(Path()..moveTo(b1.dx, b1.dy)..lineTo(tip.dx, tip.dy)..lineTo(b2.dx, b2.dy)..close(), rayPaint);
    }
    return;
  }
  _goldRing(c, g, g.ra + g.u * 2.5, g.u * 5);
  for (var i = 0; i < 16; i++) {
    c.drawCircle(_polar(g.c, g.ra + g.u * 2.5, i / 16 * _tau + t * _tau / 16), g.u * 0.9, Paint()..color = _P.goldPale);
  }
}

void _starShine(Canvas c, _Ring g, double t, bool front) {
  if (!front) {
    c.drawCircle(g.c, g.ra + g.u * 4, _blur(_a(_P.goldMain, 0.5), g.u * 6)..style = PaintingStyle.stroke..strokeWidth = g.u * 8);
    return;
  }
  _goldRing(c, g, g.ra + g.u * 2.8, g.u * 4);
  c.drawCircle(g.c, g.ra + g.u * 7.5, Paint()..color = _P.goldDark..style = PaintingStyle.stroke..strokeWidth = g.u * 0.9);
  for (var i = 0; i < 32; i++) {
    c.drawCircle(_polar(g.c, g.ra + g.u * 7.5, i / 32 * _tau), g.u * (i.isEven ? 1.1 : 0.6), Paint()..color = _P.goldLight);
  }
  for (final (i, (a, d)) in const [(-2.6, 0.75), (-1.2, 0.85), (0.3, 0.8), (1.4, 0.72), (2.4, 0.86)].indexed) {
    final p = _pulse(t, 2, i * 0.2);
    _drawSparkle(c, _polar(g.c, g.ra + g.band * d, a), g.u * (1.6 + 1.4 * p), _P.white, _P.goldLight, 0.5 + 0.5 * p);
  }
  for (var i = 0; i < 3; i++) {
    final a = _tau * (t + i / 3) - math.pi / 2;
    final p = 0.75 + 0.25 * _pulse(t, 3, i / 3);
    final o = _polar(g.c, g.ra + g.u * 2.8, a);
    c.drawCircle(o, g.u * 7 * p, _blur(_a(_P.goldPale, 0.7), g.u * 4));
    c.drawPath(_sparkle(o, g.u * 9 * p, 0.16), Paint()..color = _P.white);
    c.drawPath(_sparkle(o, g.u * 4.5 * p, 0.16), Paint()..color = _P.goldLight);
  }
}

Path _leaf(Offset base, Offset dir, double len, double wid) {
  final n = Offset(-dir.dy, dir.dx);
  final tip = base + dir * len;
  final m = base + dir * len * 0.5;
  return Path()
    ..moveTo(base.dx, base.dy)
    ..quadraticBezierTo(m.dx + n.dx * wid, m.dy + n.dy * wid, tip.dx, tip.dy)
    ..quadraticBezierTo(m.dx - n.dx * wid, m.dy - n.dy * wid, base.dx, base.dy)
    ..close();
}

void _laurel(Canvas c, _Ring g, bool front) {
  if (!front) {
    c.drawCircle(g.c, g.ra + g.u * 6, _blur(_a(_P.goldMain, 0.35), g.u * 6)..style = PaintingStyle.stroke..strokeWidth = g.u * 10);
    return;
  }
  _goldRing(c, g, g.ra + g.u * 1.2, g.u * 2);
  final rs = g.ra + g.u * 6.5;
  final s = g.band / 19.6;
  final leafPaint = Paint()..shader = LinearGradient(colors: const [_P.goldPale, _P.goldMain, _P.goldDark], begin: Alignment.topLeft, end: Alignment.bottomRight).createShader(Rect.fromCircle(center: g.c, radius: g.R));
  final vein = Paint()
    ..color = _a(_P.goldDeep, 0.7)
    ..style = PaintingStyle.stroke
    ..strokeWidth = g.u * 0.5;
  for (final side in const [-1.0, 1.0]) {
    // side -1 = left branch: angles run from the bottom (pi/2) up through pi to the top
    final a0 = math.pi / 2 - side * 0.2;
    final a1 = math.pi / 2 - side * (math.pi - 0.42);
    const leaves = 12;
    final stem = Path();
    for (var k = 0; k <= 40; k++) {
      final p = _polar(g.c, rs, a0 + (a1 - a0) * k / 40);
      k == 0 ? stem.moveTo(p.dx, p.dy) : stem.lineTo(p.dx, p.dy);
    }
    c.drawPath(stem, Paint()..color = _P.goldDark..style = PaintingStyle.stroke..strokeWidth = g.u * 1.8..strokeCap = StrokeCap.round);
    for (var k = 0; k < leaves; k++) {
      final f = k / (leaves - 1);
      final a = a0 + (a1 - a0) * f;
      final base = _polar(g.c, rs, a);
      final radial = Offset(math.cos(a), math.sin(a));
      final tangent = Offset(-math.sin(a), math.cos(a)) * -side; // toward the tip
      final size = (1 - f * 0.3) * s;
      for (final (out, len) in [(1.0, 13.5), (-0.8, 9.5)]) {
        var dir = tangent + radial * out;
        dir = dir / dir.distance;
        final leaf = _leaf(base, dir, g.u * len * size, g.u * 4.6 * size);
        c
          ..drawPath(leaf, leafPaint)
          ..drawPath(leaf, Paint()..color = _a(_P.goldDeep, 0.5)..style = PaintingStyle.stroke..strokeWidth = g.u * 0.4)
          ..drawLine(base, base + dir * g.u * len * size * 0.8, vein);
      }
      if (k.isOdd) c.drawCircle(base + radial * g.u * 2.5 * size, g.u * 1.2, Paint()..color = _P.goldLight);
    }
    final tipA = a1 - side * 0.02;
    final tipBase = _polar(g.c, rs, tipA);
    final tipDir = Offset(-math.sin(tipA), math.cos(tipA)) * -side;
    c.drawPath(_leaf(tipBase, tipDir, g.u * 9 * s, g.u * 3 * s), leafPaint);
  }
  // ribbon knot at the bottom
  final k = Offset(g.c.dx, g.c.dy + rs);
  for (final side in const [-1.0, 1.0]) {
    c.drawPath(
      Path()
        ..moveTo(k.dx, k.dy)
        ..lineTo(k.dx + side * g.u * 7, k.dy + g.u * 9)
        ..lineTo(k.dx + side * g.u * 4, k.dy + g.u * 8)
        ..lineTo(k.dx + side * g.u * 3, k.dy + g.u * 11)
        ..close(),
      Paint()..color = _P.ribbonRed,
    );
    c.drawOval(Rect.fromCenter(center: k + Offset(side * g.u * 4, -g.u * 0.5), width: g.u * 8, height: g.u * 5), Paint()..color = _P.ribbonRed);
    c.drawOval(Rect.fromCenter(center: k + Offset(side * g.u * 4, -g.u * 0.5), width: g.u * 8, height: g.u * 5), Paint()..color = _P.ribbonDark..style = PaintingStyle.stroke..strokeWidth = g.u * 0.6);
  }
  c.drawCircle(k, g.u * 2.4, Paint()..color = _P.goldMain);
  c.drawCircle(k, g.u * 2.4, Paint()..color = _P.goldDeep..style = PaintingStyle.stroke..strokeWidth = g.u * 0.5);
}

void _champion(Canvas c, _Ring g, bool front) {
  if (!front) {
    c.drawCircle(g.c, g.ra + g.u * 5, _blur(_a(_P.goldMain, 0.55), g.u * 7)..style = PaintingStyle.stroke..strokeWidth = g.u * 10);
    return;
  }
  final s = g.band / 19.6;
  final featherPaint = Paint()..shader = RadialGradient(colors: const [_P.goldPale, _P.goldMain, _P.goldDark], stops: [g.ra / g.R, 0.8, 1]).createShader(Rect.fromCircle(center: g.c, radius: g.R));
  final edge = Paint()
    ..color = _P.goldDeep
    ..style = PaintingStyle.stroke
    ..strokeWidth = g.u * 0.6;
  // wings
  for (final side in const [-1.0, 1.0]) {
    final anchor = Offset(g.c.dx + side * (g.ra - g.u * 2), g.c.dy - g.u * 4);
    for (final (deg, len) in const [(80.0, 11.0), (62.0, 16.0), (44.0, 20.0), (26.0, 21.0), (8.0, 19.0), (-10.0, 14.0)]) {
      final a = deg * math.pi / 180;
      final dir = Offset(side * math.cos(a), -math.sin(a));
      final root = anchor + Offset(0, g.u * (72 - deg) * 0.1);
      final f = _leaf(root, dir, g.u * (len + 2) * s, g.u * 6.2 * s);
      c
        ..drawPath(f, featherPaint)
        ..drawPath(f, edge)
        ..drawLine(root + dir * g.u * 3, root + dir * g.u * (len - 2) * s, Paint()..color = _a(_P.goldPale, 0.8)..strokeWidth = g.u * 0.6);
    }
  }
  _goldRing(c, g, g.ra + g.u * 2.5, g.u * 5);
  // gems on the ring
  for (final (a, col) in const [(math.pi / 2, _P.gemEmerald), (math.pi / 2 - 0.7, _P.gemSapphire), (math.pi / 2 + 0.7, _P.gemSapphire)]) {
    final o = _polar(g.c, g.ra + g.u * 2.5, a);
    final d = g.u * 2.6;
    final gem = Path()
      ..moveTo(o.dx, o.dy - d)
      ..lineTo(o.dx + d, o.dy)
      ..lineTo(o.dx, o.dy + d)
      ..lineTo(o.dx - d, o.dy)
      ..close();
    c
      ..drawPath(gem, Paint()..color = col)
      ..drawPath(gem, edge)
      ..drawCircle(o + Offset(-d * 0.3, -d * 0.3), g.u * 0.6, Paint()..color = _a(_P.white, 0.9));
  }
  // crown
  final base = g.c.dy - g.ra + g.u * 5;
  final w = g.u * 18 * s;
  final h = g.u * 22 * s;
  final cx = g.c.dx;
  final crown = Path()
    ..moveTo(cx - w, base)
    ..lineTo(cx - w * 1.08, base - h * 0.72)
    ..lineTo(cx - w * 0.55, base - h * 0.38)
    ..lineTo(cx, base - h)
    ..lineTo(cx + w * 0.55, base - h * 0.38)
    ..lineTo(cx + w * 1.08, base - h * 0.72)
    ..lineTo(cx + w, base)
    ..close();
  c
    ..drawPath(crown.shift(Offset(0, g.u)), _blur(_a(_P.black, 0.4), g.u * 1.5))
    ..drawPath(crown, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_P.goldPale, _P.goldMain, _P.goldDark]).createShader(Rect.fromLTRB(cx - w, base - h, cx + w, base)))
    ..drawPath(crown, edge);
  final band = Rect.fromLTRB(cx - w * 1.02, base - h * 0.24, cx + w * 1.02, base + g.u * 1.5);
  c
    ..drawRRect(RRect.fromRectAndRadius(band, Radius.circular(g.u)), Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_P.goldLight, _P.goldDark]).createShader(band))
    ..drawRRect(RRect.fromRectAndRadius(band, Radius.circular(g.u)), edge);
  for (final (dx, col, r) in [(0.0, _P.gemRuby, 2.2), (-0.55, _P.gemSapphire, 1.5), (0.55, _P.gemSapphire, 1.5)]) {
    final o = Offset(cx + w * dx, band.center.dy);
    c
      ..drawCircle(o, g.u * r * s, Paint()..color = col)
      ..drawCircle(o + Offset(-g.u * 0.5, -g.u * 0.5), g.u * 0.5, Paint()..color = _a(_P.white, 0.9));
  }
  for (final p in [Offset(cx, base - h), Offset(cx - w * 1.08, base - h * 0.72), Offset(cx + w * 1.08, base - h * 0.72)]) {
    c
      ..drawCircle(p, g.u * 1.9 * s, Paint()..color = _P.goldPale)
      ..drawCircle(p, g.u * 1.9 * s, edge);
  }
}

void _void(Canvas c, _Ring g, double t, bool front) {
  if (!front) {
    c.drawCircle(
      g.c,
      g.R,
      Paint()..shader = RadialGradient(colors: [_a(_P.voidDeep, 0.95), _a(_P.voidViolet, 0.45), _a(_P.voidViolet, 0)], stops: [g.ra / g.R, 0.86, 1]).createShader(Rect.fromCircle(center: g.c, radius: g.R)),
    );
    c
      ..save()
      ..translate(g.c.dx, g.c.dy)
      ..rotate(t * _tau);
    const arms = 3, steps = 48;
    final outer = g.R - g.u * 2, inner = g.ra + g.u * 2;
    for (final blur in [true, false]) {
      for (var arm = 0; arm < arms; arm++) {
        Offset at(double f) => _polar(Offset.zero, outer - (outer - inner) * f, arm * _tau / arms + f * 3.4);
        for (var k = 0; k < steps; k++) {
          final f = k / steps;
          final col = Color.lerp(_P.voidViolet, _P.voidHot, f * f)!;
          final w = g.u * (1 + f * (blur ? 5 : 2.6));
          final paint = blur ? (_blur(_a(_P.voidMagenta, f * 0.7), g.u * 2.5)..strokeWidth = w) : (Paint()..color = _a(col, 0.15 + f * 0.85)..strokeWidth = w);
          c.drawLine(at(f), at((k + 1) / steps), paint..strokeCap = StrokeCap.round);
        }
      }
    }
    c.restore();
    final rnd = math.Random(3);
    for (var i = 0; i < 26; i++) {
      final ph = rnd.nextDouble();
      final u = (t * (1 + rnd.nextInt(2)) + ph) % 1.0;
      final r = g.R - g.u * 2 - u * (g.band - g.u * 2);
      final a = ph * _tau + u * 3.2 + t * _tau;
      c.drawCircle(_polar(g.c, r, a), g.u * (0.5 + u * 0.8), Paint()..color = _a(i.isEven ? _P.voidHot : _P.voidMagenta, 0.3 + u * 0.7));
    }
    return;
  }
  // event horizon: the dark lip, the photon ring and a lensed arc over the top
  c
    ..drawCircle(g.c, g.ra + g.u * 0.8, Paint()..color = _P.voidBlack..style = PaintingStyle.stroke..strokeWidth = g.u * 3.6)
    ..drawCircle(g.c, g.ra + g.u * 3, _blur(_a(_P.voidMagenta, 0.9), g.u * 2)..style = PaintingStyle.stroke..strokeWidth = g.u * 2.4)
    ..drawCircle(g.c, g.ra + g.u * 3, Paint()..color = _P.voidHot..style = PaintingStyle.stroke..strokeWidth = g.u * 0.9);
  final lens = Rect.fromCenter(center: g.c, width: (g.ra + g.u * 8) * 2, height: (g.ra + g.u * 8) * 2);
  final shimmer = 0.6 + 0.4 * _pulse(t, 2, 0);
  c
    ..drawArc(lens, -math.pi * 0.92, math.pi * 0.84, false, _blur(_a(_P.voidHot, 0.55 * shimmer), g.u * 1.5)..style = PaintingStyle.stroke..strokeWidth = g.u * 2)
    ..drawArc(lens, -math.pi * 0.85, math.pi * 0.7, false, Paint()..color = _a(_P.white, 0.7 * shimmer)..style = PaintingStyle.stroke..strokeWidth = g.u * 0.6..strokeCap = StrokeCap.round);
  final s = _polar(g.c, g.ra + g.u * 3, -math.pi * 0.25 + t * _tau);
  _drawSparkle(c, s, g.u * 5, _P.white, _P.voidMagenta);
}
