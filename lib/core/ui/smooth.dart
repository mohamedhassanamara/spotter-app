import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../motion.dart';
import '../theme/app_theme.dart';
import 'skeleton.dart';

/// The shared pieces that keep the app from ever changing suddenly (docs/polish/ABRUPT_CHANGES.md). One rule for all of them: what was
/// there on the first build is simply there; after that a change always moves, starting from what is on screen right now, so it can
/// be interrupted at any moment. Under Reduce Motion every one of them is its end state at once.
///
///  * [Reveal]: something appears or disappears (size and fade together).
///  * [Swap]: one thing becomes another (cross-fade, the size follows).
///  * [SmoothColumn]: a list whose items are added, removed and reordered ([PresenceList] for slivers, with [SliverMoveToPlace]).
///  * [PopBadge]: a small mark on a corner.
///  * [RollingText]: a number that changes (its digits roll).
///  * [SmoothSize]: a card whose content grows or shrinks.
///  * [SlidingMarks]: a highlight that slides from one widget to the next.
///  * [fadeInFrame]: an image that fades in once decoded.
///  * [StableSlot]: a placeholder as tall as what replaces it.
/// Progress bars, rings and counters move from their old value by themselves (`FollowValue` in entrance.dart).

/// True when a change should not be animated: Reduce Motion, or nobody can see it (a hidden tab, a covered page).
bool _instant(BuildContext context) => reduceMotion(context) || !TickerMode.valuesOf(context).enabled;

// ───────────────────────────── Show / hide ─────────────────────────────

/// Shows [child], or closes over the last one when it becomes null. Arriving: the space opens, then the content fades in. Leaving: the
/// content goes first and fast, the space closes behind it. Both take the same time on a symmetric curve, so when one thing closes
/// while its twin opens elsewhere (the plate chip moving to the next set) their heights add up and nothing below them wobbles.
class Reveal extends StatefulWidget {
  const Reveal({super.key, required this.child, this.axis = Axis.vertical, this.animateFirst = false, this.fade = true, this.duration = Motion.quick});

  final Widget? child;
  final Axis axis;

  /// False for something solid that slides in from an edge (the keypad).
  final bool fade;

  /// True: also animates when it is first built with a child.
  final bool animateFirst;
  final Duration duration;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  Widget? _last;

  @override
  void initState() {
    super.initState();
    _last = widget.child;
    _c = AnimationController(vsync: this, duration: widget.duration, value: widget.child != null && !widget.animateFirst ? 1 : 0)
      ..addStatusListener((s) {
        if (s == AnimationStatus.dismissed && mounted && widget.child == null) setState(() => _last = null);
      });
    if (widget.child != null && widget.animateFirst) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _go(true);
      });
    }
  }

  void _go(bool open) {
    if (_instant(context)) {
      _c.value = open ? 1 : 0;
      // (A controller created at 1 does not report "dismissed" when it is set to 0.)
      if (!open) _last = null;
    } else {
      open ? _c.forward() : _c.reverse();
    }
  }

  @override
  void didUpdateWidget(Reveal old) {
    super.didUpdateWidget(old);
    final was = old.child != null, now = widget.child != null;
    if (now) _last = widget.child;
    if (was != now) _go(now);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child ?? _last;
    if (child == null) return const SizedBox.shrink();
    return RevealBox(animation: _c, axis: widget.axis, fade: widget.fade, leaving: widget.child == null, child: child);
  }
}

/// The size-and-fade of [Reveal] and [SmoothColumn], driven by [animation] (0 closed, 1 open).
class RevealBox extends StatelessWidget {
  const RevealBox({super.key, required this.animation, required this.child, this.axis = Axis.vertical, this.leaving = false, this.fade = true});
  final Animation<double> animation;
  final Axis axis;
  final bool leaving, fade;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        ignoring: leaving,
        child: ExcludeSemantics(
          excluding: leaving,
          child: _SizeReveal(
            animation: animation,
            axis: axis,
            child: fade ? FadeTransition(opacity: animation.drive(CurveTween(curve: const Interval(0.35, 1, curve: Curves.easeOut))), child: child) : child,
          ),
        ),
      );
}

class _SizeReveal extends SingleChildRenderObjectWidget {
  const _SizeReveal({required this.animation, required this.axis, required super.child});
  final Animation<double> animation;
  final Axis axis;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSizeReveal(animation, axis);

  @override
  void updateRenderObject(BuildContext context, _RenderSizeReveal r) => r
    ..animation = animation
    ..axis = axis;
}

/// Takes a fraction of its child's extent along [axis]. The child keeps the constraints it would have without it (unlike
/// SizeTransition, which loosens them), and nothing is clipped once it is fully open (shadows and badges stay whole).
class _RenderSizeReveal extends RenderProxyBox {
  _RenderSizeReveal(this._animation, this._axis);

