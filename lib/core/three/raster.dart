import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import 'mesh.dart';

/// The app's own 3D renderer. The CPU turns the model and sorts its triangles, the GPU fills them in one `drawVertices` call.
///
/// Light comes from a light map: a picture of a lit ball. A surface facing left and up takes the colour of the ball's upper left.
/// It costs one texture read per pixel, looks the same on Impeller and in tests, and stays an ordinary Flutter widget: it can
/// fly between pages, fade, clip and sit under text, which a native 3D view cannot.
abstract final class Light {
  static ui.Image? _image;
  static Future<ui.Image>? _loading;
  static const double quarter = 256;

  static ui.Image? get ready => _image;

  static Future<ui.Image> load() => _loading ??= () async {
        final data = await rootBundle.load('assets/three/light.png');
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
        return _image = (await codec.getNextFrame()).image;
      }();
}

/// Turns one [Mesh] into triangles on screen. Keeps its buffers, so a frame allocates only what the engine needs.
class Raster {
  Raster(this.mesh)
      : _view = Float32List(mesh.vertexCount * 3),
        _nrm = Float32List(mesh.vertexCount * 3),
        _xy = Float32List(mesh.vertexCount * 2),
        _uv = Float32List(mesh.vertexCount * 2),
        _color = Int32List(mesh.vertexCount),
        _depth = Int32List(mesh.triangleCount);

  final Mesh mesh;
  final Float32List _view, _nrm, _xy, _uv;
  final Int32List _color, _depth;
  Uint16List _order = Uint16List(0);
  static const _buckets = 4096;
  final _count = Int32List(_buckets + 1);
  Uint16List? _sorted;
  int _visible = 0;

  Float32List? _posed, _posedN;

  /// Bends the body: one 3 × 4 matrix per bone (row by row). Null = the pose the model was made in.
  void pose(Float32List? bones) {
    if (bones == null) {
      _posed = _posedN = null;
      return;
    }
    final m = mesh, p = _posed ??= Float32List(m.vertexCount * 3), n = _posedN ??= Float32List(m.vertexCount * 3);
    for (var i = 0; i < m.vertexCount; i++) {
      final x = m.positions[i * 3], y = m.positions[i * 3 + 1], z = m.positions[i * 3 + 2];
      final a = m.normals[i * 3], b = m.normals[i * 3 + 1], c = m.normals[i * 3 + 2];
      var px = 0.0, py = 0.0, pz = 0.0, nx = 0.0, ny = 0.0, nz = 0.0, total = 0.0;
      for (var k = 0; k < 3; k++) {
        final w = m.boneWeight[i * 3 + k] / 255;
        if (w == 0) continue;
        total += w;
        final o = m.boneIndex[i * 3 + k] * 12;
        px += w * (bones[o] * x + bones[o + 1] * y + bones[o + 2] * z + bones[o + 3]);
        py += w * (bones[o + 4] * x + bones[o + 5] * y + bones[o + 6] * z + bones[o + 7]);
        pz += w * (bones[o + 8] * x + bones[o + 9] * y + bones[o + 10] * z + bones[o + 11]);
        nx += w * (bones[o] * a + bones[o + 1] * b + bones[o + 2] * c);
        ny += w * (bones[o + 4] * a + bones[o + 5] * b + bones[o + 6] * c);
        nz += w * (bones[o + 8] * a + bones[o + 9] * b + bones[o + 10] * c);
      }
      if (total == 0) total = 1;
      final l = math.sqrt(nx * nx + ny * ny + nz * nz);
      p[i * 3] = px / total;
      p[i * 3 + 1] = py / total;
      p[i * 3 + 2] = pz / total;
      n[i * 3] = l == 0 ? a : nx / l;
      n[i * 3 + 1] = l == 0 ? b : ny / l;
      n[i * 3 + 2] = l == 0 ? c : nz / l;
    }
  }

  /// Puts one point somewhere by hand, after [pose] (a cable between two moving things).
  void place(int i, double x, double y, double z, double nx, double ny, double nz) {
    final p = _posed!, n = _posedN!;
    p[i * 3] = x;
    p[i * 3 + 1] = y;
    p[i * 3 + 2] = z;
    n[i * 3] = nx;
    n[i * 3 + 1] = ny;
    n[i * 3 + 2] = nz;
  }

