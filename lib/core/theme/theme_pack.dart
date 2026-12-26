import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart' show Brightness;

/// A theme of the app: a palette of color tokens plus the component style flags that give a premium pack its look (cards, the tab bar,
/// the rank hero, progress bars, celebrations, Spotter's outfit). Themes are data: one JSON file each in assets/themes/
/// (docs/store/THEMES.md). Every screen reads the active pack through the tokens ([AppColors], `context.tokens`) and the shared
/// components (SCard, ListCard, FloatingTabBar, SProgressBar, RankHeroCard, Burst); no screen styles itself per theme.
@immutable
class ThemePack {
  const ThemePack({
    required this.id,
    required this.name,
    this.tagline = '',
    this.tier = ThemeTier.simple,
    this.brightness = Brightness.dark,
    required this.colors,
    this.card = const CardStyle(),
    this.nav = const NavStyle(),
    this.hero = HeroTreatment.gradient,
    this.bar = BarStyle.rounded,
    this.celebration = const CelebrationStyle(),
    this.spotterOutfit,
    this.gradient,
    this.effect = MythicEffect.none,
  });

  final String id, name, tagline;
  final ThemeTier tier;
  final Brightness brightness;
  final ThemeColors colors;
  final CardStyle card;
  final NavStyle nav;
  final HeroTreatment hero;
  final BarStyle bar;
  final CelebrationStyle celebration;

  /// The Spotter top that comes with the pack (a cosmetic id), worn while the theme is equipped. Null: Spotter's own colors.
  final String? spotterOutfit;

  /// A legendary theme's colors move along a gradient of stops as something changes (the workout, the hour, the streak).
  final DynamicTheme? gradient;

  /// A mythic theme's living effect, drawn over the whole app (docs/store/THEMES.md).
  final MythicEffect effect;

  bool get isLight => brightness == Brightness.light;
  bool get premium => tier == ThemeTier.premium;
  bool get legendary => tier == ThemeTier.legendary || tier == ThemeTier.mythic;
  bool get mythic => tier == ThemeTier.mythic;

  /// This pack with its colors at point [t] (0..1) of its gradient; the pack itself when it is not dynamic.
  ThemePack at(double t) {
    final d = gradient;
    if (d == null || d.stops.isEmpty) return this;
    return ThemePack(
      id: id,
      name: name,
      tagline: tagline,
      tier: tier,
      brightness: brightness,
      colors: colors.withOverrides(d.colorsAt(t)),
      card: card,
      nav: nav,
      hero: hero,
      bar: bar,
      celebration: celebration,
      spotterOutfit: spotterOutfit,
      gradient: d,
      effect: effect,
    );
  }

  /// Reads a theme file. Colors missing from it fall back to [fallback] (Mint Dark), so a palette swap only lists what changes.
  factory ThemePack.fromJson(Map<String, dynamic> j, {ThemeColors fallback = ThemeColors.mintDark}) {
    final c = (j['colors'] as Map<String, dynamic>?) ?? const {};
    final style = (j['style'] as Map<String, dynamic>?) ?? const {};
    return ThemePack(
      id: j['id'] as String,
      name: j['name'] as String,
      tagline: (j['tagline'] as String?) ?? '',
      tier: ThemeTier.values.byName((j['tier'] as String?) ?? 'simple'),
      brightness: j['brightness'] == 'light' ? Brightness.light : Brightness.dark,
      colors: ThemeColors.fromJson(c, fallback),
      card: CardStyle.fromJson((style['card'] as Map<String, dynamic>?) ?? const {}),
      nav: NavStyle.fromJson((style['nav'] as Map<String, dynamic>?) ?? const {}),
      hero: HeroTreatment.values.byName((style['hero'] as String?) ?? 'gradient'),
      bar: BarStyle.values.byName((style['bar'] as String?) ?? 'rounded'),
      celebration: CelebrationStyle.fromJson((style['celebration'] as Map<String, dynamic>?) ?? const {}),
      spotterOutfit: style['spotterOutfit'] as String?,
      gradient: j['gradient'] == null ? null : DynamicTheme.fromJson(j['gradient'] as Map<String, dynamic>),
      effect: MythicEffect.values.byName((style['effect'] as String?) ?? 'none'),
    );
  }

