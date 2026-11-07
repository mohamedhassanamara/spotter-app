import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../cardio/domain/engine_rank.dart';
import '../../cardio/presentation/engine_orb.dart';

/// Debug: every form of the Engine orb side by side, and every level of one tier.
class EngineGalleryScreen extends StatelessWidget {
  const EngineGalleryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // The percentile in the middle of each tier's band, level II.
    EngineRank at(EngineTier t, double f) => engineRankFromPercentile(t.percentileFrom + (t.percentileTo - t.percentileFrom) * f);
    return Scaffold(
      appBar: AppBar(title: const Text('Engine forms')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        GridView.count(
          key: const ValueKey('engine-gallery'),
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 0.92,
          children: [
            for (final t in EngineTier.values)
              Column(children: [
                EngineOrb(key: ValueKey('orb-${t.name}'), rank: at(t, 0.5), size: 160),
                Text(at(t, 0.5).progressLabel, style: AppType.bodyS),
                Text(t == EngineTier.supernova ? '97+' : '${t.percentileFrom.round()}–${t.percentileTo.round()}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              ]),
          ],
        ),
        const SizedBox(height: 8),
        const Text('Levels I / II / III of Blaze: 1 / 2 / 3 orbit rings', style: TextStyle(color: AppColors.textSecondary)),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          for (final f in [0.1, 0.5, 0.9]) Column(children: [EngineOrb(rank: at(EngineTier.blaze, f), size: 110), Text(at(EngineTier.blaze, f).progressLabel, style: const TextStyle(fontSize: 11))]),
        ]),
      ]),
    );
  }
}