  Animation<double> _animation;
  set animation(Animation<double> v) {
    if (identical(v, _animation)) return;
    if (attached) _animation.removeListener(markNeedsLayout);
    _animation = v;
    if (attached) _animation.addListener(markNeedsLayout);
    markNeedsLayout();
  }

  Axis _axis;
  set axis(Axis v) {
    if (v == _axis) return;
    _axis = v;
    markNeedsLayout();
  }

  double get _f => Motion.even.transform(_animation.value.clamp(0.0, 1.0));
  Size _scale(Size s) => _axis == Axis.vertical ? Size(s.width, s.height * _f) : Size(s.width * _f, s.height);

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _animation.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _animation.removeListener(markNeedsLayout);
    super.detach();
  }

  BoxConstraints _inner(BoxConstraints c) => _axis == Axis.vertical ? c.copyWith(minHeight: 0) : c.copyWith(minWidth: 0);

  @override
  void performLayout() {
    child!.layout(_inner(constraints), parentUsesSize: true);
    size = constraints.constrain(_scale(child!.size));
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(_scale(child!.getDryLayout(_inner(constraints))));

  @override
  double computeMinIntrinsicHeight(double width) => super.computeMinIntrinsicHeight(width) * (_axis == Axis.vertical ? _f : 1);
  @override
  double computeMaxIntrinsicHeight(double width) => super.computeMaxIntrinsicHeight(width) * (_axis == Axis.vertical ? _f : 1);
  @override
  double computeMinIntrinsicWidth(double height) => super.computeMinIntrinsicWidth(height) * (_axis == Axis.horizontal ? _f : 1);
  @override
  double computeMaxIntrinsicWidth(double height) => super.computeMaxIntrinsicWidth(height) * (_axis == Axis.horizontal ? _f : 1);

  final LayerHandle<ClipRectLayer> _clip = LayerHandle();

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_animation.value >= 1) {
      _clip.layer = null;
      super.paint(context, offset);
    } else if (_animation.value > 0) {
      _clip.layer = context.pushClipRect(needsCompositing, offset, Offset.zero & size, super.paint, oldLayer: _clip.layer);
    }
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}

// ───────────────────────────── Swap ─────────────────────────────

/// Cross-fades between two states of the same place whenever [id] changes: the old one leaves first, the new one follows, and the size
/// moves between the two, so nothing around it jumps. The same [id] simply updates the child in place.
class Swap extends StatelessWidget {
  const Swap({super.key, required this.id, required this.child, this.alignment = Alignment.topLeft, this.duration = Motion.quick, this.sized = true, this.fill = false});
  final Object id;
  final Widget child;
  final Alignment alignment;
  final Duration duration;

  /// False when both states always have the same size (cheaper).
  final bool sized;

  /// Whole screens: both states fill the space there is.
  final bool fill;

  @override
  Widget build(BuildContext context) {
    final d = motion(context, duration);
    final switcher = AnimatedSwitcher(
      duration: d,
      reverseDuration: motion(context, Motion.press),
      switchInCurve: const Interval(0.25, 1, curve: Motion.enter),
      switchOutCurve: Motion.exit,
      transitionBuilder: (child, a) => FadeTransition(opacity: a, child: child),
      // Only the current state gives the size; the leaving one is drawn over it.
      layoutBuilder: (current, previous) => fill
          ? Stack(fit: StackFit.expand, children: [
              // (The same widgets around both, so what leaves keeps its state: a list stays where it was scrolled.)
              for (final p in [...previous, ?current])
                IgnorePointer(
                  key: p.key,
                  ignoring: p != current,
                  child: ExcludeSemantics(excluding: p != current, child: HeroMode(enabled: p == current, child: p)),
                ),
            ])
          : Stack(clipBehavior: Clip.none, fit: StackFit.passthrough, alignment: alignment, children: [
        for (final p in previous)
          Positioned.fill(
            key: p.key,
            child: IgnorePointer(
              child: ExcludeSemantics(child: OverflowBox(alignment: alignment, minHeight: 0, maxHeight: double.infinity, child: p)),
            ),
          ),
        ?current,
      ]),
      child: KeyedSubtree(key: ValueKey(id), child: child),
    );
    return sized && !fill ? SmoothSize(duration: duration, alignment: alignment, child: switcher) : switcher;
  }
}

/// Grows and shrinks with its child instead of snapping.
class SmoothSize extends StatelessWidget {
  const SmoothSize({super.key, required this.child, this.alignment = Alignment.topLeft, this.duration = Motion.quick});
  final Widget child;
  final Alignment alignment;
  final Duration duration;

  @override
  Widget build(BuildContext context) =>
      reduceMotion(context) ? child : AnimatedSize(duration: duration, curve: Motion.standard, alignment: alignment, clipBehavior: Clip.hardEdge, child: child);
}