  static ThemePack parse(String raw) => ThemePack.fromJson(jsonDecode(raw) as Map<String, dynamic>);

  /// The default look (docs/beta/DIRECTION.md): warm iron, chalk for what you read and press, heat for the work you did.
  static const iron = ThemePack(
    id: 'iron',
    name: 'Iron',
    tagline: 'Cold until you train. The original of this Spotter.',
    colors: ThemeColors.iron,
    card: CardStyle(surface: CardSurface.flat, radius: 22, border: CardBorder.none),
  );

  /// The look of the first Spotter; what a theme file leaves out comes from here.
  static const mintDark = ThemePack(id: 'mint_dark', name: 'Mint Dark', tagline: 'The original.', colors: ThemeColors.mintDark);
}

enum ThemeTier { simple, premium, legendary, mythic }

/// A mythic theme's living effect.
enum MythicEffect {
  none(''),
  eclipse('A corona of light circles the edge of the screen, a diamond-ring flare runs along it, and embers rise through the app.'),
  celestial('A starfield twinkles over the app, shooting stars cross it, and gold light pours down from above.');

  const MythicEffect(this.blurb);
  final String blurb;
}

/// What moves a legendary theme along its gradient.
enum DynamicDrive {
  /// Working sets done out of the workout's planned sets (the start of the gradient outside a workout).
  workout('Shifts with every set of your workout'),

  /// The hour of the day (midnight → midnight).
  timeOfDay('Follows the sun through the day'),

  /// The day streak: hotter the longer it runs (full heat at 60 days).
  streak('Heats up as your streak grows');

  const DynamicDrive(this.blurb);
  final String blurb;
}

/// A legendary theme's gradient: color stops (each overriding some tokens) spread evenly over 0..1. Between two stops every token
/// they set is blended; [loop] blends the last stop back into the first (the time of day).
@immutable
class DynamicTheme {
  const DynamicTheme({required this.drive, required this.stops, this.loop = false});
  final DynamicDrive drive;
  final List<Map<String, Color>> stops;
  final bool loop;

  factory DynamicTheme.fromJson(Map<String, dynamic> j) => DynamicTheme(
        drive: DynamicDrive.values.byName(j['drive'] as String),
        loop: (j['loop'] as bool?) ?? false,
        stops: [
          for (final st in (j['stops'] as List<dynamic>))
            {for (final e in (st as Map<String, dynamic>).entries) e.key: parseHexColor(e.value as String)},
        ],
      );

  /// The token overrides at [t].
  Map<String, Color> colorsAt(double t) {
    if (stops.length == 1) return stops.first;
    final n = loop ? stops.length : stops.length - 1;
    final x = (loop ? (t % 1 + 1) % 1 : t.clamp(0.0, 1.0)) * n;
    final i = x.floor().clamp(0, n - 1);
    final f = x - i;
    final a = stops[i], b = stops[(i + 1) % stops.length];
    return {
      for (final k in {...a.keys, ...b.keys})
        k: Color.lerp(a[k] ?? b[k], b[k] ?? a[k], f)!,
    };
  }

  /// The main colors of each stop (store swatches draw the gradient).
  List<Color> get primaries => [for (final s in stops) if (s['primary'] != null) s['primary']!];
}

/// Every color token a theme sets. Names match [AppColors].
@immutable
class ThemeColors {
  const ThemeColors({
    required this.background,
    required this.surface,
    required this.surfaceHigh,
    required this.surfaceTop,
    required this.outline,
    required this.outlineBright,
    required this.cardLight,
    required this.cardEdge,
    required this.pressHighlight,
    required this.primary,
    required this.onPrimary,
    required this.warning,
    required this.danger,
    required this.streak,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.xp,
    required this.hold,
    required this.green,
    required this.yellow,
    required this.red,
    required this.volumeUnder,
    required this.volumeLow,
    required this.bodyStructure,
    required this.unranked,
    required this.bodyBase,
    required this.shadow,
    this.action,
    this.onAction,
  });

