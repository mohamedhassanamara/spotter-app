import 'dart:typed_data';

import 'package:flutter/services.dart';

/// What a triangle's surface looks like: which quarter of the light map (`assets/three/light.png`) it reads.
enum Surface { skin, metal, gem, ember }

/// A small 3D model, made by the scripts in `tool/body3d/`.
///
/// File (`S3D2`, little endian): magic, vertex count, triangle count, bone count (u32 each); then per vertex, one array after the
/// other: position i16 × 3 (÷ 16000), normal i8 × 3 (÷ 127), shade u8 (baked shadow), tag u8 (which muscle), core u8 (0 on a muscle's border, 255 in its middle), bone
/// index u8 × 3, bone weight u8 × 3; padding to an even offset; triangles u16 × 3; per bone its parent i8 and joint f32 × 3.
class Mesh {
  Mesh._(this.positions, this.normals, this.shade, this.tags, this.core, this.boneIndex, this.boneWeight, this.triangles, this.boneParents, this.joints);

  /// A model put together in code (tutorials/three/kit.dart).
  Mesh({required this.positions, required this.normals, required this.shade, required this.tags, required this.core, required this.boneIndex, required this.boneWeight, required this.triangles, required this.boneParents, required this.joints});

  factory Mesh.parse(ByteData d) {
    if (d.getUint32(0, Endian.big) != 0x53334432) throw const FormatException('Not an S3D2 mesh');
    final nv = d.getUint32(4, Endian.little), nt = d.getUint32(8, Endian.little), nb = d.getUint32(12, Endian.little);
    var o = 16;
    final p = Float32List(nv * 3), n = Float32List(nv * 3);
    for (var i = 0; i < nv * 3; i++, o += 2) {
      p[i] = d.getInt16(o, Endian.little) / 16000;
    }
    for (var i = 0; i < nv * 3; i++, o++) {
      n[i] = d.getInt8(o) / 127;
    }
    Uint8List bytes(int count) {
      final out = Uint8List(count);
      for (var i = 0; i < count; i++) {
        out[i] = d.getUint8(o + i);
      }
      o += count;
      return out;
    }

    final shade = bytes(nv), tags = bytes(nv), core = bytes(nv), bi = bytes(nv * 3), bw = bytes(nv * 3);
    if (o.isOdd) o++;
    final t = Uint16List(nt * 3);
    for (var i = 0; i < nt * 3; i++, o += 2) {
      t[i] = d.getUint16(o, Endian.little);
    }
    final parents = Int8List(nb), joints = Float32List(nb * 3);
    for (var b = 0; b < nb; b++) {
      parents[b] = d.getInt8(o);
      for (var k = 0; k < 3; k++) {
        joints[b * 3 + k] = d.getFloat32(o + 1 + k * 4, Endian.little);
      }
      o += 13;
    }
    return Mesh._(p, n, shade, tags, core, bi, bw, t, parents, joints);
  }

  final Float32List positions, normals;
  final Uint8List shade, tags, core, boneIndex, boneWeight;
  final Uint16List triangles;
  final Int8List boneParents;
  final Float32List joints;

  /// The number of layers of a model without bones; 0 for one with bones.
  late final int layers = joints.isNotEmpty ? 0 : boneIndex.fold(0, (a, b) => a > b ? a : b);

  int get vertexCount => shade.length;
  int get triangleCount => triangles.length ~/ 3;

  static final _cache = <String, Future<Mesh>>{};
  static final _ready = <String, Mesh>{};

  /// Already in memory: lets a widget draw its first frame complete.
  static Mesh? ready(String asset) => _ready[asset];

  static Future<Mesh> load(String asset) => _cache[asset] ??= rootBundle.load(asset).then((d) => _ready[asset] = Mesh.parse(d));
}
