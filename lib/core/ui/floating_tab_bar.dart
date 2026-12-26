import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../motion.dart';
import '../theme/app_theme.dart';
import 'pressable.dart';
import 'tab_icons.dart';

class TabSpec {
  const TabSpec(this.glyph, this.label, this.key);
  final TabGlyph glyph;
  final String label;
  final Key key;
}

/// The floating pill tab bar: detached from the bottom edge, fully rounded, raised surface with a soft shadow. The active tab is a mint pill
/// with its icon and label (dark text); the pill slides to the next tab on a spring, with a light haptic. Inactive tabs are grey icons.
/// The active theme's [NavStyle] changes the look (frosted glass, a neon outline, a metal pill, a squared block); the layout and
/// the motion stay the same.
class FloatingTabBar extends StatelessWidget {
  const FloatingTabBar({super.key, required this.tabs, required this.currentIndex, required this.onSelect});
  final List<TabSpec> tabs;
  final int currentIndex;
  final ValueChanged<int> onSelect;

  static const double height = 64;
  static const double _pad = 8;
  static const double _activeWidth = 108;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final nav = ActiveTheme.pack.nav;
    final radius = BorderRadius.circular(nav.look == NavLook.pill ? height / 2 : nav.radius);
    final pillRadius = BorderRadius.circular(nav.look == NavLook.pill ? height : (nav.radius - _pad).clamp(4.0, height));
    // The active tab's ink: on the filled indicator it is the color on primary; the neon outline keeps the primary color itself.
    final activeInk = nav.look == NavLook.neon ? t.action : t.onAction;
    final BoxDecoration bar = switch (nav.look) {
      NavLook.pill => BoxDecoration(color: t.raised, borderRadius: radius, boxShadow: t.tabBarShadow),
      NavLook.glass => BoxDecoration(
          color: t.raised.withValues(alpha: 0.78),
          borderRadius: radius,
          border: Border.all(color: AppColors.cardEdge),
          boxShadow: t.tabBarShadow,
        ),
      NavLook.neon => BoxDecoration(
          color: t.background,
          borderRadius: radius,
          border: Border.all(color: t.action.withValues(alpha: 0.7), width: 1.2),
          boxShadow: [BoxShadow(color: t.action.withValues(alpha: 0.28), blurRadius: 22, spreadRadius: -4), ...t.tabBarShadow],
        ),
      NavLook.metal => BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [AppColors.surfaceTop, t.raised]),
          borderRadius: radius,
          border: Border.all(color: AppColors.outlineBright),
          boxShadow: t.tabBarShadow,
        ),
      NavLook.block => BoxDecoration(
          color: t.raised,
          borderRadius: radius,
          border: Border.all(color: AppColors.outlineBright, width: 1.5),
          boxShadow: t.tabBarShadow,
        ),
    };
    final BoxDecoration pill = switch (nav.look) {
      NavLook.neon => BoxDecoration(
          color: t.action.withValues(alpha: 0.12),
          borderRadius: pillRadius,
          border: Border.all(color: t.action, width: 1.5),
          boxShadow: [BoxShadow(color: t.action.withValues(alpha: 0.45), blurRadius: 14, spreadRadius: -2)],
        ),
      NavLook.metal => BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(t.action, AppColors.textPrimary, 0.35)!, t.action, Color.lerp(t.action, t.onAction, 0.12)!]),
          borderRadius: pillRadius,
        ),
      _ => BoxDecoration(color: t.action, borderRadius: pillRadius),
    };
    final Widget content = LayoutBuilder(builder: (context, c) {
        final n = tabs.length;
        final inner = c.maxWidth - _pad * 2;
        final inactiveW = (inner - _activeWidth) / (n - 1);
        return TweenAnimationBuilder<double>(
          tween: Tween(end: currentIndex.toDouble()),
          duration: motion(context, Motion.springDuration),
          curve: Motion.spring,
          builder: (context, pos, _) {
            final cp = pos.clamp(0.0, n - 1.0);
            final w = [for (var j = 0; j < n; j++) (1 - (j - cp).abs()).clamp(0.0, 1.0)];
            final raw = [for (var j = 0; j < n; j++) inactiveW + (_activeWidth - inactiveW) * w[j]];
            final scale = inner / raw.fold<double>(0, (a, b) => a + b);
            return Stack(children: [
              Positioned(
                left: _pad + pos * inactiveW,
                top: _pad,
                width: _activeWidth,
                height: height - _pad * 2,
                child: DecoratedBox(key: const ValueKey('tab-pill'), decoration: pill),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: _pad),
                child: Row(children: [
                  for (var j = 0; j < n; j++)
                    SizedBox(
                      width: raw[j] * scale,
                      height: height,
                      child: Semantics(
                        selected: j == currentIndex,
                        child: Pressable(
                          key: tabs[j].key,
                          haptic: true,
                          onTap: () => onSelect(j),
                          semanticLabel: tabs[j].label,
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                TabIcon(tabs[j].glyph, size: 24 - 3 * w[j], color: Color.lerp(t.textSecondary, activeInk, w[j])!),
                                ClipRect(
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    widthFactor: w[j],
                                    child: Padding(
                                      padding: const EdgeInsets.only(left: 5),
                                      child: Opacity(
                                        opacity: w[j],
                                        child: Text(tabs[j].label,
                                            maxLines: 1, softWrap: false, style: AppType.bodyS.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: activeInk)),
                                      ),
                                    ),
                                  ),
                                ),
                              ]),
                            ),
                          ),
                        ),
                      ),
                    ),
                ]),
              ),
            ]);
          },
        );
      });
    final Widget box = Container(key: const ValueKey('floating-tab-bar'), height: height, decoration: bar, child: content);
    if (nav.look != NavLook.glass) return box;
    return ClipRRect(borderRadius: radius, child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18), child: box));
  }
}
