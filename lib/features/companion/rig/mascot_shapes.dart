import 'dart:ui';

/// The outlines the rig and the special Spotters' designs share, in the figure's 100 × 100 box.
abstract final class MascotShapes {
  /// The blob: a big round head (the face, the headband) on a small torso, stubby legs.
  static final blobHead = Path()
    ..moveTo(50, 10)
    ..cubicTo(72, 10, 85, 22, 85, 39)
    ..cubicTo(85, 56, 70, 65, 50, 65)
    ..cubicTo(30, 65, 15, 56, 15, 39)
    ..cubicTo(15, 22, 28, 10, 50, 10)
    ..close();
  static final blobTorso = Path()
    ..moveTo(39, 58)
    ..lineTo(61, 58)
    ..quadraticBezierTo(69, 59, 69.5, 68)
    ..lineTo(68, 82)
    ..quadraticBezierTo(67.5, 87, 62, 87)
    ..lineTo(38, 87)
    ..quadraticBezierTo(32.5, 87, 32, 82)
    ..lineTo(30.5, 68)
    ..quadraticBezierTo(31, 59, 39, 58)
    ..close();

  static final coachHead = Path()
    ..moveTo(50, 11.5)
    ..cubicTo(58.5, 11.5, 63.5, 17, 63.5, 25)
    ..lineTo(63, 32)
    ..cubicTo(62.5, 37, 59, 41.5, 55, 42.8)
    ..lineTo(45, 42.8)
    ..cubicTo(41, 41.5, 37.5, 37, 37, 32)
    ..lineTo(36.5, 25)
    ..cubicTo(36.5, 17, 41.5, 11.5, 50, 11.5)
    ..close();

  static final tank = Path()
    ..moveTo(41, 46.5)
    ..quadraticBezierTo(50, 57, 59, 46.5)
    ..lineTo(63, 47.5)
    ..quadraticBezierTo(64, 55, 69, 58)
    ..quadraticBezierTo(66, 68, 62.5, 77)
    ..lineTo(37.5, 77)
    ..quadraticBezierTo(34, 68, 31, 58)
    ..quadraticBezierTo(36, 55, 37, 47.5)
    ..close();

  static final robotHead = RRect.fromLTRBR(18, 14, 82, 64, const Radius.circular(17));
  static final robotVisor = RRect.fromLTRBR(25, 23, 75, 57, const Radius.circular(12));
  static final robotTorso = RRect.fromLTRBR(31, 63, 69, 92, const Radius.circular(11));
}
