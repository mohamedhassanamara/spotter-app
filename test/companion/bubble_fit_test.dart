import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/theme/app_theme.dart';
import 'package:spotter/features/companion/presentation/spotter_strip.dart';

/// Spotter's bubble shows the whole line: a long line gets smaller text (and the lines the bubble has room for), never cut.
void main() {
  const long = "Rest's over. Smith Machine Overhead Shoulder Press, 60 kg × 5, let's move.";

  Future<RenderParagraph> pumpBubble(WidgetTester tester, {required double width, required double height, String text = long}) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(body: Center(child: SizedBox(width: width, height: height, child: SpotterBubble(text: text)))),
    ));
    return tester.renderObject<RenderParagraph>(find.descendant(of: find.byKey(const ValueKey('spotter-bubble-text')), matching: find.byType(RichText)));
  }

  testWidgets('a long line in the logger strip fits without an ellipsis', (tester) async {
    final p = await pumpBubble(tester, width: 300, height: 56);
    expect(p.didExceedMaxLines, isFalse, reason: 'the whole line shows');
    expect(p.size.height, lessThanOrEqualTo(56 - 12 + 0.5));
  });

  testWidgets('a short line keeps the normal size', (tester) async {
    final p = await pumpBubble(tester, width: 300, height: 56, text: "Let's go.");
    expect((p.text as TextSpan).style?.fontSize, 13.5);
  });

  test('fitBubbleText shrinks until it fits and uses the room for more lines', () {
    const style = TextStyle(fontSize: 13.5, height: 1.25);
    final roomy = fitBubbleText(long, style, maxWidth: 260, maxHeight: 80, maxLines: 2);
    expect(roomy.lines, greaterThanOrEqualTo(3));
    final tight = fitBubbleText(long, style, maxWidth: 200, maxHeight: 34, maxLines: 2);
    expect(tight.fontSize, lessThan(13.5));
  });
}
