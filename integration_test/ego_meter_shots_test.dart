import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/features/store/data/claims_repository.dart';
import 'package:spotter/features/store/data/store_repository.dart';
import 'package:spotter/features/store/domain/credit_rules.dart';
import 'package:spotter/features/store/domain/ego_penalty.dart';
import 'package:spotter/features/store/domain/rewards.dart';
import 'package:spotter/features/store/presentation/ego_meter.dart';
import 'package:spotter/router.dart';

import 'experience_support.dart';
import 'harness.dart';

/// The Ego Meter on Home at each level, its rules sheet, the summary results, and the workout-based boosts in the inventory.
///   flutter test integration_test/ego_meter_shots_test.dart -d SIM --dart-define=SHOTS_DIR=$PWD/docs/store/shots/ego
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('Ego Meter and workout boosts', (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh();
    await h.onboard();
    await seedExperience(h);
    await h.wait(1200);
    final store = StoreRepository(h.db!);

    Future<void> homeAt(int points) async {
      await tester.runAsync(() => store.saveEgoPenalty(EgoPenaltyState(points: points)));
      h.router.go(Routes.home);
      await h.wait(1200);
      await h.scrollToTop();
      await h.waitFor(find.byKey(const ValueKey('ego-penalty-card')));
      await tester.ensureVisible(find.byKey(const ValueKey('ego-penalty-card')));
      await h.wait(1400);
    }

    for (final p in [0, 2, 4, 6, 9]) {
      await homeAt(p);
      await h.shot('ego-home-$p');
    }
    await h.tap(find.byKey(const ValueKey('ego-penalty-card')));
    await h.wait(900);
    await h.shot('ego-rules-sheet');
    Navigator.of(tester.element(find.byType(Scaffold).first), rootNavigator: true).pop();
    await h.wait(600);
    await tester.runAsync(() => store.saveEgoPenalty(const EgoPenaltyState()));

    // The summary results, side by side.
    Navigator.of(tester.element(find.byType(Scaffold).first), rootNavigator: true).push(MaterialPageRoute<void>(
          builder: (context) => Scaffold(
            appBar: AppBar(title: const Text('Summary results')),
            body: ListView(padding: const EdgeInsets.all(16), children: const [
              EgoMeterResult(egoSets: 2, before: 3, after: 5),
              SizedBox(height: 12),
              EgoMeterResult(egoSets: 1, before: 7, after: 8, xpLost: 25, creditsLost: 5),
              SizedBox(height: 12),
              EgoMeterResult(egoSets: 0, before: 3, after: 1),
              SizedBox(height: 12),
              EgoMeterResult(egoSets: 0, before: 1, after: 0),
            ]),
          ),
        ));
    await h.wait(2200);
    await h.shot('ego-summary-results');
    await h.scrollToTop();
    await tester.drag(find.byType(ListView).last, const Offset(0, -500));
    await h.wait(1200);
    await h.shot('ego-summary-results-2');
    Navigator.of(tester.element(find.byType(Scaffold).first), rootNavigator: true).pop();
    await h.wait(600);

    // Workout boosts: held in the inventory, and one running.
    await tester.runAsync(() => ClaimsRepository(h.db!).claim(
          'level:20',
          RewardBundle(items: [Consumable.boost2.id, Consumable.boost3.id, Consumable.boost15.id]),
          reason: CreditReason.levelReward,
          note: 'Level 20',
          at: DateTime.now(),
        ));
    h.router.push(Routes.inventory);
    await h.wait(1500);
    await h.shot('boosts-inventory');
    await h.tap(find.byKey(const ValueKey('inventory-boost:x2_2w')));
    await h.wait(900);
    await h.shot('boosts-use-sheet');
    await h.tap(find.text('Start it now'));
    await h.wait(1200);
    await h.shot('boosts-running');
    h.router.go(Routes.store);
    await h.wait(1500);
    await h.tap(find.byKey(const ValueKey('store-tab-boosts')));
    await h.waitFor(find.byKey(const ValueKey('store-item-boost:x2_2w')));
    await h.wait(900);
    await h.shot('boosts-store');
    await h.expectNoLoggedErrors();
  });
}
