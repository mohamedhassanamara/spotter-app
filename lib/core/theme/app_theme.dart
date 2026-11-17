import 'package:animations/animations.dart';
import 'package:flutter/material.dart';

import '../motion.dart';
import 'tokens.dart';

export '../motion.dart' show Motion;
export 'tokens.dart';

/// "Mint Dark": flat, calm, iOS-like. The one palette of the app (docs/redesign). Mint is only for primary actions, progress and the
/// active navigation item; orange only for the streak; the tier colors only for rank things.
abstract final class AppColors {
  static const background = Color(0xFF0E0F12);
  static const surface = Color(0xFF17191E); // cards
  static const surfaceHigh = Color(0xFF1E2026); // raised: tab bar, chips, inputs
  static const surfaceTop = Color(0xFF2A2D35); // tracks, wells
  static const outline = Color(0xFF262930); // hairlines
  static const outlineBright = Color(0xFF363A44);

  /// Depth on a flat card: the light a card catches along its top (blended over its fill) and the hairline around its edge.
  static const cardLight = Color(0x0AFFFFFF);
  static const cardEdge = Color(0x0FFFFFFF);

  /// The wash over a row while it is pressed.
  static const pressHighlight = Color(0x12FFFFFF);
  static const primary = Color(0xFF7EF29A); // mint
  static const onPrimary = Color(0xFF0E0F12); // dark text on mint and on tier cards
  /// The old blue is gone: what used it is mint now.
  static const accent = primary;
  static const warning = Color(0xFFFFC145);
  static const danger = Color(0xFFFF5D6C);
  static const streak = Color(0xFFFF8A3D);
  static const textPrimary = Color(0xFFFFFFFF);
  static const textSecondary = Color(0xFF9AA0A6);
  static const textTertiary = Color(0xFF8A9097); // >= 4.5:1 on the card color
  static const xp = Color(0xFFB98CFF);
  static const hold = Color(0xFF4FD8C4); // static-hold sets

  /// Volume levels of the body map, cool → warm (no blue): under-trained → high.
  static const volumeUnder = Color(0xFF7A6BDC);
  static const volumeLow = Color(0xFFB7A8FF);

  /// The light backdrop of exercise GIFs and its shimmer highlight.
  static const gifBackdrop = Color(0xFFE9ECF2);
  static const gifBackdropHigh = Color(0xFFF7F8FB);

  /// Body-map silhouette parts that are not muscles.
  static const bodyStructure = Color(0xFF232A3A);

  static const green = Color(0xFF3DDC84);
  static const yellow = Color(0xFFFFC145);
  static const red = Color(0xFFFF5D6C);

  /// Heart-rate zone hints (Z1 → Z5): calm grey, mint, yellow, orange, red.
  static const zones = [Color(0xFF9AA0A6), Color(0xFF7EF29A), Color(0xFFFFC145), Color(0xFFFF8A3D), Color(0xFFFF5D6C)];
  static Color zone(int z) => zones[(z - 1).clamp(0, 4)];

  /// The zone gauge's segments (Z1 -> Z5): slate, green, yellow, orange, red. Z2 is green, not mint, so the mint outline of the target stays visible.
  static const gaugeZones = [textSecondary, green, yellow, streak, red];

  /// "Speed up": a cool tone that is neither mint nor blue (the old blue is gone).
  static const cool = volumeLow;

  /// Unranked muscles: a dark slate, clearly darker than any tier color.
  static const unranked = Color(0xFF3A4255);

  /// Non-muscle parts of the body map (head, hair, hands, feet, knees): the silhouette.
  static const bodyBase = Color(0xFF1C2230);
}

/// Type scale (SF Pro: the iOS system font; Flutter resolves these names on iOS). One scale for the whole app: [AppType.largeTitle],
/// [AppType.titleL] (page and section titles), [AppType.title] (row titles), [AppType.body] / [AppType.bodyS], [AppType.caption],
/// [AppType.label] (small uppercase grey), and the tabular number styles [AppType.displayXL] / [AppType.displayL] / [AppType.number].
abstract final class AppType {
  static const display = '.SF Pro Display';
  static const ui = '.SF Pro Text';
  static const tabular = [FontFeature.tabularFigures()];

