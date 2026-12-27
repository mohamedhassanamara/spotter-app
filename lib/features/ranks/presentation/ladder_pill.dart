import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// The small "See the ladder" on every rank card.
class LadderPill extends StatelessWidget {
  const LadderPill({super.key, this.label = 'See the ladder'});
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(12, 7, 8, 7),
        decoration: BoxDecoration(color: AppColors.textPrimary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(Radii.pill)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(label, style: AppType.caption.copyWith(fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(width: 2),
          Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textPrimary),
        ]),
      );
}
