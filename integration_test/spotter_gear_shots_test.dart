import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/features/companion/application/companion_controller.dart';
import 'package:spotter/features/companion/rig/mascot_pose.dart';
import 'package:spotter/features/companion/rig/mascot_view.dart';
import 'package:spotter/features/store/data/credits_repository.dart';
import 'package:spotter/features/store/data/store_providers.dart';
import 'package:spotter/features/store/domain/store_catalog.dart';
import 'package:spotter/router.dart';

import 'experience_support.dart';
import 'harness.dart';

/// Spotter gear shots (docs/store/STORE.md): the sheet from tapping Spotter on Home, the store's pieces on the picked character
/// (Blob, then Robo) with their bonuses, the free and mythic pieces, the Olympian Spotter, Eclipse's toned-down edge.
///   flutter test integration_test/spotter_gear_shots_test.dart -d SIM --dart-define=SHOTS_DIR=$PWD/docs/store/shots
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('Spotter sheet, gear on every character, Olympian, Eclipse', (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh();
    await h.onboard();
    await seedExperience(h);
    await h.wait(1200);
    ProviderContainer c() => ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
    final db = h.db!;
    await tester.runAsync(() async {
      await CreditsRepository(db).debugAdjustTo(5200, DateTime.now());
      for (final i in ['cos:towel', 'cos:shaker', 'cos:sweatbands', 'cos:headband_classic', 'cos:belt', 'cos:earbuds', 'cos:sneakers', 'cos:knee_sleeves', 'mascot:titan', 'mascot:cosmic']) {
        await db.into(db.ownedItems).insert(OwnedItemsCompanion.insert(itemId: i, acquiredAt: DateTime.now()));
      }
      final a = c().read(storeActionsProvider);
      for (final (slot, id) in const [(CosmeticSlot.head, 'cos:headband_classic'), (CosmeticSlot.shoulder, 'cos:towel'), (CosmeticSlot.hand, 'cos:shaker'), (CosmeticSlot.waist, 'cos:belt'), (CosmeticSlot.feet, 'cos:sneakers')]) {
        await a.wear(slot, id);
      }
    });

    // ---- Home: tap Spotter, its sheet ----
    h.router.go(Routes.home);
    await h.wait(2000);
    await h.scrollToTop();
    await h.wait(800);
    await h.tap(find.descendant(of: find.byKey(const ValueKey('home-spotter')), matching: find.byType(MascotView)).first);
    await h.wait(1500);
    expect(find.byKey(const ValueKey('spotter-sheet')), findsOneWidget);
    await h.shot('gear-sheet-1');
    await h.tap(find.byKey(const ValueKey('sheet-gear-cos:sweatbands')));
    await h.wait(900);
    await h.swipe(-450, ms: 450);
    await h.wait(900);
    await h.shot('gear-sheet-2');
    Navigator.of(tester.element(find.byKey(const ValueKey('spotter-sheet')))).pop();
    await h.wait(900);

    // ---- The store's pieces on the Blob, then on Robo ----
    for (final concept in [MascotConcept.blob, MascotConcept.robot]) {
      await tester.runAsync(() => c().read(companionSettingsControllerProvider).setCharacter(concept));
      h.router.push(Routes.store);
      await h.wait(1500);
      await h.scrollToTop();
      await h.tap(find.byKey(const ValueKey('store-tab-gear')));
      await h.waitFor(find.byKey(const ValueKey('store-item-cos:medal')));
      await h.wait(1200);
      await h.shot('gear-store-${concept.name}');
      await h.swipe(-420, ms: 450);
      await h.wait(1000);
      await h.shot('gear-store-${concept.name}-2');
      h.router.pop();
      await h.wait(800);
    }

    // ---- The Olympian Spotter in the store ----
    await tester.runAsync(() => c().read(companionSettingsControllerProvider).setCharacter(MascotConcept.coach));
    h.router.push(Routes.store);
    await h.wait(1500);
    await h.scrollToTop();
    await h.tap(find.byKey(const ValueKey('store-tab-spotters')));
    await h.waitFor(find.byKey(const ValueKey('store-item-mascot:olympian')));
    await h.wait(1500);
    await h.shot('gear-store-olympian');
    h.router.pop();
    await h.wait(800);

    // ---- Eclipse worn: a softer edge ----
    await tester.runAsync(() => c().read(storeActionsProvider).equipTheme('eclipse'));
    h.router.go(Routes.home);
    await h.wait(1800);
    await h.scrollToTop();
    await h.wait(1500);
    await h.shot('gear-eclipse-home');
    await tester.runAsync(() => c().read(storeActionsProvider).equipTheme('mint_dark'));
    await h.wait(600);
  });
}
