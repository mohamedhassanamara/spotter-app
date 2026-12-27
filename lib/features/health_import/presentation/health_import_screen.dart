import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../cardio/data/cardio_health_source.dart';
import '../../cardio/data/health_access.dart';
import '../data/health_import_service.dart';

/// Cardio → Import from Health: the workouts of the last 30 days that are not imported yet (any type but strength). Tick one or several and
/// import. Each workout is imported once, ever; "Ignore" hides one workout (and Restore brings it back). Spotter never writes to Health.
class HealthImportScreen extends ConsumerStatefulWidget {
  const HealthImportScreen({super.key});

  @override
  ConsumerState<HealthImportScreen> createState() => _HealthImportScreenState();
}

class _HealthImportScreenState extends ConsumerState<HealthImportScreen> {
  final _selected = <String>{};
  var _busy = false;

  Future<void> _import(List<HealthWorkout> items) async {
    final picked = [for (final w in items) if (_selected.contains(w.id)) w];
    if (picked.isEmpty) return;
    setState(() => _busy = true);
    try {
      final ids = await ref.read(healthImportProvider).importAll(picked);
      if (!mounted) return;
      _selected.clear();
      if (ids.length == 1) {
        // `go`, not `push`: the import page lives on the root navigator and the details page inside the Cardio tab. A push would build the
        // tab shell a second time over the import page (duplicate page keys: a black screen until a tab switch).
        context.go(Routes.cardioDetails(ids.single));
      } else if (ids.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Imported ${ids.length} sessions')));
        context.pop();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _ignoredSection() {
    final ignored = ref.watch(ignoredHealthWorkoutsProvider).value ?? const <HealthWorkout>[];
    return Reveal(child: ignored.isEmpty ? null : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHeader('Ignored'),
      SmoothColumn(children: [for (final w in ignored)
        AppCard(
          key: ValueKey('ignored-${w.id}'),
          child: Row(children: [
            Expanded(child: Text('${w.label} · ${DateFormat('EEE d MMM, HH:mm').format(w.start)} · ${w.minutes} min')),
            TextButton(key: ValueKey('restore-${w.id}'), onPressed: () => ref.read(healthImportProvider).restore(w.id), child: const Text('Restore')),
          ]),
        )]),
    ]));
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(importableWorkoutsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Import from Health'), actions: [IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh_rounded), onPressed: () => ref.invalidate(importableWorkoutsProvider))]),
      body: AsyncBody<List<HealthWorkout>>(
        value: list,
        builder: (items) => Stack(children: [
          ListView(padding: EdgeInsets.fromLTRB(16, 16, 16, 96 + MediaQuery.paddingOf(context).bottom), children: [
            Text('Workouts of the last 30 days that are not in Spotter yet. Strength training is not listed.', style: TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 12),
            Reveal(child: items.isNotEmpty ? null :
              AppCard(
                key: const ValueKey('import-empty'),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Nothing to import: every workout of the last 30 days is already in Spotter, or Spotter cannot see any.'),
                  const SizedBox(height: 8),
                  OutlinedButton(key: const ValueKey('import-check-access'), onPressed: () => showHealthHelp(context, ref, title: 'Can Spotter see your workouts?', message: 'Health: profile picture → Privacy → Apps → Spotter → turn on Workouts (and Heart Rate). Then refresh this list.'), child: const Text('Check Health access')),
                ]),
              )),
            SmoothColumn(children: [for (final w in items)
              _WorkoutRow(
                key: ValueKey('row-${w.id}'),
                workout: w,
                selected: _selected.contains(w.id),
                onChanged: (v) => setState(() => v ? _selected.add(w.id) : _selected.remove(w.id)),
                onIgnore: () {
                  _selected.remove(w.id);
                  ref.read(healthImportProvider).hide(w.id);
                },
              )]),
            _ignoredSection(),
          ]),
            Positioned(
              left: 16,
              right: 16,
              bottom: 16 + MediaQuery.paddingOf(context).bottom,
              child: Reveal(child: items.isEmpty ? null : SButton(
                key: const ValueKey('import-go'),
                label: _selected.isEmpty ? 'Select workouts to import' : 'Import ${_selected.length} ${_selected.length == 1 ? 'workout' : 'workouts'}',
                busy: _busy,
                onPressed: _selected.isEmpty || _busy ? null : () => _import(items),
              )),
            ),
        ]),
      ),
    );
  }
}

class _WorkoutRow extends StatelessWidget {
  const _WorkoutRow({super.key, required this.workout, required this.selected, required this.onChanged, required this.onIgnore});
  final HealthWorkout workout;
  final bool selected;
  final ValueChanged<bool> onChanged;
  final VoidCallback onIgnore;

  @override
  Widget build(BuildContext context) {
    final w = workout;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        key: ValueKey('import-${w.id}'),
        padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
        onTap: () => onChanged(!selected),
        child: Row(children: [
          Checkbox(key: ValueKey('import-check-${w.id}'), value: selected, onChanged: (v) => onChanged(v ?? false)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(w.label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              Text(
                '${DateFormat('EEE d MMM, HH:mm').format(w.start)} · ${w.minutes} min${w.avgHr == null ? '' : ' · avg ${w.avgHr!.round()} bpm'}${w.kcal == null ? '' : ' · ${w.kcal!.round()} kcal'}',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
            ]),
          ),
          TextButton(key: ValueKey('import-ignore-${w.id}'), onPressed: onIgnore, child: const Text('Ignore')),
        ]),
      ),
    );
  }
}
