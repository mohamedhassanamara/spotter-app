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
    // The theme's hero treatment: the tier's own gradient with dark ink (original, and foil on top of it), or a dark card lit by the
    // tier color (neon, engraved) with the theme's light ink. The tier color is the card's in every treatment.
    final treatment = ActiveTheme.pack.hero;
    final onTier = o != null && (treatment == HeroTreatment.gradient || treatment == HeroTreatment.foil);
    final tierColor = o == null ? null : tierColors[o.tier.index];
    final grad = o == null ? null : tierHeroGradient(o.tier.index);
    final ink = onTier ? tierCardInk : t.text;
    final soft = onTier ? tierCardInkSoft : t.textSecondary;
    final nf = NumberFormat.decimalPattern();
    final darkTrack = onTier ? tierCardTrack : t.track;
    final barInk = onTier ? tierCardInk : (tierColor ?? t.mint);
    final Widget row = Row(children: [
        heroTag == null
            ? RankBadge(score: o, size: BadgeSize.medium, width: 92, animate: false)
            : Hero(tag: heroTag!, child: RankBadge(score: o, size: BadgeSize.medium, width: 92, animate: false)),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('OVERALL RANK', style: AppType.label.copyWith(color: soft)),
            const SizedBox(height: 2),
            Text(o?.label ?? 'Unranked', style: AppType.titleL.copyWith(fontSize: 26, color: onTier || tierColor == null ? ink : AppColors.ink(tierColor, on: t.card))),
            const SizedBox(height: 8),
            if (o != null) ...[
              SProgressBar(value: o.divisionProgress, color: barInk, track: darkTrack, height: 8, semanticLabel: 'Progress to ${o.nextLabel ?? 'the next rank'}'),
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
            SProgressBar(value: levelProgress, color: t.mint, track: onTier ? tierCardTrackDeep : t.track, height: 4, semanticLabel: 'Level progress'),
          ]),
        ),
      ]);
    const pad = EdgeInsets.fromLTRB(16, 16, 18, 16);
    if (o == null || treatment == HeroTreatment.gradient) {
      return SCard(
        key: const ValueKey('home-rank-hero'),
        onTap: onTap,
        padding: pad,
        gradient: grad == null ? null : LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [grad.$1, grad.$2]),
        child: row,
      );
    }
    final c = tierColor!;
    final radius = BorderRadius.circular(t.cardRadius);
    final BoxDecoration deco = switch (treatment) {
      HeroTreatment.foil => BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [grad!.$1, grad.$2]),
          border: Border.all(color: tierCardInk.withValues(alpha: 0.25)),
        ),
      HeroTreatment.neon => BoxDecoration(
          borderRadius: radius,
          color: t.card,
          border: Border.all(color: c, width: 1.6),
          boxShadow: [BoxShadow(color: c.withValues(alpha: 0.45), blurRadius: 22, spreadRadius: -4)],
        ),
      _ => BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.track, t.card]),
          border: Border.all(color: c.withValues(alpha: 0.8), width: 2),
        ),
    };
    return Pressable(
      key: const ValueKey('home-rank-hero'),
      onTap: onTap,
      child: DecoratedBox(
        decoration: deco,
        child: Stack(children: [
          if (treatment == HeroTreatment.foil) Positioned.fill(child: ClipRRect(borderRadius: radius, child: const CustomPaint(painter: _FoilPainter()))),
          if (treatment == HeroTreatment.engraved) Positioned.fill(child: ClipRRect(borderRadius: radius, child: CustomPaint(painter: _BrushedPainter(c)))),
          Padding(padding: pad, child: Material(type: MaterialType.transparency, child: row)),
        ]),
      ),
    );
  }
}

/// Foil: two soft diagonal bands of light across the tier gradient.
class _FoilPainter extends CustomPainter {
  const _FoilPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final band = Paint()..color = tierCardShine;
    for (final (x, w) in [(0.18, 0.10), (0.34, 0.04), (0.72, 0.07)]) {
      final path = Path()
        ..moveTo(size.width * x, 0)
        ..lineTo(size.width * (x + w), 0)
        ..lineTo(size.width * (x + w) - size.height * 0.6, size.height)
        ..lineTo(size.width * x - size.height * 0.6, size.height)
        ..close();
      canvas.drawPath(path, band);
    }
  }

  @override
  bool shouldRepaint(_FoilPainter old) => false;
}

/// Engraved metal: fine horizontal brush lines and a tier-colored bevel along the top.
class _BrushedPainter extends CustomPainter {
  _BrushedPainter(this.tier);
  final Color tier;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = AppColors.cardLight
      ..strokeWidth = 1;
    for (var y = 3.0; y < size.height; y += 3) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, 3), Paint()..color = tier.withValues(alpha: 0.55));
  }

  @override
  bool shouldRepaint(_BrushedPainter old) => old.tier != tier;
}

/// The frame of Home's rank hero, in the theme's hero treatment: the tier-tinted card with its glow (original), the same with foil
/// bands, a dark card lit by a neon tier edge, or engraved metal with a tier bevel. [tierColor] null: unranked, a plain card.
class RankHeroFrame extends StatelessWidget {
  const RankHeroFrame({super.key, required this.tierColor, required this.child, this.onTap});
  final Color? tierColor;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = tierColor;
    final treatment = ActiveTheme.pack.hero;
    if (c == null || treatment == HeroTreatment.gradient) {
      return SCard(key: const ValueKey('rank-hero-frame'), onTap: onTap, accent: c, glow: c != null, child: child);
    }
    final t = context.tokens;
    final radius = BorderRadius.circular(t.cardRadius);
    final BoxDecoration deco = switch (treatment) {
      HeroTreatment.foil => cardDecoration(fill: t.card, accent: c, glow: true),
      HeroTreatment.neon => BoxDecoration(
          borderRadius: radius,
          color: t.card,
          border: Border.all(color: c, width: 1.6),
          boxShadow: [BoxShadow(color: c.withValues(alpha: 0.4), blurRadius: 22, spreadRadius: -4)],
        ),
      _ => BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.track, t.card]),
          border: Border.all(color: c.withValues(alpha: 0.8), width: 2),
        ),
    };
    return Pressable(
      key: const ValueKey('rank-hero-frame'),
      onTap: onTap,
      child: DecoratedBox(
        decoration: deco,
        child: Stack(children: [
          if (treatment == HeroTreatment.foil) Positioned.fill(child: ClipRRect(borderRadius: radius, child: CustomPaint(painter: _TintedFoilPainter(c)))),
          if (treatment == HeroTreatment.engraved) Positioned.fill(child: ClipRRect(borderRadius: radius, child: CustomPaint(painter: _BrushedPainter(c)))),
          Padding(padding: t.cardPadding, child: Material(type: MaterialType.transparency, child: child)),
        ]),
      ),
    );
  }
}

/// Foil on a dark card: diagonal bands of the tier color.
class _TintedFoilPainter extends CustomPainter {
  _TintedFoilPainter(this.tier);
  final Color tier;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (x, w, a) in [(0.10, 0.12, 0.10), (0.28, 0.04, 0.14), (0.66, 0.08, 0.08)]) {
      final path = Path()
        ..moveTo(size.width * x, 0)
        ..lineTo(size.width * (x + w), 0)
        ..lineTo(size.width * (x + w) - size.height * 0.5, size.height)
        ..lineTo(size.width * x - size.height * 0.5, size.height)
        ..close();
      canvas.drawPath(path, Paint()..color = tier.withValues(alpha: a));
    }
  }

  @override
  bool shouldRepaint(_TintedFoilPainter old) => old.tier != tier;
}
