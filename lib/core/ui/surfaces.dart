import 'package:flutter/material.dart';

import '../motion.dart';
import 'smooth.dart';

import '../theme/app_theme.dart';
import 'pressable.dart';

/// The look of a card surface, from the active theme's card style ([CardStyle]): in the original look the fill catches a little light
/// along the top (a barely-there vertical gradient) and a hairline defines its edge, so cards sit *on* the page instead of being
/// painted into it. Premium themes swap the surface (flat, glass, a diagonal sheen), the corners, the edge and the shadow.
/// With an [accent] the edge takes that color and, with [glow], the accent washes in softly from the top-left corner (a rank's
/// tier color, the gold of a record). [radius] at its default ([Radii.card]) follows the theme's corner radius.
BoxDecoration cardDecoration({required Color fill, double radius = Radii.card, Color? accent, bool glow = false, BorderRadius? borderRadius}) {
  final style = ActiveTheme.pack.card;
  final r = radius == Radii.card ? style.radius : radius;
  final top = Color.alphaBlend(AppColors.cardLight, fill);
  final (Color edge, double width) = accent != null
      ? (accent.withValues(alpha: glow ? 0.34 : 0.22), 1.0)
      : switch (style.border) {
          CardBorder.hairline => (AppColors.cardEdge, 0.5),
          CardBorder.none => (AppColors.cardEdge.withValues(alpha: 0), 0.0),
          CardBorder.accent => (AppColors.cardEdge, 1.0),
          CardBorder.bold => (AppColors.outlineBright, 1.5),
        };
  final Gradient gradient = accent != null && glow
      ? RadialGradient(center: const Alignment(-0.9, -1.1), radius: 1.5, colors: [Color.alphaBlend(accent.withValues(alpha: 0.16), top), fill], stops: const [0, 0.75])
      : switch (style.surface) {
          CardSurface.lit => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top, fill]),
          CardSurface.flat => LinearGradient(colors: [fill, fill]),
          CardSurface.glass => LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color.alphaBlend(AppColors.cardLight, top), fill.withValues(alpha: 0.86)],
            ),
          CardSurface.sheen => LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color.alphaBlend(AppColors.cardLight, top), fill, Color.alphaBlend(AppColors.cardLight, fill)],
              stops: const [0, 0.55, 1],
            ),
        };
  return BoxDecoration(
    borderRadius: borderRadius ?? BorderRadius.circular(r),
    border: Border.all(color: edge, width: width == 0 ? 0.5 : width),
    gradient: gradient,
    boxShadow: switch (style.shadow) {
      CardShadow.none => null,
      CardShadow.soft => [BoxShadow(color: AppColors.shadow, blurRadius: 18, offset: const Offset(0, 6))],
      CardShadow.glow => [BoxShadow(color: AppColors.primary.withValues(alpha: 0.10), blurRadius: 18, spreadRadius: -2)],
    },
  );
}

/// The card: 20 pt corners, generous padding, a soft top light and a hairline edge (see [cardDecoration]), no shadow.
/// Tappable cards press down a little.
class SCard extends StatelessWidget {
  const SCard({super.key, required this.child, this.onTap, this.padding, this.color, this.gradient, this.radius = Radii.card, this.haptic = false, this.semanticLabel, this.accent, this.glow = false});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;
  final Color? color;
  final Gradient? gradient;
  final double radius;
  final bool haptic;
  final String? semanticLabel;

  /// Tints the card's edge (a tier, a state); with [glow] it also washes in from the top-left corner.
  final Color? accent;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final r = radius == Radii.card ? t.cardRadius : radius;
    final shape = BorderRadius.circular(r);
    // A transparent Material inside the decoration: ListTiles and ink inside the card need a Material ancestor.
    // (A new accent, "equipped", washes in.)
    final Widget card = AnimatedDecoration(
      duration: motion(context, Motion.quick),
      decoration: gradient == null ? cardDecoration(fill: color ?? t.card, radius: r, accent: accent, glow: glow) : BoxDecoration(gradient: gradient, borderRadius: shape),
      child: Material(type: MaterialType.transparency, borderRadius: shape, child: Padding(padding: padding ?? t.cardPadding, child: child)),
    );
    return Pressable(onTap: onTap, haptic: haptic, semanticLabel: semanticLabel, child: card);
  }
}

/// A round, tinted chip holding an icon: the top-right corner of stat cards, the lead of rows (a heart in a mint chip, a flame in an orange one).
class IconChip extends StatelessWidget {
  const IconChip({super.key, required this.icon, this._color, this.size = 36, this.iconSize});
  final IconData icon;
  final Color? _color;
  Color get color => _color ?? AppColors.primary;
  final double size;
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.18), shape: BoxShape.circle),
        child: Icon(icon, size: iconSize ?? size * 0.5, color: color),
      ),
    );
  }
}

/// A quiet label next to a thing.
class SLabel extends StatelessWidget {
  const SLabel(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: AppType.label.copyWith(color: color ?? context.tokens.textSecondary));
}

/// A section title between cards, with an optional trailing widget.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing, this.padding = const EdgeInsets.fromLTRB(4, 12, 4, 0)});
  final String text;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(children: [
        Expanded(child: Text(text, style: AppType.titleL.copyWith(fontSize: 22), semanticsLabel: text)),
        ?trailing,
      ]),
    );
  }
}