  final Color background, surface, surfaceHigh, surfaceTop, outline, outlineBright, cardLight, cardEdge, pressHighlight;
  final Color primary, onPrimary, warning, danger, streak, textPrimary, textSecondary, textTertiary, xp, hold, green, yellow, red;
  final Color volumeUnder, volumeLow, bodyStructure, unranked, bodyBase, shadow;

  /// What is pressed (buttons, links, the active tab), when it is not the [primary] color.
  final Color? action, onAction;

  static const iron = ThemeColors(
    background: Color(0xFF0C0B0A),
    surface: Color(0xFF161412),
    surfaceHigh: Color(0xFF211E1B),
    surfaceTop: Color(0xFF2E2A26),
    outline: Color(0xFF26221F),
    outlineBright: Color(0xFF403A34),
    cardLight: Color(0x00F4EFE6),
    cardEdge: Color(0x00F4EFE6),
    pressHighlight: Color(0x12F4EFE6),
    primary: Color(0xFFFF6A2B),
    onPrimary: Color(0xFF140A05),
    action: Color(0xFFF4EFE6),
    onAction: Color(0xFF14110E),
    warning: Color(0xFFF2B84B),
    danger: Color(0xFFFF5B52),
    streak: Color(0xFFFF6A2B),
    textPrimary: Color(0xFFF4EFE6),
    textSecondary: Color(0xFFA8A096),
    textTertiary: Color(0xFF928A80),
    xp: Color(0xFFF0A878),
    hold: Color(0xFF8FC7C0),
    green: Color(0xFF8CCB8E),
    yellow: Color(0xFFF2B84B),
    red: Color(0xFFFF5B52),
    volumeUnder: Color(0xFF66717F),
    volumeLow: Color(0xFF93A3B5),
    bodyStructure: Color(0xFF2A2622),
    unranked: Color(0xFF4A453F),
    bodyBase: Color(0xFF211E1B),
    shadow: Color(0x80000000),
  );