  static const largeTitle = TextStyle(fontFamily: display, fontSize: 34, fontWeight: FontWeight.w700, height: 1.1, letterSpacing: 0.3);
  static const displayXL = TextStyle(fontFamily: display, fontSize: 44, fontWeight: FontWeight.w700, height: 1.05, fontFeatures: tabular);
  static const displayL = TextStyle(fontFamily: display, fontSize: 34, fontWeight: FontWeight.w700, height: 1.1, fontFeatures: tabular);
  static const titleL = TextStyle(fontFamily: display, fontSize: 24, fontWeight: FontWeight.w700, height: 1.15);
  static const title = TextStyle(fontFamily: ui, fontSize: 17, fontWeight: FontWeight.w600, height: 1.2);
  static const number = TextStyle(fontFamily: display, fontSize: 22, fontWeight: FontWeight.w700, height: 1.1, fontFeatures: tabular);
  static const body = TextStyle(fontFamily: ui, fontSize: 16, fontWeight: FontWeight.w400, height: 1.35);
  static const bodyS = TextStyle(fontFamily: ui, fontSize: 14, fontWeight: FontWeight.w400, height: 1.35);
  static const caption = TextStyle(fontFamily: ui, fontSize: 12, fontWeight: FontWeight.w400, height: 1.3);
  static const label = TextStyle(fontFamily: ui, fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.8, height: 1.2);
}

abstract final class Space {
  static const double xs = 4, s = 8, m = 12, l = 16, xl = 20, xxl = 24, xxxl = 32;
}

abstract final class Radii {
  static const double chip = 12, control = 14, button = 16, card = 20, sheet = 28, pill = 999;
}

/// One colour per rank tier, Iron → Immortal: Valorant's own tier colours (the game's competitive-tier data, via
/// valorant-api.com; docs/DECISIONS.md has the table and the gradients). Only colours: the badge artwork is
/// original. Every tier keeps ≥ 3:1 contrast with [AppColors.bodyBase] and is lighter than [AppColors.unranked]
/// (test/widget/tier_palette_test.dart).
const List<Color> tierColors = [
  Color(0xFF868986), // Iron
  Color(0xFFA5855D), // Bronze
  Color(0xFFBBC2C2), // Silver
  Color(0xFFECCF56), // Gold
  Color(0xFF59A9B6), // Platinum
  Color(0xFFB489C4), // Diamond
  Color(0xFF6AE2AF), // Champion (Valorant's Ascendant)
  Color(0xFF4F7DFF), // Olympian (royal blue and gold)
  Color(0xFFBB3D65), // Immortal
];

/// Each tier's two-colour gradient: a lighter and a deeper shade of its hue (top-left → bottom-right on badges,
/// body-map fills, RR bars and legends).
const List<(Color, Color)> tierGradients = [
  (Color(0xFFB4B7B5), Color(0xFF5E6160)), // Iron: pale steel → dark steel
  (Color(0xFFD1B085), Color(0xFF7C5522)), // Bronze: sand → deep bronze
  (Color(0xFFE6EBEB), Color(0xFF8E9696)), // Silver: bright → slate
  (Color(0xFFF7E9A2), Color(0xFFC98F1E)), // Gold: pale gold → deep amber
  (Color(0xFF8FD8E0), Color(0xFF2B7F8C)), // Platinum: ice → deep teal
  (Color(0xFFDDBDEB), Color(0xFF763BAF)), // Diamond: lilac → deep violet
  (Color(0xFFA6F5CF), Color(0xFF1C7245)), // Champion: mint → deep green
  (Color(0xFFFFD25E), Color(0xFF2F58D0)), // Olympian: bright gold → deep royal blue
  (Color(0xFFFF6E8E), Color(0xFFA02D55)), // Immortal: rose → deep crimson
];

