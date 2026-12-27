import 'dart:convert';
import 'dart:ui';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path_parsing/path_parsing.dart';

import '../../../core/domain/muscles.dart';
import '../domain/body_regions.dart';

/// One drawable part of the anatomical map (a slug's path on one side of one view).
class BodyPart {
  BodyPart({required this.slug, required this.path, this.muscle}) : role = roleForSlug(slug);

  final String slug;
  final Path path;
  final RegionRole role;
  final Muscle? muscle;
}

class BodyView {
  BodyView(this.parts) : bounds = _union(parts);

  final List<BodyPart> parts;
  final Rect bounds;

  static Rect _union(List<BodyPart> parts) {
    Rect? r;
    for (final p in parts) {
      final b = p.path.getBounds();
      r = r == null ? b : r.expandToInclude(b);
    }
    return r ?? Rect.zero;
  }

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

/// The front and back figures from `assets/body_map.json`, traced by tool/body2d/trace_body.py: one slug per ranking muscle, plus the
/// head, neck, hands, knees, shins and feet.
class BodyMap {
  BodyMap({required this.front, required this.back});

  final BodyView front;
  final BodyView back;

  static BodyMap? _cache;

  static Future<BodyMap> load() async {
    if (_cache != null) return _cache!;
    return _cache = parse(await rootBundle.loadString('assets/body_map.json'));
  }

  BodyView viewFor(Muscle m) => muscleOnBack(m) ? back : front;

  static BodyMap parse(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    BodyView view(String key) {
      return BodyView([
        for (final part in (j[key] as List<dynamic>).cast<Map<String, dynamic>>())
          for (final side in const ['common', 'left', 'right'])
            for (final d in (part[side] as List<dynamic>? ?? const []).cast<String>())
              BodyPart(slug: part['slug'] as String, path: svgPath(d), muscle: bodySlugToMuscle[part['slug']]),
      ]);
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
