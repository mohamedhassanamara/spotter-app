import 'package:flutter/material.dart';

import '../domain/engine_rank.dart';

/// Colour of each Engine tier (the full animated orb is painted in Phase 6; this is its stand-in).
Color engineColor(EngineTier t) => switch (t) {
      EngineTier.spark => const Color(0xFFFFE9A8),
      EngineTier.ember => const Color(0xFFFF6B3D),
      EngineTier.flame => const Color(0xFFFF9A2E),
      EngineTier.blaze => const Color(0xFFFFC53D),
      EngineTier.inferno => const Color(0xFFD42A2A),
      EngineTier.nova => const Color(0xFF9FD8FF),
      EngineTier.supernova => const Color(0xFFD2B8FF),
    };

class EngineOrbPlaceholder extends StatelessWidget {
  const EngineOrbPlaceholder({super.key, required this.rank, this.size = 72});
  final EngineRank rank;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = engineColor(rank.tier);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(alignment: Alignment.center, children: [
        for (var i = 0; i < (rank.level ?? 0); i++)
          Container(width: size - i * 8, height: size - i * 8, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: c.withValues(alpha: 0.35)))),
        Container(
          width: size * 0.5,
          height: size * 0.5,
          decoration: BoxDecoration(shape: BoxShape.circle, color: c, boxShadow: [BoxShadow(color: c.withValues(alpha: 0.7), blurRadius: size * 0.3)]),
        ),
      ]),
    );
  }
}
