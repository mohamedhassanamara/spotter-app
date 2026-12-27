import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/ui/ui.dart';
import '../domain/level_borders.dart';
import 'level_frame.dart';

/// Home or Profile → tap the level: how far the next one is, then every level border, the ones reached and the ones still ahead (with the level that unlocks them).
Future<void> showLevelBordersSheet(BuildContext context, {required int level}) => showAppSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (_) => LevelBordersSheet(level: level),
    );

class LevelBordersSheet extends StatelessWidget {
  const LevelBordersSheet({super.key, required this.level});
  final int level;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final current = LevelBorder.forLevel(level);
    final next = LevelBorder.nextAfter(level);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      maxChildSize: 0.95,
      builder: (context, scroll) => ListView(
        key: const ValueKey('level-borders-sheet'),
        controller: scroll,
        padding: EdgeInsets.fromLTRB(20, 8, 20, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          const _LevelNow(),
          const SizedBox(height: 22),
          Text('Level borders', style: t.titleL),
          const SizedBox(height: 4),
          Text(
            next == null
                ? 'You have the last border: ${current.name}.'
                : 'Yours: ${current.name}. Next: ${next.name} at level ${next.minLevel}. A new border every few levels, each one more ornate.',
            style: t.bodyS.copyWith(color: t.textSecondary),
          ),
          const SizedBox(height: 16),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 3,
            mainAxisSpacing: 12,
            crossAxisSpacing: 8,
            childAspectRatio: 0.74,
            children: [
              for (final b in LevelBorder.all)
                _BorderTile(border: b, unlocked: level >= b.minLevel, current: identical(b, current), level: level),
            ],
          ),
        ],
      ),
    );
  }
}

/// The level now, in its border, with the way to the next one in percent.
class _LevelNow extends ConsumerWidget {
  const _LevelNow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final level = ref.watch(levelProvider);
    return Row(children: [
      LevelFrame(level: level.level, size: 104, childSize: 75, child: LevelBadge(level: level.level, size: 75, label: true)),
      const SizedBox(width: 14),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Text('${(level.progress * 100).round()}%', key: const ValueKey('level-percent'), style: AppType.displayL.copyWith(color: AppColors.xp)),
            const SizedBox(width: 6),
            Flexible(child: Text('to level ${level.level + 1}', style: AppType.bodyS.copyWith(color: t.textSecondary))),
          ]),
          const SizedBox(height: 8),
          SProgressBar(value: level.progress, color: AppColors.xp, height: 8, semanticLabel: 'Progress to level ${level.level + 1}'),
          const SizedBox(height: 6),
          Text('${level.xpIntoLevel} / ${level.xpForNext} XP', style: AppType.bodyS.copyWith(color: t.textSecondary, fontFeatures: AppType.tabular)),
        ]),
      ),
    ]);
  }
}

class _BorderTile extends StatelessWidget {
  const _BorderTile({required this.border, required this.unlocked, required this.current, required this.level});
  final LevelBorder border;
  final bool unlocked, current;
  final int level;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      key: ValueKey('level-border-tile-${border.minLevel}'),
      decoration: BoxDecoration(
        color: t.raised,
        borderRadius: BorderRadius.circular(t.chipRadius),
        border: Border.all(color: current ? t.mint : t.hairline, width: current ? 2 : 1),
      ),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Opacity(
          opacity: unlocked ? 1 : 0.35,
          child: LevelFrame(
            level: level,
            border: border,
            size: 76,
            childSize: 44,
            animate: unlocked,
            child: DecoratedBox(
              decoration: BoxDecoration(shape: BoxShape.circle, color: t.card),
              child: Center(
                child: unlocked
                    ? Text('${border.minLevel}', style: t.bodyS.copyWith(fontWeight: FontWeight.w800, color: t.text))
                    : Icon(Icons.lock_rounded, size: 16, color: t.textSecondary),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(border.name, style: t.bodyS.copyWith(fontWeight: FontWeight.w700, color: unlocked ? t.text : t.textSecondary)),
        Text(current ? 'Yours' : 'Level ${border.minLevel}', style: t.caption.copyWith(color: current ? t.mint : t.textSecondary)),
      ]),
    );
  }
}