  /// Turns the model by [yaw], then [pitch], and projects it. [scale] is pixels per model unit, [center] where the model's origin
  /// lands. [colors] is the colour of every tag; [surfaces] how every tag takes light. With [edge],
  /// a tag's colour fades into it towards its border: a muscle glows from its middle. [lightYaw]/[lightPitch] move the lamp instead of the model.
  void project({
    required double yaw,
    double pitch = 0,
    required double scale,
    required ui.Offset center,
    required List<ui.Color> colors,
    required List<Surface> surfaces,
    ui.Color? edge,
    double lightYaw = 0,
    double lightPitch = 0,
    double distance = 7,
    double sweep = 0,
    double originY = 0,
    double originX = 0,
    double originZ = 0,
  }) {
    final m = mesh, pos = _posed ?? m.positions, nor = _posedN ?? m.normals;
    final cy = math.cos(yaw), sy = math.sin(yaw), cp = math.cos(pitch), sp = math.sin(pitch);
    final ly = math.cos(lightYaw), lsy = math.sin(lightYaw), lp = math.cos(lightPitch), lsp = math.sin(lightPitch);
    final n = colors.length;
    final er = edge?.r ?? 0, eg = edge?.g ?? 0, eb = edge?.b ?? 0;
    final r = Float64List(n), g = Float64List(n), b = Float64List(n), a = Int32List(n), us = Float64List(n), vs = Float64List(n);
    for (var i = 0; i < n; i++) {
      final c = colors[i];
      r[i] = c.r;
      g[i] = c.g;
      b[i] = c.b;
      a[i] = (c.a * 255).round() << 24;
      us[i] = (surfaces[i].index.isEven ? 0.5 : 1.5) * Light.quarter;
      vs[i] = (surfaces[i].index < 2 ? 0.5 : 1.5) * Light.quarter;
    }
    const half = Light.quarter / 2 - 3;
    for (var i = 0, j = 0; i < m.vertexCount; i++, j += 3) {
      final x = pos[j] - originX, y = pos[j + 1] - originY, z = pos[j + 2] - originZ;
      final x1 = x * cy + z * sy, z1 = z * cy - x * sy;
      final y1 = y * cp - z1 * sp, z2 = y * sp + z1 * cp;
      final k = distance / (distance - z2);
      _view[j] = x1;
      _view[j + 1] = y1;
      _view[j + 2] = z2;
      _xy[i * 2] = center.dx + x1 * k * scale;
      _xy[i * 2 + 1] = center.dy - y1 * k * scale;
      final nx = nor[j] * cy + nor[j + 2] * sy, nz0 = nor[j + 2] * cy - nor[j] * sy;
      final ny = nor[j + 1] * cp - nz0 * sp, nz = nor[j + 1] * sp + nz0 * cp;
      _nrm[j] = nx;
      _nrm[j + 1] = ny;
      _nrm[j + 2] = nz;
      var lx = nx * ly + nz * lsy;
      final lz = nz * ly - nx * lsy;
      var lyy = ny * lp - lz * lsp;
      // The eye sees each spot from a slightly different side, so a flat face catches the lamp as a sweep, not all at once.
      if (sweep > 0) {
        lx += x1 * sweep;
        lyy += y1 * sweep;
        final q = lx * lx + lyy * lyy;
        if (q > 1) {
          final e = 1 / math.sqrt(q);
          lx *= e;
          lyy *= e;
        }
      }
      final q = lx * lx + lyy * lyy;
      if (ny * lsp + lz * lp < 0 && q > 0) {
        final e = 1 / math.sqrt(q);
        lx *= e;
        lyy *= e;
      }
      final t = m.tags[i];
      _uv[i * 2] = us[t] + lx * half;
      _uv[i * 2 + 1] = vs[t] - lyy * half;
      final s = m.shade[i].toDouble();
      var e = 1.0, w = 0.0;
      var f = 0.0;
      if (edge != null) {
        final k = m.core[i] / 255;
        // A lit muscle meets its neighbours in the dark (its light map is brighter than the skin's, hence the factor) and is hottest
        // in the middle.
        final hot = surfaces[t] == Surface.ember;
        e = hot ? k * k * (3 - 2 * k) : 0.35 + 0.65 * k;
        f = (1 - e) * (hot ? 0.80 : 1);
        w = hot ? 0.34 * k * k * k : 0;
      }
      final v = 1 - w;
      _color[i] = a[t] |
          (((r[t] * e + er * f) * v + w) * s).round() << 16 |
          (((g[t] * e + eg * f) * v + w * 0.80) * s).round() << 8 |
          (((b[t] * e + eb * f) * v + w * 0.52) * s).round();
    }
    _sort(cy * cp >= 0);
  }

