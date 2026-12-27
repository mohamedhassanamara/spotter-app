import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/core/theme/theme_registry.dart';
import 'package:spotter/features/gamification/data/gamification_repository.dart';
import 'package:spotter/features/gamification/domain/xp.dart';
import 'package:spotter/features/store/data/credits_repository.dart';
import 'package:spotter/features/store/data/store_providers.dart';
import 'package:spotter/features/store/domain/store_catalog.dart';
import 'package:spotter/router.dart';

import 'experience_support.dart';
import 'harness.dart';
import 'logger_helpers.dart';

/// The legendary items tour (docs/store): level borders on Home and Profile and the borders sheet, the legendary themes and special
/// Spotters in the store, a legendary theme's preview along its gradient, buying and wearing a special Spotter, and a workout-driven
/// theme shifting as sets are done.
///   flutter test integration_test/legendary_tour_test.dart -d SIM --dart-define=SHOTS_DIR=$PWD/docs/store/shots
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('Legendary tour: borders, legendary themes, special Spotters', (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh();
    await h.onboard();
    await seedExperience(h);
    await h.wait(1200);
    ProviderContainer c() => ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
    await tester.runAsync(() => CreditsRepository(h.db!).debugAdjustTo(9000, DateTime.now()));
    // Level 47: an animated border (Amethyst).
    final have = levelFor((await tester.runAsync(() => GamificationRepository(h.db!).totalXp())) ?? 0);
    var need = 0;
    for (var l = have.level; l < 47; l++) {
      need += xpToAdvance(l);
    }
    await tester.runAsync(() => GamificationRepository(h.db!).addXp(at: DateTime.now(), amount: need - have.xpIntoLevel + 50, reason: 'tour'));
    await h.wait(1200);

    // ---- Level borders ----
    h.router.go(Routes.home);
    await h.wait(1500);
    await h.scrollToTop();
    await h.wait(800);
    await h.shot('legendary-1-home-border');
    h.router.go(Routes.profile);
    await h.wait(1500);
    await h.scrollToTop();
    await h.shot('legendary-2-profile-border');
    await h.tap(find.byKey(const ValueKey('profile-level-border')));
    await h.waitFor(find.byKey(const ValueKey('level-borders-sheet')), scroll: false);
    await h.wait(1200);
    await h.shot('legendary-3-borders-sheet');
    await h.swipe(-500, ms: 400);
    await h.wait(900);
    await h.shot('legendary-4-borders-sheet-end');
    Navigator.of(tester.element(find.byType(Scaffold).first), rootNavigator: true).pop();
    await h.settle(4);

    // ---- The store: legendary themes and special Spotters ----
    h.router.push(Routes.store);
    await h.waitFor(find.byKey(const ValueKey('store-screen')), scroll: false);
    await h.wait(1200);
    await h.shot('legendary-5-store-featured');
    await h.scrollToTop();
    await h.tap(find.byKey(const ValueKey('store-tab-themes')));
    await h.waitFor(find.byKey(const ValueKey('store-item-theme:aurora')));
    await tester.ensureVisible(find.byKey(const ValueKey('store-item-theme:aurora')));
    await h.wait(1200);
    await h.shot('legendary-6-store-legendary-themes');
    await h.scrollToTop();
    await h.tap(find.byKey(const ValueKey('store-tab-spotters')));
    await h.waitFor(find.byKey(const ValueKey('store-item-mascot:gilded')));
    await tester.ensureVisible(find.byKey(const ValueKey('store-item-mascot:gilded')));
    await h.swipe(-200, ms: 300);
    await h.wait(1200);
    await h.shot('legendary-7-store-spotters');
    await h.swipe(-420, ms: 400);
    await h.wait(1200);
    await h.shot('legendary-8-store-spotters-2');

    // ---- A legendary theme's preview, along its gradient ----
    h.router.push(Routes.storePreview('aurora'));
    await h.wait(1800);
    await h.shot('legendary-9-preview-aurora-start');
    final slider = find.byKey(const ValueKey('preview-gradient'));
    await tester.drag(slider, const Offset(400, 0));
    await h.wait(1500);
    await h.shot('legendary-10-preview-aurora-end');
    h.router.pop();
    await h.wait(1000);

    // ---- Buy and wear a special Spotter ----
    await h.scrollToTop();
    await h.waitFor(find.byKey(const ValueKey('store-item-mascot:phoenix')));
    await tester.ensureVisible(find.byKey(const ValueKey('store-item-mascot:phoenix')));
    await h.wait(600);
    await h.tap(find.byKey(const ValueKey('store-item-mascot:phoenix')));
    await h.wait(1200);
    await h.shot('legendary-11-buy-phoenix');
    await h.tap(find.byKey(const ValueKey('purchase-confirm')));
    await h.waitFor(find.byKey(const ValueKey('unlock-equip')), scroll: false, timeout: const Duration(seconds: 10));
    await h.wait(1200);
    await h.shot('legendary-12-phoenix-unlocked');
    await h.tap(find.byKey(const ValueKey('unlock-equip')));
    await h.wait(1500);
    await h.shot('legendary-13-phoenix-worn');

    // ---- A workout-driven theme shifts with the sets ----
    await tester.runAsync(() => c().read(storeActionsProvider).buy(StoreCatalog.themeItem(ThemeRegistry.byId('aurora'))));
    await tester.runAsync(() => c().read(storeActionsProvider).equipTheme('aurora'));
    h.router.go(Routes.home);
    await h.wait(1500);
    await h.scrollToTop();
    await h.shot('legendary-14-home-aurora-phoenix');
    await startPush(h);
    await h.wait(1200);
    await h.scrollToTop();
    await h.shot('legendary-15-logger-aurora-start');
    final sets = (await activeSets(h)).values.expand((s) => s).toList();
    for (final s in sets.take((sets.length * 0.6).round())) {
      await checkSet(h, s);
      await h.settle(2);
    }
    await h.wait(1500);
    await h.scrollToTop();
    await h.shot('legendary-16-logger-aurora-later');
    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
