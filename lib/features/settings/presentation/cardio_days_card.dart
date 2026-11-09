import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../cardio/data/cardio_days_editor.dart';
import '../../cardio/data/cardio_plan_repository.dart';

/// Settings → Cardio plan → Days: the days of the week you do cardio. Each day is one session; changing them lays out the rest of this week
/// and the weeks after again, and history stays as it is.
class CardioDaysCard extends ConsumerStatefulWidget {
  const CardioDaysCard({super.key});

  @override
  ConsumerState<CardioDaysCard> createState() => _CardioDaysCardState();
}

class _CardioDaysCardState extends ConsumerState<CardioDaysCard> {
  Set<int>? _edit;
  var _saving = false;

  @override
  Widget build(BuildContext context) {
    final plan = ref.watch(cardioPlanProvider);
    ref.watch(cardioPlanSpecProvider);
    if (plan == null) return const SizedBox.shrink();
    final current = ref.read(cardioDaysEditorProvider).current() ?? const <int>{};
    final days = _edit ?? current;
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final changed = _edit != null && !(_edit!.length == current.length && _edit!.containsAll(current));
    return AppCard(
      key: const ValueKey('cardio-days-card'),
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Cardio days', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 4),
        const Text('Each day you pick is one session a week (two to six). Nothing is moved for you.', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (var d = 1; d <= 7; d++)
            SChip(
              key: ValueKey('days-chip-$d'),
              label: Text(names[d - 1]),
              selected: days.contains(d),
              onSelected: (on) => setState(() {
                final next = {...days.where((x) => x != d), if (on) d};
                if (next.length <= 6) _edit = next;
              }),
            ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: Text('${days.length} session${days.length == 1 ? '' : 's'} a week${days.length < 2 ? ' (pick at least two)' : ''}', style: const TextStyle(fontSize: 13))),
          SButton(
            key: const ValueKey('days-save'),
            label: 'Save days',
            compact: true,
            expand: false,
            busy: _saving,
            onPressed: !changed || days.length < 2 || _saving
                ? null
                : () async {
                    setState(() => _saving = true);
                    await ref.read(cardioDaysEditorProvider).change(days);
                    if (mounted) setState(() { _saving = false; _edit = null; });
                  },
          ),
        ]),
      ]),
    );
  }
}