// ───────────────────────────── Lists ─────────────────────────────

/// One item of a [PresenceList]: [animation] is how much of it is there (0 to 1).
class Presence<T> {
  Presence._(this.item, this._c);
  T item;
  final AnimationController _c;
  bool _leaving = false;

  Animation<double> get animation => _c;
  bool get leaving => _leaving;
}

/// Keeps the items of a list on screen for as long as they need to come and go. [sync] takes the list as it is now and returns what to
/// show: every current item in order, plus the ones just removed, still in their old place and closing. An item that comes back while
/// it is leaving turns around from where it is.
class PresenceList<T> {
  PresenceList({required this.vsync, required this.idOf, required this.onGone, this.duration = Motion.quick});
  final TickerProvider vsync;
  final Object Function(T item) idOf;

  /// An item has finished leaving: rebuild (and [sync]) without it.
  final VoidCallback onGone;
  final Duration duration;

  List<Presence<T>>? _items;
  List<Presence<T>> get items => _items ?? const [];

  Presence<T> _create(T item, double value) {
    final p = Presence<T>._(item, AnimationController(vsync: vsync, duration: duration, value: value));
    p._c.addStatusListener((s) {
      if (s != AnimationStatus.dismissed || !p._leaving || !items.contains(p)) return;
      _items!.remove(p);
      _drop(p);
      onGone();
    });
    return p;
  }

  static void _drop(Presence<Object?> p) => WidgetsBinding.instance.addPostFrameCallback((_) => p._c.dispose());

  List<Presence<T>> sync(List<T> now, {required bool instant}) {
    final old = _items;
    if (old == null) return _items = [for (final i in now) _create(i, 1)];
    final byId = {for (final p in old) idOf(p.item): p};
    final wanted = {for (final i in now) idOf(i)};
    final next = <Presence<T>>[];
    for (final i in now) {
      final had = byId[idOf(i)];
      if (had == null) {
        final p = _create(i, instant ? 1 : 0);
        if (!instant) p._c.forward();
        next.add(p);
      } else {
        had.item = i;
        if (had._leaving) {
          had._leaving = false;
          instant ? had._c.value = 1 : had._c.forward();
        }
        next.add(had);
      }
    }
    // What is leaving stays where it was: right after the item it used to follow.
    Presence<T>? previous;
    for (final p in old) {
      if (!wanted.contains(idOf(p.item))) {
        if (instant) {
          _drop(p);
          continue;
        }
        if (!p._leaving) {
          p._leaving = true;
          p._c.reverse();
        }
        next.insert(previous == null ? 0 : next.indexOf(previous) + 1, p);
      }
      previous = p;
    }
    return _items = next;
  }

  void dispose() {
    for (final p in items) {
      p._c.dispose();
    }
  }
}

/// A column (or a row, with [axis]) whose items (each with a key) open up when added, close when removed and slide when reordered.
/// An item keeps its state through all of it.
class SmoothColumn extends StatefulWidget {
  const SmoothColumn({super.key, required this.children, this.axis = Axis.vertical, this.duration = Motion.quick});
  final List<Widget> children;
  final Axis axis;
  final Duration duration;

  @override
  State<SmoothColumn> createState() => _SmoothColumnState();
}

class _SmoothColumnState extends State<SmoothColumn> with TickerProviderStateMixin {
  late final PresenceList<Widget> _list = PresenceList(
    vsync: this,
    duration: widget.duration,
    idOf: (w) {
      assert(w.key != null, 'SmoothColumn items need keys');
      return w.key!;
    },
    onGone: () {
      if (mounted) setState(() {});
    },
  );
  late final AnimationController _move = AnimationController(vsync: this, duration: Motion.medium, value: 1);
  int _moves = 0;

  @override
  void initState() {
    super.initState();
    _list.sync(widget.children, instant: true);
  }

  List<Object> _order() => [for (final p in _list.items) if (!p.leaving) p.item.key!];

