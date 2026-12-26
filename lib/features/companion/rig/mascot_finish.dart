import 'dart:ui';

import '../../../core/theme/mascot_palette.dart';

/// The light every part of Spotter shares with the rank emblems: a bright edge on the upper left, a crisp shaded side on the lower
/// right with a little light bouncing back, polished metal with a dark band across it. Plain fills and clips, no blur, so a figure
/// stays cheap to draw.
abstract final class MascotFinish {
  /// Gives [shape] volume on top of whatever fills it. [depth]: how wide the shaded side is, in figure units.
  static void volume(Canvas c, Path shape, {double depth = 3, double dark = 0.24, double light = 0.42, double bounce = 0.16, Color shade = MascotPalette.finishShade}) {
    c.save();
    c.clipPath(shape);
    if (dark > 0) {
      c.drawPath(_crescent(shape, Offset(-depth * 0.75, -depth)), Paint()..color = shade.withValues(alpha: dark * 0.6));
      c.drawPath(_crescent(shape, Offset(-depth * 0.4, -depth * 0.55)), Paint()..color = shade.withValues(alpha: dark * 0.7));
    }
    if (bounce > 0) c.drawPath(_crescent(shape, Offset(-depth * 0.13, -depth * 0.18)), Paint()..color = MascotPalette.shine.withValues(alpha: bounce));
    if (light > 0) c.drawPath(_crescent(shape, Offset(depth * 0.24, depth * 0.32)), Paint()..color = MascotPalette.shine.withValues(alpha: light));
    c.restore();
  }

  static void rounded(Canvas c, RRect r, {double depth = 1.2, double dark = 0.26, double light = 0.45, double bounce = 0}) =>
      volume(c, Path()..addRRect(r), depth: depth, dark: dark, light: light, bounce: bounce);

  static void ball(Canvas c, Offset at, double r, {double dark = 0.24, double light = 0.4}) =>
      volume(c, Path()..addOval(Rect.fromCircle(center: at, radius: r)), depth: r * 0.55, dark: dark, light: light, bounce: 0);

  /// What is left of [shape] once a copy of it moved by [by] is taken away: the edge on the other side.
  static Path _crescent(Path shape, Offset by) => Path.combine(PathOperation.difference, shape, shape.shift(by));

  /// Polished metal from [a] to [b]: light, body, a dark band, then light again.
  static Paint metal(Offset a, Offset b, Color light, Color body, Color shade) => Paint()
    ..shader = Gradient.linear(a, b, [light, body, shade, body, Color.lerp(body, light, 0.6)!], const [0, 0.32, 0.6, 0.78, 1]);

  /// A soft window of light, brightest at its top.
  static void gloss(Canvas c, Rect r, {double angle = 0, double alpha = 0.6}) {
    c.save();
    c.translate(r.center.dx, r.center.dy);
    c.rotate(angle);
    final o = Rect.fromCenter(center: Offset.zero, width: r.width, height: r.height);
    c.drawOval(o, Paint()..shader = Gradient.linear(o.topCenter, o.bottomCenter, [MascotPalette.shine.withValues(alpha: alpha), MascotPalette.shine.withValues(alpha: 0)]));
    c.restore();
  }
}
