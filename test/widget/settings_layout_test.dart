import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/providers.dart' show databaseProvider;
import 'package:spotter/core/theme/app_theme.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/settings/presentation/cardio_settings_card.dart';
import 'package:spotter/features/settings/presentation/gym_equipment_card.dart';
import 'package:spotter/features/settings/presentation/leg_days_card.dart';
import 'package:spotter/features/watch/data/watch_link.dart';
import 'package:spotter/features/watch/data/watch_providers.dart';
import 'package:spotter/features/watch/presentation/watch_settings_card.dart';

/// Every text in [finder] is wide enough to read: a status line squeezed into a near-zero-width column (one letter per line) is the failure.
void _expectReadable(WidgetTester tester, {double minWidth = 100}) {
  for (final e in find.byType(Text).evaluate()) {
    final t = e.widget as Text;
    final s = t.data ?? t.textSpan?.toPlainText() ?? '';
    if (s.length < 25) continue; // a status sentence, not a label
    final box = e.renderObject! as RenderBox;
    expect(box.size.width, greaterThan(minWidth), reason: '"$s" is ${box.size.width.round()} pt wide');
  }
}

/// Drift closes its query streams on a zero-length timer when the tree goes away: let that run inside the test, before it ends.
Future<void> _end(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 5));
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  for (final width in [375.0, 430.0]) {
    for (final scale in [1.0, 1.5]) {
      group('Settings cards at ${width.round()} pt, text ×$scale', () {
        Future<void> pump(WidgetTester tester, Widget card, {FakeWatchLink? link}) async {
          final db = AppDatabase(NativeDatabase.memory());
          addTearDown(() => tester.runAsync(db.close));
          tester.view.physicalSize = Size(width, 900) * tester.view.devicePixelRatio;
          addTearDown(tester.view.resetPhysicalSize);
          await tester.pumpWidget(ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              cardioHealthSourceProvider.overrideWithValue(FakeCardioHealthSource()),
              watchLinkProvider.overrideWithValue(link ?? FakeWatchLink()),
            ],
            child: MaterialApp(
              theme: buildAppTheme(),
              builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
              home: Scaffold(body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: card)),
            ),
          ));
          await tester.pump(const Duration(milliseconds: 300));
          await tester.pump(const Duration(milliseconds: 300));
        }

        for (final state in [
          (name: 'installed and reachable', status: const WatchStatus(supported: true, paired: true, appInstalled: true, reachable: true, activated: true)),
          (name: 'not installed', status: const WatchStatus(supported: true, paired: true, appInstalled: false, activated: true)),
          (name: 'not paired', status: const WatchStatus(supported: true, activated: true)),
        ]) {
          testWidgets('Apple Watch card, ${state.name}: no overflow, readable status', (tester) async {
            final link = FakeWatchLink()..current = state.status;
            await pump(tester, const WatchSettingsCard(), link: link);
            expect(tester.takeException(), isNull);
            final status = tester.getSize(find.byKey(const ValueKey('watch-state')));
            expect(status.width, greaterThan(150), reason: 'the status line is ${status.width.round()} pt wide');
            _expectReadable(tester);
            await _end(tester);
          });
        }

        for (final card in <(String, Widget)>[('Cardio', const CardioSettingsCard()), ('Leg days', const LegDaysCard()), ('Gym equipment', const GymEquipmentCard())]) {
          testWidgets('${card.$1} card: no overflow, readable text', (tester) async {
            await pump(tester, card.$2);
            expect(tester.takeException(), isNull);
            _expectReadable(tester);
            await _end(tester);
          });
        }
      });
    }
  }
}