  @override
  void didUpdateWidget(SmoothColumn old) {
    super.didUpdateWidget(old);
    final instant = _instant(context);
    final before = _order();
    _list.sync(widget.children, instant: instant);
    final after = _order();
    final stayedBefore = before.where(after.toSet().contains).toList(), stayedAfter = after.where(before.toSet().contains).toList();
    if (!instant && !listEquals(stayedBefore, stayedAfter)) {
      _moves++;
      _move.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _list.dispose();
    _move.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _MovingFlex(
        animation: _move,
        generation: _moves,
        direction: widget.axis,
        children: [
          for (final p in _list.items) RevealBox(key: ValueKey(p.item.key), animation: p.animation, axis: widget.axis, leaving: p.leaving, child: p.item),
        ],
      );
}

class _MovingFlex extends Flex {
  const _MovingFlex({required this.animation, required this.generation, required super.direction, required super.children}) : super(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch);
  final Animation<double> animation;
  final int generation;

  @override
  RenderFlex createRenderObject(BuildContext context) => _RenderMovingFlex(animation, generation, direction: direction, textDirection: Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, _RenderMovingFlex renderObject) {
    super.updateRenderObject(context, renderObject);
    renderObject.generation = generation;
  }
}

/// A column or row that, when its [generation] changes, draws every child sliding from where it was to its new place.
class _RenderMovingFlex extends RenderFlex {
  _RenderMovingFlex(this._animation, this._generation, {super.direction, super.textDirection})
      : _laidOut = _generation,
        super(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch);

  final Animation<double> _animation;
  int _generation, _laidOut;
  set generation(int v) {
    if (v == _generation) return;
    _generation = v;
    markNeedsLayout();
  }

  /// How far each child was from its new place when the move began.
  final Map<RenderBox, double> _from = {};
  double _shift(RenderBox c) {
    final f = _from[c];
    return f == null || _animation.value >= 1 ? 0 : f * (1 - Motion.standard.transform(_animation.value));
  }

  double _place(RenderBox c) {
    final o = (c.parentData! as FlexParentData).offset;
    return direction == Axis.vertical ? o.dy : o.dx;
  }

  Offset _along(double v) => direction == Axis.vertical ? Offset(0, v) : Offset(v, 0);

  void _tick() => markNeedsPaint();

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _animation.addListener(_tick);
  }

  @override
  void detach() {
    _animation.removeListener(_tick);
    super.detach();
  }

  @override
  void performLayout() {
    if (_generation == _laidOut) return super.performLayout();
    _laidOut = _generation;
    final was = <RenderBox, double>{};
    for (var c = firstChild; c != null; c = childAfter(c)) {
      // (A child laid out for the first time has no old place.)
      if (c.hasSize) was[c] = _place(c) + (_shown[c] ?? 0);
    }
    super.performLayout();
    _from.clear();
    for (var c = firstChild; c != null; c = childAfter(c)) {
      final w = was[c];
      if (w != null) _from[c] = w - _place(c);
    }
  }

  /// The shifts last painted: a move interrupted by another continues from there.
  final Map<RenderBox, double> _shown = {};

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_animation.value >= 1) {
      _from.clear();
      _shown.clear();
      return super.paint(context, offset);
    }
    for (var c = firstChild; c != null; c = childAfter(c)) {
      final s = _shown[c] = _shift(c);
      context.paintChild(c, (c.parentData! as FlexParentData).offset + offset + _along(s));
    }
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final o = (child.parentData! as FlexParentData).offset + _along(_shift(child));
    transform.translateByDouble(o.dx, o.dy, 0, 1);
  }
}

// ───────────────────────────── Slivers ─────────────────────────────

/// A section of a scroll view that slides to its new place when [order] changes (exercises reordered in the logger).
class SliverMoveToPlace extends StatefulWidget {
  const SliverMoveToPlace({super.key, required this.order, required this.sliver});

  /// Anything that changes when the sections are reordered (and only then).
  final Object order;
  final Widget sliver;

  @override
  State<SliverMoveToPlace> createState() => _SliverMoveToPlaceState();
}

class _SliverMoveToPlaceState extends State<SliverMoveToPlace> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Motion.medium, value: 1);
  int _generation = 0;

  @override
  void didUpdateWidget(SliverMoveToPlace old) {
    super.didUpdateWidget(old);
    if (old.order != widget.order && !_instant(context)) {
      _generation++;
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _SliverShift(animation: _c, generation: _generation, sliver: widget.sliver);
}

class _SliverShift extends SingleChildRenderObjectWidget {
  const _SliverShift({required this.animation, required this.generation, required Widget sliver}) : super(child: sliver);
  final Animation<double> animation;
  final int generation;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSliverShift(animation, generation);
  @override
  void updateRenderObject(BuildContext context, _RenderSliverShift r) => r.generation = generation;
}

class _RenderSliverShift extends RenderProxySliver {
  _RenderSliverShift(this._animation, this._generation) : _laidOut = _generation;
  final Animation<double> _animation;
  int _generation, _laidOut;
  set generation(int v) {
    if (v == _generation) return;
    _generation = v;
    markNeedsLayout();
  }

  double? _place;
  double _from = 0;
  double get _shift => _animation.value >= 1 ? 0 : _from * (1 - Motion.standard.transform(_animation.value));

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _animation.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _animation.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void performLayout() {
    final now = constraints.precedingScrollExtent;
    if (_laidOut != _generation) {
      _laidOut = _generation;
      _from = _place == null ? 0 : _place! - now;
    }
    _place = now;
    super.performLayout();
  }

  @override
  void paint(PaintingContext context, Offset offset) => super.paint(context, offset + Offset(0, _shift));

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) {
    super.applyPaintTransform(child, transform);
    transform.translateByDouble(0, _shift, 0, 1);
  }
}

