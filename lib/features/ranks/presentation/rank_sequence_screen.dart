import 'dart:math' as math;
import '../../../core/haptics.dart';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/fit_text.dart';
import '../../workout/data/finish_service.dart';
import '../domain/ranks.dart';
import 'rank_badge.dart';

/// The Finish rank sequence: the ranks in [gains] animate in turn, in the order given. The overall rank stays at the top; the lifts fly in
/// below it one by one, their bars fill, and in a new division the new badge slams over the old one (with the haptic). Nothing
/// advances by itself: a tap fast-forwards the animation and, once it is done, a Continue button appears. [onDone] is
/// called once, by that button.
class RankSequenceScreen extends StatefulWidget {
  const RankSequenceScreen({super.key, required this.gains, required this.onDone, this.title = 'RANK PROGRESS', this.topInset = 52, this.overall});

  /// The overall rank whose rank-up was just shown full screen: it stands at the top with its new badge, already settled.
  final RankChange? overall;

  final String title;

  /// Room at the top for what its parent lays over it (the Skip button; Spotter and Skip after a workout).
  final double topInset;

  /// [SessionSummary.rankGains]: lifts, muscles, regions, overall, in that order.
  final List<RankChange> gains;
  final VoidCallback onDone;

  /// Total time budget for the whole sequence; each row gets an equal share within [minRow]..[maxRow].
  static const budget = Duration(milliseconds: 3600);
  static const minRow = Duration(milliseconds: 300);
  static const maxRow = Duration(milliseconds: 1100);

  @override
  State<RankSequenceScreen> createState() => _RankSequenceScreenState();
}

class _Row {
  const _Row({this.header, this.change});
  final String? header;
  final RankChange? change;
}

class _RankSequenceScreenState extends State<RankSequenceScreen> with SingleTickerProviderStateMixin {
  late final List<_Row> _rows;
  late final Duration _rowTime;
  late final AnimationController _c;
  final _buzzedRows = <int>{};
  bool _done = false;
  bool _complete = false;

