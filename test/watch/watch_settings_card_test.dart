import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/platform/platform_words.dart';
import 'package:spotter/core/theme/app_theme.dart';
import 'package:spotter/features/watch/data/watch_channel.dart';
import 'package:spotter/features/watch/data/watch_sync.dart';
import 'package:spotter/features/watch/presentation/watch_settings_card.dart';

void main() {
  tearDown(() => PlatformWords.debugAndroid = null);

  Future<String> show(WidgetTester tester, {required bool android, required WatchStatus status}) async {
    PlatformWords.debugAndroid = android;
    tester.view.physicalSize = const Size(360, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer(overrides: [watchSettingsProvider.overrideWith((ref) => Stream.value(const WatchSettings()))]);
    addTearDown(c.dispose);
    c.read(watchStatusProvider.notifier).set(status);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(theme: buildAppTheme(), home: const Scaffold(body: SingleChildScrollView(child: WatchSettingsCard()))),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    return tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? '').join('\n');
  }

  const states = [WatchStatus(supported: true), WatchStatus(supported: true, paired: true), WatchStatus(supported: true, paired: true, installed: true), WatchStatus(supported: true, paired: true, installed: true, reachable: true)];

  testWidgets('Android speaks of a Wear OS watch and never of Apple', (tester) async {
    final titles = <String>{};
    for (final s in states) {
      final text = await show(tester, android: true, status: s);
      expect(text, isNot(contains(RegExp('Apple|iPhone|Low Power'))));
      titles.add(text.split('\n').first);
    }
    expect(titles, ['No watch connected', 'Not on your watch yet', 'Ready', 'Connected']);
  });

  testWidgets('the iPhone keeps its words', (tester) async {
    expect(await show(tester, android: false, status: states.first), startsWith('No Apple Watch'));
    expect(await show(tester, android: false, status: states.last), contains('updates to this iPhone'));
  });
}
