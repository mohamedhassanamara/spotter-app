import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:spotter/core/theme/app_theme.dart';
import 'package:spotter/router.dart';

void main() {
  testWidgets('an ordinary page slides in over a few frames, and can be swiped back', (tester) async {
    final r = GoRouter(routes: [
      GoRoute(path: '/', pageBuilder: (_, s) => screenPage(s, const Scaffold(body: Text('below')))),
      GoRoute(path: '/b', pageBuilder: (_, s) => screenPage(s, const Scaffold(body: Text('above')))),
    ]);
    addTearDown(r.dispose);
    await tester.pumpWidget(MaterialApp.router(theme: buildAppTheme().copyWith(platform: TargetPlatform.iOS), routerConfig: r));
    r.push('/b');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.getTopLeft(find.text('above')).dx, inExclusiveRange(1, 800), reason: 'on its way, not already there');
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('above')).dx, 0);
    await tester.flingFrom(const Offset(5, 300), const Offset(500, 0), 1500);
    await tester.pumpAndSettle();
    expect(find.text('above'), findsNothing);
  });

  test('every route names its page: go_router would build one without a transition', () {
    final source = File('lib/router.dart').readAsStringSync();
    expect(RegExp(r'(?<![A-Za-z])builder:').allMatches(source.substring(source.indexOf('GoRouter buildRouter'))), isEmpty);
  });
}
