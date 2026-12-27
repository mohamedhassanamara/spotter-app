import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/widgets/common.dart';

void main() {
  testWidgets('AsyncBody: a state that comes back mid-fade does not duplicate keys', (tester) async {
    Widget body(AsyncValue<int> v) => MaterialApp(home: Scaffold(body: AsyncBody<int>(value: v, loading: const Text('loading'), builder: (d) => Text('data $d'))));
    await tester.pumpWidget(body(const AsyncLoading()));
    await tester.pumpWidget(body(const AsyncData(1)));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpWidget(body(const AsyncLoading()));
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(body(const AsyncData(2)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('data 2'), findsOneWidget);
    expect(find.text('loading'), findsNothing);
  });
}
