import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/theme/tokens.dart';
import 'package:spotter/features/store/presentation/cosmetic_art.dart';

/// Pumps every cover and special border. With COSMETIC_SHEET (a PNG path) set, also writes a contact sheet of them for review.
void main() {
  final out = Platform.environment['COSMETIC_SHEET'];

  Widget sheet(GlobalKey key) {
    final t = SpotterTokens.mintDark;
    Widget cell(double w, double h, Widget child) => Padding(padding: const EdgeInsets.all(4), child: SizedBox(width: w, height: h, child: child));
    Widget covers(double w, double h) => Wrap(children: [for (final id in coverIds) cell(w, h, CoverArt(id: id, animate: false))]);
    Widget borders(String? Function(int) id, int count) => Wrap(
      children: [
        for (var i = 0; i < count; i++)
          cell(
            156,
            156,
            Center(
              child: SpecialBorder(id: id(i), size: 140, animate: false, child: ColoredBox(color: t.raised)),
            ),
          ),
      ],
    );
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: RepaintBoundary(
          key: key,
          child: ColoredBox(
            color: t.background,
            child: SizedBox(
              width: 1312,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  covers(320, 180),
                  covers(320, 145),
                  covers(156, 195),
                  borders((i) => borderIds[i], borderIds.length),
                  borders((i) => i == 0 ? null : 'border:unknown', 2),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('every cover and border paints', (tester) async {
    tester.view
      ..physicalSize = const Size(1320, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(sheet(key));
    expect(tester.takeException(), isNull);
    expect(find.byType(CoverArt), findsNWidgets(coverIds.length * 3));
    expect(find.byType(SpecialBorder), findsNWidgets(borderIds.length + 2));
    // the unknown cover falls back too
    await tester.pumpWidget(const Directionality(textDirection: TextDirection.ltr, child: SizedBox(width: 100, height: 60, child: CoverArt(id: 'cover:nope'))));
    expect(tester.takeException(), isNull);

    if (out == null) return;
    await tester.pumpWidget(sheet(key));
    await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await boundary.toImage();
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File(out).writeAsBytesSync(png!.buffer.asUint8List());
    });
  });

  testWidgets('animated pieces tick without errors and stop when animations are disabled', (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Wrap(
          children: [
            for (final id in coverIds) SizedBox(width: 160, height: 90, child: CoverArt(id: id)),
            for (final id in borderIds) SpecialBorder(id: id, size: 80, child: const SizedBox.expand()),
          ],
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
    expect(tester.hasRunningAnimations, isTrue);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Wrap(
            children: [
              for (final id in coverIds) SizedBox(width: 160, height: 90, child: CoverArt(id: id)),
              for (final id in borderIds) SpecialBorder(id: id, size: 80, child: const SizedBox.expand()),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });
}
