import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/ui.dart';
import '../application/companion_controller.dart';
import '../application/workout_spotter.dart' show RestPhase;
import '../rig/mascot_pose.dart';
import '../rig/mascot_view.dart';

/// Size of the logger mascot's box (the figure inside is ~32 pt tall).
const double spotterLoggerSize = 40;

/// The logger's Spotter: a small mascot at the right end of the exercise strip under the header, and its speech bubble
/// laid over that strip only (never over the inputs, the set rows or the keypad). Tap the mascot: the last line again.
/// Long-press: muted for this workout. Tap the bubble: gone.
///
/// [child] is the exercise strip (or nothing for a one-exercise workout). The rest phases (start, 30 s left, ending) are
/// reported through [onRestPhase] from [restEndsAt] / [restTotal].
class SpotterStrip extends ConsumerStatefulWidget {
  const SpotterStrip({
    super.key,
    required this.child,
    required this.height,
    required this.resting,
    this.restEndsAt,
    this.restTotal,
    this.onRestPhase,
    this.muted = false,
  });

  final Widget? child;
  final double height;
  final bool resting;
  final DateTime? restEndsAt;
  final int? restTotal;
  final void Function(RestPhase phase, int secondsTotal)? onRestPhase;
  final bool muted;

  @override
  ConsumerState<SpotterStrip> createState() => _SpotterStripState();
}

class _SpotterStripState extends ConsumerState<SpotterStrip> {
  Timer? _restTick;
  DateTime? _restFor;
  final _fired = <RestPhase>{};

  @override
  void initState() {
    super.initState();
    _syncRest();
  }

  @override
  void didUpdateWidget(SpotterStrip old) {
    super.didUpdateWidget(old);
    if (old.restEndsAt != widget.restEndsAt || old.resting != widget.resting) _syncRest();
  }

  void _syncRest() {
    final end = widget.restEndsAt;
    if (!widget.resting || end == null) {
      _restTick?.cancel();
      _restTick = null;
      _restFor = null;
      return;
    }
    if (_restFor != end) {
      _restFor = end;
      _fired.clear();
      _check(start: true);
    }
    _restTick ??= Timer.periodic(const Duration(seconds: 1), (_) => _check());
  }

  void _check({bool start = false}) {
    final end = _restFor;
    final cb = widget.onRestPhase;
    if (end == null || cb == null) return;
    final left = end.difference(DateTime.now()).inMilliseconds / 1000;
    final total = widget.restTotal ?? left.round();
    void fire(RestPhase p) {
      if (_fired.add(p)) cb(p, total);
    }

    if (start && left > total - 3) fire(RestPhase.start);
    if (total >= 60 && left <= 30.5 && left > 20) fire(RestPhase.thirtyLeft);
    if (left <= 4 && left > 0) fire(RestPhase.ending);
    if (left <= 0) {
      _restTick?.cancel();
      _restTick = null;
    }
  }

