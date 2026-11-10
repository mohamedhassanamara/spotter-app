import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../cardio/data/cardio_health_source.dart';
import '../../cardio/data/health_access.dart';
import '../../workout/data/backfill_service.dart';
import '../data/health_import_service.dart';

/// Settings → Import → From Apple Health: the Health workouts of the last 14 days that are not in Spotter yet. A strength workout is logged
/// (its time and length prefilled) or linked to a workout you already have; a cardio workout becomes a completed session and runs the usual
/// results flow. Each workout is linked once; Spotter never writes a Health workout for an imported one.
class HealthImportScreen extends ConsumerStatefulWidget {
  const HealthImportScreen({super.key});

  @override
  ConsumerState<HealthImportScreen> createState() => _HealthImportScreenState();
}

class _HealthImportScreenState extends ConsumerState<HealthImportScreen> {
  String? _busyId;

  Future<void> _import(HealthWorkout w) async {
    setState(() => _busyId = w.id);
    try {
      final svc = ref.read(healthImportProvider);
      final targets = await svc.targetsFor(w);
      CardioTarget? target = targets.first;
      if (targets.length > 1) {
        // Which planned session does this workout complete? The best fit is first.
        if (!mounted) return;
        target = await showModalBottomSheet<CardioTarget>(
          context: context,
          builder: (ctx) => SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Padding(padding: EdgeInsets.all(16), child: Text('Which session did this complete?', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
              for (var i = 0; i < targets.length; i++)
                ListTile(key: ValueKey('import-target-$i'), title: Text(targets[i].label), trailing: i == 0 ? const Text('Best fit') : null, onTap: () => Navigator.pop(ctx, targets[i])),
            ]),
          ),
        );
        if (target == null) return;
      }
      final id = await svc.importCardio(w, target: target);
      ref.invalidate(unlinkedHealthWorkoutsProvider);
      if (mounted && id != null) await context.push(Routes.cardioResult(id));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _link(HealthWorkout w) async {
    final svc = ref.read(backfillProvider);
    final day = DateTime(w.start.year, w.start.month, w.start.day);
    final candidates = [...await svc.workoutsOn(day.subtract(const Duration(days: 1))), ...await svc.workoutsOn(day)];
    if (!mounted) return;
    final picked = await showModalBottomSheet<int>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(padding: EdgeInsets.all(16), child: Text('Link to which workout?', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
          if (candidates.isEmpty)
            const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 16), child: Text('No Spotter workout on that day or the day before. Log it instead: it takes the Health workout\'s time and length.', key: ValueKey('link-none'))),
          for (final s in candidates)
            ListTile(key: ValueKey('link-session-${s.id}'), title: Text(s.name), subtitle: Text(DateFormat('EEE d MMM, HH:mm').format(s.startedAt)), onTap: () => Navigator.pop(ctx, s.id)),
          if (candidates.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: SButton(key: const ValueKey('link-log-instead'), label: 'Log it instead', expand: true, onPressed: () {
                Navigator.pop(ctx);
                context.push(Routes.logPast(day, health: w.id));
              }),
            ),
        ]),
      ),
    );
    if (picked == null) return;
    await ref.read(healthImportProvider).linkStrength(w, picked);
    ref.invalidate(unlinkedHealthWorkoutsProvider);
  }

  List<Widget> _ignoredSection(BuildContext context) {
    final ignored = ref.watch(ignoredHealthWorkoutsProvider).value ?? const <HealthWorkout>[];
    if (ignored.isEmpty) return const [];
    return [
      const SectionHeader('Ignored'),
      for (final w in ignored)
        AppCard(
          key: ValueKey('ignored-${w.id}'),
          child: Row(children: [
            Expanded(child: Text('${w.label} · ${DateFormat('EEE d MMM, HH:mm').format(w.start)} · ${w.minutes} min')),
            TextButton(key: ValueKey('restore-${w.id}'), onPressed: () => ref.read(healthImportProvider).restore(w.id), child: const Text('Restore')),
          ]),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(unlinkedHealthWorkoutsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('From Apple Health'), actions: [IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh_rounded), onPressed: () => ref.invalidate(unlinkedHealthWorkoutsProvider))]),
      body: AsyncBody<List<HealthWorkout>>(
        value: list,
        builder: (items) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Workouts of the last 14 days that are not in Spotter yet.', style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          if (items.isEmpty)
            AppCard(
              key: const ValueKey('import-empty'),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Nothing to import: every Health workout of the last 14 days is already in Spotter, or Spotter cannot see any.'),
                const SizedBox(height: 8),
                OutlinedButton(key: const ValueKey('import-check-access'), onPressed: () => showHealthHelp(context, ref, title: 'Can Spotter see your workouts?', message: 'Health: profile picture → Privacy → Apps → Spotter → turn on Workouts (and Heart Rate). Then refresh this list.'), child: const Text('Check Health access')),
              ]),
            ),
          for (final w in items) _WorkoutCard(workout: w, busy: _busyId == w.id, onLog: () => context.push(Routes.logPast(DateTime(w.start.year, w.start.month, w.start.day), health: w.id)), onLink: () => _link(w), onImport: () => _import(w), onHide: () => ref.read(healthImportProvider).hide(w.id)),
          ..._ignoredSection(context),
        ]),
      ),
    );
  }
}