  @override
  void initState() {
    super.initState();
    String? last;
    _rows = [];
    for (final g in widget.gains) {
      final h = switch (g.scope) {
        RankChangeScope.exercise => 'LIFTS',
        RankChangeScope.muscle => 'MUSCLES',
        RankChangeScope.region => 'REGIONS',
        RankChangeScope.overall => 'OVERALL RANK',
      };
      if (h != last) {
        _rows.add(_Row(header: h));
        last = h;
      }
      _rows.add(_Row(change: g));
    }
    final changes = widget.gains.length;
    final ms = (RankSequenceScreen.budget.inMilliseconds / math.max(1, changes)).clamp(RankSequenceScreen.minRow.inMilliseconds, RankSequenceScreen.maxRow.inMilliseconds);
    _rowTime = Duration(milliseconds: ms.round());
    _c = AnimationController(vsync: this, duration: _rowTime * changes + const Duration(milliseconds: 350));
    _c.addListener(_haptics);
    if (changes == 0) {
      _complete = true;
    } else {
      _c.forward().whenComplete(() {
        if (mounted) setState(() => _complete = true);
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reduce Motion: the result, without the show.
    if (reduceMotion(context) && !_complete) {
      _c.removeListener(_haptics);
      _c.value = 1;
      _complete = true;
    }
  }

  /// Which gain (not header) a row is: its position among the changes.
  int _changeIndex(int row) => _rows.take(row + 1).where((r) => r.change != null).length - 1;

  /// Fraction of the whole timeline at which change [i] starts / ends.
  double _start(int i) => (_rowTime * i).inMilliseconds / _c.duration!.inMilliseconds;
  double _end(int i) => (_rowTime * (i + 1)).inMilliseconds / _c.duration!.inMilliseconds;

  void _haptics() {
    for (var r = 0; r < _rows.length; r++) {
      final ch = _rows[r].change;
      if (ch == null) continue;
      final i = _changeIndex(r);
      final labelChanged = ch.fromScore == null || ch.fromScore!.label != ch.toScore.label;
      // Felt on the frame the new badge slams in, or else as the bar stops.
      final p = ((_c.value - _start(i)) / (_end(i) - _start(i))).clamp(0.0, 1.0);
      if ((p >= _GainRow.popsAt || _GainRow.swapped(ch, p)) && _buzzedRows.add(i)) {
        if (labelChanged) {
          Haptics.milestone();
        } else {
          Haptics.select();
        }
      }
    }
  }

  /// A tap while it plays: jump to the end of the animation (the Continue button then shows).
  void _fastForward() {
    if (_complete) return;
    _c.removeListener(_haptics);
    _c.value = 1;
    setState(() => _complete = true);
  }

  void _continue() {
    if (_done || !mounted) return;
    _done = true;
    widget.onDone();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: GestureDetector(
        key: const ValueKey('rank-sequence'),
        behavior: HitTestBehavior.opaque,
        onTap: _fastForward,
        child: SafeArea(
          child: Padding(
            // The first line is the Skip button's (top right, laid over this screen by its parent).
            padding: EdgeInsets.fromLTRB(16, widget.topInset, 16, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(widget.title, textAlign: TextAlign.center, style: AppType.displayL.copyWith(letterSpacing: 4, fontSize: 24)),
              const SizedBox(height: 4),
              Text(_complete ? ' ' : 'Tap to skip the animation', textAlign: TextAlign.center, style: AppType.bodyS.copyWith(color: AppColors.textTertiary)),
              const SizedBox(height: 14),
              if (widget.overall != null) Padding(padding: const EdgeInsets.only(bottom: 4), child: _GainRow(change: widget.overall!, progress: 1, large: true)),
              // The overall rank keeps its place at the top while the lifts come and go.
              if (_rows.any(_pinned))
                AnimatedBuilder(
                  animation: _c,
                  builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (var r = 0; r < _rows.length; r++)
                      if (_pinned(_rows[r])) _rowWidget(r),
                  ]),
                ),
              Expanded(
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (context, _) {
                    // Top-aligned while it fits; once it overflows the newest rows stay in view (reverse scroll).
                    return LayoutBuilder(
                      builder: (context, box) => SingleChildScrollView(
                        reverse: true,
                        // Still while it plays; at the end a long list can be looked through.
                        physics: _complete ? const ClampingScrollPhysics() : const NeverScrollableScrollPhysics(),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: box.maxHeight),
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              for (var r = 0; r < _rows.length; r++)
                                if (!_pinned(_rows[r])) _rowWidget(r),
                            ]),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (_complete && widget.gains.isEmpty)
                Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('No rank moved in this workout.', textAlign: TextAlign.center, style: AppType.body.copyWith(color: AppColors.textSecondary))),
              // The button's place is kept from the start: it fades in when the sequence is over, the list never jumps.
              const SizedBox(height: 8),
              SizedBox(
                height: 58,
                child: _complete ? FadeUp(child: BigButton(key: const ValueKey('after-continue'), label: 'Continue', icon: Icons.arrow_forward_rounded, onPressed: _continue)) : null,
              ),
            ]),
          ),
        ),
      ),
    );
  }

  static bool _pinned(_Row r) => r.change?.scope == RankChangeScope.overall;

  Widget _rowWidget(int r) {
    final row = _rows[r];
    final v = _c.value;
    if (row.header != null) {
      if (r + 1 < _rows.length && _pinned(_rows[r + 1])) return const SizedBox.shrink(); // named on its own card
      // A header shows with the first change after it.
      final next = _changeIndex(r) + 1;
      if (v < _start(next)) return const SizedBox.shrink();
      return _grow(v - _start(next), Container(width: double.infinity, padding: const EdgeInsets.fromLTRB(4, 14, 4, 6), child: Text(row.header!, style: AppType.label.copyWith(color: AppColors.textSecondary))));
    }
    final i = _changeIndex(r);
    if (v < _start(i)) return const SizedBox.shrink();
    final p = ((v - _start(i)) / (_end(i) - _start(i))).clamp(0.0, 1.0);
    return _grow(
      v - _start(i),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: _GainRow(key: ValueKey('gain-${row.change!.scope.name}-${row.change!.name}'), change: row.change!, progress: p, large: _pinned(row)),
      ),
    );
  }

  /// Makes room for a row in its first 160 ms ([since] its start, in fractions of the timeline), so the rows above slide instead of jumping.
  Widget _grow(double since, Widget child) => Align(
        alignment: Alignment.topCenter,
        heightFactor: Curves.easeOutCubic.transform((since * _c.duration!.inMilliseconds / 160).clamp(0.0, 1.0)),
        child: child,
      );
}

/// One rank climbing from its old score to its new one. Its card flies in from in front of the screen; the bar stands at the old RR, what was
/// won shows faintly ahead of it, then the bar fills that in (and wraps at a division) with the number following. On the frame it crosses into
/// a new division or tier, the new badge slams over the old one and the card lights up in its colour. [large]: the overall rank.
class _GainRow extends StatelessWidget {
  const _GainRow({super.key, required this.change, required this.progress, this.large = false});
  final RankChange change;
  final bool large;

  /// Where in the row's time the bar starts to move (the row has landed, the old value was seen), and where it stops.
  static const movesAt = 0.16, popsAt = 0.78;

  /// 0..1 through this row's animation.
  final double progress;

  static ({double ahead, double fill}) _gain(double progress) => gainPhases(((progress - movesAt) / (popsAt - movesAt)).clamp(0.0, 1.0));

  /// What the row shows at [progress]. A first placement has no "from": the badge shows the new rank and only the bar fills.
  static RankScore _at(RankChange c, double progress) => switch (c.fromScore) {
        null => c.toScore,
        final from => progress >= popsAt ? c.toScore : RankScore(from.value + (c.toScore.value - from.value) * _gain(progress).fill),
      };

  /// Past the edge of the old division.
  static bool swapped(RankChange c, double progress) => c.fromScore != null && _at(c, progress).label != c.fromScore!.label;

