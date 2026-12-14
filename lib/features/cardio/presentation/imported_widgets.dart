import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/progress.dart';
import '../domain/engine_rank.dart';
import '../domain/max_hr.dart';
import '../domain/session_score.dart';
import '../domain/zones.dart';
import 'engine_orb.dart';

/// Colour of each heart-rate zone (Zone 1 … 5), from the app palette.
List<Color> get zoneColors => [AppColors.textTertiary, AppColors.primary, AppColors.accent, AppColors.warning, AppColors.danger];

/// The small orb in the Engine colour of a session's label: Recovery → Spark … Peak → Inferno.
class ScoreOrb extends StatelessWidget {
  const ScoreOrb({super.key, required this.label, this.size = 32});
  final ScoreLabel label;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tier = EngineTier.values[label.engineTierIndex];
    final mid = tier.percentileFrom + (tier.percentileTo - tier.percentileFrom) * 0.5;
    return SizedBox(width: size, height: size, child: EngineOrb(rank: engineRankFromPercentile(mid), size: size, gauge: false, animate: false));
  }
}

/// Seconds as "1 h 05 min" / "32 min".
String durationText(int seconds) {
  final m = (seconds / 60).round();
  return m >= 60 ? '${m ~/ 60} h ${(m % 60).toString().padLeft(2, '0')} min' : '$m min';
}

/// The heart-rate graph with the five zone bands behind the line: each band is a quiet tint of its zone with its name in the
/// zone's color, and the line takes the color of the zone it is in (with a soft glow and an area that fades to the floor).
/// [progress] 0 → 1 draws it from left to right.
class ZoneHrGraphPainter extends CustomPainter {
  ZoneHrGraphPainter({required this.samples, required this.start, required this.end, required this.zones, this.progress = 1});
  final List<HrSample> samples;
  final DateTime start;
  final DateTime end;
  final HrZones zones;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (samples.isEmpty) return;
    final totalSec = math.max(1, end.difference(start).inSeconds);
    final bpms = [for (final s in samples) s.bpm];
    final lo = math.min(bpms.reduce(math.min), zones.zone(1).low.toDouble()) - 6;
    final hi = math.max(bpms.reduce(math.max), zones.zone(5).low.toDouble()) + 6;
    double y(double bpm) => size.height - (bpm - lo) / (hi - lo) * size.height;
    double x(DateTime d) => (d.difference(start).inMilliseconds / 1000 / totalSec).clamp(0.0, 1.0) * size.width;

    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(rect, const Radius.circular(12)));
    final colors = <Color>[], stops = <double>[];
    for (var z = 5; z >= 1; z--) {
      final zone = zones.zone(z);
      final top = (y(z == 5 ? hi : zone.high.toDouble())).clamp(0.0, size.height), bottom = (y(z == 1 ? lo : zone.low.toDouble())).clamp(0.0, size.height);
      final c = zoneColors[z - 1];
      final band = Rect.fromLTRB(0, top, size.width, bottom);
      canvas.drawRect(band, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [c.withValues(alpha: 0.05), c.withValues(alpha: 0.16)]).createShader(band));
      if (z > 1) canvas.drawLine(Offset(0, bottom), Offset(size.width, bottom), Paint()..color = c.withValues(alpha: 0.3)..strokeWidth = 1);
      final tp = TextPainter(text: TextSpan(text: 'Z$z', style: TextStyle(color: c, fontSize: 10, fontWeight: FontWeight.w700)), textDirection: TextDirection.ltr)..layout();
      if (bottom - top >= 13) tp.paint(canvas, Offset(size.width - tp.width - 6, top + 2));
      // The line's color follows the zone it is in.
      colors
        ..add(c)
        ..add(c);
      stops
        ..add((top / size.height + 0.01).clamp(0.0, 1.0))
        ..add((bottom / size.height - 0.01).clamp(0.0, 1.0));
    }
    // About one point per 4 px keeps a long session smooth and cheap.
    final step = math.max(1, (samples.length / (size.width / 4)).floor());
    final path = Path();
    var first = true;
    var lastX = 0.0;
    for (var i = 0; i < samples.length; i += step) {
      final p = Offset(x(samples[i].at), y(samples[i].bpm));
      first ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      first = false;
      lastX = p.dx;
    }
    final shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors, stops: stops).createShader(rect);
    canvas.clipRect(Rect.fromLTRB(0, 0, size.width * progress.clamp(0.0, 1.0), size.height));
    final firstX = x(samples.first.at);
    final area = Path.from(path)
      ..lineTo(lastX, size.height)
      ..lineTo(firstX, size.height)
      ..close();
    canvas.drawPath(area, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [AppColors.textPrimary.withValues(alpha: 0.16), AppColors.textPrimary.withValues(alpha: 0)]).createShader(rect));
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeJoin = StrokeJoin.round
        ..shader = shader
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6)
        ..color = AppColors.textPrimary.withValues(alpha: 0.4),
    );
    canvas.drawPath(path, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.2..strokeJoin = StrokeJoin.round..strokeCap = StrokeCap.round..shader = shader);
    canvas.restore();
  }

  @override
  bool shouldRepaint(ZoneHrGraphPainter old) => old.samples != samples || old.zones != zones || old.start != start || old.end != end || old.progress != progress;
}

/// One horizontal bar per zone with its time and share.
class ZoneBreakdown extends StatelessWidget {
  const ZoneBreakdown({super.key, required this.zoneSeconds});
  final Map<int, double> zoneSeconds;

  @override
  Widget build(BuildContext context) {
    final total = zoneSeconds.values.fold<double>(0, (a, b) => a + b);
    return Column(children: [
      for (var z = 1; z <= 5; z++)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            SizedBox(width: 26, child: Text('Z$z', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
            Expanded(
              // The app's bar: rounded, and it fills when it appears.
              child: SProgressBar(
                key: ValueKey('zone-bar-$z'),
                value: total <= 0 ? 0 : (zoneSeconds[z] ?? 0) / total,
                height: 8,
                color: zoneColors[z - 1],
                semanticLabel: 'Zone $z',
              ),
            ),
            SizedBox(width: 92, child: Text('${durationText((zoneSeconds[z] ?? 0).round())} · ${total <= 0 ? 0 : ((zoneSeconds[z] ?? 0) / total * 100).round()}%', textAlign: TextAlign.right, style: TextStyle(fontSize: 12, color: AppColors.textSecondary))),
          ]),
        ),
    ]);
  }
}