  static const mintDark = ThemeColors(
    background: Color(0xFF0E0F12),
    surface: Color(0xFF17191E),
    surfaceHigh: Color(0xFF1E2026),
    surfaceTop: Color(0xFF2A2D35),
    outline: Color(0xFF262930),
    outlineBright: Color(0xFF363A44),
    cardLight: Color(0x0AFFFFFF),
    cardEdge: Color(0x0FFFFFFF),
    pressHighlight: Color(0x12FFFFFF),
    primary: Color(0xFF7EF29A),
    onPrimary: Color(0xFF0E0F12),
    warning: Color(0xFFFFC145),
    danger: Color(0xFFFF5D6C),
    streak: Color(0xFFFF8A3D),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFF9AA0A6),
    textTertiary: Color(0xFF8A9097),
    xp: Color(0xFFB98CFF),
    hold: Color(0xFF4FD8C4),
    green: Color(0xFF3DDC84),
    yellow: Color(0xFFFFC145),
    red: Color(0xFFFF5D6C),
    volumeUnder: Color(0xFF7A6BDC),
    volumeLow: Color(0xFFB7A8FF),
    bodyStructure: Color(0xFF232A3A),
    unranked: Color(0xFF3A4255),
    bodyBase: Color(0xFF1C2230),
    shadow: Color(0x66000000),
  );

  /// The tokens by name, for the contrast checks and the theme report.
  Map<String, Color> get byName => {
        'background': background, 'surface': surface, 'surfaceHigh': surfaceHigh, 'surfaceTop': surfaceTop, 'outline': outline,
        'outlineBright': outlineBright, 'cardLight': cardLight, 'cardEdge': cardEdge, 'pressHighlight': pressHighlight, 'primary': primary,
        'onPrimary': onPrimary, 'warning': warning, 'danger': danger, 'streak': streak, 'textPrimary': textPrimary,
        'textSecondary': textSecondary, 'textTertiary': textTertiary, 'xp': xp, 'hold': hold, 'green': green, 'yellow': yellow, 'red': red,
        'volumeUnder': volumeUnder, 'volumeLow': volumeLow, 'bodyStructure': bodyStructure, 'unranked': unranked, 'bodyBase': bodyBase,
        'shadow': shadow, 'action': ?action, 'onAction': ?onAction,
      };

  /// These colors with some tokens replaced (names as in [byName]).
  ThemeColors withOverrides(Map<String, Color> o) {
    if (o.isEmpty) return this;
    Color c(String k, Color d) => o[k] ?? d;
    return ThemeColors(
      background: c('background', background),
      surface: c('surface', surface),
      surfaceHigh: c('surfaceHigh', surfaceHigh),
      surfaceTop: c('surfaceTop', surfaceTop),
      outline: c('outline', outline),
      outlineBright: c('outlineBright', outlineBright),
      cardLight: c('cardLight', cardLight),
      cardEdge: c('cardEdge', cardEdge),
      pressHighlight: c('pressHighlight', pressHighlight),
      primary: c('primary', primary),
      onPrimary: c('onPrimary', onPrimary),
      warning: c('warning', warning),
      danger: c('danger', danger),
      streak: c('streak', streak),
      textPrimary: c('textPrimary', textPrimary),
      textSecondary: c('textSecondary', textSecondary),
      textTertiary: c('textTertiary', textTertiary),
      xp: c('xp', xp),
      hold: c('hold', hold),
      green: c('green', green),
      yellow: c('yellow', yellow),
      red: c('red', red),
      volumeUnder: c('volumeUnder', volumeUnder),
      volumeLow: c('volumeLow', volumeLow),
      bodyStructure: c('bodyStructure', bodyStructure),
      unranked: c('unranked', unranked),
      bodyBase: c('bodyBase', bodyBase),
      shadow: c('shadow', shadow),
      action: o['action'] ?? action,
      onAction: o['onAction'] ?? onAction,
    );
  }

  factory ThemeColors.fromJson(Map<String, dynamic> j, ThemeColors f) {
    Color c(String k, Color d) => j[k] == null ? d : parseHexColor(j[k] as String);
    return ThemeColors(
      background: c('background', f.background),
      surface: c('surface', f.surface),
      surfaceHigh: c('surfaceHigh', f.surfaceHigh),
      surfaceTop: c('surfaceTop', f.surfaceTop),
      outline: c('outline', f.outline),
      outlineBright: c('outlineBright', f.outlineBright),
      cardLight: c('cardLight', f.cardLight),
      cardEdge: c('cardEdge', f.cardEdge),
      pressHighlight: c('pressHighlight', f.pressHighlight),
      primary: c('primary', f.primary),
      onPrimary: c('onPrimary', f.onPrimary),
      warning: c('warning', f.warning),
      danger: c('danger', f.danger),
      streak: c('streak', f.streak),
      textPrimary: c('textPrimary', f.textPrimary),
      textSecondary: c('textSecondary', f.textSecondary),
      textTertiary: c('textTertiary', f.textTertiary),
      xp: c('xp', f.xp),
      hold: c('hold', f.hold),
      green: c('green', f.green),
      yellow: c('yellow', f.yellow),
      red: c('red', f.red),
      volumeUnder: c('volumeUnder', f.volumeUnder),
      volumeLow: c('volumeLow', f.volumeLow),
      bodyStructure: c('bodyStructure', f.bodyStructure),
      unranked: c('unranked', f.unranked),
      bodyBase: c('bodyBase', f.bodyBase),
      shadow: c('shadow', f.shadow),
      action: j['action'] == null ? null : parseHexColor(j['action'] as String),
      onAction: j['onAction'] == null ? null : parseHexColor(j['onAction'] as String),
    );
  }
}

