import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../domain/engine_rank.dart';
import '../domain/max_hr.dart';
import '../domain/session_score.dart';
import '../domain/zones.dart';
import 'engine_orb.dart';

/// Colour of each heart-rate zone (Zone 1 … 5), from the app palette.
const zoneColors = [AppColors.textTertiary, AppColors.primary, AppColors.accent, AppColors.warning, AppColors.danger];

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

/// The heart-rate graph with the five zone bands behind the line.
class ZoneHrGraphPainter extends CustomPainter {
  ZoneHrGraphPainter({required this.samples, required this.start, required this.end, required this.zones});
  final List<HrSample> samples;
  final DateTime start;
  final DateTime end;
  final HrZones zones;

  @override
  void paint(Canvas canvas, Size size) {
    if (samples.isEmpty) return;
    final totalSec = math.max(1, end.difference(start).inSeconds);
    final bpms = [for (final s in samples) s.bpm];
    final lo = math.min(bpms.reduce(math.min), zones.zone(1).low.toDouble()) - 6;
    final hi = math.max(bpms.reduce(math.max), zones.zone(5).low.toDouble()) + 6;
    double y(double bpm) => size.height - (bpm - lo) / (hi - lo) * size.height;
    double x(DateTime d) => (d.difference(start).inMilliseconds / 1000 / totalSec).clamp(0.0, 1.0) * size.width;

    for (var z = 1; z <= 5; z++) {
      final zone = zones.zone(z);
      final top = z == 5 ? hi : zone.high.toDouble();
      final bottom = z == 1 ? lo : zone.low.toDouble();
      canvas.drawRect(Rect.fromLTRB(0, y(top).clamp(0, size.height), size.width, y(bottom).clamp(0, size.height)), Paint()..color = zoneColors[z - 1].withValues(alpha: 0.16));
      final tp = TextPainter(text: TextSpan(text: 'Z$z', style: const TextStyle(color: AppColors.textSecondary, fontSize: 10)), textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, Offset(size.width - tp.width - 4, y(top).clamp(0, size.height - 12) + 1));
    }
    // About one point per 4 px keeps a long session smooth and cheap.
    final step = math.max(1, (samples.length / (size.width / 4)).floor());
    final path = Path();
    var first = true;
    for (var i = 0; i < samples.length; i += step) {
      final p = Offset(x(samples[i].at), y(samples[i].bpm));
      first ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      first = false;
    }
    canvas.drawPath(path, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.2..strokeJoin = StrokeJoin.round..color = AppColors.textPrimary);
  }

  @override
  bool shouldRepaint(ZoneHrGraphPainter old) => old.samples != samples || old.zones != zones || old.start != start || old.end != end;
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
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  key: ValueKey('zone-bar-$z'),
                  value: total <= 0 ? 0 : (zoneSeconds[z] ?? 0) / total,
                  minHeight: 10,
                  backgroundColor: AppColors.outline,
                  valueColor: AlwaysStoppedAnimation(zoneColors[z - 1]),
                ),
              ),
            ),
            SizedBox(width: 92, child: Text('${durationText((zoneSeconds[z] ?? 0).round())} · ${total <= 0 ? 0 : ((zoneSeconds[z] ?? 0) / total * 100).round()}%', textAlign: TextAlign.right, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary))),
          ]),
        ),
    ]);
  }
}
