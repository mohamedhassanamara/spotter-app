import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/theme/theme_pack.dart';
import 'package:spotter/features/store/domain/credit_rules.dart';
import 'package:spotter/features/store/domain/store_catalog.dart';

/// Spotter gear's small bonuses, the new free and mythic pieces, the Olympian Spotter, and the items gated by a level and a
/// rank but sold for credits.
void main() {
  StoreItem item(String id) => [...StoreCatalog.cosmetics, ...StoreCatalog.mascots, ...StoreCatalog.titles, ...StoreCatalog.covers, ...StoreCatalog.borders]
      .firstWhere((i) => i.id == id);

  test('every piece has a bonus, and gear stays well under a special Spotter', () {
    for (final c in StoreCatalog.cosmetics) {
      expect(StoreCatalog.gear[c.id], isNotNull, reason: c.id);
      expect(StoreCatalog.gear[c.id]!.isEmpty, isFalse, reason: c.id);
    }
    // Everything at once is capped.
    final all = GearBonus.total(StoreCatalog.gear.keys);
    expect(all.xpPct, GearBonus.maxXpPct);
    expect(all.credits, GearBonus.maxCredits);
    expect(GearBonus.maxXpPct * 100, lessThan(MascotPerks.stargazer * 100 * 100 / 1.5));
    expect(GearBonus.total(['cos:headband_classic', 'cos:chain']).label, '+2% XP · +3 credits');
    expect(GearBonus.total(const []).isEmpty, isTrue);
  });

  test('gear XP and credits', () {
    expect(gearBonusXp(['cos:headband_classic', 'cos:sweatbands'], 200), 8);
    expect(gearBonusXp(['cos:storm_crown', 'cos:medal', 'cos:cape'], 200), 12); // 9% capped at 6%
    expect(gearBonusXp(['cos:cap'], 200), 0);
    expect(gearBonusXp(['cos:headband_classic'], 0), 0);
    const earns = [CreditEarn(reason: CreditReason.workout, amount: 15, sourceEventId: 'workout:1', note: 'Pull')];
    final paid = applyGearCredits(['cos:chain', 'cos:cap'], earns, sessionId: 1);
    expect(paid.last.amount, 5);
    expect(paid.last.sourceEventId, 'gear:1');
    expect(applyGearCredits(['cos:chain'], const [], sessionId: 1), isEmpty);
    expect(applyGearCredits(['cos:headband_classic'], earns, sessionId: 1), earns);
  });

  test('a free piece and a mythic piece, like the themes and Spotters', () {
    final medal = item('cos:medal');
    expect(medal.freeUnlock, isTrue);
    expect(medal.meetsRequirement(level: 25, overallTier: 3), isTrue);
    expect(medal.meetsRequirement(level: 24, overallTier: 3), isFalse);
    final crown = item('cos:storm_crown');
    expect(crown.mythic, isTrue);
    expect(crown.freeUnlock, isFalse);
    expect(crown.meetsRequirement(level: 50, overallTier: 4), isFalse);
    expect(crown.meetsRequirement(level: 50, overallTier: 5), isTrue);
  });

  test('the Olympian Spotter: free, level 60 and overall Olympian, Thunder perk', () {
    final o = item('mascot:olympian');
    expect(o.freeUnlock, isTrue);
    expect(o.minLevel, 60);
    expect(o.minOverallTier, 7);
    expect(o.perk, MascotPerk.thunder);
    expect(perkBonusXp(MascotPerk.thunder, 200, prCount: 3), 30);
    const earns = [
      CreditEarn(reason: CreditReason.workout, amount: 20, sourceEventId: 'w', note: 'w'),
      CreditEarn(reason: CreditReason.pr, amount: 30, sourceEventId: 'p', note: 'p'),
    ];
    expect(applyPerkCredits(MascotPerk.thunder, earns, sessionId: 1).map((e) => e.amount), [20, 45]);
  });

  test('gated but sold: a title, a border, a cover and two themes', () {
    for (final (id, level, tier) in const [('title:heavy_hitter', 20, 3), ('border:solaris', 25, 3), ('cover:galaxy', 30, 4)]) {
      final i = item(id);
      expect(i.price, greaterThan(0), reason: id);
      expect(i.freeUnlock, isFalse, reason: id);
      expect((i.minLevel, i.minOverallTier), (level, tier), reason: id);
    }
    expect(StoreCatalog.themeUnlocks['inferno'], (level: 10, tier: 2, free: false));
    expect(StoreCatalog.themeUnlocks['chroma'], (level: 20, tier: 3, free: false));
    final inferno = ThemePack(id: 'inferno', name: 'Inferno', tier: ThemeTier.legendary, colors: ThemePack.mintDark.colors);
    final it = StoreCatalog.themeItem(inferno);
    expect(it.price, StoreCatalog.legendaryThemePrice);
    expect(it.meetsRequirement(level: 10, overallTier: 1), isFalse);
    expect(it.meetsRequirement(level: 10, overallTier: 2), isTrue);
  });
}
