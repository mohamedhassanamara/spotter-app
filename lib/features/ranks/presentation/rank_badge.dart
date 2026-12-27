import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/ui/ui.dart';
import '../domain/ranks.dart';

enum BadgeSize {
  small(30),
  medium(68),
  hero(184);

  const BadgeSize(this.width);
  final double width;
}

/// The badge of Home's rank card flies to the top of the ladder and back.
const rankLadderHero = 'rank-ladder-badge';

/// The flight of a badge between two pages: the same badge, scaled to wherever it is on the way.
Widget rankBadgeFlight(BuildContext context, Animation<double> animation, HeroFlightDirection direction, BuildContext from, BuildContext to) =>
    FittedBox(child: (to.widget as Hero).child);

/// Original rank emblem, drawn in code: a cut stone in a metal setting. Iron and Bronze are rough cuts. Iron has one
/// pair of blades and every rank up to Platinum adds one; Diamond floats splinters around the stone. The top three each have an idea of their own:
/// Champion an emerald in a golden laurel wreath with a crown; Olympian a sapphire on a star of golden
/// blades; Immortal a black ruby with a star burning inside, circled by rings for ever. The division (1–3) is that many lit
/// stones under the emblem; division 2 adds a stone on each shoulder and division 3 a crest on top (Champion: the full crown and a jewelled
/// wreath; Olympian: the full star, its sapphire blades edged in gold).
///
/// Big badges catch the light once when they appear; Immortal keeps glowing. Neither moves under Reduce Motion.
class RankBadge extends StatefulWidget {
  const RankBadge({super.key, required this.score, this.size = BadgeSize.medium, this.animate = true, this.width});

  final RankScore? score;
  final BadgeSize size;

  /// Apex shimmer/glow. Disable in long lists.
  final bool animate;

  /// Overrides [size]'s width.
  final double? width;

  static const double aspect = 130 / 120; // height / width

  @override
  State<RankBadge> createState() => _RankBadgeState();
}

class _RankBadgeState extends State<RankBadge> with TickerProviderStateMixin {
  /// Immortal's endless loop, or the one sweep of light over a big badge.
  AnimationController? _c;
  bool _loops = false;

  void _sync() {
    final still = !widget.animate || widget.score == null || reduceMotion(context);
    final loops = !still && widget.score!.isApex;
    final sweeps = !still && !loops && (widget.width ?? widget.size.width) >= 96;
    if (!loops && !sweeps) {
      _c?.dispose();
      _c = null;
    } else if (_c == null || loops != _loops) {
      _c?.dispose();
      _c = AnimationController(vsync: this, duration: Duration(milliseconds: loops ? 5200 : 1500));
      loops ? _c!.repeat() : _c!.forward();
    }
    _loops = loops;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant RankBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.score?.label != widget.score?.label && !_loops) {
      _c?.dispose();
      _c = null;
    }
    _sync();
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.width ?? widget.size.width;
    final s = widget.score;
    final label = s == null ? 'Unranked' : s.label;
    Widget paint(double phase) => CustomPaint(
          size: Size(w, w * RankBadge.aspect),
          painter: EmblemPainter(tier: s?.tier, division: s == null || s.isApex ? 0 : s.divisionIndex + 1, phase: _loops ? phase : 0, sweep: _loops ? (phase * 2.4).clamp(0.0, 1.0) : phase),
        );
    return Semantics(
      label: '$label rank',
      child: RepaintBoundary(
        child: _c == null ? paint(0) : AnimatedBuilder(animation: _c!, builder: (_, _) => paint(_c!.value)),
      ),
    );
  }
}

/// Paints one emblem in a 120 × 130 design box.
class EmblemPainter extends CustomPainter {
  EmblemPainter({required this.tier, required this.division, this.phase = 0, this.sweep = 0});

  /// Null = unranked.
  final Tier? tier;

  /// 1–3 lit division marks; 0 = none (Immortal, unranked).
  final int division;

  /// 0..1 loop: the glow breathes, shards float, rays turn, sparks twinkle. 0 is the resting picture.
  final double phase;

  /// 0..1: a band of light crossing the emblem. 0 and 1 are the resting picture.
  final double sweep;

  static const _w = 120.0, _h = 130.0;

  // What the achievement badges share with the emblems: the metals and stones, the wreath and the cut gem.
  static const boxAspect = _h / _w;
  static List<Color> metalOf(Tier t) => _metal(t);
  static List<Color> stoneOf(Tier t) => _stone(t);
  static Color shadeOf(List<Color> ramp, double f) => _at(ramp, f);
  static void paintGem(Canvas canvas, Offset c, double rx, double ry, List<Color> stone, List<Color> metal) =>
      EmblemPainter(tier: null, division: 0)._gem(canvas, c, rx, ry, stone, metal);
  static void paintLaurel(Canvas canvas, Tier t, {bool fine = true}) {
    final p = EmblemPainter(tier: t, division: 0).._fine = fine;
    p._laurel(canvas, t, false);
    canvas.save();
    canvas.transform(_flip);
    p._laurel(canvas, t, true);
    canvas.restore();
  }

