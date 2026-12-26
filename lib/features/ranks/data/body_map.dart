import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_parsing/path_parsing.dart';

import '../../../core/domain/muscles.dart';
import '../domain/body_regions.dart';

/// One drawable part of the anatomical map (a slug's path on one side of one view, or a piece of
/// one after splitting).
class BodyPart {
  BodyPart({required this.slug, required this.path, this.muscle}) : role = roleForSlug(slug);

  final String slug;
  final Path path;
  final RegionRole role;
  final Muscle? muscle;
}

class BodyView {
  BodyView({required this.parts, required this.outline, required this.bounds});

  final List<BodyPart> parts;

  /// The whole body, under the muscles.
  final Path outline;

  /// What the lamp does to the figure, as a grey picture over [bounds] (mid grey changes nothing). It arrives a moment after the shapes.
  final ValueNotifier<Image?> light = ValueNotifier(null);

  /// The same width and height in both views, so front and back are drawn at one size.
  final Rect bounds;

  /// Bounds of every part drawn for [m] in this view, or null.
  Rect? boundsOf(Muscle m) {
    Rect? r;
    for (final p in parts) {
      if (p.muscle != m) continue;
      final b = p.path.getBounds();
      r = r == null ? b : r.expandToInclude(b);
    }
    return r;
  }

  Set<Muscle> get muscles => {for (final p in parts) ?p.muscle};
}

/// The front and back figures from `assets/body_map.json` (built by `tool/body2d/build_body.py`).
class BodyMap {
  BodyMap({required this.front, required this.back});

  final BodyView front;
  final BodyView back;

  static BodyMap? _cache;

  static Future<BodyMap> load() async {
    if (_cache != null) return _cache!;
    final map = _cache = parse(await rootBundle.loadString('assets/body_map.json'));
    unawaited(loadLight(map.front, 'front'));
    unawaited(loadLight(map.back, 'back'));
    return map;
  }

  static Future<void> loadLight(BodyView view, String name) async {
    final data = await rootBundle.load('assets/body_light_$name.png');
    final codec = await instantiateImageCodec(data.buffer.asUint8List());
    view.light.value = (await codec.getNextFrame()).image;
  }

  BodyView viewFor(Muscle m) => muscleOnBack(m) ? back : front;

  static BodyMap parse(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    BodyView view(String key) {
      final v = j[key] as Map<String, dynamic>;
      final half = (j['halfWidth'] as num).toDouble();
      return BodyView(
        bounds: Rect.fromLTRB(-half, 96, half, 1343),
        outline: svgPath(v['outline'] as String),
        parts: [
          for (final part in (v['parts'] as List<dynamic>).cast<Map<String, dynamic>>())
            for (final side in const ['left', 'right'])
              for (final d in (part[side] as List<dynamic>).cast<String>())
                BodyPart(slug: part['slug'] as String, path: svgPath(d), muscle: bodySlugToMuscle[part['slug']]),
        ],
      );
    }

    return BodyMap(front: view('front'), back: view('back'));
  }
}

Path svgPath(String d) {
  final proxy = _PathProxy();
  writeSvgPathDataToPath(d, proxy);
  return proxy.path;
}

class _PathProxy extends PathProxy {
  final Path path = Path();

  @override
  void moveTo(double x, double y) => path.moveTo(x, y);

  @override
  void lineTo(double x, double y) => path.lineTo(x, y);

  @override
  void cubicTo(double x1, double y1, double x2, double y2, double x3, double y3) => path.cubicTo(x1, y1, x2, y2, x3, y3);

  @override
  void close() => path.close();
}
