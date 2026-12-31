import 'package:flutter/material.dart';

import '../domain/modality.dart';

/// What a cardio session is done on: somebody doing it, the machine in a softer tone. The icon font has no elliptical, no exercise bike and no
/// stair machine, so all five are drawn here, in the manner of the tab icons, on a 24 pt grid. Size and colour come from the [IconTheme] as with an [Icon].
class MachineIcon extends StatelessWidget {
  const MachineIcon(this.machine, {super.key, this.size, this.color, this.semanticLabel});
  final CardioModality machine;
  final double? size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context), s = (size ?? theme.size ?? 24) * 1.15;
    final icon = SizedBox.square(dimension: s, child: CustomPaint(painter: _MachinePainter(machine, color ?? theme.color ?? DefaultTextStyle.of(context).style.color!)));
    return semanticLabel == null ? ExcludeSemantics(child: icon) : Semantics(label: semanticLabel, child: icon);
  }
}

class _MachinePainter extends CustomPainter {
  _MachinePainter(this.machine, this.color);
  final CardioModality machine;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    // The machine in one see-through layer, so its parts do not show where they cross; then the person.
    canvas.saveLayer(const Rect.fromLTWH(-1, -1, 26, 26), Paint()..color = color.withValues(alpha: 0.5));
    _draw(canvas, machinePart: true);
    canvas.restore();
    _draw(canvas, machinePart: false);
  }

  void _draw(Canvas canvas, {required bool machinePart}) {
    void line(double w, List<(double, double)> p, {bool soft = false}) {
      if (soft != machinePart) return;
      canvas.drawPath(
        Path()..addPolygon([for (final (x, y) in p) Offset(x, y)], false),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    void head(double x, double y) {
      if (!machinePart) canvas.drawCircle(Offset(x, y), 2.3, Paint()..color = color);
    }

    void ring(double x, double y, double r, double w) {
      if (!machinePart) return;
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = w,
      );
    }

    void runner() {
      head(14.2, 3.4);
      line(3.4, [(12.4, 8.2), (10.6, 12.6)]);
      line(1.8, [(12.8, 7.8), (15, 10.8), (18, 10.2)]);
      line(1.8, [(11.6, 7.6), (7.8, 7.9), (6.1, 10.8)]);
      line(2.1, [(11, 13), (14.7, 14.9), (13.8, 19)]);
      line(2.1, [(10.3, 12.9), (8.7, 16.6), (4.6, 17.2)]);
    }

    switch (machine) {
      case CardioModality.outdoorRun:
        // The open road.
        runner();
        line(1.6, [(1.8, 21.8), (9.4, 21.8)], soft: true);
        line(1.6, [(13, 21.8), (17, 21.8)], soft: true);
        line(1.6, [(20.6, 21.8), (22.2, 21.8)], soft: true);
      case CardioModality.treadmill:
        // The deck, the upright and the console.
        line(2.2, [(2, 21.8), (20.6, 21.8)], soft: true);
        line(1.7, [(20.6, 21.4), (22, 9.4), (19.4, 8.6)], soft: true);
        runner();
      case CardioModality.bike:
        // It stands on two feet; the flywheel is in front.
        ring(17, 16.4, 4, 1.7);
        line(1.6, [(4.4, 21.9), (9.4, 21.9)], soft: true);
        line(1.6, [(14.4, 21.9), (20.4, 21.9)], soft: true);
        line(1.7, [(7, 21.6), (7, 13.2)], soft: true);
        line(1.7, [(7, 18.6), (17, 16.4), (18.2, 8.2), (20.4, 7.4)], soft: true);
        line(2.2, [(5, 12.8), (9, 12.8)], soft: true);
        head(12, 3);
        line(3.2, [(10.6, 7.4), (7.8, 11)]);
        line(1.8, [(11, 7.4), (14, 9.8), (18.2, 8.4)]);
        line(2.1, [(8.2, 11.4), (13, 12.4), (11.8, 17.4), (13.6, 17.6)]);
      case CardioModality.stairMachine:
        // Moving steps between its rail and its foot.
        line(2, [(3.2, 21.8), (8, 21.8), (8, 18), (12.6, 18), (12.6, 14.2), (17.4, 14.2)], soft: true);
        line(1.7, [(17.8, 21.8), (21.4, 21.8), (21.4, 7.6), (18.4, 6.8)], soft: true);
        head(12.2, 2.9);
        line(3.2, [(11.2, 7.2), (9.8, 11.2)]);
        line(1.8, [(11.6, 7.2), (14.6, 9.4), (18, 7.6)]);
        line(2.1, [(10.4, 11.5), (14, 10.9), (13.6, 13.2)]);
        line(2.1, [(9.6, 11.6), (9.2, 15.2), (8.8, 17)]);
      case CardioModality.elliptical:
        // The two pedals on their long arms, the wheel behind them and the moving handles.
        ring(4.9, 17.4, 3, 1.6);
        line(1.6, [(2.6, 21.9), (21.6, 21.9)], soft: true);
        line(1.7, [(4.9, 15.4), (14.4, 17.6), (19, 15.4)], soft: true);
        line(1.7, [(4.9, 19.4), (19.6, 18.6)], soft: true);
        line(1.7, [(19.6, 21.6), (19, 14), (16, 5.6)], soft: true);
        line(1.7, [(19, 14), (20.6, 5)], soft: true);
        head(10.6, 2.9);
        line(3.2, [(10.4, 7.2), (10, 11.2)]);
        line(1.8, [(10.8, 7), (13.4, 9.4), (16.6, 7.4)]);
        line(1.8, [(10, 7), (13, 7.4), (20, 6.8)]);
        line(2.1, [(10.4, 11.6), (13.6, 13.2), (12.6, 16.4), (14.4, 16.7)]);
        line(2.1, [(9.8, 11.6), (9.2, 15.4), (7.2, 18.2), (9.2, 18.4)]);
    }
  }

  @override
  bool shouldRepaint(_MachinePainter old) => old.machine != machine || old.color != color;
}
