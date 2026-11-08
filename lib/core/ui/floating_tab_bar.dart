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
    return Container(
      key: const ValueKey('floating-tab-bar'),
      height: height,
      decoration: BoxDecoration(color: t.raised, borderRadius: BorderRadius.circular(height / 2), boxShadow: t.tabBarShadow),
      child: LayoutBuilder(builder: (context, c) {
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
                child: DecoratedBox(key: const ValueKey('tab-pill'), decoration: BoxDecoration(color: t.mint, borderRadius: BorderRadius.circular(height))),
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
                                TabIcon(tabs[j].glyph, size: 24 - 3 * w[j], color: Color.lerp(t.textSecondary, t.onMint, w[j])!),
                                ClipRect(
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    widthFactor: w[j],
                                    child: Padding(
                                      padding: const EdgeInsets.only(left: 5),
                                      child: Opacity(
                                        opacity: w[j],
                                        child: Text(tabs[j].label,
                                            maxLines: 1, softWrap: false, style: AppType.bodyS.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: t.onMint)),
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
      }),
    );
  }
}
