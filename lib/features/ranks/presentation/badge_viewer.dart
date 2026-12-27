import 'package:flutter/material.dart';

import '../../../core/haptics.dart';
import '../../../core/motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../domain/ranks.dart';
import 'rank_badge.dart';

/// Every step of the ladder that has a badge of its own, lowest first: Iron 1 … Olympian 3, Immortal.
final ladderSteps = [for (var p = 0; p <= RankScore.apexPoints.toInt(); p++) RankScore(p.toDouble())];

/// Opens the badge of [points] over the whole screen; swiping goes through all the others. [asks] says what a step takes (one line per lift).
Future<void> showBadgeViewer(BuildContext context, {required double points, RankScore? overall, List<(String, String)> Function(double points)? asks}) =>
    Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<void>(
      transitionDuration: motion(context, Motion.medium),
      reverseTransitionDuration: motion(context, Motion.quick),
      pageBuilder: (_, _, _) => BadgeViewer(points: points, overall: overall, asks: asks),
      transitionsBuilder: (_, a, _, child) {
        final c = CurvedAnimation(parent: a, curve: Motion.enter, reverseCurve: Motion.exit);
        return FadeTransition(opacity: c, child: ScaleTransition(scale: Tween(begin: 0.94, end: 1.0).animate(c), child: child));
      },
    ));

class BadgeViewer extends StatefulWidget {
  const BadgeViewer({super.key, required this.points, this.overall, this.asks});
  final double points;
  final RankScore? overall;
  final List<(String, String)> Function(double points)? asks;

  @override
  State<BadgeViewer> createState() => _BadgeViewerState();
}

class _BadgeViewerState extends State<BadgeViewer> {
  late int _at = widget.points.floor().clamp(0, ladderSteps.length - 1);
  late final PageController _pages = PageController(initialPage: _at);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int i) {
    if (i < 0 || i >= ladderSteps.length) return;
    reduceMotion(context) ? _pages.jumpToPage(i) : _pages.animateToPage(i, duration: Motion.medium, curve: Motion.standard);
  }

  @override
  Widget build(BuildContext context) {
    final color = tierColor(ladderSteps[_at].tier);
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
              Text('${_at + 1} of ${ladderSteps.length}', style: AppType.bodyS.copyWith(color: AppColors.textSecondary, fontFeatures: AppType.tabular)),
              const SizedBox(width: 16),
            ]),
            Expanded(
              child: PageView.builder(
                controller: _pages,
                itemCount: ladderSteps.length,
                onPageChanged: (i) {
                  Haptics.select();
                  setState(() => _at = i);
                },
                itemBuilder: (context, i) => _page(context, ladderSteps[i]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                IconButton(tooltip: 'Previous badge', onPressed: _at == 0 ? null : () => _go(_at - 1), icon: const Icon(Icons.chevron_left_rounded, size: 32)),
                Text('Swipe to see them all', style: AppType.caption.copyWith(color: AppColors.textSecondary)),
                IconButton(tooltip: 'Next badge', onPressed: _at == ladderSteps.length - 1 ? null : () => _go(_at + 1), icon: const Icon(Icons.chevron_right_rounded, size: 32)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _page(BuildContext context, RankScore step) {
    final color = tierColor(step.tier);
    final asks = widget.asks?.call(step.value) ?? const <(String, String)>[];
    final mine = widget.overall;
    final here = mine != null && mine.label == step.label;
    final state = mine == null
        ? null
        : here
            ? 'You are here · ${mine.rr} RR'
            : mine.value >= step.value
                ? 'Already passed'
                : 'Still ahead of you';
    return LayoutBuilder(
      builder: (context, c) {
        final width = (c.maxHeight * 0.5 / RankBadge.aspect).clamp(140.0, c.maxWidth * 0.82);
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              RankBadge(score: step, size: BadgeSize.hero, width: width),
              const SizedBox(height: 18),
              Text(step.label, style: AppType.displayL.copyWith(color: color)),
              if (state != null) ...[
                const SizedBox(height: 4),
                Text(state, style: AppType.body.copyWith(color: here ? AppColors.textPrimary : AppColors.textSecondary, fontWeight: here ? FontWeight.w700 : null)),
              ],
              if (asks.isNotEmpty) ...[
                const SizedBox(height: 20),
                Row(children: [
                  for (final (name, kg) in asks)
                    Expanded(
                      child: Column(children: [
                        Text(kg, style: AppType.number),
                        const SizedBox(height: 2),
                        Text(name, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.caption.copyWith(color: AppColors.textSecondary)),
                      ]),
                    ),
                ]),
              ],
            ]),
          ),
        );
      },
    );
  }
}