// ───────────────────────────── Numbers ─────────────────────────────

/// A text with numbers in it whose digits roll when it changes, each from the digit it is showing right now, up when the number grew
/// and down when it shrank. Every other character slides to its new place. At rest it is a plain [Text] (tabular digits), so the
/// width never jitters. Not for something the person is typing.
class RollingText extends StatefulWidget {
  const RollingText(this.text, {super.key, this.style, this.align = TextAlign.start, this.duration = Motion.medium, this.textKey, this.maxLines = 1});
  final String text;
  final TextStyle? style;

  /// Which edge stays put when the width changes.
  final TextAlign align;
  final Duration duration;

  /// Key of the [Text] itself.
  final Key? textKey;
  final int maxLines;

  @override
  State<RollingText> createState() => _RollingTextState();
}

/// One character place. Digits hold an unwrapped position (12.5 is halfway from 2 to 3 on the second turn), others just their glyph.
class _Slot {
  _Slot({this.glyph, this.from = 0, this.to = 0, this.x0 = 0, this.x1 = 0, this.a0 = 1});
  final String? glyph;
  final double from, to, x0, x1, a0;
  double digit(double t) => from + (to - from) * t;
  double x(double t) => x0 + (x1 - x0) * t;
  double alpha(double t) => a0 + (1 - a0) * t;
}

class _RollingTextState extends State<RollingText> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration, value: 1);

  /// What is on screen (held back while nobody can see it, so the change plays when the screen comes back).
  late String _shown = widget.text;
  List<_Slot> _slots = const [];
  TextStyle _style = const TextStyle();
  TextScaler _scaler = TextScaler.noScaling;

  static final _number = RegExp(r'-?\d[\d,.]*');
  static double? _valueOf(String s) => double.tryParse((_number.firstMatch(s)?.group(0) ?? '').replaceAll(',', ''));
  static bool _isDigit(String c) => c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    TickerMode.valuesOf(context);
    _sync();
  }

  @override
  void didUpdateWidget(RollingText old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (_shown == widget.text) return;
    if (reduceMotion(context)) {
      _shown = widget.text;
      _c.value = 1;
      return;
    }
    if (!TickerMode.valuesOf(context).enabled) return;
    _resolveStyle();
    _roll(_shown, widget.text);
    _shown = widget.text;
    _c.duration = widget.duration;
    _c.forward(from: 0);
  }

  void _resolveStyle() {
    _style = DefaultTextStyle.of(context).style.merge(widget.style).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    _scaler = MediaQuery.textScalerOf(context);
  }

  TextPainter _layout(String s) => TextPainter(text: TextSpan(text: s, style: _style), textDirection: TextDirection.ltr, textScaler: _scaler, maxLines: 1)..layout();

  ({List<double> x, double width}) _places(String s) {
    final p = _layout(s);
    final x = [for (var i = 0; i < s.length; i++) p.getOffsetForCaret(TextPosition(offset: i), Rect.zero).dx];
    final w = p.width;
    p.dispose();
    return (x: x, width: w);
  }

  void _roll(String a, String b) {
    final t = Motion.enter.transform(_c.value);
    final pa = _places(a), pb = _places(b);
    final grow = (pb.width - pa.width) * switch (widget.align) { TextAlign.end || TextAlign.right => 1.0, TextAlign.center => 0.5, _ => 0.0 };
    final up = (_valueOf(b) ?? 0) >= (_valueOf(a) ?? 0);
    // Places are matched from the right (units under units).
    final old = _slots.length == a.length && _c.isAnimating
        ? [for (final s in _slots) _Slot(glyph: s.glyph, from: s.digit(t), to: s.to, x0: s.x(t), a0: s.alpha(t))]
        : [for (var i = 0; i < a.length; i++) _Slot(glyph: _isDigit(a[i]) ? null : a[i], from: double.tryParse(a[i]) ?? 0, to: double.tryParse(a[i]) ?? 0, x0: pa.x[i])];
    final out = <_Slot>[];
    for (var i = 0; i < b.length; i++) {
      final j = i - b.length + a.length;
      final was = j >= 0 ? old[j] : null;
      final digit = _isDigit(b[i]);
      final x1 = pb.x[i];
      final x0 = was == null ? x1 : was.x0 + grow;
      if (!digit) {
        final same = was != null && was.glyph == b[i];
        out.add(_Slot(glyph: b[i], x0: x0, x1: x1, a0: same ? was.a0 : 0));
        continue;
      }
      final target = int.parse(b[i]);
      final start = was == null || was.glyph != null ? (up ? target - 1.0 : target + 1.0) : was.from;
      // The nearest turn of the wheel that shows [target], going up when the number grew.
      var to = (start / 10).floor() * 10.0 + target;
      if (up && to < start - 0.001) to += 10;
      if (!up && to > start + 0.001) to -= 10;
      // The same digit as before stays (or finishes the turn it is on).
      if (was != null && was.glyph == null && a[j] == b[i]) to = was.to;
      out.add(_Slot(from: start, to: to, x0: x0, x1: x1, a0: was == null || was.glyph != null ? 0 : was.a0));
    }
    _slots = out;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _resolveStyle();
    final text = Text(_shown, key: widget.textKey, maxLines: widget.maxLines, overflow: TextOverflow.ellipsis, textAlign: widget.align, style: _style);
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final rolling = _c.isAnimating && _slots.length == _shown.length;
        return CustomPaint(
          foregroundPainter: rolling ? _RollPainter(_slots, Motion.enter.transform(_c.value), _style, _scaler) : null,
          child: Opacity(opacity: rolling ? 0 : 1, alwaysIncludeSemantics: true, child: child),
        );
      },
      child: text,
    );
  }
}