  @override
  Widget build(BuildContext context) {
    final from = change.fromScore, to = change.toScore;
    final gain = _gain(progress);
    final shown = _at(change, progress);
    final lit = swapped(change, progress) || (from == null && progress > popsAt);
    final newTier = from != null && from.tier != to.tier;
    final color = tierColor(shown.tier);
    final gainLp = ((to.value - (from?.value ?? 0)) * 100).round();
    final barProgress = from == null ? to.divisionProgress * gain.fill : shown.divisionProgress;
    // Within the division on screen: up to its end while the gain reaches into the next one.
    final ghost = from == null
        ? to.divisionProgress * gain.ahead
        : (from.value + (to.value - from.value) * gain.ahead - (shown.value - shown.divisionProgress)).clamp(0.0, 1.0);
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final appear = still ? 1.0 : Curves.easeOutCubic.transform((progress * 5).clamp(0.0, 1.0));
    final badge = large ? 74.0 : 54.0;
    return Opacity(
      opacity: appear,
      child: Transform.scale(
        // In from the front, and down onto its place.
        scale: 1 + 0.45 * (1 - appear),
        child: Shine(
          // A new division or tier: light sweeps over the card as the badge lands.
          playOnBuild: false,
          trigger: lit && progress < 1 ? true : null,
          child: GameCard(
            accent: lit || large ? color : null,
            glow: lit,
            padding: EdgeInsets.fromLTRB(12, large ? 14 : 10, 14, large ? 14 : 10),
            child: Row(children: [
              Burst(
                trigger: lit && progress < 1 ? true : null,
                // A new tier hits harder than a new division.
                power: newTier || large ? BurstPower.medium : BurstPower.subtle,
                color: color,
                radius: badge * (newTier ? 1.5 : 1.05),
                sparks: newTier ? 24 : 12,
                child: _BadgeSlam(score: shown, width: badge),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (large) Text('OVERALL RANK', style: AppType.label.copyWith(color: AppColors.textSecondary)),
                  Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                    Expanded(
                      child: large
                          ? _rankText(from, to, shown, color, AppType.titleL)
                          : FitText(change.name, maxLines: 2, minSize: 13, style: AppType.title.copyWith(fontSize: 16)),
                    ),
                    const SizedBox(width: 8),
                    Text(from == null ? 'NEW' : '+$gainLp RR',
                        key: ValueKey('gain-lp-${change.name}'), style: AppType.title.copyWith(fontSize: large ? 18 : 16, fontWeight: FontWeight.w800, color: AppColors.ink(AppColors.primary))),
                  ]),
                  if (!large) ...[
                    const SizedBox(height: 2),
                    _rankText(from, to, shown, color, AppType.bodyS),
                  ],
                  const SizedBox(height: 7),
                  RrBar(progress: barProgress, ghost: ghost, color: color, tier: shown.tier, height: 8, animate: false),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _rankText(RankScore? from, RankScore to, RankScore shown, Color color, TextStyle style) => Text(
        from == null
            ? 'Placed: ${to.labelWithRr}'
            : (from.label != to.label && progress >= 0.99 ? '${from.label} → ${to.label}' : shown.labelWithRr),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style.copyWith(color: AppColors.ink(color), fontWeight: FontWeight.w700, fontSize: style == AppType.titleL ? 19 : null),
      );
}

/// A rank badge that is replaced with force: when [score] gets another division or tier, the old badge is knocked out of the way and the new
/// one comes down from above and springs. It has its own time, however short the row's is.
class _BadgeSlam extends StatefulWidget {
  const _BadgeSlam({required this.score, required this.width});
  final RankScore score;
  final double width;

  @override
  State<_BadgeSlam> createState() => _BadgeSlamState();
}

class _BadgeSlamState extends State<_BadgeSlam> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  RankScore? _old;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 750), value: 1);
  }

  @override
  void didUpdateWidget(_BadgeSlam old) {
    super.didUpdateWidget(old);
    if (old.score.label != widget.score.label && !reduceMotion(context)) {
      _old = old.score;
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _badge(RankScore s) => RankBadge(score: s, size: BadgeSize.small, width: widget.width, animate: false);

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final v = _c.value, old = _old;
          final fall = (v / 0.2).clamp(0.0, 1.0), spring = ((v - 0.2) / 0.8).clamp(0.0, 1.0), gone = (v / 0.45).clamp(0.0, 1.0);
          return Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
            if (old != null && gone < 1)
              Positioned.fill(
                child: Opacity(
                  opacity: 1 - gone,
                  child: Transform.translate(offset: Offset(26 * gone, -34 * gone), child: Transform.rotate(angle: 0.7 * gone, child: Transform.scale(scale: 1 - 0.3 * gone, child: _badge(old)))),
                ),
              ),
            Opacity(
              opacity: fall,
              child: Transform.scale(scale: fall < 1 ? 2.4 - 1.55 * Curves.easeIn.transform(fall) : 0.85 + 0.15 * Curves.elasticOut.transform(spring), child: _badge(widget.score)),
            ),
          ]);
        },
      );
}
