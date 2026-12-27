import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

/// The motion tokens: every duration, curve and spring of the app. Nothing runs longer than [slow] except celebrations
/// ([emphasized] inside a screen; the full-screen rank-up and streak shows have their own timelines). The rules are in
/// docs/experience/REPORT.md ("The motion language").
abstract final class Motion {
  /// A finger going down: the press must show even on the quickest tap.
  static const press = Duration(milliseconds: 90);
  static const fast = Duration(milliseconds: 150); // press feedback, small state changes
  /// Something appears, leaves, swaps or slides to its new place: the pace of an action repeated many times (logging sets).
  static const quick = Duration(milliseconds: 200);
  static const medium = Duration(milliseconds: 250); // transitions, entrances, tab switches
  static const slow = Duration(milliseconds: 400); // sheets, container transforms, fills
  /// A celebration inside a screen (a set ticked, a burst, a shine sweeping over a card): the only thing longer than [slow].
  static const emphasized = Duration(milliseconds: 600);
  /// Old name of [medium].
  static const base = medium;

  /// Per-item delay of a staggered entrance.
  static const stagger = Duration(milliseconds: 40);

  /// Standard curves: things arriving decelerate (ease-out), things leaving accelerate (ease-in).
  static const Curve enter = Curves.easeOutCubic;
  static const Curve exit = Curves.easeInCubic;
  static const Curve standard = Curves.easeInOutCubic;
  static const Curve pop = Curves.easeOutBack;

  /// Exactly symmetric (what it does backwards is what it does forwards), unlike [standard]: for sizes, so one thing closing while
  /// another opens always adds up to the same height.
  static const Curve even = Cubic(0.65, 0, 0.35, 1);

  /// The named springs. [spring]: the tab pill and other snappy moves (settles in ~0.35 s with a small overshoot);
  /// [springSoft]: sheets and success moments (a bit bouncier).
  static const springDescription = SpringDescription(mass: 1, stiffness: 520, damping: 34);
  static const springSoftDescription = SpringDescription(mass: 1, stiffness: 300, damping: 26);
  /// Duration to run a [spring] curve for (its settle time).
  static const springDuration = Duration(milliseconds: 350);
  static const springSheetDescription = SpringDescription(mass: 1, stiffness: 400, damping: 40);
  static const Curve spring = SpringCurve(springDescription, settleSeconds: 0.35);
  /// Sheets slide up on a critically damped spring: no overshoot (a sheet cannot go past its top).
  static const Curve springSheet = SpringCurve(springSheetDescription, settleSeconds: 0.4);
  static const Curve springSoft = SpringCurve(springSoftDescription, settleSeconds: 0.4);
}

/// A spring as a [Curve]: the position of a unit spring (0 → 1) over [settleSeconds], so it can drive any implicit animation.
class SpringCurve extends Curve {
  const SpringCurve(this.spring, {required this.settleSeconds});
  final SpringDescription spring;
  final double settleSeconds;

  @override
  double transformInternal(double t) => SpringSimulation(spring, 0, 1, 0).x(t * settleSeconds);
}


/// True when the person asked the system for less motion (iOS Reduce Motion): every animation in the app then jumps to its end.
bool reduceMotion(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// [d], or zero under Reduce Motion.
Duration motion(BuildContext context, Duration d) => reduceMotion(context) ? Duration.zero : d;

/// Fade + slide-up entrance for list items, 25 ms apart. Only for what is on the screen when its list first appears: a row that scrolls into
/// view later is simply there. Plays once.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({super.key, required this.index, required this.child, this.enabled = true});
  final int index;

  /// False for a list that already arrives in another way.
  final bool enabled;
  final Widget child;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> {
  bool? _plays;

  @override
  Widget build(BuildContext context) {
    final position = Scrollable.maybeOf(context)?.position;
    final plays = _plays ??= widget.enabled && !reduceMotion(context) && widget.index < 12 && !(position != null && position.hasPixels && (position.pixels > 0 || position.isScrollingNotifier.value));
    if (!plays || reduceMotion(context)) return widget.child;
    final delay = widget.index.clamp(0, 8) * 25;
    final total = delay + 220;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      builder: (context, v, child) {
        final t = Curves.easeOutCubic.transform(((v * total - delay) / 220).clamp(0.0, 1.0));
        return Opacity(opacity: t, child: Transform.translate(offset: Offset(0, (1 - t) * 12), child: child));
      },
      child: widget.child,
    );
  }
}