class _RollPainter extends CustomPainter {
  _RollPainter(this.slots, this.t, this.style, this.scaler);
  final List<_Slot> slots;
  final double t;
  final TextStyle style;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(-size.width, 0, size.width * 2, size.height));
    final h = size.height;
    void glyph(String g, double x, double y, double alpha) {
      if (alpha <= 0.01) return;
      final p = TextPainter(
        text: TextSpan(text: g, style: style.copyWith(color: (style.color ?? AppColors.textPrimary).withValues(alpha: (style.color?.a ?? 1) * alpha))),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      p.paint(canvas, Offset(x, y));
      p.dispose();
    }

    for (final s in slots) {
      final x = s.x(t), a = s.alpha(t).clamp(0.0, 1.0);
      if (s.glyph != null) {
        glyph(s.glyph!, x, 0, a);
        continue;
      }
      final d = s.digit(t), lo = d.floorToDouble(), f = d - lo;
      // The next digit comes from below as this one leaves through the top; both fade at the edges.
      glyph('${(lo % 10).toInt()}', x, -f * h * 0.8, a * (1 - f));
      if (f > 0) glyph('${((lo + 1) % 10).toInt()}', x, (1 - f) * h * 0.8, a * f);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RollPainter old) => true;
}

// ───────────────────────────── Sliding highlight ─────────────────────────────

/// One mark of [SlidingMarks]: [decoration] drawn around the widget holding [target].
class SlidingMark {
  const SlidingMark({required this.target, required this.decoration, this.over = false});
  final GlobalKey? target;
  final BoxDecoration decoration;

  /// Drawn over the content (a focus ring) instead of behind it.
  final bool over;
}

/// Draws marks around widgets inside [child]. When a mark's target changes it slides (and resizes) from where it is now to the new
/// one; while the target itself moves, the mark follows it. No target: it fades out in place.
class SlidingMarks extends StatefulWidget {
  const SlidingMarks({super.key, required this.marks, required this.child, this.duration = Motion.quick});

  /// Always the same number of marks, in the same order.
  final List<SlidingMark> marks;
  final Widget child;
  final Duration duration;

  @override
  State<SlidingMarks> createState() => _SlidingMarksState();
}

class _MarkState {
  _MarkState(this.c, this.mark);
  final AnimationController c;
  SlidingMark mark;
  GlobalKey? drawn; // the target being slid to (or faded out from)
  Rect? from; // null: it appears in place
  Rect? shown;
  bool visible = false;
}

class _SlidingMarksState extends State<SlidingMarks> with TickerProviderStateMixin {
  late final List<_MarkState> _marks = [
    for (final m in widget.marks)
      _MarkState(AnimationController(vsync: this, duration: widget.duration, value: 1), m)
        ..drawn = m.target
        ..visible = m.target != null,
  ];

