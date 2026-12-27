import 'dart:ui' show Color;

import '../../../core/theme/level_border_palette.dart';

/// The ornaments a border is built from; higher borders add more of them.
class BorderOrnaments {
  const BorderOrnaments({
    this.rings = 1,
    this.rivets = 0,
    this.crest = false,
    this.laurel = false,
    this.gems = 0,
    this.wings = false,
    this.crown = false,
    this.spikes = 0,
    this.shimmer = false,
    this.flames = false,
    this.prism = false,
    this.orbit = 0,
  });

  /// Concentric bands (1–3).
  final int rings;

  /// Little studs around the band.
  final int rivets;

  /// A chevron crest at the top.
  final bool crest;

  /// Leaves along the lower sides.
  final bool laurel;

  /// Gems set into the band.
  final int gems;
  final bool wings;
  final bool crown;

  /// Crystal points around the outside.
  final int spikes;

  /// A light that sweeps around the band (animated).
  final bool shimmer;

  /// Flames licking up the sides (animated).
  final bool flames;

  /// The band turns through the rainbow (animated).
  final bool prism;

  /// Sparks orbiting the frame (animated).
  final int orbit;

  bool get animated => shimmer || flames || prism || orbit > 0;
}

/// A level border: unlocked at [minLevel], kept until the next one. Like the frames of many games, it changes as the level grows,
/// plain at first and more ornate, then animated, every five levels (then at 60, 75 and 100).
class LevelBorder {
  const LevelBorder({required this.minLevel, required this.name, required this.colors, required this.ornaments});
  final int minLevel;
  final String name;
  final ({Color main, Color light, Color dark, Color accent}) colors;
  final BorderOrnaments ornaments;

  static const all = [
    LevelBorder(minLevel: 1, name: 'Rookie', colors: LevelBorderPalette.rookie, ornaments: BorderOrnaments()),
    LevelBorder(minLevel: 5, name: 'Bronze', colors: LevelBorderPalette.bronze, ornaments: BorderOrnaments(rings: 2, rivets: 4)),
    LevelBorder(minLevel: 10, name: 'Iron', colors: LevelBorderPalette.iron, ornaments: BorderOrnaments(rings: 2, rivets: 8)),
    LevelBorder(minLevel: 15, name: 'Silver', colors: LevelBorderPalette.silver, ornaments: BorderOrnaments(rings: 2, rivets: 8, crest: true)),
    LevelBorder(minLevel: 20, name: 'Gold', colors: LevelBorderPalette.gold, ornaments: BorderOrnaments(rings: 2, crest: true, laurel: true)),
    LevelBorder(minLevel: 25, name: 'Jade', colors: LevelBorderPalette.jade, ornaments: BorderOrnaments(rings: 2, laurel: true, gems: 3)),
    LevelBorder(minLevel: 30, name: 'Platinum', colors: LevelBorderPalette.platinum, ornaments: BorderOrnaments(rings: 3, gems: 3, wings: true)),
    LevelBorder(minLevel: 35, name: 'Ruby', colors: LevelBorderPalette.ruby, ornaments: BorderOrnaments(rings: 3, gems: 4, wings: true, crown: true)),
    LevelBorder(minLevel: 40, name: 'Sapphire', colors: LevelBorderPalette.sapphire, ornaments: BorderOrnaments(rings: 3, gems: 4, crown: true, spikes: 8, wings: true)),
    LevelBorder(minLevel: 45, name: 'Amethyst', colors: LevelBorderPalette.amethyst, ornaments: BorderOrnaments(rings: 3, gems: 6, crown: true, wings: true, shimmer: true)),
    LevelBorder(minLevel: 50, name: 'Diamond', colors: LevelBorderPalette.diamond, ornaments: BorderOrnaments(rings: 3, gems: 6, crown: true, spikes: 12, shimmer: true)),
    LevelBorder(minLevel: 60, name: 'Master', colors: LevelBorderPalette.master, ornaments: BorderOrnaments(rings: 3, gems: 6, crown: true, wings: true, flames: true)),
    LevelBorder(minLevel: 75, name: 'Grandmaster', colors: LevelBorderPalette.grandmaster, ornaments: BorderOrnaments(rings: 3, gems: 8, crown: true, wings: true, flames: true, spikes: 12, orbit: 3)),
    LevelBorder(minLevel: 100, name: 'Legend', colors: LevelBorderPalette.legend, ornaments: BorderOrnaments(rings: 3, gems: 8, crown: true, wings: true, prism: true, spikes: 16, orbit: 6, shimmer: true)),
  ];

  /// The border for [level] (the highest one unlocked).
  static LevelBorder forLevel(int level) => all.lastWhere((b) => level >= b.minLevel, orElse: () => all.first);

  /// The next border to unlock after [level], if any.
  static LevelBorder? nextAfter(int level) => all.where((b) => b.minLevel > level).firstOrNull;
}