/// Page transitions of the platform, skipped under Reduce Motion.
class ReduceMotionTransitions extends PageTransitionsBuilder {
  const ReduceMotionTransitions(this.inner);
  final PageTransitionsBuilder inner;

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) =>
      reduceMotion(context) ? child : inner.buildTransitions<T>(route, context, animation, secondaryAnimation, child);
}

/// Push navigation on iOS: the horizontal shared-axis move (the page slides in along x while it fades in, the one below slides away
/// a little). It is the Cupertino slide underneath, so the edge swipe-back keeps working (the animations package's own shared axis has none).
class SharedAxisIosTransitions extends PageTransitionsBuilder {
  const SharedAxisIosTransitions();

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    if (reduceMotion(context)) return child;
    final fade = CurvedAnimation(parent: animation, curve: const Interval(0, 0.6, curve: Curves.easeOut));
    return const CupertinoPageTransitionsBuilder().buildTransitions<T>(route, context, animation, secondaryAnimation, FadeTransition(opacity: fade, child: child));
  }
}

/// The bottom-bar tabs: every branch keeps its state (like an IndexedStack) and a tab switch is a fade-through: the old tab fades out,
/// then the new one fades in with a slight scale-up ([Motion.medium]).
class FadeBranches extends StatefulWidget {
  const FadeBranches({super.key, required this.currentIndex, required this.children});
  final int currentIndex;
  final List<Widget> children;

  @override
  State<FadeBranches> createState() => _FadeBranchesState();
}

class _FadeBranchesState extends State<FadeBranches> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Motion.medium, value: 1);
  int? _previous;

  /// +1 when the new tab is to the right of the old one, -1 to the left: the new tab drifts in from that side.
  int _direction = 1;

  /// How far the incoming tab travels (logical pixels).
  static const double _shift = 14;

  @override
  void didUpdateWidget(FadeBranches old) {
    super.didUpdateWidget(old);
    if (old.currentIndex != widget.currentIndex) {
      _direction = widget.currentIndex > old.currentIndex ? 1 : -1;
      if (reduceMotion(context)) {
        _previous = null;
      } else {
        _previous = old.currentIndex;
        _c.forward(from: 0).whenComplete(() {
          if (mounted) setState(() => _previous = null);
        });
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The two fades overlap: the new tab is already arriving while the old one leaves, so the screen is never empty.
    final outgoing = CurvedAnimation(parent: _c, curve: const Interval(0, 0.5, curve: Curves.easeIn));
    final incoming = CurvedAnimation(parent: _c, curve: const Interval(0.08, 1, curve: Curves.easeOutCubic));
    return Stack(
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < widget.children.length; i++)
          Offstage(
            offstage: i != widget.currentIndex && i != _previous,
            child: TickerMode(
              enabled: i == widget.currentIndex,
              // The same widget chain for every tab, so a tab keeps its state when it is hidden.
              child: FadeTransition(
                opacity: i == widget.currentIndex ? incoming : (i == _previous ? ReverseAnimation(outgoing) : const AlwaysStoppedAnimation<double>(1)),
                // The same chain for every tab (a tab must keep its state): only the animation differs.
                child: SlideTransition(
                  position: i == widget.currentIndex ? _DriftTween(_direction * _shift).animate(incoming) : const AlwaysStoppedAnimation<Offset>(Offset.zero),
                  transformHitTests: false,
                  child: ScaleTransition(
                    scale: i == widget.currentIndex ? Tween<double>(begin: 0.985, end: 1).animate(incoming) : const AlwaysStoppedAnimation<double>(1),
                    // Only the tab on screen takes part in shared-element flights.
                    child: HeroMode(enabled: i == widget.currentIndex, child: widget.children[i]),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A few pixels of horizontal travel as a fraction of the screen width (what [SlideTransition] wants), ending at rest.
class _DriftTween extends Animatable<Offset> {
  const _DriftTween(this.pixels);
  final double pixels;

  @override
  Offset transform(double t) => Offset(pixels / 390 * (1 - t), 0);
}
