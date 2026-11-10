import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../cardio/data/cardio_providers.dart';
import '../../cardio/domain/max_hr.dart';

/// Settings → Cardio: the max HR (value, source, editable), the bike zone offset and the live zones.
class CardioSettingsCard extends ConsumerWidget {
  const CardioSettingsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(currentCardioSettingsProvider);
    final snap = ref.watch(cardioSnapshotProvider).value;
    final ctrl = ref.read(cardioSettingsControllerProvider);
    if (snap == null) return const AppCard(child: Text('Reading Apple Health…'));
    final run = snap.zones();
    final bike = snap.zones(bike: true, bikeOffset: s.bikeOffsetBpm);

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
          subtitle: Text(snap.restingHrKnown ? '7-day average from Apple Health, refreshed weekly' : 'No recent reading in Health: using a default'),
          trailing: Text('${snap.restingHr.round()} bpm', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        ),
        ListTile(
          title: const Text('Indoor bike zone offset'),
          subtitle: const Text('Bike zones sit this far below running zones'),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
              key: const ValueKey('bike-offset-minus'),
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: s.bikeOffsetBpm > 0 ? () => ctrl.setBikeOffset(s.bikeOffsetBpm - 1) : null,
            ),
            Text('${s.bikeOffsetBpm.round()} bpm', key: const ValueKey('bike-offset-value'), style: const TextStyle(fontWeight: FontWeight.w800)),
            IconButton(
              key: const ValueKey('bike-offset-plus'),
              icon: const Icon(Icons.add_circle_outline),
              onPressed: s.bikeOffsetBpm < 20 ? () => ctrl.setBikeOffset(s.bikeOffsetBpm + 1) : null,
            ),
          ]),
        ),
        SwitchListTile(
          key: const ValueKey('cardio-remove-after-linking'),
          title: const Text('Remove from Watch after linking'),
          subtitle: const Text('Spotter plans and analyzes. It sends each session to your Watch; you record it in the Workout app, and Spotter imports it afterwards. Off: you delete the sent workout yourself.'),
          value: s.removeAfterLinking,
          onChanged: ctrl.setRemoveAfterLinking,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: const [
              Expanded(child: Text('Zone', style: TextStyle(color: AppColors.textSecondary, fontSize: 12))),
              SizedBox(width: 110, child: Text('Run · stairs · elliptical', style: TextStyle(color: AppColors.textSecondary, fontSize: 12))),
              SizedBox(width: 90, child: Text('Bike', textAlign: TextAlign.right, style: TextStyle(color: AppColors.textSecondary, fontSize: 12))),
            ]),
            for (var i = 1; i <= 5; i++)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(children: [
                  Expanded(child: Text('Zone $i', style: const TextStyle(fontWeight: FontWeight.w700))),
                  SizedBox(width: 110, child: Text(run.zone(i).range, key: ValueKey('zone-run-$i'))),
                  SizedBox(width: 90, child: Text(bike.zone(i).range, key: ValueKey('zone-bike-$i'), textAlign: TextAlign.right)),
                ]),
              ),
            const SizedBox(height: 6),
            Text('Karvonen: resting HR + % × (max − resting). The stair machine and elliptical use the running zones.',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
          ]),
        ),
      ]),
    );
  }

  /// Returns the new max HR, -1 for "use automatic", null when cancelled.
  static Future<int?> _editMaxHr(BuildContext context, MaxHrEstimate current, {required bool hasManual}) {
    final c = TextEditingController(text: '${current.bpm}');
    return showDialog<int>(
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
