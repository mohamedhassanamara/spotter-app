import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/core/theme/theme_registry.dart';
import 'package:spotter/features/store/data/credits_repository.dart';
import 'package:spotter/features/store/data/store_providers.dart';
import 'package:spotter/router.dart';

import 'experience_support.dart';
import 'harness.dart';
import 'logger_helpers.dart';

/// Store tour (docs/store): Home and the logger in every theme, the store's sections, How to earn, the live theme preview, a purchase
/// (confirm → unlock → wear it now), a real-life reward redeemed, the wallet, Settings → Appearance, Profile's entry, and the
/// after-workout credits step.
///   flutter test integration_test/store_tour_test.dart -d SIM --dart-define=SHOTS_DIR=$PWD/docs/store
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('Store tour: themes, store, preview, purchase, rewards, wallet, credits step', (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh();
    await h.onboard();
    await seedExperience(h);
    await h.wait(1200);
    ProviderContainer c() => ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
    await tester.runAsync(() => CreditsRepository(h.db!).debugAdjustTo(2400, DateTime.now()));
    Future<void> closeSheet() async {
      Navigator.of(tester.element(find.byType(Scaffold).first), rootNavigator: true).pop();
      await h.settle(4);
    }

    // A workout in progress (six sets done) for the logger shots, finished at the end for the credits step.
    await startPush(h);
    final sets = (await activeSets(h)).values.expand((s) => s).take(6).toList();
    for (final s in sets) {
      await checkSet(h, s);
      await h.settle(2);
    }
    await h.scrollToTop();

    // ---- Every theme: Home and the logger ----
    for (final p in ThemeRegistry.all) {
      await tester.runAsync(() => c().read(storeActionsProvider).equipTheme(p.id));
      h.router.go(Routes.home);
      await h.wait(1500);
      await h.scrollToTop();
      await h.wait(800);
      await h.shot('theme-${p.id}-home');
      h.router.push(Routes.workout);
      await h.wait(1500);
      await h.scrollToTop();
      await h.wait(600);
      await h.shot('theme-${p.id}-logger');
      h.router.pop();
      await h.wait(800);
    }
    await tester.runAsync(() => c().read(storeActionsProvider).equipTheme('mint_dark'));
    h.router.go(Routes.home);
    await h.wait(1200);

    // ---- The store ----
    await h.tap(find.byKey(const ValueKey('home-credits-chip')));
    await h.waitFor(find.byKey(const ValueKey('store-screen')), scroll: false);
    await h.wait(1600);
    await h.shot('store-1-top');
    for (final (i, tab) in ['spotters', 'gear', 'themes', 'profile', 'boosts', 'rewards'].indexed) {
      await h.tap(find.byKey(ValueKey('store-tab-$tab')));
      await h.wait(900);
      await h.shot('store-${i + 2}-$tab');
    }
    await h.tap(find.byKey(const ValueKey('store-tab-today')));
    await h.wait(600);
    await h.scrollToTop();
    await h.tap(find.byKey(const ValueKey('how-to-earn')));
    await h.wait(1000);
    await h.shot('store-how-to-earn');
    await closeSheet();
    await h.wait(800);

    // ---- The live preview of a premium pack ----
    h.router.push(Routes.storePreview('neon_arena'));
    await h.wait(2500);
    await h.shot('preview-home');
    await h.tap(find.byKey(const ValueKey('preview-tab-logger')));
    await h.wait(2500);
    await h.shot('preview-logger');
    h.router.pop();
    await h.wait(1200);

    // ---- A purchase: Spotter's protein shaker ----
    final cap = find.byKey(const ValueKey('store-item-cos:shaker'));
    await h.scrollToTop();
    await h.tap(find.byKey(const ValueKey('store-tab-gear')));
    await h.waitFor(cap);
    await tester.ensureVisible(cap);
    await h.wait(500);
    await h.tap(cap);
    await h.wait(1000);
    await h.shot('purchase-1-confirm');
    await h.tap(find.byKey(const ValueKey('purchase-confirm')));
    await h.wait(500);
    await h.shot('purchase-2-coins');
    await h.wait(1800);
    await h.shot('purchase-3-unlocked');
    await h.tap(find.byKey(const ValueKey('unlock-equip')));
    await h.wait(1200);
    await tester.ensureVisible(cap);
    await h.wait(600);
    await h.shot('purchase-4-worn');

    // ---- A real-life reward ----
    final movie = find.text('Movie night');
    await h.scrollToTop();
    await h.tap(find.byKey(const ValueKey('store-tab-rewards')));
    await h.waitFor(movie);
    await tester.ensureVisible(movie);
    await h.wait(400);
    await h.tap(movie);
    await h.wait(1000);
    await h.shot('reward-1-confirm');
    await h.tap(find.byKey(const ValueKey('purchase-confirm')));
    await h.wait(2400);
    await h.shot('reward-2-enjoy');
    await h.tap(find.byKey(const ValueKey('unlock-done')));
    await h.wait(800);
    await h.tap(find.byKey(const ValueKey('reward-add')));
    await h.wait(900);
    await h.shot('reward-3-editor');
    await closeSheet();
    await h.wait(700);
    h.router.push(Routes.rewardHistory);
    await h.wait(1200);
    await h.shot('reward-4-history');
    h.router.pop();
    await h.wait(600);

    // ---- The wallet ----
    h.router.push(Routes.wallet);
    await h.wait(1400);
    await h.shot('wallet-1-all');
    await h.tap(find.byKey(const ValueKey('wallet-filter-spent')));
    await h.wait(800);
    await h.shot('wallet-2-spent');
    h.router.go(Routes.home);
    await h.wait(1200);

    // ---- Home's chip, Profile's entry, Settings → Appearance ----
    await h.shot('home-credits-chip');
    h.router.go(Routes.profile);
    await h.wait(1400);
    await h.shot('profile-store-entry');
    h.router.push(Routes.settings);
    await h.wait(1000);
    await h.tap(find.byKey(const ValueKey('settings-appearance')));
    await h.waitFor(find.byKey(const ValueKey('appearance-card')));
    await tester.ensureVisible(find.byKey(const ValueKey('appearance-card')));
    await h.wait(700);
    await h.shot('settings-appearance');
    h.router.go(Routes.home);
    await h.wait(1000);

    // ---- Finish the workout: the credits step comes last ----
    h.router.push(Routes.workout);
    await h.wait(1200);
    await h.scrollToTop();
    await h.tap(find.text('Finish'));
    await h.confirmFinish();
    await h.settle(6);
    if (find.text('Update routine?').evaluate().isNotEmpty) await h.tap(find.byKey(const ValueKey('keep-routine')));
    await h.waitForSummary();
    final end = DateTime.now().add(const Duration(seconds: 90));
    while (DateTime.now().isBefore(end) && find.byKey(const ValueKey('credits-step')).evaluate().isEmpty) {
      await h.settle(3);
      if (find.byKey(const ValueKey('rank-up-continue')).evaluate().isNotEmpty) {
        await tester.tapAt(const Offset(200, 400));
      } else if (find.byKey(const ValueKey('after-continue')).evaluate().isNotEmpty) {
        await tester.tap(find.byKey(const ValueKey('after-continue')));
      } else if (find.byKey(const ValueKey('rank-sequence')).evaluate().isNotEmpty) {
        await tester.tap(find.byKey(const ValueKey('rank-sequence')));
      }
      await h.wait(400);
    }
    expect(find.byKey(const ValueKey('credits-step')), findsOneWidget, reason: 'the credits step after a workout that earned some');
    await h.wait(2600);
    await h.shot('after-credits');
    await h.tap(find.byKey(const ValueKey('after-continue')));
    await h.wait(1200);
    await h.expectNoLoggedErrors();
  });
}
