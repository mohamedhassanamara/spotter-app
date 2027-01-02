import 'package:flutter/material.dart';

import '../../../core/domain/format.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../readiness/domain/readiness.dart';
import '../data/session_repository.dart';
import '../domain/lighter_switch.dart';

/// At the top of a Yellow or Red day's workout: which plan it follows. Gone once no open set can change.
class LighterDayBanner extends StatelessWidget {
  const LighterDayBanner({super.key, required this.session, required this.onPick});
  final ActiveSession session;
  final ValueChanged<bool> onPick;

  @override
  Widget build(BuildContext context) {
    final open = [for (final e in session.exercises) if (LighterSwitch.of(e) case final l? when l.canSwitch) (e, l)];
    return Reveal(child: open.isEmpty ? null : _card(context, open.first.$1.suggestion!.band, full: open.every((x) => x.$2.isFull)));
  }

  Widget _card(BuildContext context, ReadinessBand? band, {required bool full}) {
    final t = context.tokens;
    return Container(
      key: const ValueKey('lighter-day'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: t.card, borderRadius: BorderRadius.circular(Radii.card)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: bandColor(band), shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Expanded(child: Text('${band?.label ?? 'Lighter'} day', style: AppType.body.copyWith(fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 2),
        Swap(
          id: full,
          child: Text(
            full ? 'You feel good: last time\'s weights on every open set.' : 'Less weight, and still a little more work than last time.',
            style: AppType.bodyS.copyWith(color: t.textSecondary),
          ),
        ),
        const SizedBox(height: 10),
        SSegmented<bool>(
          selected: full,
          onChanged: (v) {
            if (v != full) onPick(v);
          },
          segments: const [
            SSegment(false, 'Lighter plan', key: ValueKey('day-lighter')),
            SSegment(true, 'I feel good', key: ValueKey('day-full')),
          ],
        ),
      ]),
    );
  }
}

/// On an exercise's card: why it is lighter, how close it is to beating last time, and the way to last time's weights and back.
class LighterDayLine extends StatelessWidget {
  const LighterDayLine({super.key, required this.exercise, required this.plan, required this.onPick});
  final ActiveExercise exercise;
  final LighterSwitch plan;
  final ValueChanged<bool> onPick;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens, id = exercise.row.id, info = plan.info, band = exercise.suggestion?.band;
    final color = bandColor(band);
    String amount(double v) => info.inReps ? '${v.round()}' : formatVolume(v).replaceAll(' kg', '');
    final unit = info.inReps ? 'reps' : 'kg';
    return Padding(
      key: ValueKey('lighter-line-$id'),
      padding: const EdgeInsets.only(top: 2, bottom: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Swap(
          id: plan.isFull,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 5), child: Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle))),
            const SizedBox(width: 8),
            Expanded(child: Text(plan.isFull ? 'Last time\'s weights, as you chose' : info.reason, style: AppType.bodyS.copyWith(color: t.textSecondary))),
          ]),
        ),
        if (info.beats) ...[
          const SizedBox(height: 8),
          SProgressBar(
            value: info.before <= 0 ? 0 : (plan.done / info.before).clamp(0, 1),
            height: 4,
            color: plan.beaten ? t.mint : color,
            track: t.raised,
            semanticLabel: 'Work against last time, ${amount(plan.done)} of ${amount(info.before)} $unit',
          ),
        ],
        const SizedBox(height: 2),
        // The line to beat and the way to the other plan share a row, or take two where the text is large.
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, children: [
          if (info.beats)
            Text.rich(
              key: ValueKey('beat-$id'),
              TextSpan(children: [
                TextSpan(text: plan.beaten ? 'Last time beaten  ' : 'Beat last time  ', style: TextStyle(fontWeight: FontWeight.w600, color: plan.beaten ? t.mint : t.text)),
                TextSpan(text: '${amount(plan.done)} / ${amount(info.before)} $unit'),
              ]),
              style: AppType.bodyS.copyWith(fontSize: 12, color: t.textSecondary, fontFeatures: AppType.tabular),
            ),
          if (plan.canSwitch)
            SChip(
              key: ValueKey('lighter-switch-$id'),
              avatar: Icon(plan.isFull ? Icons.trending_down_rounded : Icons.bolt_rounded, size: 18),
              selected: plan.feltEasy,
              label: Text(plan.isFull ? 'Lighter plan' : plan.feltEasy ? 'That was easy' : 'I feel good'),
              onPressed: () => onPick(!plan.isFull),
            ),
        ]),
      ]),
    );
  }
}