  /// Back to front, by depth buckets: linear time, no allocation. A model without bones is built in layers (its bone slot says
  /// which): layers go first, depth inside them second, and from behind the layers run the other way.
  void _sort(bool facing) {
    final t = mesh.triangles, nt = mesh.triangleCount;
    if (_order.length != t.length) _order = Uint16List(t.length);
    var lo = double.infinity, hi = -double.infinity;
    for (var i = 2; i < _view.length; i += 3) {
      final z = _view[i];
      if (z < lo) lo = z;
      if (z > hi) hi = z;
    }
    final k = (_buckets - 1) / math.max(hi - lo, 1e-6);
    _count.fillRange(0, _count.length, 0);
    var visible = 0;
    final layers = mesh.layers;
    for (var i = 0; i < nt; i++) {
      final a = t[i * 3], b = t[i * 3 + 1], c = t[i * 3 + 2];
      final area = (_xy[b * 2] - _xy[a * 2]) * (_xy[c * 2 + 1] - _xy[a * 2 + 1]) - (_xy[c * 2] - _xy[a * 2]) * (_xy[b * 2 + 1] - _xy[a * 2 + 1]);
      if (area >= 0) {
        _depth[i] = -1;
        continue;
      }
      // The head, hands and feet are pieces of their own, pushed into the body: at the seam they win.
      final z = (_view[a * 3 + 2] + _view[b * 3 + 2] + _view[c * 3 + 2]) / 3 + (layers == 0 && mesh.tags[a] == 21 ? 0.07 : 0);
      var d = math.min(((z - lo) * k).toInt(), _buckets - 1);
      if (layers > 0) {
        final l = mesh.boneIndex[a * 3];
        d = (((facing ? l : layers - l) + d / _buckets) / (layers + 1) * _buckets).toInt();
      }
      _depth[i] = d;
      _count[d + 1]++;
      visible++;
    }
    for (var i = 0; i < _buckets; i++) {
      _count[i + 1] += _count[i];
    }
    for (var i = 0; i < nt; i++) {
      final d = _depth[i];
      if (d < 0) continue;
      final o = _count[d]++ * 3;
      _order[o] = t[i * 3];
      _order[o + 1] = t[i * 3 + 1];
      _order[o + 2] = t[i * 3 + 2];
    }
    _visible = visible;
    _sorted = Uint16List.sublistView(_order, 0, visible * 3);
  }

  static final _light = <ui.Image, ui.Paint>{};

  static ui.Paint _paint(ui.Image light) => _light[light] ??= ui.Paint()
    ..isAntiAlias = true
    ..filterQuality = ui.FilterQuality.medium
    ..shader = ui.ImageShader(light, ui.TileMode.clamp, ui.TileMode.clamp, Float64List.fromList(const [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]), filterQuality: ui.FilterQuality.medium);

  void draw(ui.Canvas canvas, ui.Image light) {
    if (_visible == 0) return;
    final v = ui.Vertices.raw(ui.VertexMode.triangles, _xy, textureCoordinates: _uv, colors: _color, indices: _sorted);
    canvas.drawVertices(v, ui.BlendMode.modulate, _paint(light));
    v.dispose();
  }

  /// The tag under a point on screen (the nearest triangle there), or null.
  int? hit(ui.Offset p) {
    final s = _sorted;
    if (s == null) return null;
    for (var i = s.length - 3; i >= 0; i -= 3) {
      final a = s[i], b = s[i + 1], c = s[i + 2];
      double side(int u, int v) => (_xy[v * 2] - _xy[u * 2]) * (p.dy - _xy[u * 2 + 1]) - (p.dx - _xy[u * 2]) * (_xy[v * 2 + 1] - _xy[u * 2 + 1]);
      if (side(a, b) <= 0 && side(b, c) <= 0 && side(c, a) <= 0) return mesh.tags[a];
    }
    return null;
  }

  /// Where a tag's surface sits on screen: the middle of its visible triangles.
  ui.Offset? middle(int tag) {
    final s = _sorted;
    if (s == null) return null;
    var x = 0.0, y = 0.0, n = 0;
    for (var i = 0; i < s.length; i += 3) {
      if (mesh.tags[s[i]] != tag) continue;
      x += _xy[s[i] * 2];
      y += _xy[s[i] * 2 + 1];
      n++;
    }
    return n == 0 ? null : ui.Offset(x / n, y / n);
  }
}
