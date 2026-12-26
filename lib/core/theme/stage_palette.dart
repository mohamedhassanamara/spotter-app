import 'package:flutter/material.dart';

/// The colors of the exercise demo: the lifter is clay, the muscles at work glow, the steel is steel. The light map darkens all of
/// them, so they are lighter here than they look.
class StageColors {
  const StageColors({required this.body, required this.work, required this.help, required this.steel, required this.plate, required this.pad, required this.frame, required this.edge, required this.shadow});

  factory StageColors.of({required bool light, required Color work}) => StageColors(
        body: light ? const Color(0xFFF4EEE7) : const Color(0xFFD2CAC2),
        work: work,
        help: Color.lerp(work, light ? const Color(0xFFF4EEE7) : const Color(0xFFD2CAC2), .38)!,
        steel: const Color(0xFFFFFFFF),
        plate: const Color(0xFF6A625C),
        pad: const Color(0xFF7A6F68),
        frame: const Color(0xFF9A928A),
        edge: light ? const Color(0xFFC9C1B8) : const Color(0xFFA79F97),
        shadow: light ? const Color(0x38000000) : const Color(0x30FFE9D6),
      );

  final Color shadow, body, work, help, steel, plate, pad, frame, edge;
}
