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
  static const iris = Color(0xFF0E5B38);
  static const irisLight = Color(0xFF46D07F);
  static const coachIris = Color(0xFF5A3215);
  static const coachIrisLight = Color(0xFFB5743C);

  // The finish (see mascot_finish.dart): the shaded side of every part.
  static const finishShade = Color(0xFF07182A);

  // Gear: headband, sweatband, lanyard.
  static const coral = Color(0xFFFF8A5C);
  static const coralLight = Color(0xFFFFB894);
  static const coralDeep = Color(0xFFA63E1C);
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
  static const hairLight = Color(0xFF7A563F);
  static const skinDeep = Color(0xFF8C5232);

  // Robot shell and visor.
  static const shell = Color(0xFFE3E9EE);
  static const shellShade = Color(0xFFB3BEC8);
  static const visor = Color(0xFF12171C);
  static const visorEdge = Color(0xFF2B333B);
  static const led = Color(0xFF8CFFAA);
  static const ledGlow = Color(0x557EF29A);

  // Gold (the medal, clasps), the special Spotters' capes, and the premium packs' tanks.
  static const fur = Color(0xFFF6F3EE);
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

  // Special Spotters (store skins): their auras.
  static const goldGlow = Color(0x66FFD25C);
  static const goldSpark = Color(0xFFFFF1B8);
  static const coin = Color(0xFFF2C14E);
  static const coinRim = Color(0xFFB8862A);
  static const coinShine = Color(0xFFFFF4CF);
  static const flameCore = Color(0xFFFFE08A);
  static const flame = Color(0xFFFF8A3D);
  static const flameDeep = Color(0x00E0312B);
  static const ember = Color(0xFFFFB13D);
  static const nebula = Color(0x558A3CFF);
  static const nebulaEdge = Color(0x003E138A);
  static const star = Color(0xFFF4ECFF);
  static const obsidianGlow = Color(0x44F2C14E);

  // Special Spotters: their materials (each skin is drawn per character, not recolored).
  // Gilded: polished gold, a ruby in the crown, a clover for luck.
  static const gildLight = Color(0xFFFFF0B3);
  static const gild = Color(0xFFF5C542);
  static const gildShade = Color(0xFFC9921E);
  static const gildDeep = Color(0xFF8A5A0B);
  static const ruby = Color(0xFFE0315A);
  static const clover = Color(0xFF3FBF6A);
  static const cloverShade = Color(0xFF23864A);
  // Cosmic: deep space, a glowing ring, lavender light.
  static const cosmicLight = Color(0xFF8C7BFF);
  static const cosmic = Color(0xFF4B3BC9);
  static const cosmicShade = Color(0xFF2A1F7A);
  static const cosmicDeep = Color(0xFF170F4A);
  static const ring = Color(0xFF7FE8FF);
  static const ringShade = Color(0xFF3AA9D6);
  static const cosmicLed = Color(0xFFC9B8FF);
  static const cosmicLedGlow = Color(0x669C7BFF);
  static const moon = Color(0xFFFFF4C2);
  // Phoenix: fire from gold at the top to crimson at the feet, feathers.
  static const fireLight = Color(0xFFFFD27A);
  static const fire = Color(0xFFFF7A2E);
  static const fireShade = Color(0xFFD93A1E);
  static const fireDeep = Color(0xFF8C1A14);
  static const feather = Color(0xFFFFB13D);
  static const fireLed = Color(0xFFFFE08A);
  static const fireLedGlow = Color(0x66FF8A3D);
  // Tycoon: obsidian and gold, a white shirt under a black waistcoat.
  static const onyxLight = Color(0xFF5A606B);
  static const onyx = Color(0xFF30343C);
  static const onyxShade = Color(0xFF1B1E24);
  static const onyxDeep = Color(0xFF0D0F12);
  static const shirt = Color(0xFFF4F1EA);
  static const shirtShade = Color(0xFFD9D3C6);
  static const goldLed = Color(0xFFFFD86B);
  static const goldLedGlow = Color(0x66F2C14E);
  static const lightBrow = Color(0xFFF4ECFF);
  // The blob's costumes: an astronaut's suit and helmet glass.
  static const suit = Color(0xFFF2F4F8);
  static const suitShade = Color(0xFFC3CAD6);
  static const suitDeep = Color(0xFF8A93A3);
  static const glass = Color(0x1A9FE8FF);
  static const glassShine = Color(0xB3FFFFFF);
  // Titan: a Spartan's bronze, a crimson crest and cape, leather straps.
  static const bronzeLight = Color(0xFFF6D29A);
  static const bronze = Color(0xFFD7944A);
  static const bronzeShade = Color(0xFFA2612A);
  static const bronzeDeep = Color(0xFF5C3414);
  static const crimsonLight = Color(0xFFF0554F);
  static const crimson = Color(0xFFC8262E);
  static const crimsonShade = Color(0xFF8A1520);
  static const crimsonDeep = Color(0xFF560C14);
  static const leather = Color(0xFF8A5530);
  static const leatherShade = Color(0xFF5A3418);
  static const titanLed = Color(0xFFFFC870);
  static const titanLedGlow = Color(0x66FF9A3D);
  static const heatGlow = Color(0x55E8873A);
  static const dust = Color(0xFFD9B48A);
  static const bronzeSpark = Color(0xFFFFD9A0);
  // Dragon: emerald scales, molten gold, ivory horns, jade membranes.
  static const dragonLight = Color(0xFF34C77E);
  static const dragon = Color(0xFF13905A);
  static const dragonShade = Color(0xFF0A6640);
  static const dragonDeep = Color(0xFF053A24);
  static const molten = Color(0xFFFFB524);
  static const moltenLight = Color(0xFFFFE27A);
  static const moltenDeep = Color(0xFFB86E0A);
  static const horn = Color(0xFFF6EBCF);
  static const hornShade = Color(0xFFC2A577);
  static const membrane = Color(0xFF1E7A52);
  static const membraneLight = Color(0xFF52C78E);
  static const dragonLed = Color(0xFFC6FF7A);
  static const dragonLedGlow = Color(0x6670FF9A);
  static const dragonGlow = Color(0x5530E08A);
  static const dragonFlame = Color(0xFF6CFFA8);
  static const dragonFlameEdge = Color(0x0019B36A);
  static const dragonEmber = Color(0xFFFFD45C);
  // Celestial: white and gold robes, sky-blue trim, a halo, light.
  static const robe = Color(0xFFFFFDF7);
  static const robeShade = Color(0xFFE2DDCE);
  static const robeDeep = Color(0xFFA9A28F);
  static const sky = Color(0xFF7CC8FF);
  static const skyShade = Color(0xFF3F8FD8);
  static const skyDeep = Color(0xFF235A93);
  static const halo = Color(0xFFFFE9A3);
  static const haloGlow = Color(0x99FFD86B);
  static const celestialLed = Color(0xFFFFF1BF);
  static const celestialLedGlow = Color(0x66A8DCFF);
  static const heavenGlow = Color(0x4498D8FF);
  static const ray = Color(0x40FFF1C4);
  static const rayEdge = Color(0x00FFF1C4);
  static const mote = Color(0xFFFFF8DC);
  // Olympian: white chiton, royal blue, a gold laurel, lightning.
  static const royal = Color(0xFF3F63E0);
  static const royalLight = Color(0xFF6E8DFF);
  static const royalShade = Color(0xFF2843A8);
  static const royalDeep = Color(0xFF172A70);
  static const laurel = Color(0xFFE8C25A);
  static const laurelLight = Color(0xFFFFE6A0);
  static const laurelShade = Color(0xFFA9822A);
  static const bolt = Color(0xFFEAF4FF);
  static const boltCore = Color(0xFFFFF6C2);
  static const boltGlow = Color(0x996FA8FF);
  static const stormGlow = Color(0x553F63E0);
  static const olympLed = Color(0xFFD9ECFF);
  static const olympLedGlow = Color(0x666FA8FF);
  // Gear: terry (headband, towel), the medal, a shaker, a lifting belt, knee sleeves, running shoes, the golden dumbbell.
  static const terry = Color(0xFFF7F5EE);
  static const terryShade = Color(0xFFC9C4B5);
  static const medalRibbon = Color(0xFF3F63E0);
  static const medalRibbonAlt = Color(0xFFE8475B);
  static const shakerBody = Color(0xFFDCE6F0);
  static const shakerShade = Color(0xFF9FB0C2);
  static const shakerFill = Color(0xFFC9A27E);
  static const shakerLid = Color(0xFF2B3340);
  static const beltLeather = Color(0xFF6B3F22);
  static const beltLeatherLight = Color(0xFF8C5A34);
  static const beltStitch = Color(0xFFE2C79C);
  static const sleeve = Color(0xFF30353E);
  static const sleeveEdge = Color(0xFF4A515C);
  static const runShoe = Color(0xFF3E7BFA);
  static const runShoeShade = Color(0xFF2350B8);
  static const sole = Color(0xFFF4F4F2);
  static const budLight = Color(0xFF7EF29A);
  static const barGold = Color(0xFFF2C94C);
  static const barGoldLight = Color(0xFFFFF0B0);
  static const barGoldDeep = Color(0xFF8E6A14);
  static const barGlow = Color(0x66FFD86B);

  // Effects.
  static const spark = Color(0xFFFFD25C);
  static const sweat = Color(0xFF6FE0D0);
  static const zzz = Color(0xFFB9C0C8);
  static const shadow = Color(0x40000000);
  static const confetti = [Color(0xFF7EF29A), Color(0xFFFFD25C), Color(0xFFFF8A5C), Color(0xFFB98CFF), Color(0xFFFFFFFF), Color(0xFF6FE0D0)];
}
