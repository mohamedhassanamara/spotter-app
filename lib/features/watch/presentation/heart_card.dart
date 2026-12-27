import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/platform/platform_words.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../data/watch_records.dart';
import '../data/watch_sync.dart';
import '../domain/watch_protocol.dart';

/// The workout's heart rate from the Watch: average, highest, calories, the graph and the time in each zone. Nothing when the Watch
/// recorded nothing.
class HeartCard extends ConsumerWidget {
  const HeartCard({super.key, required this.sessionId, this.margin = EdgeInsets.zero});
  final int sessionId;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(heartRecordProvider(sessionId)).value;
    return Reveal(child: r == null ? null : Padding(padding: margin, child: HeartRecordView(record: r)));
  }
}

class HeartRecordView extends StatelessWidget {
  const HeartRecordView({super.key, required this.record});
  final HeartRecord record;

  @override
  Widget build(BuildContext context) {
    final r = record, zoned = r.zoneSeconds.fold<int>(0, (a, b) => a + b);
    final beats = r.points.where((p) => p > 0);
    return AppCard(
      key: const ValueKey('heart-card'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.favorite_rounded, size: 18, color: AppColors.danger),
          const SizedBox(width: 8),
          const Expanded(child: Text('Heart rate', style: AppType.title)),
          Text('from your ${PlatformWords.watchShort}', style: AppType.caption.copyWith(color: AppColors.textSecondary)),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _Fact(value: r.average == 0 ? '—' : '${r.average}', label: 'average bpm')),
          Expanded(child: _Fact(value: r.max == 0 ? '—' : '${r.max}', label: 'highest bpm')),
          Expanded(child: _Fact(value: r.kcal == 0 ? '—' : '${r.kcal}', label: PlatformWords.isAndroid ? 'kcal' : 'active kcal')),
        ]),
        if (beats.length > 2) ...[
          const SizedBox(height: 14),
          Semantics(
            label: 'Heart rate graph, from ${beats.reduce((a, b) => a < b ? a : b)} to ${beats.reduce((a, b) => a > b ? a : b)} beats per minute',
            child: SizedBox(height: 96, child: CustomPaint(size: Size.infinite, painter: HeartGraphPainter(r.points, line: AppColors.danger, grid: AppColors.outline, text: AppColors.textSecondary))),
          ),
          const SizedBox(height: 4),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('0:00', style: AppType.caption.copyWith(color: AppColors.textSecondary)),
            if (r.seconds > 0) Text(formatClock(Duration(seconds: r.seconds)), style: AppType.caption.copyWith(color: AppColors.textSecondary)),
          ]),
        ],
        if (zoned > 0) ...[
          const SizedBox(height: 14),
          for (var i = r.zoneSeconds.length - 1; i >= 0; i--)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                SizedBox(width: 56, child: Text('Zone ${i + 1}', style: AppType.caption.copyWith(color: AppColors.textSecondary))),
                Expanded(child: SProgressBar(value: r.zoneSeconds[i] / zoned, height: 8, color: heartZoneColor(i + 1), semanticLabel: 'Zone ${i + 1}')),
                SizedBox(width: 52, child: Text(formatClock(Duration(seconds: r.zoneSeconds[i])), textAlign: TextAlign.end, style: AppType.caption.copyWith(fontFeatures: AppType.tabular))),
              ]),
            ),
        ],
      ]),
    );
  }
}

/// Easy to hard, in the theme's own colors.
Color heartZoneColor(int zone) => switch (zone) {
      <= 1 => AppColors.textSecondary,
      2 => AppColors.primary,
      3 => AppColors.warning,
      4 => AppColors.streak,
      _ => AppColors.danger,
    };

class _Fact extends StatelessWidget {
  const _Fact({required this.value, required this.label});
  final String value, label;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: AppType.number),
        Text(label, style: AppType.caption.copyWith(color: AppColors.textSecondary)),
      ]);
}