  @override
  void didUpdateWidget(SlidingMarks old) {
    super.didUpdateWidget(old);
    assert(widget.marks.length == _marks.length);
    for (final (i, m) in widget.marks.indexed) {
      final s = _marks[i];
      final before = s.mark.target;
      s.mark = m;
      if (before == m.target) continue;
      final wasShown = before != null || (s.c.isAnimating && !s.visible);
      s.from = wasShown ? s.shown : null;
      s.visible = m.target != null;
      if (m.target != null) s.drawn = m.target;
      _instant(context) ? s.c.value = 1 : s.c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    for (final m in _marks) {
      m.c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _MarksBox(marks: _marks, repaint: Listenable.merge([for (final m in _marks) m.c]), child: widget.child);
}

class _MarksBox extends SingleChildRenderObjectWidget {
  const _MarksBox({required this.marks, required this.repaint, required super.child});
  final List<_MarkState> marks;
  final Listenable repaint;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMarks(marks, repaint);
  @override
  void updateRenderObject(BuildContext context, _RenderMarks r) => r
    ..repaint = repaint
    ..markNeedsPaint();
}

class _RenderMarks extends RenderProxyBox {
  _RenderMarks(this.marks, this._repaint);
  final List<_MarkState> marks;
  Listenable _repaint;
  set repaint(Listenable v) {
    if (attached) _repaint.removeListener(markNeedsPaint);
    _repaint = v;
    if (attached) _repaint.addListener(markNeedsPaint);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _repaint.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _repaint.removeListener(markNeedsPaint);
    super.detach();
  }

  Rect? _rectOf(GlobalKey? key) {
    // Not findRenderObject(): a widget removed in this very frame still answers to its key while this paints. It is no longer attached.
    final o = (key?.currentContext as Element?)?.renderObject;
    if (o is! RenderBox || !o.attached || !o.hasSize) return null;
    for (RenderObject? p = o; p != this; p = p.parent) {
      if (p == null) return null; // not inside this box
    }
    return MatrixUtils.transformRect(o.getTransformTo(this), Offset.zero & o.size);
  }

  void _paintMarks(Canvas canvas, Offset offset, bool over) {
    for (final m in marks) {
      if (m.mark.over != over) continue;
      final t = Motion.enter.transform(m.c.value);
      final target = _rectOf(m.drawn);
      final Rect? rect;
      double alpha = 1;
      if (!m.visible) {
        rect = m.shown ?? target;
        alpha = 1 - m.c.value;
      } else if (target == null) {
        rect = null;
      } else if (m.from == null) {
        rect = target;
        alpha = t;
      } else {
        rect = Rect.lerp(m.from, target, t);
      }
      if (m.visible || alpha > 0) m.shown = rect;
      if (rect == null || alpha <= 0) continue;
      final d = m.mark.decoration;
      final faded = alpha >= 1
          ? d
          : d.copyWith(
              color: d.color?.withValues(alpha: d.color!.a * alpha),
              border: d.border == null ? null : Border.fromBorderSide((d.border! as Border).top.copyWith(color: (d.border! as Border).top.color.withValues(alpha: (d.border! as Border).top.color.a * alpha))),
            );
      final painter = faded.createBoxPainter();
      painter.paint(canvas, offset + rect.topLeft, ImageConfiguration(size: rect.size));
      painter.dispose();
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _paintMarks(context.canvas, offset, false);
    super.paint(context, offset);
    _paintMarks(context.canvas, offset, true);
  }
}

/// A small mark (a dot, a "+5%" tag, a check) that pops in and out of a corner.
class PopBadge extends StatelessWidget {
  const PopBadge({super.key, required this.child});
  final Widget? child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: motion(context, Motion.quick),
        reverseDuration: motion(context, Motion.press),
        switchInCurve: Motion.enter,
        switchOutCurve: Motion.exit,
        transitionBuilder: (child, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween<double>(begin: 0.4, end: 1).animate(a), child: child)),
        child: child == null ? const SizedBox.shrink(key: ValueKey('no-badge')) : KeyedSubtree(key: const ValueKey('badge'), child: child!),
      );
}

// ───────────────────────────── Images and placeholders ─────────────────────────────

/// `frameBuilder` of an [Image]: already decoded, it is simply there; decoded later, it fades in.
Widget fadeInFrame(BuildContext context, Widget child, int? frame, bool wasSynchronouslyLoaded) => wasSynchronouslyLoaded
    ? child
    : AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: motion(context, Motion.fast), curve: Motion.enter, child: child);

/// Content that is still loading ([child] null) as a skeleton exactly as tall as the content was the last time it was on screen
/// ([estimate] before that), then the content, cross-faded.
class StableSlot extends StatelessWidget {
  const StableSlot({super.key, required this.id, required this.child, required this.estimate});
  final String id;
  final Widget? child;
  final double estimate;

  static final Map<String, double> _heights = {};

  @override
  Widget build(BuildContext context) {
    final c = child;
    return Swap(
      id: c == null ? 'loading' : 'ready',
      duration: Motion.medium,
      child: c == null ? SkeletonBox(height: _heights[id] ?? estimate, radius: Radii.card) : _Measured(onHeight: (h) => _heights[id] = h, child: c),
    );
  }
}

class _Measured extends SingleChildRenderObjectWidget {
  const _Measured({required this.onHeight, required super.child});
  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMeasured(onHeight);
  @override
  void updateRenderObject(BuildContext context, _RenderMeasured r) => r.onHeight = onHeight;
}

class _RenderMeasured extends RenderProxyBox {
  _RenderMeasured(this.onHeight);
  ValueChanged<double> onHeight;

  @override
  void performLayout() {
    super.performLayout();
    onHeight(size.height);
  }
}

/// Builds [builder] the first time its tab is in front and keeps showing the result afterwards, also behind another tab, so coming back
/// (or seeing it leave) never goes through a blank page. Until then: an empty box [height] tall.
class OnceShown extends StatefulWidget {
  const OnceShown({super.key, required this.builder, this.height = 0});
  final WidgetBuilder builder;
  final double height;

