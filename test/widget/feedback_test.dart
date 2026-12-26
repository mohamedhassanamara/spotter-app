// Settings → Send feedback: everything that goes is shown first, and nothing goes by itself.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';
import 'package:spotter/core/diagnostics/error_log.dart';
import 'package:spotter/core/theme/app_theme.dart';
import 'package:spotter/features/settings/domain/feedback_text.dart';
import 'package:spotter/features/settings/presentation/feedback_screen.dart';

void main() {
  test('the message is the words, the version and the system', () {
    expect(feedbackText('  It froze. ', version: '1.0.0 (1)', system: 'ios 27'), 'It froze.\n\n· Spotter Beta 1.0.0 (1)\n· ios 27');
  });

  test('the log leaves the phone\'s folders out and stops at the newest ones', () {
    final e = [
      for (var i = 0; i < 30; i++)
        ErrorEntry(at: DateTime(2026, 1, 1, 0, i), source: 'caught', error: 'Cannot open /private/var/mobile/Containers/Data/Application/AB-12/Documents/spotter.sqlite, code $i', stack: '#0 main (package:spotter/main.dart:1)', route: '/home'),
    ];
    final log = feedbackLog(e);
    expect(log, isNot(contains('/var/')));
    expect(log, isNot(contains('AB-12')));
    expect(log, contains('spotter.sqlite, code 29'));
    expect('code '.allMatches(log).length, 20);
    expect(log.indexOf('code 29'), lessThan(log.indexOf('code 28')));
  });

  testWidgets('nothing is sent until asked; then only what is on the page', (tester) async {
    final sent = <ShareParams>[];
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        theme: buildAppTheme(),
        home: FeedbackScreen(pickImage: () async => XFile('/nowhere/shot.png'), share: (p) async => sent.add(p)),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const ValueKey('feedback-send')));
    await tester.pump();
    expect(sent, isEmpty, reason: 'there is nothing to send yet');

    await tester.enterText(find.byKey(const ValueKey('feedback-text')), 'The timer is hard to read');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('feedback-picture')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Change the screenshot'), findsOneWidget);
    expect(sent, isEmpty);

    await tester.tap(find.byKey(const ValueKey('feedback-send')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(sent, hasLength(1));
    expect(sent.single.text, startsWith('The timer is hard to read'));
    expect(sent.single.files!.map((f) => f.path), ['/nowhere/shot.png']);
  });
}
