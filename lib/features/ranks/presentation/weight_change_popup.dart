import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/ui/ui.dart';
import '../../../core/haptics.dart';
import '../../../core/motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/overlays.dart';
import '../../coach/domain/suggestion_engine.dart' show formatKg;
import '../domain/ranks.dart';
import '../domain/weight_rank_change.dart';
import 'rank_badge.dart';

OverlayEntry? _current;
GlobalKey<_BannerState>? _banner;
Timer? _hide;

/// "Weight change detected" banner at the top of the screen; tapping it opens the overall rank change.
/// A newer change replaces the one showing. It hides itself after a few seconds.
void showWeightChangePopup(NavigatorState navigator, WeightRankChange change) {
  _remove();
  final overlay = navigator.overlay;
  if (overlay == null) return;
  final key = _banner = GlobalKey<_BannerState>();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (ctx) => _Banner(
      key: key,
      change: change,
      onTap: () {
        dismissWeightChangePopup();
        showAppSheet<void>(context: navigator.context, builder: (_) => WeightRankSheet(change: change));
      },
      onGone: () {
        if (_banner == key) _remove();
      },
    ),
  );
  _current = entry;
  overlay.insert(entry);
  Haptics.tap();
  _hide = Timer(const Duration(seconds: 6), dismissWeightChangePopup);
}

/// Slides the banner back out (at once under Reduce Motion).
void dismissWeightChangePopup() {
  _hide?.cancel();
  _hide = null;
  final state = _banner?.currentState;
  state == null ? _remove() : state.leave();
}

void _remove() {
  _hide?.cancel();
  _hide = null;
  _current?.remove();
  _current = null;
  _banner = null;
}

String _signedKg(double d) => '${d >= 0 ? '+' : '−'}${formatKg(d.abs())} kg';

class _Banner extends StatefulWidget {
  const _Banner({super.key, required this.change, required this.onTap, required this.onGone});
  final WeightRankChange change;
  final VoidCallback onTap;

  /// It has left the screen.
  final VoidCallback onGone;

  @override
  State<_Banner> createState() => _BannerState();
}

class _BannerState extends State<_Banner> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Motion.medium, reverseDuration: Motion.quick);
  bool _started = false, _leaving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    reduceMotion(context) ? _c.value = 1 : _c.forward();
  }

  void leave() {
    if (_leaving) return;
    setState(() => _leaving = true);
    if (reduceMotion(context)) return widget.onGone();
    _c.reverse().then((_) => widget.onGone());
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.change;
    final top = MediaQuery.of(context).viewPadding.top + 8;
    final anim = CurvedAnimation(parent: _c, curve: Motion.enter, reverseCurve: Motion.exit);
    return Positioned(
      top: top,
      left: 16,
      right: 16,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, -1.4), end: Offset.zero).animate(anim),
        child: FadeTransition(
          opacity: anim,
          child: IgnorePointer(ignoring: _leaving, child: Dismissible(
            key: const ValueKey('weight-change-popup'),
            direction: DismissDirection.up,
            onDismissed: (_) => widget.onGone(),
            child: Material(
              color: AppColors.surfaceHigh,
              elevation: 8,
              shadowColor: Colors.black54,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.card), side: BorderSide(color: AppColors.outline)),
              child: InkWell(
                borderRadius: BorderRadius.circular(Radii.card),
                onTap: widget.onTap,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                  child: Row(children: [
                    Icon(Icons.monitor_weight_rounded, color: AppColors.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Text('Weight change detected', style: AppType.title.copyWith(color: AppColors.textPrimary)),
                        const SizedBox(height: 2),
                        Text(
                          '${formatKg(c.fromKg)} → ${formatKg(c.toKg)} kg (${_signedKg(c.deltaKg)}) · Tap to see your rank',
                          style: AppType.bodyS.copyWith(color: AppColors.textSecondary),
                        ),
                      ]),
                    ),
                    Icon(Icons.chevron_right_rounded, color: AppColors.textTertiary),
                  ]),
                ),
              ),
            ),
          )),
        ),
      ),
    );
  }
}

/// Overall rank before → after the weigh-in.
class WeightRankSheet extends StatelessWidget {
  const WeightRankSheet({super.key, required this.change});
  final WeightRankChange change;

  @override
  Widget build(BuildContext context) {
    final c = change;
    final rr = c.deltaRr;
    final color = rr > 0 ? AppColors.primary : (rr < 0 ? AppColors.danger : AppColors.textSecondary);
    return AppSheet(
      title: 'Global rank',
      subtitle: 'Bodyweight ${formatKg(c.fromKg)} → ${formatKg(c.toKg)} kg (${_signedKg(c.deltaKg)}). Your lifts are scored at your latest weight.',
      children: [
        if (c.after == null)
          Text('No global rank yet: log a few lifts to get one.', style: AppType.body.copyWith(color: AppColors.textSecondary))
        else ...[
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _Side(label: 'Before', score: c.before),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Icon(Icons.arrow_forward_rounded, color: AppColors.textTertiary)),
            _Side(label: 'Now', score: c.after),
          ]),
          const SizedBox(height: 16),
          Center(
            child: Text(
              rr == 0 ? 'No change' : '${rr > 0 ? '+' : '−'}${rr.abs()} RR',
              style: AppType.number.copyWith(color: color),
            ),
          ),
          if (c.labelChanged && c.before != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Center(
                child: Text(
                  rr > 0 ? 'Ranked up to ${c.after!.label}' : 'Dropped to ${c.after!.label}',
                  style: AppType.bodyS.copyWith(color: AppColors.textSecondary),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _Side extends StatelessWidget {
  const _Side({required this.label, required this.score});
  final String label;
  final RankScore? score;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Text(label.toUpperCase(), style: AppType.label.copyWith(color: AppColors.textTertiary)),
        const SizedBox(height: 8),
        RankBadge(score: score, size: BadgeSize.medium),
        const SizedBox(height: 8),
        Text(score?.labelWithRr ?? 'Unranked', style: AppType.bodyS.copyWith(color: AppColors.textPrimary)),
      ]);
}
