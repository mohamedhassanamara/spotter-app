import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../motion.dart';

/// Wraps the whole app: when the theme changes, the last picture in the old colors dissolves over the app in its new ones, instead of every
/// color jumping at once. The app under it is the live one: a tap during the fade works. Nothing under Reduce Motion.
class ThemeFade extends StatefulWidget {
  const ThemeFade({super.key, required this.themeId, required this.child});

  /// Changes with the theme (and only then).
  final Object themeId;
  final Widget child;

  @override
  State<ThemeFade> createState() => _ThemeFadeState();
}

class _ThemeFadeState extends State<ThemeFade> with SingleTickerProviderStateMixin {
  final _boundary = GlobalKey();
  late final AnimationController _c = AnimationController(vsync: this, duration: Motion.slow);
  ui.Image? _old;

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) setState(_drop);
    });
  }

  void _drop() {
    final image = _old;
    _old = null;
    if (image != null) WidgetsBinding.instance.addPostFrameCallback((_) => image.dispose());
  }

  @override
  void didUpdateWidget(ThemeFade old) {
    super.didUpdateWidget(old);
    if (old.themeId == widget.themeId || reduceMotion(context)) return;
    final box = _boundary.currentContext?.findRenderObject();
    if (box is! RenderRepaintBoundary || !box.hasSize) return;
    try {
      // The layer still holds the last frame drawn. One pixel per point is enough for a picture that is already fading.
      final image = box.toImageSync(pixelRatio: 1);
      _drop();
      _old = image;
      _c.value = 0;
      // The clock starts once the app has been rebuilt in its new colors: that frame is the longest there is, and would eat the fade.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && identical(_old, image)) _c.forward(from: 0);
      });
    } catch (_) {
      // Nothing painted yet: nothing to fade from.
    }
  }

  @override
  void dispose() {
    _c.dispose();
    _old?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(textDirection: TextDirection.ltr, fit: StackFit.expand, children: [
        RepaintBoundary(key: _boundary, child: widget.child),
        if (_old case final image?)
          IgnorePointer(
            child: RawImage(image: image, fit: BoxFit.fill, opacity: ReverseAnimation(CurvedAnimation(parent: _c, curve: Motion.even))),
          ),
      ]);
}
