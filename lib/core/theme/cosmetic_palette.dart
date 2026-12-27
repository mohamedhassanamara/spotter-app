import 'package:flutter/painting.dart';

/// The colours of the store's profile covers and special borders (artwork: the same in every theme, like [LevelBorderPalette]).
/// Painted by lib/features/store/presentation/cosmetic_art.dart.
abstract final class CosmeticPalette {
  // ---- shared ----
  static const white = Color(0xFFFFFFFF);
  static const black = Color(0xFF000000);
  static const neutralTop = Color(0xFF2A2F3A);
  static const neutralBottom = Color(0xFF12151B);
  static const goldMain = Color(0xFFF2C14E);
  static const goldLight = Color(0xFFFFE7A0);
  static const goldPale = Color(0xFFFFF6D8);
  static const goldDark = Color(0xFFB8862A);
  static const goldDeep = Color(0xFF7A5414);

  // ---- cover:dawn_peaks ----
  static const dawnSky = [Color(0xFF2B2D6E), Color(0xFF7B3F8C), Color(0xFFE0667A), Color(0xFFFF9A5A), Color(0xFFFFD9A0)];
  static const dawnSun = Color(0xFFFFF1C4);
  static const dawnSunGlow = Color(0xFFFFB25C);
  static const dawnRidges = [Color(0xFFB0698E), Color(0xFF7E4580), Color(0xFF4D2A66), Color(0xFF2A1840), Color(0xFF150C24)];
  static const dawnMist = Color(0xFFFFD2B0);

  // ---- cover:ocean_sunset ----
  static const oceanSky = [Color(0xFF1C2457), Color(0xFF5B2F74), Color(0xFFD9566A), Color(0xFFFF9466), Color(0xFFFFC879)];
  static const oceanSun = Color(0xFFFFE8A8);
  static const oceanSunGlow = Color(0xFFFF8A4C);
  static const oceanSea = [Color(0xFF6A3B78), Color(0xFF2E2560), Color(0xFF0E1638)];
  static const oceanCloud = Color(0xFFFF9E8C);
  static const oceanCloudShade = Color(0xFF8A3D72);
  static const oceanGlint = Color(0xFFFFD58A);

  // ---- cover:winter_night ----
  static const winterSky = [Color(0xFF070D26), Color(0xFF15244F), Color(0xFF2E4677)];
  static const winterMoon = Color(0xFFF6F3E2);
  static const winterMoonCrater = Color(0xFFD9D4BC);
  static const winterMoonGlow = Color(0xFFB8D0FF);
  static const winterHills = [Color(0xFF2F4572), Color(0xFF223459)];
  static const winterLake = [Color(0xFF7FA6D1), Color(0xFF3E5E8E)];
  static const winterSnow = [Color(0xFFEAF2FC), Color(0xFFB4C8E4)];
  static const winterPine = Color(0xFF0C1830);
  static const winterPineFar = Color(0xFF1A2B4F);
  static const winterCabin = Color(0xFF3A2418);
  static const winterWindow = Color(0xFFFFC861);

  // ---- cover:city_neon ----
  static const citySky = [Color(0xFF07041A), Color(0xFF240A45), Color(0xFF5E1268)];
  static const cityPink = Color(0xFFFF3EA5);
  static const cityCyan = Color(0xFF2BF0FF);
  static const cityViolet = Color(0xFF8A4BFF);
  static const cityFar = Color(0xFF241446);
  static const cityNear = Color(0xFF0B0718);
  static const cityWindow = Color(0xFFFFD27A);
  static const cityMoon = Color(0xFFFFD6F0);

  // ---- cover:volcano ----
  static const volcanoSky = [Color(0xFF0E0507), Color(0xFF34100F), Color(0xFF8A2C12)];
  static const volcanoSmoke = Color(0xFF2A1C1C);
  static const volcanoRock = [Color(0xFF2E1815), Color(0xFF140B0B)];
  static const volcanoRim = Color(0xFF5A2A1A);
  static const lavaYellow = Color(0xFFFFE07A);
  static const lavaOrange = Color(0xFFFF7A1A);
  static const lavaRed = Color(0xFFD8261A);
  static const ember = Color(0xFFFFB347);

  // ---- cover:galaxy ----
  static const galaxySpace = [Color(0xFF1A0F3E), Color(0xFF080518), Color(0xFF020108)];
  static const nebulaMagenta = Color(0xFFD23BD4);
  static const nebulaBlue = Color(0xFF3B5BDB);
  static const nebulaTeal = Color(0xFF2BC8D0);
  static const nebulaPink = Color(0xFFFF6BA8);
  static const starBlue = Color(0xFFCFE0FF);
  static const planet = [Color(0xFF6A4BD8), Color(0xFF241458)];
  static const planetRing = Color(0xFFE2C9FF);

  // ---- cover:olympus ----
  static const olympusSky = [Color(0xFF3A2C78), Color(0xFF8A5A9E), Color(0xFFE59A58), Color(0xFFFFE3A6)];
  static const olympusRay = Color(0xFFFFF1C8);
  static const cloud = Color(0xFFFFF8EC);
  static const cloudShade = Color(0xFFE8C99A);
  static const cloudDeep = Color(0xFFB98A6A);
  static const marbleShadow = Color(0xFF9A6A1E);

  // ---- cover:eclipse ----
  static const eclipseSky = [Color(0xFF2A0F4E), Color(0xFF12062A), Color(0xFF040108)];
  static const eclipseViolet = Color(0xFF7A2BE0);
  static const eclipseMagenta = Color(0xFFC23BD4);
  static const corona = Color(0xFFFFE9A8);
  static const coronaHot = Color(0xFFFFFBEA);
  static const eclipseMoon = Color(0xFF040108);
  static const eclipseHills = Color(0xFF0A0414);

  // ---- border:fire ----
  static const fireRed = Color(0xFFE0321B);
  static const fireOrange = Color(0xFFFF7A1A);
  static const fireYellow = Color(0xFFFFD34D);
  static const fireCore = Color(0xFFFFF4C2);
  static const fireDark = Color(0xFF7A1408);

  // ---- border:frost ----
  static const frostWhite = Color(0xFFF2FBFF);
  static const frostIce = Color(0xFF9EE4FF);
  static const frostBlue = Color(0xFF3A9BE0);
  static const frostDeep = Color(0xFF1A4F8C);

  // ---- border:circuit ----
  static const circuitBase = Color(0xFF071A22);
  static const circuitCyan = Color(0xFF2BF0FF);
  static const circuitTeal = Color(0xFF0FA3B8);
  static const circuitPink = Color(0xFFFF3EA5);

  // ---- border:solaris ----
  static const solarisCore = Color(0xFFFFF2B0);
  static const solarisOrange = Color(0xFFFF9A2A);

  // ---- border:champion ----
  static const gemRuby = Color(0xFFE0315B);
  static const gemSapphire = Color(0xFF3A6BFF);
  static const gemEmerald = Color(0xFF2FBF8F);
  static const ribbonRed = Color(0xFFB0203E);
  static const ribbonDark = Color(0xFF6E0F24);

  // ---- border:void ----
  static const voidBlack = Color(0xFF020005);
  static const voidViolet = Color(0xFF8A3CFF);
  static const voidMagenta = Color(0xFFFF4FD8);
  static const voidHot = Color(0xFFF3D9FF);
  static const voidDeep = Color(0xFF2A0A55);
}
