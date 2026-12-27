import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/ui.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../cardio/data/cardio_plan.dart';
import '../../cardio/data/cardio_providers.dart';
import '../../cardio/data/health_access.dart';
import '../../cardio/domain/max_hr.dart';
import '../../../core/platform/platform_words.dart';

/// Settings → Cardio: the plan, the max HR (value, source, editable), the resting HR, the zones, the Health permissions help and the VO2 max diagnostics.
class CardioSettingsCard extends ConsumerWidget {
  const CardioSettingsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(currentCardioSettingsProvider);
    final snap = ref.watch(cardioSnapshotProvider).value;
    final ctrl = ref.read(cardioSettingsControllerProvider);
    if (snap == null) return AppCard(child: Text('Reading ${PlatformWords.health}…'));
    final run = snap.zones(), hasPlan = ref.watch(cardioPlanSpecProvider.select((p) => p.value != null));

    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(children: [
        ListTile(
          key: const ValueKey('cardio-max-hr'),
          title: const Text('Max heart rate'),
          subtitle: Text('${snap.maxHr.sourceLabel}. ${snap.maxHr.note}'),
          trailing: Text('${snap.maxHr.bpm} bpm', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          onTap: () async {
            final r = await _editMaxHr(context, snap.maxHr, hasManual: s.manualMaxHr != null);
            if (r == null) return;
            await ctrl.setManualMaxHr(r < 0 ? null : r);
          },
        ),
        ListTile(
          title: const Text('Resting heart rate'),
          subtitle: Text(snap.restingHrKnown ? '7-day average from ${PlatformWords.health}, refreshed weekly' : 'No recent reading in Health: using a default'),
          trailing: Text('${snap.restingHr.round()} bpm', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('Zone', style: TextStyle(color: AppColors.textSecondary, fontSize: 12))),
              Text('Heart rate', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
            ]),
            for (var i = 1; i <= 5; i++)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(children: [
                  Expanded(child: Text('Zone $i', style: const TextStyle(fontWeight: FontWeight.w700))),
                  Text(run.zone(i).range, key: ValueKey('zone-run-$i')),
                ]),
              ),
            const SizedBox(height: 6),
            Text('Karvonen: resting HR + % × (max − resting). Your sessions use these zones.', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
          ]),
        ),
        if (hasPlan)
          ListTile(
            key: const ValueKey('cardio-plan-settings'),
            leading: const Icon(Icons.route_rounded),
            title: const Text('Cardio plan'),
            subtitle: const Text('Change its goal, days and machines, or end it'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => context.push(Routes.cardioPlan),
          ),
        ListTile(
          key: const ValueKey('cardio-bike-offset'),
          title: const Text('Bike zones'),
          subtitle: const Text('The heart runs slower on a bike at the same effort'),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            SIconButton(icon: Icons.remove_rounded, label: 'Less', onPressed: () => ctrl.setBikeOffset(s.bikeOffsetBpm - 1)),
            SizedBox(width: 62, child: Text('−${s.bikeOffsetBpm.round()} bpm', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800))),
            SIconButton(icon: Icons.add_rounded, label: 'More', onPressed: () => ctrl.setBikeOffset(s.bikeOffsetBpm + 1)),
          ]),
        ),
        ListTile(
          key: const ValueKey('cardio-health-help'),
          leading: const Icon(Icons.help_outline_rounded),
          title: const Text('Health permissions'),
          subtitle: const Text('Reading VO2 max and heart rate, and saving your sessions'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => showHealthHelp(context, ref),
        ),
        ListTile(
          key: const ValueKey('cardio-vo2-diagnostics'),
          leading: const Icon(Icons.monitor_heart_outlined),
          title: const Text('VO2 max diagnostics'),
          subtitle: const Text('What Spotter can read from Health'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => showVo2Diagnostics(context, ref),
        ),
      ]),
    );
  }

  /// Returns the new max HR, -1 for "use automatic", null when cancelled.
  static Future<int?> _editMaxHr(BuildContext context, MaxHrEstimate current, {required bool hasManual}) {
    final c = TextEditingController(text: '${current.bpm}');
    return showAppDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Max heart rate'),
        content: TextField(
          key: const ValueKey('max-hr-field'),
          controller: c,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(suffixText: 'bpm', helperText: '120–230'),
        ),
        actions: [
          if (hasManual) TextButton(onPressed: () => Navigator.pop(ctx, -1), child: const Text('Use automatic')),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            key: const ValueKey('max-hr-save'),
            onPressed: () {
              final v = int.tryParse(c.text);
              Navigator.pop(ctx, v?.clamp(120, 230).toInt());
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
