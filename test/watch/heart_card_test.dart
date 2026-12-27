import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/theme/app_theme.dart';
import 'package:spotter/features/watch/domain/watch_protocol.dart';
import 'package:spotter/features/watch/presentation/heart_card.dart';

void main() {
  Future<void> show(WidgetTester tester, HeartRecord r, {double width = 375, double scale = 1}) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: MediaQuery(data: MediaQueryData(textScaler: TextScaler.linear(scale)), child: Scaffold(body: SingleChildScrollView(child: HeartRecordView(record: r)))),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('the graph, the numbers and the time in zones; no overflow with large text', (tester) async {
    for (final scale in [1.0, 1.3]) {
      await show(tester, const HeartRecord(average: 128, max: 171, kcal: 312, points: [90, 120, 0, 0, 150, 171], zoneSeconds: [60, 600, 900, 300, 5], seconds: 3700), scale: scale);
      expect(tester.takeException(), isNull);
      for (final t in ['128', '171', '312', 'Zone 5', '1:01:40', '15:00']) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      expect(find.bySemanticsLabel(RegExp('from 90 to 171')), findsOneWidget);
    }
  });

  testWidgets('what was not measured is a dash, never a zero', (tester) async {
    await show(tester, const HeartRecord(average: 0, max: 0, kcal: 0, points: [], zoneSeconds: []));
    expect(find.text('—'), findsNWidgets(3));
    expect(find.textContaining('Zone'), findsNothing);
  });

  test('a record survives being stored, and nonsense is no record', () {
    const r = HeartRecord(average: 1, max: 2, kcal: 3, points: [4, 0], zoneSeconds: [5, 6, 7, 8, 9], seconds: 10);
    final b = HeartRecord.decode(r.encode())!;
    expect([b.average, b.max, b.kcal, b.seconds, b.points, b.zoneSeconds], [1, 2, 3, 10, [4, 0], [5, 6, 7, 8, 9]]);
    expect(HeartRecord.decode(null), isNull);
    expect(HeartRecord.decode('2|x'), isNull);
  });
}