ThemeData buildAppTheme() {
  const scheme = ColorScheme.dark(
    primary: AppColors.primary,
    onPrimary: AppColors.onPrimary,
    secondary: AppColors.accent,
    onSecondary: Color(0xFF04203A),
    surface: AppColors.surface,
    onSurface: AppColors.textPrimary,
    surfaceContainerHighest: AppColors.surfaceHigh,
    surfaceContainerHigh: AppColors.surfaceHigh,
    surfaceContainer: AppColors.surface,
    error: AppColors.danger,
    outline: AppColors.outline,
    outlineVariant: AppColors.outline,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: Brightness.dark, fontFamily: AppType.ui);
  final text = base.textTheme.apply(bodyColor: AppColors.textPrimary, displayColor: AppColors.textPrimary);
  TextStyle? disp(TextStyle? s, double size, FontWeight w) => s?.copyWith(fontFamily: AppType.display, fontSize: size, fontWeight: w, letterSpacing: 0);
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.background,
    splashFactory: NoSplash.splashFactory, // flat: press feedback is a scale, not a ripple
    // A raw InkWell or ListTile lights up a little while pressed (no ripple): nothing tappable is ever dead under the finger.
    highlightColor: AppColors.pressHighlight,
    extensions: const [SpotterTokens.mintDark],
    textTheme: text.copyWith(
      displayLarge: disp(text.displayLarge, 44, FontWeight.w700),
      displayMedium: disp(text.displayMedium, 36, FontWeight.w700),
      displaySmall: disp(text.displaySmall, 34, FontWeight.w700),
      headlineLarge: disp(text.headlineLarge, 30, FontWeight.w700),
      headlineMedium: disp(text.headlineMedium, 26, FontWeight.w700),
      headlineSmall: disp(text.headlineSmall, 24, FontWeight.w700),
      titleLarge: disp(text.titleLarge, 20, FontWeight.w600),
      titleMedium: text.titleMedium?.copyWith(fontSize: 17, fontWeight: FontWeight.w600),
      bodyLarge: text.bodyLarge?.copyWith(fontSize: 16, fontWeight: FontWeight.w400),
      bodyMedium: text.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w400),
      labelLarge: text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.iOS: SharedAxisIosTransitions(), // horizontal shared axis, keeps the edge swipe-back
      TargetPlatform.android: ReduceMotionTransitions(SharedAxisPageTransitionsBuilder(transitionType: SharedAxisTransitionType.horizontal)),
    }),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      // Depth: once content scrolls under the bar, the bar casts a soft shadow on it (same color, no tint).
      scrolledUnderElevation: 4,
      shadowColor: Color(0x99000000),
      centerTitle: false,
      titleTextStyle: TextStyle(fontFamily: AppType.display, fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.card)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        textStyle: const TextStyle(fontFamily: AppType.ui, fontSize: 17, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.control)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        textStyle: const TextStyle(fontFamily: AppType.ui, fontSize: 16, fontWeight: FontWeight.w600),
        side: BorderSide.none,
        backgroundColor: AppColors.surfaceHigh,
        foregroundColor: AppColors.textPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.control)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: AppColors.primary,
        textStyle: const TextStyle(fontFamily: AppType.ui, fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        minimumSize: const Size(48, 44),
        backgroundColor: AppColors.surfaceHigh,
        selectedBackgroundColor: AppColors.primary,
        selectedForegroundColor: AppColors.onPrimary,
        foregroundColor: AppColors.textSecondary,
        side: BorderSide.none,
        textStyle: const TextStyle(fontFamily: AppType.ui, fontWeight: FontWeight.w600, fontSize: 14),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surfaceHigh,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(Radii.control), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(Radii.control), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.control),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surfaceHigh,
      surfaceTintColor: Colors.transparent,
      indicatorColor: AppColors.primary,
    ),
    // Tabs inside a page: the selected one sits on a soft raised pill (the same idea as the floating tab bar), no underline.
    tabBarTheme: TabBarThemeData(
      labelColor: AppColors.textPrimary,
      unselectedLabelColor: AppColors.textSecondary,
      indicatorColor: AppColors.primary,
      indicatorSize: TabBarIndicatorSize.tab,
      indicator: BoxDecoration(color: AppColors.surfaceTop, borderRadius: BorderRadius.circular(Radii.control)),
      indicatorAnimation: TabIndicatorAnimation.elastic,
      splashFactory: NoSplash.splashFactory,
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      dividerColor: Colors.transparent,
      labelStyle: TextStyle(fontFamily: AppType.ui, fontWeight: FontWeight.w600, fontSize: 15),
      unselectedLabelStyle: TextStyle(fontFamily: AppType.ui, fontWeight: FontWeight.w500, fontSize: 15),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: AppColors.surfaceHigh,
      side: BorderSide.none,
      labelStyle: const TextStyle(fontFamily: AppType.ui, fontWeight: FontWeight.w500),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.chip)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: AppColors.outlineBright,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.sheet))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surfaceHigh,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.card + 4)),
      titleTextStyle: const TextStyle(fontFamily: AppType.display, fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
    ),
    // The floating action button is a pill, like the tab bar it floats above.
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.primary,
      foregroundColor: AppColors.onPrimary,
      elevation: 6,
      highlightElevation: 2,
      shape: StadiumBorder(),
      extendedPadding: EdgeInsets.symmetric(horizontal: 20),
      extendedTextStyle: TextStyle(fontFamily: AppType.ui, fontSize: 16, fontWeight: FontWeight.w600),
    ),
    dividerTheme: const DividerThemeData(color: AppColors.outline, space: 1, thickness: 0.5),
    // Rows: the title leads, the subtitle is a quieter second line (it used to have the title's weight and color).
    listTileTheme: const ListTileThemeData(
      minVerticalPadding: 12,
      titleTextStyle: TextStyle(fontFamily: AppType.ui, fontSize: 16, fontWeight: FontWeight.w500, height: 1.25, color: AppColors.textPrimary),
      subtitleTextStyle: TextStyle(fontFamily: AppType.ui, fontSize: 13.5, fontWeight: FontWeight.w400, height: 1.35, color: AppColors.textSecondary),
      iconColor: AppColors.textSecondary,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.surfaceTop,
      contentTextStyle: const TextStyle(fontFamily: AppType.ui, fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textPrimary),
      actionTextColor: AppColors.primary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.control)),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.primary),
  );
}
