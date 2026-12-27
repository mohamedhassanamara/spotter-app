import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/core/theme/theme_registry.dart';
import 'package:spotter/features/store/data/credits_repository.dart';
import 'package:spotter/features/store/data/store_providers.dart';
import 'package:spotter/features/store/domain/store_catalog.dart';
import 'package:spotter/router.dart';

import 'experience_support.dart';
import 'harness.dart';
import 'logger_helpers.dart';

/// Daily tasks and the deal of the day (docs/store): Home's "Today's tasks", the deal card, buying the deal at its price, and a
/// workout ticking tasks off (their credits in the after-workout credits step).
///   flutter test integration_test/daily_deal_tour_test.dart -d SIM --dart-define=SHOTS_DIR=$PWD/docs/store/shots
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('Daily tasks and deal of the day', (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh();
    await h.onboard();
    await seedExperience(h);
    await h.wait(1200);
    ProviderContainer c() => ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
    await tester.runAsync(() => CreditsRepository(h.db!).debugAdjustTo(5000, DateTime.now()));

    // ---- Home: today's tasks ----
    h.router.go(Routes.home);
    await h.wait(1500);
    await h.waitFor(find.byKey(const ValueKey('daily-tasks')));
    await tester.ensureVisible(find.byKey(const ValueKey('daily-tasks')));
    await h.wait(900);
    await h.shot('daily-1-home-tasks');

    // ---- The store: the deal card, then buying it ----
    h.router.push(Routes.store);
    await h.waitFor(find.byKey(const ValueKey('deal-of-the-day')), scroll: false);
    await h.wait(1500);
    await h.shot('deal-1-store');
    final deal = (await tester.runAsync(() => c().read(dealOfDayProvider.future)))!;
    final item = deal.apply(StoreCatalog.byId(deal.itemId, ThemeRegistry.all)!);
    await h.tap(find.byKey(const ValueKey('deal-of-the-day')));
    await h.wait(1500);
    if (item.kind == StoreItemKind.theme) {
      await h.shot('deal-2-preview');
      await h.tap(find.byKey(const ValueKey('preview-buy')));
      await h.wait(1000);
    }
    await h.shot('deal-3-confirm');
    final before = (await tester.runAsync(() => CreditsRepository(h.db!).balance()))!;
    await h.tap(find.byKey(const ValueKey('purchase-confirm')));
    await h.wait(2600);
    final after = (await tester.runAsync(() => CreditsRepository(h.db!).balance()))!;
    expect(before - after, item.price, reason: 'bought at the deal price');
    expect(item.price, lessThan(item.listPrice!));
    if (find.byKey(const ValueKey('unlock-equip')).evaluate().isNotEmpty) {
      await h.tap(find.byKey(const ValueKey('unlock-later')).evaluate().isNotEmpty ? find.byKey(const ValueKey('unlock-later')) : find.byKey(const ValueKey('unlock-equip')));
    } else if (find.byKey(const ValueKey('unlock-done')).evaluate().isNotEmpty) {
      await h.tap(find.byKey(const ValueKey('unlock-done')));
    }
    await h.wait(1200);
    if (item.kind == StoreItemKind.theme && find.byKey(const ValueKey('theme-preview')).evaluate().isNotEmpty) {
      h.router.pop();
      await h.wait(1000);
    }
    await h.scrollToTop();
    await h.wait(800);
    await h.shot('deal-4-bought');

    // ---- A workout: the tasks it does are paid in the credits step, and ticked on Home ----
    h.router.go(Routes.home);
    await h.wait(800);
    await startPush(h);
    final sets = (await activeSets(h)).values.expand((s) => s).toList();
    for (final s in sets) {
      await checkSet(h, s);
      await h.settle(2);
    }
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
    await h.wait(3200);
    await h.shot('daily-2-credits-step');
    await h.tap(find.byKey(const ValueKey('after-continue')));
    await h.wait(1500);
    h.router.go(Routes.home);
    await h.wait(1500);
    await h.waitFor(find.byKey(const ValueKey('daily-tasks')));
    await tester.ensureVisible(find.byKey(const ValueKey('daily-tasks')));
    await h.wait(900);
    await h.shot('daily-3-home-ticked');
    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
