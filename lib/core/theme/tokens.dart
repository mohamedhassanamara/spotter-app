import 'package:flutter/material.dart';

import 'app_theme.dart';

/// The design tokens of the app in one theme extension: colors, type scale, spacing, radii, shadows and motion.
/// `context.tokens` reads them; the static [AppColors] / [AppType] / [Radii] / [Space] / [Motion] hold the same values for code
/// that has no context. Style: docs/redesign (flat, calm iOS; "Mint Dark").
@immutable
class SpotterTokens extends ThemeExtension<SpotterTokens> {
  const SpotterTokens({
    required this.background,
    required this.card,
    required this.raised,
    required this.track,
    required this.hairline,
    required this.mint,
    required this.onMint,
    required this.text,
    required this.textSecondary,
    required this.textTertiary,
    required this.streak,
    required this.danger,
    required this.screenMargin,
    required this.gap,
    required this.cardPadding,
    required this.cardRadius,
    required this.chipRadius,
    required this.tabBarShadow,
    required this.cardShadow,
  });

  // Colors.
  final Color background, card, raised, track, hairline;
  final Color mint, onMint;
  final Color text, textSecondary, textTertiary;
  final Color streak, danger;

  // Spacing and radii.
  final double screenMargin, gap, cardRadius, chipRadius;
  final EdgeInsets cardPadding;

  // Shadows.
  final List<BoxShadow> tabBarShadow, cardShadow;

  /// The type scale (one for the whole app).
  TextStyle get largeTitle => AppType.largeTitle;
  TextStyle get titleL => AppType.titleL;
  TextStyle get title => AppType.title;
  TextStyle get body => AppType.body;
  TextStyle get bodyS => AppType.bodyS;
  TextStyle get caption => AppType.caption;
  TextStyle get label => AppType.label.copyWith(color: textSecondary);
  TextStyle get bigNumber => AppType.displayXL;
  TextStyle get number => AppType.number;

  /// The motion tokens (durations, curves, springs).
  Duration get fast => Motion.fast;
  Duration get medium => Motion.medium;
  Duration get slow => Motion.slow;

  static const mintDark = SpotterTokens(
    background: AppColors.background,
    card: AppColors.surface,
    raised: AppColors.surfaceHigh,
    track: AppColors.surfaceTop,
    hairline: AppColors.outline,
    mint: AppColors.primary,
    onMint: AppColors.onPrimary,
    text: AppColors.textPrimary,
    textSecondary: AppColors.textSecondary,
    textTertiary: AppColors.textTertiary,
    streak: AppColors.streak,
    danger: AppColors.danger,
    screenMargin: 16,
    gap: 12,
    cardPadding: EdgeInsets.all(18),
    cardRadius: 20,
    chipRadius: 12,
    tabBarShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 8))],
    cardShadow: [],
  );

  @override
  SpotterTokens copyWith({Color? mint}) => SpotterTokens(
        background: background,
        card: card,
        raised: raised,
        track: track,
        hairline: hairline,
        mint: mint ?? this.mint,
        onMint: onMint,
        text: text,
        textSecondary: textSecondary,
        textTertiary: textTertiary,
        streak: streak,
        danger: danger,
        screenMargin: screenMargin,
        gap: gap,
        cardPadding: cardPadding,
        cardRadius: cardRadius,
        chipRadius: chipRadius,
        tabBarShadow: tabBarShadow,
        cardShadow: cardShadow,
      );

  /// One theme only (dark): nothing to interpolate.
  @override
  SpotterTokens lerp(ThemeExtension<SpotterTokens>? other, double t) => this;
}

extension SpotterTokensX on BuildContext {
  SpotterTokens get tokens => Theme.of(this).extension<SpotterTokens>() ?? SpotterTokens.mintDark;
}

/// The rank hero card's fill for a tier: the tier's own two-color gradient, with the deep end pulled toward the light end so that
/// dark text ([AppColors.onPrimary]) has ≥ 4.5:1 contrast on every tier (test/widget/tier_palette_test.dart).
(Color, Color) tierHeroGradient(int tierIndex) {
  final (light, deep) = tierGradients[tierIndex];
  return (light, Color.lerp(light, deep, 0.3)!);
}

/// Dark text on a tier card: primary and secondary ink.
const Color tierCardInk = AppColors.onPrimary;
const Color tierCardInkSoft = Color(0xE60E0F12);

/// Dark translucent tracks of bars on a tier card.
const Color tierCardTrack = Color(0x730E0F12);
const Color tierCardTrackDeep = Color(0xE60E0F12);
