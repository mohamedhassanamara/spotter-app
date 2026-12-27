import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/ui/ui.dart';
import 'package:spotter/features/store/data/store_repository.dart';
import 'package:spotter/features/store/domain/store_catalog.dart';

import '../shots/app_driver.dart';
import '../support/demo_data.dart';

/// The store and the inventory, one category at a time.
void main() {
  Finder key(String k) => find.byKey(ValueKey(k));

  Future<AppDriver> open(WidgetTester t, {String phone = '17pro', double text = 1, bool things = true}) => AppDriver.open(t, 'shelves-$phone-$text-$things', phone: phone, text: text, at: DateTime(2026, 12, 27, 18), seed: (db, now) async {
        await fillDemo(db, at: now);
        if (!things) return;
        for (final id in ['mascot:gilded', 'cos:shaker', 'cos:sweatbands', 'cos:shoes', 'theme:ocean', 'title:gym_rat', ...StoreCatalog.covers.take(2).map((c) => c.id), StoreCatalog.borders.first.id]) {
          await db.into(db.ownedItems).insert(OwnedItemsCompanion.insert(itemId: id, acquiredAt: now));
        }
        for (final id in ['boost:x2_2w', 'boost:x2_2w', 'boost:x3_2w', 'shield']) {
          await db.into(db.inventoryItems).insert(InventoryItemsCompanion.insert(itemId: id, source: 'test', acquiredAt: now));
        }
        await StoreRepository(db).setCosmetic(CosmeticSlot.hand, 'cos:shaker');
      });

  for (final (phone, text) in const [('17pro', 1.0), ('se', 1.0), ('se', 1.6)]) {
    testWidgets('every category of the store and the inventory ($phone, text $text)', (t) async {
      final d = await open(t, phone: phone, text: text);
      await d.go('/profile');
      await d.push('/store');
      expect(key('store-balance'), findsOneWidget);
      await d.shot('store-today');
      await t.drag(find.byKey(const ValueKey('store-scroll')), const Offset(0, -620));
      await d.settle();
      await d.shot('store-today-2');
      expect(key('store-tab-today').hitTestable(), findsNothing, reason: 'the tabs scroll away with the page');
      await d.go('/profile');
      await d.push('/store');
      for (final (tab, first) in const [('spotters', 'mascot:gilded'), ('gear', 'cos:shaker'), ('themes', 'theme:ocean'), ('profile', 'title:gym_rat'), ('boosts', 'shield'), ('rewards', '')]) {
        await d.tap(key('store-tab-$tab'));
        expect(key('store-balance-chip'), findsOneWidget, reason: 'the balance stays in sight');
        if (first.isNotEmpty) expect(key('store-item-$first'), findsOneWidget);
        await d.shot('store-$tab');
        for (var i = 0; i < 2 && tab != 'rewards'; i++) {
          await t.drag(find.byKey(const ValueKey('store-scroll')), const Offset(0, -560));
          await d.settle(6);
          await d.shot('store-$tab-${i + 2}');
        }
        // Back up to the tabs.
        await t.drag(find.byKey(const ValueKey('store-scroll')), const Offset(0, 4000));
        await d.settle(6);
      }
      d.router.pop();
      await d.settle();

      await d.push('/inventory');
      expect(key('inventory-boost:x3_2w'), findsOneWidget, reason: 'opens where there is something');
      await d.shot('inventory-boosts');
      for (final tab in const ['spotters', 'gear', 'themes', 'titles', 'covers', 'borders']) {
        await d.tap(key('inventory-tab-$tab'));
        expect(find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('owned-')), findsWidgets, reason: tab);
        await d.shot('inventory-$tab');
      }
      await d.close();
    });
  }

  testWidgets('owned gear is in the inventory: put on and taken off there, and the outfit shows what it gives', (t) async {
    final d = await open(t);
    await d.push('/inventory');
    await d.tap(key('inventory-tab-gear'));
    expect(find.textContaining('+2 credits a workout'), findsOneWidget);
    await d.tap(key('owned-cos:sweatbands'));
    expect(find.textContaining('+1% XP · +2 credits a workout'), findsOneWidget);
    await d.tap(key('owned-cos:shaker'));
    expect(find.textContaining('+1% XP a workout'), findsOneWidget);
    await d.tap(key('inventory-tab-boosts'));
    await d.tap(key('inventory-boost:x2_2w'));
    await d.shot('use');
    await d.tap(key('inventory-use'));
    expect(find.textContaining('×2 XP · '), findsWidgets, reason: 'it runs');
    await d.close();
  });

  testWidgets('a theme I own is put on from the store; one I do not own opens its preview', (t) async {
    final d = await open(t);
    await d.push('/store?shelf=themes');
    await d.tap(key('store-item-theme:ocean'));
    expect(ActiveTheme.equipped.id, 'ocean');
    expect(find.byKey(const ValueKey('store-screen')), findsOneWidget);
    await d.tap(key('store-item-theme:mint_dark'));
    expect(ActiveTheme.equipped.id, 'mint_dark');
    await d.tap(key('store-item-theme:ember'));
    expect(key('preview-buy'), findsOneWidget);
    d.router.pop();
    await d.settle();
    await d.close();
  });

  testWidgets('an empty category says where its things come from and leads to that part of the store', (t) async {
    final d = await open(t, things: false);
    await d.push('/inventory');
    await d.tap(key('inventory-tab-gear'));
    expect(find.text('No gear yet'), findsOneWidget);
    await d.shot('inventory-empty');
    await d.tap(key('inventory-to-store'));
    expect(key('store-item-cos:shaker'), findsOneWidget);
    await d.close();
  });
}