class _WorkoutCard extends StatelessWidget {
  const _WorkoutCard({required this.workout, required this.busy, required this.onLog, required this.onLink, required this.onImport, required this.onHide});
  final HealthWorkout workout;
  final bool busy;
  final VoidCallback onLog, onLink, onImport, onHide;

  @override
  Widget build(BuildContext context) {
    final w = workout;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        key: ValueKey('import-${w.id}'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(w.label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 2),
          Text('${DateFormat('EEE d MMM, HH:mm').format(w.start)} · ${w.minutes} min${w.avgHr == null ? '' : ' · avg ${w.avgHr!.round()} bpm'}${w.kcal == null ? '' : ' · ${w.kcal!.round()} kcal'}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 4, children: [
            if (w.isStrength) ...[
              FilledButton(key: ValueKey('import-log-${w.id}'), onPressed: onLog, child: const Text('Log it')),
              OutlinedButton(key: ValueKey('import-link-${w.id}'), onPressed: onLink, child: const Text('Link to a workout')),
            ] else if (w.isCardio)
              FilledButton(key: ValueKey('import-cardio-${w.id}'), onPressed: busy ? null : onImport, child: Text(busy ? 'Importing…' : 'Import as session'))
            else
              const Text('Spotter imports strength and cardio workouts only.', style: TextStyle(fontSize: 13)),
            TextButton(key: ValueKey('import-hide-${w.id}'), onPressed: onHide, child: const Text("Don't ask about this one")),
          ]),
        ]),
      ),
    );
  }
}

/// The gentle card on Home: an unlinked Health workout from today.
class HealthWorkoutHomeCard extends ConsumerWidget {
  const HealthWorkoutHomeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(unlinkedTodayProvider).value;
    if (w == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GameCard(
        key: const ValueKey('home-health-workout'),
        accent: AppColors.accent,
        onTap: () => context.push(Routes.healthImport),
        child: Row(children: [
          const Icon(Icons.watch_rounded, color: AppColors.accent),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Log your Watch workout?', style: TextStyle(fontWeight: FontWeight.w800)),
            Text('${w.label}, ${w.minutes} min', style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          ])),
          PopupMenuButton<String>(
            key: const ValueKey('home-health-menu'),
            onSelected: (v) async {
              final svc = ref.read(healthImportProvider);
              if (v == 'later') await svc.snooze(w.id);
              if (v == 'ignore') await svc.hide(w.id);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'later', child: Text('Not now (ask again tomorrow)')),
              PopupMenuItem(value: 'ignore', child: Text("Don't ask about this one")),
            ],
          ),
          const Icon(Icons.chevron_right_rounded),
        ]),
      ),
    );
  }
}
