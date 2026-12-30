import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/library/domain/gear.dart';
import 'package:spotter/features/library/presentation/gear_icon.dart';

/// Every equipment drawing, on a dark and a light tile. LOOK=<folder> writes the picture.
void main() {
  testWidgets('every piece of gear draws', (t) async {
    t.view.physicalSize = const Size(1440, 1300);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    Widget sheet(Color tile, Color ink) => ColoredBox(
          color: tile,
          child: Wrap(children: [
            for (final g in Gear.values)
              SizedBox(width: 120, height: 150, child: Column(children: [const SizedBox(height: 10), GearIcon(g, size: 104), Text(g.name, style: TextStyle(color: ink, fontSize: 13))])),
          ]),
        );
    await t.pumpWidget(MaterialApp(
        home: SingleChildScrollView(child: RepaintBoundary(key: key, child: Column(children: [sheet(const Color(0xFF23252B), Colors.white), sheet(const Color(0xFFE9EDF0), Colors.black)])))));
    expect(t.takeException(), isNull);
    final folder = Platform.environment['LOOK'];
    if (folder == null) return;
    await t.runAsync(() async {
      final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
      File('$folder/gear.png').writeAsBytesSync((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  });
}
