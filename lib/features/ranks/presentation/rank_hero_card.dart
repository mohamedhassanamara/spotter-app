import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/ui.dart';
import '../domain/ranks.dart';
import 'rank_badge.dart';

/// The rank hero: a card filled with the current tier's own gradient (light enough for dark text), the badge on the left; rank name,
/// RR bar and level / XP on the right. Gold when Gold, and so on; a plain card while unranked.
class RankHeroCard extends StatelessWidget {
  const RankHeroCard({super.key, required this.overall, required this.level, required this.levelProgress, required this.xpInto, required this.xpForNext, this.onTap, this.heroTag});
  final RankScore? overall;
  final int level;
  final double levelProgress;
  final int xpInto, xpForNext;
  final VoidCallback? onTap;

  /// Hero tag of the badge, for the flight into a rank detail page (null: no hero; tags must be unique per route).
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final o = overall;
    final t = context.tokens;
    final grad = o == null ? null : tierHeroGradient(o.tier.index);
    final ink = o == null ? t.text : tierCardInk;
    final soft = o == null ? t.textSecondary : tierCardInkSoft;
    final nf = NumberFormat.decimalPattern();
    final darkTrack = o == null ? t.track : const Color(0x730E0F12);
    return SCard(
      key: const ValueKey('home-rank-hero'),
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 16, 18, 16),
      gradient: grad == null ? null : LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [grad.$1, grad.$2]),
      child: Row(children: [
        heroTag == null
            ? RankBadge(score: o, size: BadgeSize.medium, width: 92, animate: false)
            : Hero(tag: heroTag!, child: RankBadge(score: o, size: BadgeSize.medium, width: 92, animate: false)),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('OVERALL RANK', style: AppType.label.copyWith(color: soft)),
            const SizedBox(height: 2),
            Text(o?.label ?? 'Unranked', style: AppType.titleL.copyWith(fontSize: 26, color: ink)),
            const SizedBox(height: 8),
            if (o != null) ...[
              SProgressBar(value: o.divisionProgress, color: tierCardInk, track: darkTrack, height: 8, semanticLabel: 'Progress to ${o.nextLabel ?? 'the next rank'}'),
              const SizedBox(height: 6),
              Row(children: [
                CountUpText(o.rr, suffix: ' / 100 RR', style: AppType.bodyS.copyWith(color: ink, fontWeight: FontWeight.w700)),
                const Spacer(),
                if (o.nextLabel != null) Text('Next: ${o.nextLabel}', style: AppType.caption.copyWith(color: soft)),
              ]),
            ] else
              Text('Log a ranked lift to place on the ladder.', style: AppType.bodyS.copyWith(color: soft)),
            const SizedBox(height: 10),
            Row(children: [
              Text('Level $level', style: AppType.bodyS.copyWith(color: ink, fontWeight: FontWeight.w700)),
              const Spacer(),
              Text('${nf.format(xpInto)} / ${nf.format(xpForNext)} XP', style: AppType.caption.copyWith(color: soft, fontFeatures: AppType.tabular)),
            ]),
            const SizedBox(height: 4),
            SProgressBar(value: levelProgress, color: t.mint, track: darkTrack == t.track ? t.track : const Color(0xE60E0F12), height: 4, semanticLabel: 'Level progress'),
          ]),
        ),
      ]),
    );
  }
}
