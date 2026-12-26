import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/domain/muscles.dart';
import 'package:spotter/core/theme/stage_palette.dart';
import 'package:spotter/core/three/mesh.dart';
import 'package:spotter/core/three/raster.dart';
import 'package:spotter/features/tutorials/three/lifts.dart';
import 'package:spotter/features/tutorials/three/stage.dart';

/// Pictures of every lift from start to end, to look at while working on them: `SHEET=<png> flutter test test/three/lifts_sheet_test.dart`.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final out = Platform.environment['SHEET'], only = Platform.environment['LIFT'], turn = double.tryParse(Platform.environment['YAW'] ?? '');
  testWidgets('lift sheet', (t) async {
    await t.runAsync(() async {
      final targets = _targets();
      final light = await Light.load(), body = await Mesh.load('assets/three/body.bin');
      final lifts = [for (final l in Lift.all) if (only == null || only.split(',').contains(l.id)) l];
      const cols = 3;
      final w = 520.0;
      final rec = ui.PictureRecorder(), c = Canvas(rec);
      c.drawColor(const Color(0xFF0C0B0A), BlendMode.src);
      for (final (r, l) in lifts.indexed) {
        final stage = Stage(l, body, works: targets[l.id]?.$1 ?? {}, helps: targets[l.id]?.$2 ?? {});
        for (var k = 0; k < cols; k++) {
          c.save();
          c.translate(k * w, r * w);
          c.clipRect(Offset.zero & Size(w, w));
          stage.paint(c, Size(w, w), light, t: k / (cols - 1), yaw: turn, pitch: turn == null ? null : 0.02, colors: sheetColors);
          c.restore();
        }
        debugPrint('${l.id} reach error ${stage.rig.reachError.toStringAsFixed(4)}');
      }
      final img = await rec.endRecording().toImage((w * cols).round(), (w * lifts.length).round());
      File(out!).writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  }, skip: out == null);
}

/// What each exercise trains, straight from the library file.
Map<String, (Set<Muscle>, Set<Muscle>)> _targets() => {
      for (final e in (jsonDecode(File('assets/library/library.json').readAsStringSync()) as Map)['exercises'] as List)
        (e as Map)['id'] as String: (
          {for (final MapEntry(:key, :value) in (e['targets'] as Map).entries) if ((value as num) >= 1) ?Muscle.fromKey(key as String)},
          {for (final MapEntry(:key, :value) in (e['targets'] as Map).entries) if ((value as num) < 1) ?Muscle.fromKey(key as String)},
        ),
    };

final sheetColors = StageColors.of(light: false, work: const Color(0xFFFF6A2B));