  /// Fine lines are left out where they would only be noise (badges in lists).
  bool _fine = true;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / _w, size.height / _h);
    _fine = scale > 0.42;
    canvas.save();
    canvas.translate((size.width - _w * scale) / 2, (size.height - _h * scale) / 2);
    canvas.scale(scale);
    final t = tier;
    if (t == null) {
      _unranked(canvas);
    } else {
      _emblem(canvas, t);
      if (division > 0) _marks(canvas, t, division);
    }
    canvas.restore();
  }

  // ---- palette ----

  /// The stone's colours from the brightest reflection to the darkest depth.
  static List<Color> _stone(Tier t) => switch (t) {
        Tier.iron => const [Color(0xFFC9CBCD), Color(0xFF8F9294), Color(0xFF5B5E61), Color(0xFF2B2D30)],
        Tier.bronze => const [Color(0xFFFFE2C4), Color(0xFFD99A62), Color(0xFF9A5A2B), Color(0xFF4A2510)],
        Tier.silver => const [Color(0xFFFFFFFF), Color(0xFFD3DCE4), Color(0xFF8E9CAA), Color(0xFF465361)],
        Tier.gold => const [Color(0xFFFFF7CF), Color(0xFFFFD25A), Color(0xFFDB9318), Color(0xFF7A4604)],
        Tier.platinum => const [Color(0xFFE6FFFD), Color(0xFF7FE3E2), Color(0xFF2A9AA6), Color(0xFF0A4854)],
        Tier.diamond => const [Color(0xFFFBF0FF), Color(0xFFCB9BFF), Color(0xFF8145E0), Color(0xFF34107E)],
        Tier.champion => const [Color(0xFFE4FFEF), Color(0xFF6CEBA6), Color(0xFF1FA463), Color(0xFF064A2B)],
        Tier.olympian => const [Color(0xFFE6F0FF), Color(0xFF7BA6FF), Color(0xFF2C5BEB), Color(0xFF0B1F80)],
        Tier.immortal => const [Color(0xFFFF8C96), Color(0xFF6E1628), Color(0xFF2C0D17), Color(0xFF0B0407)],
      };

  /// The setting, the wings and the crown: the tier's metal.
  static List<Color> _metal(Tier t) => switch (t) {
        Tier.iron => const [Color(0xFF9DA0A3), Color(0xFF66696C), Color(0xFF3C3E41), Color(0xFF1D1E20)],
        Tier.bronze => const [Color(0xFFFFD9B0), Color(0xFFC98A55), Color(0xFF7E4A24), Color(0xFF3A1D0C)],
        Tier.silver => const [Color(0xFFFFFFFF), Color(0xFFC6D0D9), Color(0xFF7C8996), Color(0xFF36414C)],
        Tier.gold || Tier.champion || Tier.olympian => const [Color(0xFFFFF6CE), Color(0xFFFFCF5C), Color(0xFFC98312), Color(0xFF5E3603)],
        Tier.platinum => const [Color(0xFFF0FFFE), Color(0xFFA9E4E6), Color(0xFF4A9BA6), Color(0xFF123F4A)],
        Tier.diamond => const [Color(0xFFFFFFFF), Color(0xFFE0CBFF), Color(0xFF9A74DB), Color(0xFF3C2278)],
        Tier.immortal => const [Color(0xFFFFE6E0), Color(0xFFF08C8C), Color(0xFF93283C), Color(0xFF2A0810)],
      };

  /// [ramp] at [f]: 0 = brightest, 1 = darkest.
  static Color _at(List<Color> ramp, double f) {
    final x = f.clamp(0.0, 1.0) * (ramp.length - 1), i = math.min(x.floor(), ramp.length - 2);
    return Color.lerp(ramp[i], ramp[i + 1], x - i)!;
  }

  static Paint _grad(Offset a, Offset b, List<Color> colors, [List<double>? stops]) => Paint()..shader = ui.Gradient.linear(a, b, colors, stops ?? (colors.length == 2 ? null : [for (var i = 0; i < colors.length; i++) i / (colors.length - 1)]));

  static Paint _line(double width, Color color) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round
    ..color = color;

  // ---- geometry (the crystal) ----

  static const _c = Offset(60, 59);
  static const _top = Offset(60, 11), _ur = Offset(89, 34), _lr = Offset(80, 84), _bot = Offset(60, 107), _ll = Offset(40, 84), _ul = Offset(31, 34);
  static const _t1 = Offset(60, 30), _t2 = Offset(77, 46), _t3 = Offset(60, 82), _t4 = Offset(43, 46);
  static const _mr = Offset(84.6, 58), _ml = Offset(35.4, 58);

  /// Facets of a full cut: the corners, then how dark each is at its top and at its bottom. The light comes from the top left.
  static const List<(List<Offset>, double, double)> _cut = [
    ([_ul, _top, _t1, _t4], 0.02, 0.30),
    ([_top, _ur, _t2, _t1], 0.24, 0.46),
    ([_ul, _t4, _ml], 0.30, 0.42),
    ([_ml, _t4, _t3, _ll], 0.42, 0.62),
    ([_ur, _mr, _t2], 0.52, 0.66),
    ([_mr, _lr, _t3, _t2], 0.68, 0.88),
    ([_ll, _t3, _bot], 0.60, 0.40),
    ([_t3, _lr, _bot], 0.94, 0.72),
    ([_t1, _t3, _t4], 0.14, 0.58), // table, left half
    ([_t1, _t2, _t3], 0.32, 0.72), // table, right half
  ];
  static const List<(List<Offset>, double, double)> _cutIron = [
    ([_ul, _top, _t1], 0.18, 0.34),
    ([_top, _ur, _t1], 0.40, 0.52),
    ([_ul, _t1, _bot, _ll], 0.36, 0.66),
    ([_t1, _ur, _lr, _bot], 0.66, 0.92),
  ];
  static const List<(List<Offset>, double, double)> _cutBronze = [
    ([_ul, _top, _t1, _t4], 0.08, 0.32),
    ([_top, _ur, _t2, _t1], 0.30, 0.48),
    ([_ul, _t4, _bot, _ll], 0.38, 0.62),
    ([_ur, _lr, _bot, _t2], 0.68, 0.90),
    ([_t4, _t1, _bot], 0.22, 0.62),
    ([_t1, _t2, _bot], 0.38, 0.76),
  ];

  static Path _poly(List<Offset> pts) => Path()..addPolygon(pts, true);
  static Path _outline(double grow) => _poly([for (final p in const [_top, _ur, _lr, _bot, _ll, _ul]) _c + (p - _c) * grow]);
  static final Float64List _flip = (Matrix4.identity()
        ..translateByDouble(120, 0, 0, 1)
        ..scaleByDouble(-1, 1, 1, 1))
      .storage;

  double get _breath => 0.5 - 0.5 * math.cos(phase * math.pi * 2);

  // ---- emblem ----

  void _emblem(Canvas canvas, Tier t) {
    final i = t.index;
    final crowned = i >= Tier.champion.index;
    canvas.save();
    // The first tiers are a little smaller; crowned tiers make room for the crown.
    final s = switch (t) { Tier.iron => 0.84, Tier.bronze => 0.90, Tier.champion || Tier.olympian => 0.88, Tier.immortal => 0.86, _ => 0.96 };
    canvas.translate(60, crowned ? 67 : 59);
    canvas.scale(s);
    canvas.translate(-60, -59);

    if (i >= Tier.platinum.index) _glow(canvas, t);
    void both(void Function(bool far) side) {
      side(false);
      canvas.save();
      canvas.transform(_flip);
      side(true);
      canvas.restore();
    }

    switch (t) {
      case Tier.champion:
        both((far) => _laurel(canvas, t, far));
      case Tier.olympian:
        _star(canvas, t);
      case Tier.immortal:
        _nebula(canvas);
        _orbits(canvas, front: false);
      case Tier.iron || Tier.bronze || Tier.silver || Tier.gold || Tier.platinum:
        both((far) => _wing(canvas, t, i + 1, far: far));
      default:
    }
    if (t == Tier.diamond) _floatingShards(canvas, t);
    _setting(canvas, t);
    _crystal(canvas, t);
    if (division >= 2) _studs(canvas, t);
    if (t == Tier.champion) {
      _crown(canvas, t);
      // Division 3: the wreath carries a stone on each branch.
      if (division >= 3) {
        for (final x in const [-1.0, 1.0]) {
          _gem(canvas, Offset(60 + 46 * x, 64), 5.0, 7.0, _stone(t), _metal(t));
        }
      }
    } else if (t == Tier.olympian) {
      final g = division >= 3 ? 1.25 : 1.0;
      _gem(canvas, const Offset(60, 10), 6.6 * g, 9.4 * g, _stone(t), _metal(t));
    } else if (t == Tier.immortal) {
      _orbits(canvas, front: true);
    } else if (division >= 3) {
      _gem(canvas, const Offset(60, 10), 6.2, 8.4, _stone(t), _metal(t));
    }
    if (sweep > 0 && sweep < 1) _sweep(canvas);
    if (i >= Tier.gold.index && _fine) _sparks(canvas, t);
    canvas.restore();
  }

  void _glow(Canvas canvas, Tier t) {
    final a = switch (t) { Tier.immortal => 0.62, Tier.olympian || Tier.champion => 0.42, _ => 0.32 } * (0.86 + 0.14 * _breath);
    final c = _at(_stone(t), 0.45);
    canvas.drawCircle(_c, 68, Paint()..shader = ui.Gradient.radial(_c, 68, [c.withValues(alpha: a), c.withValues(alpha: a * 0.35), c.withValues(alpha: 0)], const [0.25, 0.6, 1]));
  }

  /// A pointed leaf or feather from [root] along [dir]: its two halves in different light, and a bright vein.
  void _blade(Canvas canvas, Offset root, Offset dir, double len, double half, List<Color> ramp, {double bend = 0, double tone = 0, double full = 0.45, double blunt = 0}) {
    final side = Offset(-dir.dy, dir.dx);
    Offset at(double u, double v) => root + dir * (len * u) + side * (v + bend * len * u * u);
    final tip = at(1, 0);
    Path edge(double s) {
      final a = at(full * 0.55, s * half * 1.15), b = at(full + (1 - full) * (0.45 + blunt * 0.5), s * half * (0.95 + blunt * 0.25));
      return Path()
        ..moveTo(root.dx, root.dy)
        ..cubicTo(a.dx, a.dy, b.dx, b.dy, tip.dx, tip.dy);
    }

    final mid = at(0.5, 0);
    Path halfOf(double s) => edge(s)
      ..quadraticBezierTo(mid.dx, mid.dy, root.dx, root.dy)
      ..close();
    final up = halfOf(-1), low = halfOf(1);
    canvas.drawPath(Path.from(up)..addPath(low, Offset.zero), _line(1.3, Colors.black.withValues(alpha: 0.35)));
    canvas.drawPath(up, _grad(root, tip, [_at(ramp, 0.62 + tone), _at(ramp, 0.24 + tone), _at(ramp, 0.02 + tone)], const [0, 0.45, 1]));
    canvas.drawPath(low, _grad(root, tip, [_at(ramp, 0.86 + tone), _at(ramp, 0.56 + tone), _at(ramp, 0.34 + tone)], const [0, 0.45, 1]));
    if (_fine) canvas.drawPath(edge(-1), _line(0.6, _at(ramp, 0).withValues(alpha: 0.75)));
  }

  /// Champion: the winner's wreath. A golden branch rises from under the stone, its leaves in pairs.
  void _laurel(Canvas canvas, Tier t, bool far) {
    final m = _metal(t);
    const n = 8;
    Offset on(double u) {
      final a = (108 + 112 * u) * math.pi / 180;
      return Offset(60 + 47 * math.cos(a) * (1 + 0.04 * u), 58 + 46 * math.sin(a));
    }

    final stem = Path()..moveTo(on(0).dx, on(0).dy);
    for (var k = 1; k <= 20; k++) {
      stem.lineTo(on(k / 20).dx, on(k / 20).dy);
    }
    canvas.drawPath(stem, _line(2.2, _at(m, 0.80)));
    canvas.drawPath(stem, _line(0.9, _at(m, 0.30)));
    for (var k = 0; k < n; k++) {
      final u = 0.06 + k * 0.125, p = on(u), q = on(u + 0.02);
      final along = (q - p) / (q - p).distance;
      final out = Offset(along.dy, -along.dx) * -1; // away from the stone
      final size = 15.5 - 3.6 * (u - 0.35).abs() * 2;
      Offset lean(double w) {
        final d = along * 0.80 + out * w;
        return d / d.distance;
      }

      _blade(canvas, p, lean(-0.62), size * 0.86, 3.6, m, bend: 0.10, tone: far ? 0.16 : 0.10);
      _blade(canvas, p, lean(0.62), size, 4.2, m, bend: -0.10, tone: far ? 0.08 : 0);
    }
    _blade(canvas, on(1), (on(1) - on(0.97)) / (on(1) - on(0.97)).distance, 14, 3.8, m, tone: far ? 0.08 : 0);
  }

  /// Olympian: the storm god's star. Golden blades and splinters of sapphire burst from behind the stone.
  void _star(Canvas canvas, Tier t) {
    final gold = _metal(t), blue = _stone(t);
    const c = Offset(60, 57);
    canvas.drawCircle(c, 66, Paint()..shader = ui.Gradient.radial(c, 66, [_at(blue, 0.30).withValues(alpha: 0.60 + 0.15 * _breath), _at(blue, 0.5).withValues(alpha: 0.18), _at(blue, 0.5).withValues(alpha: 0)], const [0.35, 0.7, 1]));
    void blade(double degrees, double len, double half, List<Color> ramp) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(degrees * math.pi / 180);
      final tip = Offset(0, -len), l = Offset(-half, -len * 0.50), r = Offset(half, -len * 0.50);
      // The lamp stays at the upper left while the blade turns.
      final lit = math.cos((degrees + 90 + 50) * math.pi / 180) * 0.16;
      final all = _poly([Offset.zero, l, tip, r]);
      canvas.drawPath(all, _line(1.6, Colors.black.withValues(alpha: 0.40)));
      canvas.drawPath(_poly([Offset.zero, l, tip]), _grad(Offset(0, -len * 0.4), tip, [_at(ramp, 0.50 + lit), _at(ramp, 0.16 + lit)]));
      canvas.drawPath(_poly([Offset.zero, r, tip]), _grad(Offset(0, -len * 0.4), tip, [_at(ramp, 0.84 - lit), _at(ramp, 0.52 - lit)]));
      if (_fine) canvas.drawPath(all, _line(0.6, _at(ramp, 0).withValues(alpha: 0.65)));
      canvas.restore();
    }

    for (final (a, len) in const [(18.0, 56.0), (52.0, 55.0), (86.0, 49.0), (119.0, 46.0)]) {
      // Division 3: the splinters grow into full sapphire blades edged in gold, and the star closes all around.
      for (final d in [a, -a]) {
        if (division >= 3) blade(d, len + 11, 8.4, gold);
        blade(d, division >= 3 ? len + 5 : len, division >= 3 ? 5.8 : 4.6, blue);
      }
    }
    for (final (a, len) in const [(136.0, 52.0), (102.0, 57.0), (69.0, 63.0), (35.0, 66.0)]) {
      blade(a, len, 7.0, gold);
      blade(-a, len, 7.0, gold);
    }
    blade(0, 71, 7.4, gold);
  }

  /// Where Immortal's rings run: a tilted circle seen from the side. [a] goes once around; its lower half passes in front.
  static Offset _orbit(double a, double rx, double ry, double tilt) {
    final x = rx * math.cos(a), y = ry * math.sin(a), c = math.cos(tilt), s = math.sin(tilt);
    return Offset(60 + x * c - y * s, 59 + x * s + y * c);
  }

  static const _rings = [(63.0, 17.0, -0.50, 3.4), (63.0, 17.0, 0.50, 3.4)];

  /// Immortal: rings that circle the stone for ever, with fragments riding on them.
  void _orbits(Canvas canvas, {required bool front}) {
    const metal = [Color(0xFFFFF4EE), Color(0xFFFFB9A8), Color(0xFFC4505A), Color(0xFF4A101C)];
    for (final (k, (rx, ry, tilt, width)) in _rings.indexed) {
      final arc = Path();
      const steps = 40;
      for (var q = 0; q <= steps; q++) {
        final a = (front ? 0 : math.pi) + math.pi * q / steps;
        final p = _orbit(a, rx, ry, tilt);
        q == 0 ? arc.moveTo(p.dx, p.dy) : arc.lineTo(p.dx, p.dy);
      }
      final from = _orbit(math.pi, rx, ry, tilt), to = _orbit(0, rx, ry, tilt);
      Paint band(double w, List<Color> colors) => _line(w, Colors.white)..shader = ui.Gradient.linear(from, to, colors, [for (var i = 0; i < colors.length; i++) i / (colors.length - 1)]);
      final dim = front ? 0.0 : 0.30;
      canvas.drawPath(arc.shift(const Offset(0, 1.4)), _line(width + 0.8, Colors.black.withValues(alpha: 0.45)));
      canvas.drawPath(arc, band(width, [_at(metal, 0.45 + dim), _at(metal, 0.06 + dim), _at(metal, 0.62 + dim), _at(metal, 0.20 + dim), _at(metal, 0.75 + dim * 0.6)]));
      if (_fine) canvas.drawPath(arc, _line(0.7, _at(metal, 0.95).withValues(alpha: 0.75)));
      // Two fragments on each ring, always opposite each other.
      for (final half in const [0.0, 0.5]) {
        final turn = (phase + half + 0.09 + k * 0.23) % 1.0, a = turn * math.pi * 2;
        if ((turn < 0.5) != front) continue;
        final p = _orbit(a, rx, ry, tilt), near = 0.80 + 0.35 * math.sin(a);
        canvas.drawCircle(p, 9 * near, Paint()..shader = ui.Gradient.radial(p, 9 * near, const [Color(0xAAFF5470), Color(0x00FF5470)]));
        _gem(canvas, p, 4.6 * near, 6.6 * near, const [Color(0xFFFFE9E6), Color(0xFFFF6A80), Color(0xFFD0183F), Color(0xFF5A0A1C)], metal);
      }
    }
  }

  /// Immortal: deep space behind the stone.
  void _nebula(Canvas canvas) {
    const c = Offset(60, 58);
    canvas.drawCircle(c, 68, Paint()..shader = ui.Gradient.radial(c, 68, [const Color(0xFFFF2E55).withValues(alpha: 0.62 + 0.14 * _breath), const Color(0xFFB0123C).withValues(alpha: 0.30), const Color(0xFF5A1470).withValues(alpha: 0.12), const Color(0x005A1470)], const [0.2, 0.5, 0.78, 1]));
    // Splinters of the first setting, held in place around the stone.
    final m = _metal(Tier.immortal);
    for (final (a, near, far, half) in const [(0.0, 50.0, 72.0, 5.6), (27.0, 47.0, 64.0, 4.6), (-27.0, 47.0, 64.0, 4.6), (153.0, 46.0, 60.0, 4.2), (-153.0, 46.0, 60.0, 4.2)]) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(a * math.pi / 180);
      final lift = 1.2 * math.sin((phase + a / 90) * math.pi * 2);
      final b = Offset(0, -near - lift), t = Offset(0, -far - lift), l = Offset(-half, -near - (far - near) * 0.38 - lift), r = Offset(half, -near - (far - near) * 0.38 - lift);
      canvas.drawPath(_poly([b, l, t]), _grad(t, b, [_at(m, 0.0), _at(m, 0.34)]));
      canvas.drawPath(_poly([b, r, t]), _grad(t, b, [_at(m, 0.34), _at(m, 0.80)]));
      if (_fine) canvas.drawPath(_poly([b, l, t, r]), _line(0.6, const Color(0xFFFFC4C4).withValues(alpha: 0.7)));
      canvas.restore();
    }
  }

  /// Immortal: a star burns in the middle of the black stone.
  void _core(Canvas canvas) {
    const c = Offset(60, 54);
    final g = 0.80 + 0.20 * _breath;
    canvas.drawCircle(c, 38, Paint()
      ..blendMode = BlendMode.plus
      ..shader = ui.Gradient.radial(c, 38, [const Color(0xFFFF4A66).withValues(alpha: 0.95 * g), const Color(0xFFC81340).withValues(alpha: 0.45 * g), const Color(0x00C81340)], const [0, 0.42, 1]));
    Path star(double long, double wide, double waist) => _poly([
          for (var q = 0; q < 8; q++)
            c + Offset(math.sin(q * math.pi / 4), -math.cos(q * math.pi / 4)) * (q.isOdd ? waist : (q % 4 == 0 ? long : wide)),
        ]);
    canvas.drawPath(star(33 * g, 15 * g, 4.4), Paint()..color = const Color(0xFFFF8FA0).withValues(alpha: 0.55));
    canvas.drawPath(star(27 * g, 11 * g, 2.8), Paint()..color = const Color(0xFFFFF3EE));
    canvas.drawCircle(c, 9, Paint()..shader = ui.Gradient.radial(c, 9, const [Color(0xFFFFFFFF), Color(0x00FFD0D0)]));
  }

  /// The left wing: one blade for Iron up to five for Platinum, evenly spaced down the side and evenly fanned, the longest on top. ([far] = the right one, in less light.)
  void _wing(Canvas canvas, Tier t, int n, {bool far = false}) {
    final m = _metal(t);
    for (var k = n - 1; k >= 0; k--) {
      // 0 at the shoulder, 1 at the lowest blade.
      final u = n == 1 ? 0.0 : k / (n - 1), reach = (n - 1) / 4;
      final a = (42 - (12 + 44 * reach) * u) * math.pi / 180;
      final len = 27.0 + 19 * reach - (3 + 13 * reach) * u;
      final root = Offset(39 + 5.0 * u * reach, 40 + 40 * reach * u);
      final dir = Offset(-math.cos(a), -math.sin(a)), down = Offset(-math.sin(a), math.cos(a)) * -1;
      final side = Offset(-down.dx, -down.dy); // towards the lower edge
      final half = 6.6 - 0.9 * reach;
      final tip = root + dir * len - side * (half * 0.9);
      final up = root - side * half * 0.8, low = root + side * half;
      final elbow = root + dir * (len * 0.60) + side * (half * 0.95);
      final path = Path()
        ..moveTo(up.dx, up.dy)
        ..quadraticBezierTo((root + dir * (len * 0.55) - side * half * 0.25).dx, (root + dir * (len * 0.55) - side * half * 0.25).dy, tip.dx, tip.dy)
        ..quadraticBezierTo((root + dir * (len * 0.86) + side * half * 0.5).dx, (root + dir * (len * 0.86) + side * half * 0.5).dy, elbow.dx, elbow.dy)
        ..lineTo(low.dx, low.dy)
        ..close();
      final lit = far ? 0.12 : 0.0;
      canvas.drawPath(path.shift(const Offset(0, 1.6)), Paint()..color = Colors.black.withValues(alpha: 0.35));
      canvas.drawPath(path, _grad(root, tip, [_at(m, 0.98), _at(m, 0.62 + lit), _at(m, 0.30 + lit), _at(m, 0.08 + lit)], const [0.1, 0.42, 0.75, 1]));
      // The lower half of the blade turns away from the light.
      final spine = Path()
        ..moveTo(root.dx, root.dy)
        ..quadraticBezierTo((root + dir * (len * 0.6) + side * half * 0.2).dx, (root + dir * (len * 0.6) + side * half * 0.2).dy, tip.dx, tip.dy);
      canvas.drawPath(
        Path.from(spine)
          ..quadraticBezierTo((root + dir * (len * 0.86) + side * half * 0.5).dx, (root + dir * (len * 0.86) + side * half * 0.5).dy, elbow.dx, elbow.dy)
          ..lineTo(low.dx, low.dy)
          ..close(),
        Paint()..color = _at(m, 0.92).withValues(alpha: 0.50),
      );
      if (_fine) {
        canvas.drawPath(spine, _line(0.7, Colors.white.withValues(alpha: far ? 0.22 : 0.38)));
        canvas.drawPath(
          Path()
            ..moveTo(up.dx, up.dy)
            ..quadraticBezierTo((root + dir * (len * 0.55) - side * half * 0.25).dx, (root + dir * (len * 0.55) - side * half * 0.25).dy, tip.dx, tip.dy),
          _line(0.9, _at(m, 0).withValues(alpha: far ? 0.45 : 0.85)),
        );
      }
    }
  }

  /// The metal the stone sits in: a bevelled rim with a dark groove inside.
  void _setting(Canvas canvas, Tier t) {
    final m = _metal(t);
    final outer = _outline(1.0), inner = _outline(0.905);
    canvas.drawPath(outer.shift(const Offset(0, 2.6)), Paint()..color = Colors.black.withValues(alpha: 0.42));
    canvas.drawPath(outer, _grad(const Offset(34, 14), const Offset(86, 104), [_at(m, 0.02), _at(m, 0.34), _at(m, 0.70), _at(m, 0.40), _at(m, 0.86)], const [0, 0.28, 0.55, 0.74, 1]));
    canvas.drawPath(inner, Paint()..color = _at(m, 1));
    if (_fine) {
      canvas.drawPath(outer, _line(0.8, _at(m, 0).withValues(alpha: division >= 3 ? 1 : 0.55)));
      canvas.drawPath(inner, _line(0.7, _at(m, 0.05).withValues(alpha: 0.35)));
    }
  }

  void _crystal(Canvas canvas, Tier t) {
    final i = t.index;
    final ramp = _stone(t);
    canvas.save();
    canvas.translate(_c.dx, _c.dy);
    canvas.scale(0.868);
    canvas.translate(-_c.dx, -_c.dy);
    final cut = i == 0 ? _cutIron : i == 1 ? _cutBronze : _cut;
    for (final (pts, a, b) in cut) {
      final p = _poly(pts), r = p.getBounds();
      canvas.drawPath(p, _grad(r.topCenter, r.bottomCenter, [_at(ramp, a), _at(ramp, b)]));
      // The same colour once more as a hairline: no dark seams between neighbours.
      canvas.drawPath(p, _line(0.4, _at(ramp, (a + b) / 2)));
    }
    if (i >= Tier.silver.index) {
      canvas.save();
      canvas.clipPath(_poly(const [_t1, _t2, _t3, _t4]));
      // Reflections of the back facets, seen through the table.
      canvas.drawPath(_poly(const [Offset(60, 82), Offset(47, 55), Offset(60, 62)]), Paint()..color = _at(ramp, 0.12).withValues(alpha: 0.42));
      canvas.drawPath(_poly(const [Offset(60, 82), Offset(73, 55), Offset(60, 62)]), Paint()..color = _at(ramp, 0.95).withValues(alpha: 0.34));
      canvas.drawPath(_poly(const [Offset(60, 40), Offset(70, 49), Offset(60, 62), Offset(50, 49)]), _grad(const Offset(52, 40), const Offset(66, 62), [_at(ramp, 0).withValues(alpha: 0.75), _at(ramp, 0.35).withValues(alpha: 0.15)]));
      if (i >= Tier.platinum.index && t != Tier.immortal) {
        // Lit from inside.
        final g = 0.55 + 0.35 * _breath;
        canvas.drawCircle(const Offset(60, 53), 24, Paint()..shader = ui.Gradient.radial(const Offset(60, 53), 24, [Colors.white.withValues(alpha: g.clamp(0.0, 1.0)), _at(ramp, 0.2).withValues(alpha: 0.35), _at(ramp, 0.2).withValues(alpha: 0)], const [0, 0.45, 1]));
      }
      canvas.restore();
    }
    if (_fine) {
      final edge = _line(0.75, Colors.white.withValues(alpha: i < 2 ? 0.28 : 0.55));
      final faint = _line(0.6, Colors.white.withValues(alpha: i < 2 ? 0.12 : 0.24));
      if (i == 0) {
        canvas.drawPath(Path()..moveTo(_ul.dx, _ul.dy)..lineTo(_t1.dx, _t1.dy)..lineTo(_ur.dx, _ur.dy)..moveTo(_t1.dx, _t1.dy)..lineTo(_bot.dx, _bot.dy), faint);
      } else if (i == 1) {
        canvas.drawPath(Path()..moveTo(_t4.dx, _t4.dy)..lineTo(_t1.dx, _t1.dy)..lineTo(_t2.dx, _t2.dy)..moveTo(_ul.dx, _ul.dy)..lineTo(_t4.dx, _t4.dy)..lineTo(_bot.dx, _bot.dy), edge);
        canvas.drawPath(Path()..moveTo(_top.dx, _top.dy)..lineTo(_bot.dx, _bot.dy)..moveTo(_ur.dx, _ur.dy)..lineTo(_t2.dx, _t2.dy)..lineTo(_bot.dx, _bot.dy), faint);
      } else {
        canvas.drawPath(Path()..moveTo(_t3.dx, _t3.dy)..lineTo(_t4.dx, _t4.dy)..lineTo(_t1.dx, _t1.dy)..lineTo(_t2.dx, _t2.dy)..moveTo(_ul.dx, _ul.dy)..lineTo(_t4.dx, _t4.dy)..moveTo(_top.dx, _top.dy)..lineTo(_t1.dx, _t1.dy), edge);
        canvas.drawPath(
            Path()..moveTo(_t2.dx, _t2.dy)..lineTo(_t3.dx, _t3.dy)..lineTo(_bot.dx, _bot.dy)..moveTo(_ur.dx, _ur.dy)..lineTo(_t2.dx, _t2.dy)..lineTo(_mr.dx, _mr.dy)..moveTo(_ml.dx, _ml.dy)..lineTo(_t4.dx, _t4.dy)..moveTo(_ll.dx, _ll.dy)..lineTo(_t3.dx, _t3.dy)..lineTo(_lr.dx, _lr.dy),
            faint);
      }
    }
    if (t == Tier.immortal) {
      canvas.save();
      canvas.clipPath(_outline(1));
      _core(canvas);
      canvas.restore();
    }
    // The window the stone reflects: a soft sheen over its upper left.
    canvas.drawPath(_poly(const [_ul, _top, Offset(66, 16), Offset(38, 66), _ml]), _grad(const Offset(36, 24), const Offset(58, 56), [Colors.white.withValues(alpha: i < 2 ? 0.16 : 0.34), Colors.white.withValues(alpha: 0)]));
    canvas.restore();
  }

  /// A small cut stone in its own rim.
  void _gem(Canvas canvas, Offset c, double rx, double ry, List<Color> ramp, List<Color> metal) {
    Path d(double g) => _poly([c + Offset(0, -ry * g), c + Offset(rx * g, 0), c + Offset(0, ry * g), c + Offset(-rx * g, 0)]);
    canvas.drawPath(d(1).shift(const Offset(0, 1)), Paint()..color = Colors.black.withValues(alpha: 0.4));
    canvas.drawPath(d(1), _grad(c + Offset(-rx, -ry), c + Offset(rx, ry), [_at(metal, 0), _at(metal, 0.75)]));
    const g = 0.74;
    for (final (x, y, f) in const [(-1.0, -1.0, 0.04), (1.0, -1.0, 0.34), (-1.0, 1.0, 0.52), (1.0, 1.0, 0.84)]) {
      canvas.drawPath(_poly([c, c + Offset(rx * g * x, 0), c + Offset(0, ry * g * y)]), Paint()..color = _at(ramp, f));
    }
  }

  /// Division 2: a stone on each shoulder.
  void _studs(Canvas canvas, Tier t) {
    for (final x in const [31.5, 88.5]) {
      _gem(canvas, Offset(x, 35), 4.6, 6.2, _stone(t), _metal(t));
    }
  }

  /// Diamond: splinters floating around the stone.
  void _floatingShards(Canvas canvas, Tier t) {
    final r = _stone(t);
    var k = 0;
    for (final (c, rx, ry, turn) in const [(Offset(17, 27), 5.4, 12.0, 0.34), (Offset(9, 58), 3.6, 8.0, 0.10), (Offset(19, 86), 4.6, 10.5, -0.36)]) {
      for (final m in const [1.0, -1.0]) {
        final y = math.sin((phase + k * 0.17) * math.pi * 2) * 2.0 - math.sin(k * 0.17 * math.pi * 2) * 2.0;
        canvas.save();
        canvas.translate(60 + (c.dx - 60) * m, c.dy + y);
        canvas.rotate(-turn * m);
        for (final (a, b, f) in [(Offset(-rx, -ry * 0.15), Offset(0, -ry), 0.06), (Offset(rx, -ry * 0.15), Offset(0, -ry), 0.40), (Offset(-rx, -ry * 0.15), Offset(0, ry), 0.44), (Offset(rx, -ry * 0.15), Offset(0, ry), 0.80)]) {
          canvas.drawPath(_poly([a, b, Offset(0, -ry * 0.05)]), Paint()..color = _at(r, f));
        }
        if (_fine) canvas.drawPath(_poly([Offset(-rx, -ry * 0.15), Offset(0, -ry), Offset(rx, -ry * 0.15), Offset(0, ry)]), _line(0.6, Colors.white.withValues(alpha: 0.5)));
        canvas.restore();
        k++;
      }
    }
  }

  /// The crown grows out of the setting: cut spikes fanned along its two upper edges, on a band that follows them, with a stone at the peak.
  void _crown(Canvas canvas, Tier t) {
    final m = _metal(t);
    final n = division >= 3 ? 2 : 1; // spikes on each side of the middle one: division 3 wears the full crown
    for (var k = n; k >= 0; k--) {
      for (final side in k == 0 ? const [1.0] : const [-1.0, 1.0]) {
        const step = 11.0;
        final base = Offset(60 + side * k * step, 13 + k * step * 0.79);
        final a = side * k * 0.24;
        final up = Offset(math.sin(a), -math.cos(a)), out = Offset(math.cos(a), math.sin(a));
        final len = (k == 0 ? 25.0 : 21.0 + (k - 1) * 4.0) , w = k == 0 ? 4.6 : 3.8;
        final tip = base + up * len, l = base + up * (len * 0.36) - out * w, r = base + up * (len * 0.36) + out * w;
        final all = _poly([base, l, tip, r]);
        canvas.drawPath(all.shift(const Offset(0, 1.4)), Paint()..color = Colors.black.withValues(alpha: 0.4));
        canvas.drawPath(_poly([base, l, tip]), _grad(tip, base, [_at(m, 0.0), _at(m, 0.42)]));
        canvas.drawPath(_poly([base, r, tip]), _grad(tip, base, [_at(m, 0.40), _at(m, 0.86)]));
        if (_fine) canvas.drawPath(all, _line(0.6, _at(m, 0).withValues(alpha: 0.6)));
      }
    }
    final band = _poly(const [Offset(60, 7), Offset(83, 25), Offset(88, 34), Offset(60, 15.5), Offset(32, 34), Offset(37, 25)]);
    canvas.drawPath(band.shift(const Offset(0, 1.6)), Paint()..color = Colors.black.withValues(alpha: 0.4));
    canvas.drawPath(band, _grad(const Offset(34, 20), const Offset(86, 20), [_at(m, 0.30), _at(m, 0.02), _at(m, 0.44), _at(m, 0.74)], const [0, 0.38, 0.62, 1]));
    if (_fine) canvas.drawPath(band, _line(0.6, _at(m, 0).withValues(alpha: 0.7)));
    _gem(canvas, const Offset(60, 12), 5.0, 6.8, _stone(t), m);
  }

  /// A band of light crossing the stone and its rim.
  void _sweep(Canvas canvas) {
    final x = 10 + 120 * Curves.easeInOut.transform(sweep);
    canvas.save();
    canvas.clipPath(_outline(1));
    canvas.drawRect(
      const Rect.fromLTWH(20, 0, 80, 120),
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.linear(Offset(x - 22, 40), Offset(x + 2, 52), [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: 0.55), Colors.white.withValues(alpha: 0)], const [0, 0.5, 1]),
    );
    canvas.restore();
  }

  /// Small four-pointed glints that come and go.
  void _sparks(Canvas canvas, Tier t) {
    final n = switch (t) { Tier.immortal => 0, Tier.gold => 1, Tier.platinum => 2, Tier.diamond || Tier.champion => 3, _ => 4 };
    const at = [(Offset(42, 26), 6.5), (Offset(85, 74), 4.2), (Offset(97, 22), 4.6), (Offset(24, 70), 3.6)];
    for (var k = 0; k < n; k++) {
      final (c, size) = at[k];
      final r = size * (0.72 + 0.28 * math.cos((phase + k * 0.29) * math.pi * 2));
      final star = Path()..moveTo(c.dx, c.dy - r);
      for (var q = 1; q <= 4; q++) {
        final a = -math.pi / 2 + q * math.pi / 2;
        star.quadraticBezierTo(c.dx, c.dy, c.dx + r * math.cos(a), c.dy + r * math.sin(a));
      }
      canvas.drawCircle(c, r * 0.9, Paint()..shader = ui.Gradient.radial(c, r * 0.9, [Colors.white.withValues(alpha: 0.4), Colors.white.withValues(alpha: 0)]));
      canvas.drawPath(star, Paint()..color = Colors.white.withValues(alpha: 0.95));
    }
  }

  /// The division: 1–3 small stones under the emblem, lit up to the division.
  void _marks(Canvas canvas, Tier t, int lit) {
    for (var k = 0; k < 3; k++) {
      final c = Offset(60 + (k - 1) * 13.0, 121);
      if (k < lit) {
        _gem(canvas, c, 5.2, 7, _stone(t), _metal(t));
      } else {
        final d = _poly([c + const Offset(0, -6), c + const Offset(4.4, 0), c + const Offset(0, 6), c + const Offset(-4.4, 0)]);
        canvas.drawPath(d, Paint()..color = _at(_stone(t), 1).withValues(alpha: 0.45));
        canvas.drawPath(d, _line(0.9, _at(_stone(t), 0.62).withValues(alpha: 0.75)));
      }
    }
  }

  /// No rank yet: the empty setting, waiting for its stone.
  void _unranked(Canvas canvas) {
    final c = AppColors.unranked;
    canvas.drawPath(_outline(0.96), Paint()..color = c.withValues(alpha: 0.22));
    canvas.drawPath(_outline(0.96), _line(2.2, c));
    canvas.save();
    canvas.translate(_c.dx, _c.dy);
    canvas.scale(0.84);
    canvas.translate(-_c.dx, -_c.dy);
    final p = Path();
    for (final (pts, _, _) in _cut) {
      p.addPolygon(pts, true);
    }
    canvas.drawPath(p, _line(1.1, c.withValues(alpha: 0.55)));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant EmblemPainter old) => old.tier != tier || old.division != division || old.phase != phase || old.sweep != sweep;
}