  @override
  State<OnceShown> createState() => _OnceShownState();
}

class _OnceShownState extends State<OnceShown> {
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    if (!_shown && TickerMode.valuesOf(context).enabled) _shown = true;
    return _shown ? Builder(builder: widget.builder) : SizedBox(height: widget.height);
  }
}

/// A page of a [TabBarView] that stays as it was while another one shows.
class KeptPage extends StatefulWidget {
  const KeptPage({super.key, required this.child});
  final Widget child;

  @override
  State<KeptPage> createState() => _KeptPageState();
}

class _KeptPageState extends State<KeptPage> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// For lists that [SmoothColumn] can't hold (lazy, reorderable): [builder] gets the items with what is still on its way out among them, each
/// with its animation, to be shown in a [PresenceItem].
class PresenceBuilder<T> extends StatefulWidget {
  const PresenceBuilder({super.key, required this.items, required this.idOf, required this.builder});
  final List<T> items;
  final Object Function(T item) idOf;
  final Widget Function(BuildContext context, List<Presence<T>> shown) builder;

  @override
  State<PresenceBuilder<T>> createState() => _PresenceBuilderState<T>();
}

class _PresenceBuilderState<T> extends State<PresenceBuilder<T>> with TickerProviderStateMixin {
  late final PresenceList<T> _list = PresenceList<T>(
    vsync: this,
    idOf: (i) => widget.idOf(i),
    onGone: () {
      if (mounted) setState(() {});
    },
  );

  @override
  void initState() {
    super.initState();
    _list.sync(widget.items, instant: true);
  }

  @override
  void didUpdateWidget(PresenceBuilder<T> old) {
    super.didUpdateWidget(old);
    _list.sync(widget.items, instant: _instant(context));
  }

  @override
  void dispose() {
    _list.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, List.of(_list.items));
}

/// One item of a [PresenceBuilder]: opens as it arrives, closes (and takes no more taps) as it leaves.
class PresenceItem extends StatelessWidget {
  const PresenceItem({super.key, required this.presence, required this.child});
  final Presence<Object?> presence;
  final Widget child;

  @override
  Widget build(BuildContext context) => RevealBox(animation: presence.animation, leaving: presence.leaving, child: child);
}

/// For lists the user reorders by hand: keeps the order they dropped until the data has caught up, so a dropped row never flicks back.
class HeldOrder<T> extends StatefulWidget {
  const HeldOrder({super.key, required this.items, required this.idOf, required this.onReorder, required this.builder});
  final List<T> items;
  final Object Function(T item) idOf;

  /// The new order, to be saved.
  final void Function(List<T> items) onReorder;
  final Widget Function(BuildContext context, List<T> items, void Function(List<T> items) reorder) builder;

  @override
  State<HeldOrder<T>> createState() => _HeldOrderState<T>();
}

class _HeldOrderState<T> extends State<HeldOrder<T>> {
  List<Object>? _held;

  List<Object> _ids(HeldOrder<T> w) => [for (final i in w.items) w.idOf(i)];

  @override
  void didUpdateWidget(HeldOrder<T> old) {
    super.didUpdateWidget(old);
    // Any news from the data (this order saved, a row added or gone) takes over.
    if (_held != null && !listEquals(_ids(old), _ids(widget))) _held = null;
  }

  @override
  Widget build(BuildContext context) {
    final held = _held;
    final items = held == null ? widget.items : ([...widget.items]..sort((a, b) => held.indexOf(widget.idOf(a)).compareTo(held.indexOf(widget.idOf(b)))));
    return widget.builder(context, items, (next) {
      setState(() => _held = [for (final i in next) widget.idOf(i)]);
      widget.onReorder(next);
    });
  }
}

/// A [DecoratedBox] whose decoration changes smoothly. Unlike an [AnimatedContainer] it takes no room for the border, so what is inside
/// never moves or gets narrower.
class AnimatedDecoration extends ImplicitlyAnimatedWidget {
  const AnimatedDecoration({super.key, required this.decoration, required this.child, required super.duration});
  final Decoration decoration;
  final Widget child;

  @override
  AnimatedWidgetBaseState<AnimatedDecoration> createState() => _AnimatedDecorationState();
}

class _AnimatedDecorationState extends AnimatedWidgetBaseState<AnimatedDecoration> {
  DecorationTween? _decoration;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) =>
      _decoration = visitor(_decoration, widget.decoration, (v) => DecorationTween(begin: v as Decoration)) as DecorationTween?;

  @override
  Widget build(BuildContext context) => DecoratedBox(decoration: _decoration!.evaluate(animation), child: widget.child);
}