/// `#RRGGBB` or `#AARRGGBB`.
Color parseHexColor(String hex) {
  var h = hex.replaceFirst('#', '');
  if (h.length == 6) h = 'FF$h';
  if (h.length != 8) throw FormatException('Bad color "$hex"');
  return Color(int.parse(h, radix: 16));
}

/// How a card's surface is painted.
enum CardSurface {
  /// A barely-there light along the top (the original).
  lit,

  /// One flat fill.
  flat,

  /// Translucent over the page, with a bright edge.
  glass,

  /// A diagonal sheen from the raised color into the card color.
  sheen,
}

/// A card's edge.
enum CardBorder { hairline, none, accent, bold }

/// What casts under a card.
enum CardShadow { none, soft, glow }

@immutable
class CardStyle {
  const CardStyle({this.surface = CardSurface.lit, this.radius = 20, this.border = CardBorder.hairline, this.shadow = CardShadow.none});
  final CardSurface surface;
  final double radius;
  final CardBorder border;
  final CardShadow shadow;

  factory CardStyle.fromJson(Map<String, dynamic> j) => CardStyle(
        surface: CardSurface.values.byName((j['surface'] as String?) ?? 'lit'),
        radius: ((j['radius'] as num?) ?? 20).toDouble(),
        border: CardBorder.values.byName((j['border'] as String?) ?? 'hairline'),
        shadow: CardShadow.values.byName((j['shadow'] as String?) ?? 'none'),
      );
}

/// The tab bar's look: the floating pill (original), frosted glass, a neon outline, a metal pill, or a squared block.
enum NavLook { pill, glass, neon, metal, block }

@immutable
class NavStyle {
  const NavStyle({this.look = NavLook.pill, this.radius = 32});
  final NavLook look;

  /// Corner radius of the bar (the active indicator follows it).
  final double radius;

  factory NavStyle.fromJson(Map<String, dynamic> j) =>
      NavStyle(look: NavLook.values.byName((j['look'] as String?) ?? 'pill'), radius: ((j['radius'] as num?) ?? 32).toDouble());
}

/// The rank hero card: the tier's gradient (original), with a foil shine, as a dark card lit by a neon tier edge, or engraved metal.
enum HeroTreatment { gradient, foil, neon, engraved }

/// Progress bars: rounded (original), glowing, segmented in tens, or square-ended.
enum BarStyle { rounded, glow, segmented, square }

/// The burst played on moments (a set ticked, a record, a purchase): sparks (original), confetti, rising embers, or coins.
enum CelebrationEffect { sparks, confetti, embers, coins }

@immutable
class CelebrationStyle {
  const CelebrationStyle({this.effect = CelebrationEffect.sparks, this.colors = const []});
  final CelebrationEffect effect;

  /// Extra colors the pieces take (empty: the burst's own color).
  final List<Color> colors;

  factory CelebrationStyle.fromJson(Map<String, dynamic> j) => CelebrationStyle(
        effect: CelebrationEffect.values.byName((j['effect'] as String?) ?? 'sparks'),
        colors: [for (final c in (j['colors'] as List<dynamic>?) ?? const []) parseHexColor(c as String)],
      );
}

/// WCAG 2 contrast ratio of two opaque colors.
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// [c] made readable as text on [on] (≥ [min]:1), keeping its hue: darkened on a light background, lightened on a dark one.
/// Returned unchanged when it already reads.
Color readableOn(Color c, Color on, {double min = 4.5}) {
  if (contrastRatio(c, on) >= min) return c;
  final hsl = HSLColor.fromColor(c);
  final darken = on.computeLuminance() > 0.4;
  for (var i = 1; i <= 100; i++) {
    final l = darken ? hsl.lightness * (1 - i / 100) : hsl.lightness + (1 - hsl.lightness) * i / 100;
    final cand = hsl.withLightness(l.clamp(0.0, 1.0)).toColor();
    if (contrastRatio(cand, on) >= min) return cand;
  }
  return darken ? const Color(0xFF000000) : const Color(0xFFFFFFFF);
}
