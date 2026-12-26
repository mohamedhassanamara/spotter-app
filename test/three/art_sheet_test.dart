import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/domain/muscles.dart';
import 'package:spotter/features/ranks/data/body_map.dart';
import 'package:spotter/features/ranks/domain/ranks.dart';
import 'package:spotter/features/ranks/presentation/anatomy_graph.dart';
import 'package:spotter/features/ranks/presentation/rank_badge.dart';

/// Renders the rank body at phone width: `BODY=<png> flutter test test/three/art_sheet_test.dart`.
void main() {
  final out = Platform.environment['BODY'];
  testWidgets('body sheet', (t) async {
    t.view.physicalSize = const Size(402 * 3, 470 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final map = BodyMap.parse(File('assets/body_map.json').readAsStringSync());
    // Typical ranks after some months of training; BODY_ALL=1 shows every tier instead.
    final tiers = Platform.environment['BODY_ALL'] != null
        ? {for (final m in Muscle.values) m: m.index % 9}
        : {for (final m in Muscle.values) m: const {Muscle.upperChest, Muscle.lowerChest, Muscle.lats, Muscle.quadriceps, Muscle.triceps, Muscle.frontDelt}.contains(m) ? 3 : const {Muscle.adductors, Muscle.abductors, Muscle.forearms, Muscle.rearDelt, Muscle.calves, Muscle.lowerBack}.contains(m) ? 1 : 2};
    await t.runAsync(() async {
      for (final (v, n) in [(map.front, 'front'), (map.back, 'back')]) {
        final codec = await ui.instantiateImageCodec(File('assets/body_light_$n.png').readAsBytesSync());
        v.light.value = (await codec.getNextFrame()).image;
      }
    });
    final key = GlobalKey();
    await t.pumpWidget(ProviderScope(
      overrides: [bodyMapProvider.overrideWith((ref) => map)],
      child: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: RepaintBoundary(
            key: key,
            child: ColoredBox(
              color: const Color(0xFF0C0B0A),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: AnatomyGraph(
                  mode: BodyGraphMode.ranks,
                  scores: {for (final e in tiers.entries) e.key: RankScore(e.value * 3.0)},
                  volume: const {},
                  onTap: (_, _) {},
                ),
              ),
            ),
          ),
        ),
      ),
    ));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.runAsync(() async {
      final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 5);
      File(out!).writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  }, skip: out == null);

  final badges = Platform.environment['BADGES'];
  test('badge sheet', () async {
    final rec = ui.PictureRecorder(), c = Canvas(rec);
    c.drawColor(const Color(0xFF0C0B0A), BlendMode.src);
    void badge(Offset at, double w, Tier? t, int d, {double phase = 0, double sweep = 0}) {
      c.save();
      c.translate(at.dx, at.dy);
      EmblemPainter(tier: t, division: d, phase: phase, sweep: sweep).paint(c, Size(w, w * RankBadge.aspect));
      c.restore();
    }

    for (var i = 0; i < 10; i++) {
      final t = i == 0 ? null : Tier.values[i - 1];
      badge(Offset(20 + (i % 5) * 410.0, 20 + (i ~/ 5) * 450.0), 380, t, i == 0 || i == 9 ? 0 : (i - 1) % 3 + 1);
      // The size on Home and in lists, at 3 pixels per point.
      badge(Offset(30 + i * 204.0, 940), 150, t, i == 0 || i == 9 ? 0 : 3);
      badge(Offset(60 + i * 204.0, 1130), 84, t, i == 0 || i == 9 ? 0 : 2);
    }
    final img = await rec.endRecording().toImage(2080, 1240);
    File(badges!).writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
  }, skip: badges == null);
}
