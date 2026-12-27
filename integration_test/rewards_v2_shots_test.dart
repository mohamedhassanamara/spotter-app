import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/features/store/data/credits_repository.dart';
import 'package:spotter/features/store/data/store_providers.dart';
import 'package:spotter/features/store/domain/store_catalog.dart';
import 'package:spotter/router.dart';

import 'experience_support.dart';
import 'harness.dart';

/// Rewards v2 shots (docs/store/REWARDS.md): Profile's season card and hub, the season screen, the level track to 100, the store's
/// mythic themes and their effect (store card, preview, worn), the Spotter perks, My Card's title picker.
///   flutter test integration_test/rewards_v2_shots_test.dart -d SIM --dart-define=SHOTS_DIR=$PWD/docs/store/shots
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('Rewards v2: season, level track, mythic themes, perks, My Card', (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh();
    await h.onboard();
    await seedExperience(h);
    await h.wait(1200);
    ProviderContainer c() => ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
    final db = h.db!;
    await tester.runAsync(() async {
      await CreditsRepository(db).debugAdjustTo(3400, DateTime.now());
      // Some held items, and a title to wear.
      for (final i in ['boost:x2_24h', 'shield']) {
        await db.into(db.inventoryItems).insert(InventoryItemsCompanion.insert(itemId: i, source: 'shots', acquiredAt: DateTime.now()));
      }
      await db.into(db.ownedItems).insert(OwnedItemsCompanion.insert(itemId: 'title:primed_lifter', acquiredAt: DateTime.now()));
      await db.into(db.ownedItems).insert(OwnedItemsCompanion.insert(itemId: 'title:dedicated', acquiredAt: DateTime.now()));
    });
    await tester.runAsync(() => c().read(storeActionsProvider).equipProfile(StoreItemKind.title, 'title:primed_lifter'));

    // ---- Profile: the hub and the season card ----
    h.router.go(Routes.profile);
    await h.wait(1500);
    await h.waitFor(find.byKey(const ValueKey('season-card')));
    await h.wait(900);
    await h.shot('v2-profile-season-card');
    await h.waitFor(find.byKey(const ValueKey('hub-inventory')));
    await h.wait(600);
    await h.shot('v2-profile-hub');

    // ---- The season ----
    h.router.push(Routes.season);
    await h.wait(1800);
    await h.shot('v2-season-1-top');
    await h.swipe(-560, ms: 450);
    await h.wait(900);
    await h.shot('v2-season-2-chests');
    await h.swipe(-560, ms: 450);
    await h.wait(900);
    await h.shot('v2-season-3-calendar');
    h.router.pop();
    await h.wait(800);

    // ---- The level track ----
    await h.waitFor(find.byKey(const ValueKey('level-rewards-info')));
    await h.tap(find.byKey(const ValueKey('level-rewards-info')));
    await h.wait(1500);
    await h.shot('v2-level-track-start');
    await tester.drag(find.byKey(const ValueKey('level-rewards-track')), const Offset(-4000, 0));
    await h.wait(1500);
    await h.shot('v2-level-track-end');
    Navigator.of(tester.element(find.byType(Scaffold).first), rootNavigator: true).pop();
    await h.wait(900);

    // ---- The store: mythic themes, Spotters ----
    h.router.push(Routes.store);
    await h.wait(1500);
    await h.scrollToTop();
    await h.tap(find.byKey(const ValueKey('store-tab-themes')));
    await h.waitFor(find.byKey(const ValueKey('store-item-theme:eclipse')));
    await h.wait(1500);
    await h.shot('v2-store-mythic-themes');
    await h.scrollToTop();
    await h.tap(find.byKey(const ValueKey('store-tab-spotters')));
    await h.waitFor(find.byKey(const ValueKey('store-item-mascot:titan')));
    await h.wait(1200);
    await h.shot('v2-store-spotters');
    await h.swipe(-500, ms: 450);
    await h.wait(1000);
    await h.shot('v2-store-spotters-2');
    h.router.pop();
    await h.wait(800);

    // ---- Previews ----
    for (final id in ['eclipse', 'celestial']) {
      h.router.push(Routes.storePreview(id));
      await h.wait(2500);
      await h.shot('v2-preview-$id');
      h.router.pop();
      await h.wait(1200);
    }

    // ---- Worn: the effect over the whole app ----
    for (final id in ['eclipse', 'celestial']) {
      await tester.runAsync(() => c().read(storeActionsProvider).equipTheme(id));
      h.router.go(Routes.home);
      await h.wait(1800);
      await h.scrollToTop();
      await h.wait(1500);
      await h.shot('v2-worn-$id-home');
      h.router.go(Routes.profile);
      await h.wait(2200);
      await h.shot('v2-worn-$id-profile');
    }
    await tester.runAsync(() => c().read(storeActionsProvider).equipTheme('mint_dark'));
    await h.wait(800);

    // ---- My Card ----
    h.router.push(Routes.myCard);
    await h.wait(1500);
    await h.swipe(-400, ms: 450);
    await h.wait(900);
    await h.shot('v2-my-card-title-picker');
  });
}