/// The heart rate over the workout. A gap in the readings is a gap in the line.
class HeartGraphPainter extends CustomPainter {
  HeartGraphPainter(this.points, {required this.line, required this.grid, required this.text});
  final List<int> points;
  final Color line, grid, text;

  @override
  void paint(Canvas canvas, Size size) {
    final beats = points.where((p) => p > 0);
    if (beats.length < 2) return;
    final low = (beats.reduce((a, b) => a < b ? a : b) ~/ 10) * 10, high = (beats.reduce((a, b) => a > b ? a : b) / 10).ceil() * 10;
    final span = (high - low).clamp(20, 250).toDouble();
    const right = 30.0;
    double x(int i) => i / (points.length - 1) * (size.width - right);
    double y(num v) => size.height - (v - low) / span * size.height;
    for (final v in [low, low + span / 2, low + span]) {
      canvas.drawLine(Offset(0, y(v)), Offset(size.width - right, y(v)), Paint()..color = grid);
      final label = TextPainter(text: TextSpan(text: '${v.round()}', style: AppType.caption.copyWith(fontSize: 10, color: text)), textDirection: TextDirection.ltr)..layout();
      label.paint(canvas, Offset(size.width - label.width, (y(v) - label.height / 2).clamp(0, size.height - label.height)));
      label.dispose();
    }
    final path = Path(), fill = Path();
    int? start, last;
    void close() {
      final a = start, b = last;
      if (a != null && b != null) {
        fill
          ..lineTo(x(b), size.height)
          ..lineTo(x(a), size.height)
          ..close();
      }
      start = null;
    }

    for (var i = 0; i < points.length; i++) {
      if (points[i] <= 0) {
        close();
        continue;
      }
      final p = Offset(x(i), y(points[i]));
      if (start == null) {
        start = i;
        path.moveTo(p.dx, p.dy);
        fill.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
        fill.lineTo(p.dx, p.dy);
      }
      last = i;
    }
    close();
    canvas.drawPath(
        fill,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [line.withValues(alpha: 0.3), line.withValues(alpha: 0)])
              .createShader(Offset.zero & size));
    canvas.drawPath(
        path,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(HeartGraphPainter old) => old.points != points || old.line != line || old.grid != grid || old.text != text;
}

/// The heart rate right now, while the Watch records this workout.
class HeartNow extends ConsumerWidget {
  const HeartNow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final beat = ref.watch(watchBeatProvider), bpm = beat?.bpm;
    return Reveal(
      child: bpm == null
          ? null
          : Padding(
              key: const ValueKey('heart-now'),
              padding: EdgeInsets.fromLTRB(context.tokens.screenMargin, 8, context.tokens.screenMargin, 0),
              child: Semantics(
                label: 'Heart rate $bpm, ${beat!.kcal} ${PlatformWords.isAndroid ? '' : 'active '}calories, from your ${PlatformWords.watchShort}',
                child: ExcludeSemantics(
                  child: Row(children: [
                    Icon(Icons.favorite_rounded, size: 15, color: beat.zone > 0 ? heartZoneColor(beat.zone) : AppColors.danger),
                    const SizedBox(width: 5),
                    RollingText('$bpm', style: AppType.bodyS.copyWith(fontWeight: FontWeight.w700, fontFeatures: AppType.tabular)),
                    Text(beat.zone > 0 ? ' bpm · zone ${beat.zone}' : ' bpm', style: AppType.bodyS.copyWith(color: AppColors.textSecondary)),
                    const Spacer(),
                    Text('${beat.kcal} kcal', style: AppType.bodyS.copyWith(color: AppColors.textSecondary, fontFeatures: AppType.tabular)),
                    const SizedBox(width: 6),
                    Icon(Icons.watch_rounded, size: 15, color: AppColors.textSecondary),
                  ]),
                ),
              ),
            ),
    );
  }
}
