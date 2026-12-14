import 'package:flutter/painting.dart';

/// The colors of Spotter the mascot (artwork drawn by the rig's painters). Mint from the app, a coral accent for its gear,
/// warm ink for the face. Kept here with the other tokens so the no-hard-coded-colors lint stays clean.
abstract final class MascotPalette {
  // Mint body (the app's mint and its shades).
  static const mint = Color(0xFF7EF29A);
  static const mintLight = Color(0xFFC4FFD3);
  static const mintShade = Color(0xFF4CCB78);
  static const mintDeep = Color(0xFF2B8F55);

  // Face.
  static const sclera = Color(0xFFF8FBF9);
  static const pupil = Color(0xFF14181E);
  static const ink = Color(0xFF14181E);
  static const mouth = Color(0xFF2A1218);
  static const tongue = Color(0xFFFF7A86);
  static const blush = Color(0x66FF7A8A);
  static const shine = Color(0xFFFFFFFF);

  // Gear: headband, sweatband, lanyard.
  static const coral = Color(0xFFFF8A5C);
  static const coralShade = Color(0xFFE0653A);
  static const stripe = Color(0xFFFFF3EC);

  // Iron: plates, bar.
  static const plate = Color(0xFF2A2E36);
  static const plateLight = Color(0xFF3D434E);
  static const plateRim = Color(0xFF555D6A);
  static const steel = Color(0xFFC9D1DA);
  static const steelShade = Color(0xFF8E98A4);

  // Coach: skin and hair.
  static const skin = Color(0xFFE9B68C);
  static const skinLight = Color(0xFFF6CFAA);
  static const skinShade = Color(0xFFC98E64);
  static const hair = Color(0xFF3A2A22);

  // Robot shell and visor.
  static const shell = Color(0xFFE3E9EE);
  static const shellShade = Color(0xFFB3BEC8);
  static const visor = Color(0xFF12171C);
  static const visorEdge = Color(0xFF2B333B);
  static const led = Color(0xFF8CFFAA);
  static const ledGlow = Color(0x557EF29A);

  // Store cosmetics: cap, Santa hat, beanie, chain, cape, and the premium packs' tanks.
  static const capBlue = Color(0xFF2B3A55);
  static const capShade = Color(0xFF1C2638);
  static const santaRed = Color(0xFFD63A3A);
  static const santaShade = Color(0xFFA82626);
  static const fur = Color(0xFFF6F3EE);
  static const beanie = Color(0xFF6C5CE7);
  static const beanieShade = Color(0xFF4B3CC4);
  static const gold = Color(0xFFF2C14E);
  static const goldShade = Color(0xFFB8862A);
  static const goldLight = Color(0xFFFFE7A0);
  static const capeRed = Color(0xFFB3213A);
  static const capeShade = Color(0xFF7E1428);
  static const neonPink = Color(0xFFFF4FAE);
  static const neonViolet = Color(0xFF7A3CFF);
  static const neonCyan = Color(0xFF3EE7FF);
  static const tankBlack = Color(0xFF1E1A12);
  static const tankBlackShade = Color(0xFF120F0A);
  static const ironTank = Color(0xFF3A414F);
  static const ironTankShade = Color(0xFF252A33);

  // Effects.
  static const spark = Color(0xFFFFD25C);
  static const sweat = Color(0xFF6FE0D0);
  static const zzz = Color(0xFFB9C0C8);
  static const shadow = Color(0x40000000);
  static const confetti = [Color(0xFF7EF29A), Color(0xFFFFD25C), Color(0xFFFF8A5C), Color(0xFFB98CFF), Color(0xFFFFFFFF), Color(0xFF6FE0D0)];
}
