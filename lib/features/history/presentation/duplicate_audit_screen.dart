import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../data/duplicate_audit.dart';

final duplicateAuditProvider = FutureProvider.autoDispose<DuplicateAudit>((ref) => auditDatabase(ref.watch(databaseProvider)));

/// Settings → Possible duplicate workouts: read-only. Lists workouts on the same day with overlapping times and workouts created from Health.
/// Nothing is deleted here; open a workout in History to delete it by hand.
class DuplicateAuditScreen extends ConsumerWidget {
  const DuplicateAuditScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final audit = ref.watch(duplicateAuditProvider);
    final f = DateFormat('EEE d MMM, HH:mm');
    Widget row(WorkoutSpan w) => ListTile(
          dense: true,
          title: Text(w.name),
          subtitle: Text('${f.format(w.start)} to ${DateFormat('HH:mm').format(w.end)} · ${w.source}${w.fromHealth ? ' · from Health' : ''} · ${w.xp} XP'),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Possible duplicates')),
      body: AsyncBody<DuplicateAudit>(
        value: audit,
        builder: (a) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Workouts that look like the same session recorded twice. Nothing is deleted automatically.', style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          if (a.isEmpty) const AppCard(key: ValueKey('duplicates-none'), child: Text('No suspicious workouts found.')),
          if (a.overlapping.isNotEmpty) const SectionHeader('Same day, overlapping times'),
          for (final g in a.overlapping) AppCard(key: ValueKey('dup-group-${g.first.id}'), padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: [for (final w in g) row(w)])),
          if (a.fromHealth.isNotEmpty) const SectionHeader('Created from Health'),
          if (a.fromHealth.isNotEmpty) AppCard(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: [for (final w in a.fromHealth) row(w)])),
        ]),
      ),
    );
  }
}
