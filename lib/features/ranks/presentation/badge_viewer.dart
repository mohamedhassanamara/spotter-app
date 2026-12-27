import 'package:flutter/material.dart';

import '../../../core/haptics.dart';
import '../../../core/motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../domain/ranks.dart';
import 'rank_badge.dart';

/// Every step of the ladder that has a badge of its own, lowest first: Iron 1 … Olympian 3, Immortal.
final ladderSteps = [for (var p = 0; p <= RankScore.apexPoints.toInt(); p++) RankScore(p.toDouble())];

/// One step of a ladder as the viewer shows it over the whole screen.
class LadderStep {
  const LadderStep({required this.label, required this.color, required this.art, this.state, this.here = false, this.asks = const []});
  final String label;
  final Color color;

  /// The badge, as large as the room it gets.
  final Widget Function(BoxConstraints room) art;

  /// "You are here", "Already passed", "Still ahead of you"; null when the person is not on the ladder yet.
  final String? state;
  final bool here;

  /// What the step takes: (name, amount).
  final List<(String, String)> asks;
}

/// Opens the badge of [points] over the whole screen; swiping goes through all the others. [asks] says what a step takes (one line per lift).
Future<void> showBadgeViewer(BuildContext context, {required double points, RankScore? overall, List<(String, String)> Function(double points)? asks}) => showLadderViewer(
      context,
      at: points.floor(),
      steps: [
        for (final s in ladderSteps)
          LadderStep(
            label: s.label,
            color: tierColor(s.tier),
            art: (room) => RankBadge(score: s, size: BadgeSize.hero, width: (room.maxHeight * 0.5 / RankBadge.aspect).clamp(140.0, room.maxWidth * 0.82)),
            here: overall?.label == s.label,
            state: overall == null
                ? null
                : overall.label == s.label
                    ? 'You are here · ${overall.rr} RR'
                    : overall.value >= s.value
                        ? 'Already passed'
                        : 'Still ahead of you',
            asks: asks?.call(s.value) ?? const [],
          ),
      ],
    );

/// Opens step [at] of a ladder over the whole screen; swiping goes through the others.
Future<void> showLadderViewer(BuildContext context, {required List<LadderStep> steps, required int at}) =>
    Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<void>(
      transitionDuration: motion(context, Motion.medium),
      reverseTransitionDuration: motion(context, Motion.quick),
      pageBuilder: (_, _, _) => LadderViewer(steps: steps, at: at),
      transitionsBuilder: (_, a, _, child) {
        final c = CurvedAnimation(parent: a, curve: Motion.enter, reverseCurve: Motion.exit);
        return FadeTransition(opacity: c, child: ScaleTransition(scale: Tween(begin: 0.94, end: 1.0).animate(c), child: child));
      },
    ));

class LadderViewer extends StatefulWidget {
  const LadderViewer({super.key, required this.steps, required this.at});
  final List<LadderStep> steps;
  final int at;

  @override
  State<LadderViewer> createState() => _LadderViewerState();
}

class _LadderViewerState extends State<LadderViewer> {
  late int _at = widget.at.clamp(0, widget.steps.length - 1);
  late final PageController _pages = PageController(initialPage: _at);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int i) {
    if (i < 0 || i >= widget.steps.length) return;
    reduceMotion(context) ? _pages.jumpToPage(i) : _pages.animateToPage(i, duration: Motion.medium, curve: Motion.standard);
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.steps[_at].color;
    return Scaffold(
      key: const ValueKey('badge-viewer'),
      body: AnimatedContainer(
        duration: motion(context, Motion.slow),
        decoration: BoxDecoration(gradient: RadialGradient(center: const Alignment(0, -0.25), radius: 0.95, colors: [color.withValues(alpha: 0.24), color.withValues(alpha: 0)])),
        child: SafeArea(
          child: Column(children: [
            Row(children: [
              IconButton(key: const ValueKey('badge-viewer-close'), tooltip: 'Close', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
              const Spacer(),
              Text('${_at + 1} of ${widget.steps.length}', style: AppType.bodyS.copyWith(color: AppColors.textSecondary, fontFeatures: AppType.tabular)),
              const SizedBox(width: 16),
            ]),
            Expanded(
              child: PageView.builder(
                controller: _pages,
                itemCount: widget.steps.length,
                onPageChanged: (i) {
                  Haptics.select();
                  setState(() => _at = i);
                },
                itemBuilder: (context, i) => _page(context, widget.steps[i]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                IconButton(tooltip: 'Previous badge', onPressed: _at == 0 ? null : () => _go(_at - 1), icon: const Icon(Icons.chevron_left_rounded, size: 32)),
                Text('Swipe to see them all', style: AppType.caption.copyWith(color: AppColors.textSecondary)),
                IconButton(tooltip: 'Next badge', onPressed: _at == widget.steps.length - 1 ? null : () => _go(_at + 1), icon: const Icon(Icons.chevron_right_rounded, size: 32)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _page(BuildContext context, LadderStep step) => LayoutBuilder(
        builder: (context, c) => SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              step.art(c),
              const SizedBox(height: 18),
              Text(step.label, style: AppType.displayL.copyWith(color: step.color)),
              if (step.state != null) ...[
                const SizedBox(height: 4),
                Text(step.state!, style: AppType.body.copyWith(color: step.here ? AppColors.textPrimary : AppColors.textSecondary, fontWeight: step.here ? FontWeight.w700 : null)),
              ],
              if (step.asks.isNotEmpty) ...[
                const SizedBox(height: 20),
                Row(children: [
                  for (final (name, amount) in step.asks)
                    Expanded(
                      child: Column(children: [
                        Text(amount, style: AppType.number),
                        const SizedBox(height: 2),
                        Text(name, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.caption.copyWith(color: AppColors.textSecondary)),
                      ]),
                    ),
                ]),
              ],
            ]),
          ),
        ),
      );
}