/// Stat card: a big tabular number, a label, small detail text and a round tinted icon chip in the top-right corner.
class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.value,
    required this.label,
    this.detail,
    this.chipIcon,
    this._chipColor,
    this.onTap,
    this.footer,
  });

  /// Usually a [CountUpText] (or any widget in the number style).
  final Widget value;
  final String label;
  final Widget? detail;
  final IconData? chipIcon;
  final Color? _chipColor;
  Color get chipColor => _chipColor ?? AppColors.primary;
  final VoidCallback? onTap;

  /// Extra content under the detail (the streak's week dots).
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: DefaultTextStyle(style: AppType.displayXL.copyWith(color: t.text), child: value)),
              if (chipIcon != null) IconChip(icon: chipIcon!, color: chipColor, size: 38),
            ],
          ),
          const SizedBox(height: 2),
          Text(label, style: AppType.title.copyWith(fontSize: 16, color: t.text)),
          if (detail != null) ...[
            const SizedBox(height: 4),
            DefaultTextStyle(style: AppType.caption.copyWith(color: t.textSecondary), child: detail!),
          ],
          if (footer != null) ...[const SizedBox(height: 10), footer!],
        ],
      ),
    );
  }
}

/// A card of rows with hairline separators ([ListRow]s).
class ListCard extends StatelessWidget {
  const ListCard({super.key, required this.children, this.padding = EdgeInsets.zero});
  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final line = Divider(height: 0.5, thickness: 0.5, indent: 60, endIndent: 0, color: t.hairline);
    return DecoratedBox(
      decoration: cardDecoration(fill: t.card, radius: t.cardRadius),
      child: Padding(
        padding: padding,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(t.cardRadius),
          // A row that is added, removed or filtered opens and closes in place. (Not in a very long list: it would cost more than it shows.)
          child: children.length > 60
              ? Column(children: [
                  for (var i = 0; i < children.length; i++) ...[
                    if (i > 0) line,
                    children[i],
                  ],
                ])
              : SmoothColumn(children: [
                  for (var i = 0; i < children.length; i++)
                    Column(key: ValueKey(children[i].key ?? i), children: [
                      if (i > 0) line,
                      children[i],
                    ]),
                ]),
        ),
      ),
    );
  }
}

/// One row of a [ListCard]: a leading icon, a title and grey subtitle, a trailing widget or chevron.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    this.icon,
    this.leading,
    this.iconColor,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.chevron = true,
    this.maxSubtitleLines = 1,
  });

  final IconData? icon;
  final Widget? leading;
  final Color? iconColor;
  final Widget title;
  final Widget? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool chevron;
  final int maxSubtitleLines;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final lead = leading ?? (icon == null ? null : Icon(icon, size: 26, color: iconColor ?? t.textSecondary));
    return Pressable(
      onTap: onTap,
      scale: 0.98,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(children: [
            if (lead != null) ...[SizedBox(width: 30, child: Center(child: lead)), const SizedBox(width: 14)],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                DefaultTextStyle(style: AppType.title.copyWith(color: t.text), child: title),
                if (subtitle != null)
                  DefaultTextStyle(
                    style: AppType.caption.copyWith(color: t.textSecondary, fontSize: 13),
                    maxLines: maxSubtitleLines,
                    overflow: TextOverflow.ellipsis,
                    child: Padding(padding: const EdgeInsets.only(top: 2), child: subtitle!),
                  ),
              ]),
            ),
            ?trailing,
            if (chevron && onTap != null) ...[const SizedBox(width: 8), Icon(Icons.chevron_right_rounded, size: 22, color: t.textTertiary)],
          ]),
        ),
      ),
    );
  }
}

/// Rows on the page itself, a hairline between them, no box around them: the app's plain list.
class Rows extends StatelessWidget {
  const Rows({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final line = Divider(height: 0.5, thickness: 0.5, color: context.tokens.hairline);
    Widget at(int i) => Column(key: ValueKey(children[i].key ?? i), crossAxisAlignment: CrossAxisAlignment.stretch, children: [if (i > 0) line, children[i]]);
    final rows = [for (var i = 0; i < children.length; i++) at(i)];
    // A row that is added, removed or filtered opens and closes in place. (Not in a very long list: it would cost more than it shows.)
    return rows.length > 60 ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows) : SmoothColumn(children: rows);
  }
}

/// One line of [Rows]: what it is, a few words about it, and a value or a chevron at the end.
class PlainRow extends StatelessWidget {
  const PlainRow({super.key, this.leading, this.leadingWidth = 56, required this.title, this.detail, this.below, this.trailing, this.onTap, this.chevron});
  final Widget? leading;
  final double leadingWidth;
  final String title;
  final String? detail;
  final Widget? below, trailing;
  final VoidCallback? onTap;

  /// Null: shown when the row opens something and has nothing else at its end.
  final bool? chevron;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(children: [
          if (leading != null) SizedBox(width: leadingWidth, child: Align(alignment: Alignment.centerLeft, child: leading)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.title.copyWith(color: t.text)),
              if (detail != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(detail!, style: AppType.bodyS.copyWith(color: t.textSecondary))),
              ?below,
            ]),
          ),
          if (trailing != null) Padding(padding: const EdgeInsets.only(left: 12), child: trailing),
          if (chevron ?? (onTap != null && trailing == null)) Padding(padding: const EdgeInsets.only(left: 6), child: Icon(Icons.chevron_right_rounded, size: 22, color: t.textTertiary)),
        ]),
      ),
    );
    return onTap == null ? row : Pressable(onTap: onTap, scale: 0.985, child: row);
  }
}
