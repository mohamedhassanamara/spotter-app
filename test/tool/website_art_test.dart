import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/cardio/domain/engine_rank.dart';
import 'package:spotter/features/cardio/presentation/engine_orb.dart';
import 'package:spotter/features/companion/rig/mascot_painter.dart';
import 'package:spotter/features/companion/rig/mascot_pose.dart';
import 'package:spotter/features/companion/rig/mascot_skins.dart';
import 'package:spotter/features/gamification/domain/achievement_tracks.dart';
import 'package:spotter/features/gamification/domain/achievements.dart';
import 'package:spotter/features/gamification/presentation/achievement_badge.dart';
import 'package:spotter/features/ranks/domain/ranks.dart';
import 'package:spotter/features/ranks/presentation/rank_badge.dart';
import 'package:spotter/features/store/domain/seasons.dart';
import 'package:spotter/features/store/domain/store_catalog.dart';
import 'package:spotter/features/store/presentation/season_screens.dart';

import '../golden/golden_helpers.dart';

/// The website's emblems, Engine forms, badges, Spotters, gear and seasons, drawn by the app itself so the two never differ. Writes PNGs with a clear
/// background to WEBSITE_ART (a folder); tool/website_art.sh turns them into the site's WebP files. Skipped without it.
void main() {
  final out = Platform.environment['WEBSITE_ART'];

  testWidgets('website art', (tester) async {
    await loadGoldenFonts();
    Future<void> save(String name, Size size, void Function(Canvas) paint) async => tester.runAsync(() async {
          final rec = ui.PictureRecorder();
          paint(Canvas(rec));
          final img = await rec.endRecording().toImage(size.width.toInt(), size.height.toInt());
          final f = File('$out/$name.png')..createSync(recursive: true);
          f.writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        });
    Future<void> widget(String name, Widget child, Size size) async {
      final key = GlobalKey();
      await tester.pumpWidget(MaterialApp(
        home: Center(child: RepaintBoundary(key: key, child: SizedBox.fromSize(size: size, child: Center(child: child)))),
      ));
      await tester.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final f = File('$out/$name.png')..createSync(recursive: true);
        f.writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      });
    }

    // Room around the emblems for wings, wreaths and glow.
    for (final t in Tier.values) {
      for (var d = 1; d <= 3; d++) {
        if (t == Tier.immortal && d > 1) continue;
        await save('ranks/${t.name}-$d', const Size(480, 520), (c) {
          c.translate(48, 52);
          EmblemPainter(tier: t, division: t == Tier.immortal ? 0 : d).paint(c, const Size(384, 416));
        });
      }
    }
    // The Engine's seven forms, with the orbits of level II, at a moment when the flames stand tall.
    await tester.runAsync(EngineOrbPainter.preload);
    for (final t in EngineTier.values) {
      await save('engine/${t.name}', const Size(552, 552), (c) {
        c.scale(3);
        c.translate(-8, -8);
        EngineOrbPainter(shader: EngineOrbPainter.newShader(), tier: t, level: t == EngineTier.supernova ? null : 2, heat: 0, t: () => 2.22, gauge: false).paint(c, const Size(200, 200));
      });
    }
    for (final concept in MascotConcept.values) {
      for (final skin in <MascotSkin?>[null, ...MascotSkin.values]) {
        for (final s in [MascotState.idle, MascotState.hyped]) {
          await save('spotters/${concept.name}-${skin?.name ?? 'original'}${s == MascotState.hyped ? '-hyped' : ''}', const Size(360, 360), (c) {
            MascotPainter(concept: concept, pose: MascotPose.of(s), outfit: MascotOutfit.none.withSkin(skin?.id), effectT: 0.3).paint(c..translate(24, 40), const Size(312, 312));
          });
        }
      }
      await save('spotters/${concept.name}-geared', const Size(360, 360), (c) {
        final all = MascotOutfit(gear: {for (final g in StoreCatalog.cosmetics) if (g.slot != CosmeticSlot.top) g.id});
        MascotPainter(concept: concept, pose: MascotPose.of(MascotState.idle), outfit: all, effectT: 0.3).paint(c..translate(24, 40), const Size(312, 312));
      });
    }
    final defs = [
      for (final j in ((jsonDecode(File('assets/achievements.json').readAsStringSync()) as Map<String, dynamic>)['achievements'] as List<dynamic>).cast<Map<String, dynamic>>()) AchievementDef.fromJson(j),
    ];
    for (final t in buildTracks([for (final d in defs) TrackStep(d, null, 0)])) {
      for (var i = 1; i <= t.stages; i++) {
        await widget('achievements/${t.id}-$i', AchievementBadge(track: t, stage: i, size: 130), const Size(160, 170));
      }
    }
    for (var i = 0; i < 4; i++) {
      await widget('seasons/chest-$i', ChestArt(color: chestColor(i), size: 120), const Size(130, 130));
      await widget('seasons/season-${i + 1}', SeasonScene(quarter: i + 1, look: SeasonLook(Season(2026, i + 1)), ground: const Color(0xFF13161B)), const Size(360, 220));
    }
  }, skip: out == null);
}
