import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/smooth.dart';
import '../../../core/ui/surfaces.dart' show IconChip;
import '../../../core/widgets/common.dart';
import '../domain/deload.dart';
import '../domain/suggestion_engine.dart';

/// Home: a deload week is *suggested* (never started for you) when 3+ exercises stall or regress in a week, or readiness has been Red
/// for 3 days in a row. Accepting it runs the next sessions at about 87.5 % of last weight, 3 reps before failure; they are not a base
/// for progression. While one runs, this card says so and lets you end it.
class DeloadCard extends ConsumerWidget {
  const DeloadCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final state = ref.watch(deloadStateProvider).value;
    final until = state?.until;
    final active = until != null && now.isBefore(until);
    final advice = active ? null : ref.watch(deloadAdviceProvider);
    return Reveal(
      child: !active && advice == null ? null : Swap(id: active, child: active ? _active(ref, until) : _advice(ref, advice!, now)),
    );
  }

  Widget _active(WidgetRef ref, DateTime until) {
    final repo = ref.read(gymRepositoryProvider);
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: GameCard(
          key: const ValueKey('deload-active'),
          accent: AppColors.accent,
          child: Row(
            children: [
              IconChip(icon: Icons.self_improvement_rounded, color: AppColors.accent, size: 34),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Deload week until ${DateFormat('d MMM').format(until)}: about ${(SuggestionEngine.deloadFactor * 100).toStringAsFixed(1).replaceFirst('.0', '')} % of last weight, '
                  '${SuggestionEngine.deloadRir} reps before failure.',
                  style: AppType.bodyS,
                ),
              ),
              TextButton(key: const ValueKey('deload-end'), onPressed: repo.endDeload, child: const Text('End')),
            ],
          ),
        ),
      );
  }

  Widget _advice(WidgetRef ref, DeloadAdvice advice, DateTime now) {
    final repo = ref.read(gymRepositoryProvider);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: GameCard(
        key: const ValueKey('deload-card'),
        accent: AppColors.warning,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconChip(icon: Icons.self_improvement_rounded, color: AppColors.warning, size: 34),
                const SizedBox(width: 12),
                Expanded(child: Text('A deload week may help', style: AppType.titleL.copyWith(fontSize: 17))),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${_cap(advice.reason)}. Weights drop to about ${(SuggestionEngine.deloadFactor * 100).toStringAsFixed(1).replaceFirst('.0', '')} %, you stop '
              '${SuggestionEngine.deloadRir}–${SuggestionEngine.deloadRir + 1} reps before failure, and those sessions do not count as a base for progression. '
              'Nothing changes unless you accept.',
              style: AppType.bodyS.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(key: const ValueKey('deload-dismiss'), onPressed: () => repo.dismissDeload(now), child: const Text('Not now')),
                const SizedBox(width: 8),
                FilledButton(
                  key: const ValueKey('deload-accept'),
                  onPressed: () => repo.startDeload(now),
                  child: const Text('Start a deload week'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}