  @override
  void dispose() {
    _restTick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final settings = ref.watch(currentCompanionSettingsProvider);
    if (!settings.enabled) return Reveal(child: widget.child);
    final spot = ref.watch(companionProvider);
    final ctrl = ref.read(companionProvider.notifier);
    final line = spot.line;
    return SizedBox(
      key: const ValueKey('spotter-strip'),
      height: widget.height,
      child: Stack(clipBehavior: Clip.none, children: [
        Row(children: [
          // (One exercise: no strip. It fades in with the second.)
          Expanded(child: Swap(id: widget.child == null, sized: false, child: widget.child ?? const SizedBox.shrink())),
          Padding(
            padding: EdgeInsets.only(right: t.screenMargin - 4),
            child: Semantics(
              button: true,
              label: 'Spotter. Double-tap to repeat the last line. Long-press to mute for this workout.',
              child: GestureDetector(
                key: const ValueKey('spotter-logger'),
                behavior: HitTestBehavior.opaque,
                onTap: ctrl.repeatLast,
                onLongPress: () async {
                  Haptics.warning();
                  await ctrl.muteWorkout();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(const SnackBar(
                        key: ValueKey('spotter-muted-snackbar'),
                        duration: Duration(seconds: 2),
                        persist: false,
                        content: Text('Spotter is quiet for the rest of this workout'),
                      ));
                  }
                },
                child: SizedBox(
                  width: spotterLoggerSize + 4,
                  height: widget.height,
                  child: Stack(alignment: Alignment.center, children: [
                    MascotView(
                      concept: settings.character,
                      state: widget.muted ? MascotState.idle : spot.pose,
                      size: spotterLoggerSize,
                      talking: !widget.muted && spot.talking,
                    ),
                    Positioned(
                      right: 0,
                      bottom: 6,
                      child: PopBadge(
                        child: !widget.muted
                            ? null
                            : Container(
                                key: const ValueKey('spotter-muted-badge'),
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(color: t.raised, shape: BoxShape.circle, border: Border.all(color: t.hairline)),
                                child: Icon(Icons.volume_off_rounded, size: 11, color: t.textSecondary),
                              ),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ]),
        // The bubble covers the strip only, left of the mascot.
        Positioned(
          left: t.screenMargin,
          right: spotterLoggerSize + t.screenMargin + 6,
          top: 6,
          bottom: 6,
          child: IgnorePointer(
            ignoring: line == null,
            child: AnimatedSwitcher(
              duration: motion(context, Motion.medium),
              switchInCurve: Motion.enter,
              switchOutCurve: Motion.exit,
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: ScaleTransition(scale: Tween(begin: 0.92, end: 1.0).animate(a), alignment: Alignment.centerRight, child: child),
              ),
              child: line == null
                  ? const SizedBox.shrink(key: ValueKey('no-bubble'))
                  : SpotterBubble(key: ValueKey('bubble-${spot.seq}'), text: line.text, onTap: ctrl.dismiss),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Spotter's speech: a raised pill with a tail toward the mascot on its right. The whole line always shows: when it does not fit
/// [maxLines] (or the bubble's height) at the normal size, the text gets smaller (down to [_minFont]), and a bubble with room for
/// more lines uses them. Only a line too long even then ends in an ellipsis.
class SpotterBubble extends StatelessWidget {
  const SpotterBubble({super.key, required this.text, this.onTap, this.tail = AxisDirection.right, this.maxLines = 2});
  final String text;
  final VoidCallback? onTap;

  /// Which side the mascot is on.
  final AxisDirection tail;
  final int maxLines;

  static const double _font = 15, _minFont = 11, _lineHeight = 1.25;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final base = t.bodyS.copyWith(fontSize: _font, height: _lineHeight, color: t.text, fontWeight: FontWeight.w500);
    final padding = EdgeInsets.fromLTRB(tail == AxisDirection.left ? 16 : 12, 6, tail == AxisDirection.right ? 16 : 12, 6);
    return Semantics(
      liveRegion: true,
      label: 'Spotter says: $text',
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('spotter-bubble'),
        onTap: onTap,
        child: CustomPaint(
          painter: _BubblePainter(fill: t.raised, edge: AppColors.spotter.withValues(alpha: 0.55), tail: tail),
          child: Container(
            alignment: Alignment.centerLeft,
            padding: padding,
            child: LayoutBuilder(builder: (context, c) {
              final fit = fitBubbleText(text, base, maxWidth: c.maxWidth, maxHeight: c.maxHeight, maxLines: maxLines, scaler: MediaQuery.textScalerOf(context));
              return Text(
                text,
                key: const ValueKey('spotter-bubble-text'),
                maxLines: fit.lines,
                overflow: TextOverflow.ellipsis,
                style: base.copyWith(fontSize: fit.fontSize),
              );
            }),
          ),
        ),
      ),
    );
  }
}

/// The biggest font size (from [style]'s size down to 10) at which [text] fits [maxWidth] × [maxHeight] in at most [maxLines] lines, or
/// more lines when the height has room for them. Falls back to the smallest size (with an ellipsis) when nothing fits.
({double fontSize, int lines}) fitBubbleText(String text, TextStyle style, {required double maxWidth, required double maxHeight, required int maxLines, TextScaler scaler = TextScaler.noScaling}) {
  final start = style.fontSize ?? SpotterBubble._font;
  final lh = style.height ?? SpotterBubble._lineHeight;
  if (!maxWidth.isFinite || maxWidth <= 0) return (fontSize: start, lines: maxLines);
  for (var fs = start; fs >= SpotterBubble._minFont - 0.01; fs -= 0.5) {
    final lineH = scaler.scale(fs) * lh;
    final lines = maxHeight.isFinite ? (maxHeight / lineH).floor().clamp(1, 6) : maxLines;
    final allowed = maxHeight.isFinite ? lines : maxLines;
    final tp = TextPainter(text: TextSpan(text: text, style: style.copyWith(fontSize: fs)), textDirection: TextDirection.ltr, maxLines: allowed, textScaler: scaler)
      ..layout(maxWidth: maxWidth);
    final fits = !tp.didExceedMaxLines && (!maxHeight.isFinite || tp.height <= maxHeight + 0.5);
    tp.dispose();
    if (fits) return (fontSize: fs, lines: allowed);
  }
  final lineH = scaler.scale(SpotterBubble._minFont) * lh;
  return (fontSize: SpotterBubble._minFont, lines: maxHeight.isFinite ? (maxHeight / lineH).floor().clamp(1, 6) : maxLines);
}

class _BubblePainter extends CustomPainter {
  _BubblePainter({required this.fill, required this.edge, required this.tail});
  final Color fill, edge;
  final AxisDirection tail;

  @override
  void paint(Canvas canvas, Size size) {
    const tailW = 7.0, r = 14.0;
    final right = tail == AxisDirection.right;
    final body = Rect.fromLTRB(right ? 0 : tailW, 0, right ? size.width - tailW : size.width, size.height);
    final path = Path()..addRRect(RRect.fromRectAndRadius(body, const Radius.circular(r)));
    final cy = size.height / 2;
    final tailPath = right
        ? (Path()
          ..moveTo(body.right - 2, cy - 6)
          ..quadraticBezierTo(body.right + 2, cy - 1, size.width, cy + 4)
          ..quadraticBezierTo(body.right, cy + 4, body.right - 2, cy + 6)
          ..close())
        : (Path()
          ..moveTo(body.left + 2, cy - 6)
          ..quadraticBezierTo(body.left - 2, cy - 1, 0, cy + 4)
          ..quadraticBezierTo(body.left, cy + 4, body.left + 2, cy + 6)
          ..close());
    final all = Path.combine(PathOperation.union, path, tailPath);
    canvas.drawPath(all, Paint()..color = fill);
    canvas.drawPath(all, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = edge);
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.fill != fill || old.edge != edge || old.tail != tail;
}
