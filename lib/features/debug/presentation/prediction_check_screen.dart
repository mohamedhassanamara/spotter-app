import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../cardio/data/cardio_lift_providers.dart';
import '../../cardio/domain/lift_prediction.dart';

/// Debug: the lifting prediction tested on this device's own history. For each of the last 21 days it predicts the day from the
/// history *before* it and compares the predicted leg-day flag with what was actually lifted.
class PredictionCheckScreen extends ConsumerWidget {
  const PredictionCheckScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rotation = ref.watch(routineLegInfoProvider);
    final history = ref.watch(pastLiftsProvider);
    final today = ref.watch(clockProvider)();
    final days = backtest(rotation: rotation, history: history, today: today);
    final correct = days.where((d) => d.legCorrect).length;
    final actualLegs = days.where((d) => d.actualLeg).length;
    final hitLegs = days.where((d) => d.actualLeg && d.predictedLeg).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Leg-day prediction check')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text('Leg day right on $correct of ${days.length} days', key: const ValueKey('prediction-accuracy'), style: AppType.titleL),
        Text('Real leg days predicted: $hitLegs of $actualLegs', key: const ValueKey('prediction-legs'), style: const TextStyle(color: AppColors.textSecondary)),
        const SizedBox(height: 12),
        for (final d in days.reversed)
          ListTile(
            dense: true,
            leading: Icon(d.legCorrect ? Icons.check_circle_rounded : Icons.cancel_rounded, color: d.legCorrect ? AppColors.primary : AppColors.danger),
            title: Text(DateFormat('EEE d MMM').format(d.date)),
            subtitle: Text('Predicted: ${d.predicted?.name ?? 'rest'}${d.predictedLeg ? ' (leg day)' : ''} · Actual: ${d.actual?.name ?? 'rest'}${d.actualLeg ? ' (leg day)' : ''}'),
          ),
      ]),
    );
  }
}
