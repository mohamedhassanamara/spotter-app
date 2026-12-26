import '../../../core/domain/units.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/ui.dart';
import '../../../app_providers.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../store/data/reward_providers.dart';
import '../../store/data/store_providers.dart';
import '../../store/domain/rewards.dart';
import '../../store/presentation/my_card_screen.dart';
import '../../store/presentation/profile_cosmetics.dart';
import '../../store/presentation/progression_screens.dart';
import '../../store/presentation/season_screens.dart';
import '../../store/presentation/reward_widgets.dart';
import '../../store/presentation/cosmetic_art.dart';
import '../../store/presentation/store_widgets.dart' show CoinIcon, CreditAmount;
import '../../gamification/domain/achievements.dart';
import '../../gamification/domain/streaks.dart';
import '../../gamification/presentation/level_borders_sheet.dart';
import '../../gamification/presentation/level_frame.dart';
import '../../ranks/domain/ranks.dart';
import '../../ranks/presentation/progress_screen.dart' show enterBodyweight;
import '../../../core/platform/platform_words.dart';

IconData achievementIcon(String name) => switch (name) {
      'fitness' => Icons.fitness_center_rounded,
      'cardio' => Icons.local_fire_department_rounded,
      'trophy' => Icons.emoji_events_rounded,
      'shield' => Icons.shield_rounded,
      'bed' => Icons.bedtime_rounded,
      'trending' => Icons.trending_up_rounded,
      'target' => Icons.gps_fixed_rounded,
      'fire' => Icons.local_fire_department_rounded,
      'rank' => Icons.military_tech_rounded,
      'star' => Icons.star_rounded,
      'weight' => Icons.scale_rounded,
      'bolt' => Icons.bolt_rounded,
      'crown' => Icons.workspace_premium_rounded,
      'compass' => Icons.explore_rounded,
      'leaf' => Icons.eco_rounded,
      'moon' => Icons.bedtime_rounded,
      'calendar' => Icons.event_available_rounded,
      'layers' => Icons.layers_rounded,
      _ => Icons.star_rounded,
    };

/// You: your card, your level, the season, what you own and what you have earned.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final level = ref.watch(levelProvider);
    final days = ref.watch(dayStreakProvider);
    final history = ref.watch(historyProvider).value;
    final thisWeek = history == null ? 0 : sessionsThisWeek(history, ref.watch(clockProvider)());
    final discipline = ref.watch(disciplineProvider);
    final bw = ref.watch(latestBodyWeightProvider).value;
    final number = NumberFormat.decimalPattern();

    return Scaffold(
      appBar: AppBar(
        title: const Text('You'),
        actions: [
          IconButton(
            iconSize: 26,
            tooltip: 'Settings',
            onPressed: () => context.push(Routes.settings),
            icon: const Icon(Icons.settings_outlined),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          const _ProfileHeader(),
          const SizedBox(height: 20),
          // The level border around the badge changes as the level grows; tap it to see them all.
          Pressable(
            key: const ValueKey('profile-level-border'),
            onTap: () => showLevelBordersSheet(context, level: level.level),
            scale: 0.985,
            child: Row(children: [
              LevelFrame(level: level.level, size: 84, childSize: 60, child: LevelBadge(level: level.level, size: 60)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  RollingText('Level ${level.level}', style: AppType.titleL.copyWith(color: t.text)),
                  const SizedBox(height: 8),
                  RrBar(progress: level.progress, color: AppColors.xp),
                  const SizedBox(height: 6),
                  RollingText('${number.format(level.xpForNext - level.xpIntoLevel)} XP to level ${level.level + 1}',
                      style: AppType.bodyS.copyWith(color: t.textSecondary, fontFeatures: AppType.tabular)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 20),
          IntrinsicHeight(
            child: Row(children: [
              _Figure(value: '${days?.days ?? 0}', label: 'day streak'),
              VerticalDivider(width: 1, thickness: 0.5, color: t.hairline),
              _Figure(key: const ValueKey('profile-sessions-this-week'), value: '$thisWeek', label: 'this week'),
              VerticalDivider(width: 1, thickness: 0.5, color: t.hairline),
              _Figure(value: number.format(history?.sessions.length ?? 0), label: 'workouts'),
            ]),
          ),
          const SizedBox(height: 24),
          SeasonCard(onTap: () => context.push(Routes.season)),
          const SizedBox(height: 12),
          const _Ways(),
          const SectionLabel('About you'),
          Rows(children: [
            PlainRow(
              key: const ValueKey('profile-bodyweight'),
              onTap: () => enterBodyweight(context, ref),
              title: 'Bodyweight',
              detail: bw == null
                  ? 'Ranks need it'
                  : '${bw.source == 'health' ? 'From ${PlatformWords.health}' : 'Entered by you'}, ${DateFormat('d MMM').format(bw.measuredAt)}',
              trailing: RollingText(bw == null ? 'Add' : '${formatKg1(bw.kg)} $unitLabel', align: TextAlign.end, style: AppType.number.copyWith(fontSize: 22, color: t.text)),
              chevron: true,
            ),
            PlainRow(
              title: 'Sticking to the plan',
              detail: discipline == null
                  ? 'How often you lift what Spotter suggests. Log a few sets to see it.'
                  : discipline >= 85
                      ? 'You mostly lift what Spotter suggests.'
                      : discipline >= 70
                          ? 'You often pick a different weight.'
                          : 'You mostly pick your own weights.',
              trailing: RollingText(discipline == null ? '–' : '${discipline.round()}%', align: TextAlign.end, style: AppType.number.copyWith(fontSize: 22, color: t.text)),
            ),
          ]),
          const _AchievementsPreview(),
        ],
      ),
    );
  }
}

/// A number and what it counts, one of a strip.
class _Figure extends StatelessWidget {
  const _Figure({super.key, required this.value, required this.label});
  final String value, label;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          FittedBox(fit: BoxFit.scaleDown, child: RollingText(value, align: TextAlign.center, style: AppType.displayL.copyWith(color: context.tokens.text))),
          Text(label, textAlign: TextAlign.center, style: AppType.bodyS.copyWith(color: context.tokens.textSecondary)),
        ]),
      );
}

/// What training earned: the store, the things you own, the level rewards.
class _Ways extends ConsumerWidget {
  const _Ways();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final claimable = ref.watch(claimableCountProvider);
    final held = (ref.watch(inventoryProvider).value ?? const []).length;
    final next = ref.watch(levelCheckpointsProvider).where((c) => !c.reached).firstOrNull;
    return Rows(children: [
      PlainRow(
        key: const ValueKey('hub-store'),
        onTap: () => context.push(Routes.store),
        leading: Icon(Icons.storefront_outlined, color: t.textSecondary),
        leadingWidth: 40,
        title: 'Store',
        detail: 'Looks for the app, for Spotter and for your card',
        trailing: CreditAmount(ref.watch(creditsBalanceProvider).value ?? 0),
        chevron: true,
      ),
      PlainRow(
        key: const ValueKey('hub-rewards'),
        onTap: () => showLevelRewards(context),
        leading: Icon(Icons.redeem_rounded, color: t.textSecondary),
        leadingWidth: 40,
        title: 'Rewards',
        detail: claimable > 0 ? '$claimable waiting for you' : next == null ? 'A reward every few levels' : 'The next one is at level ${next.level}',
        trailing: PopBadge(
          child: claimable == 0
              ? null
              : Container(
                  constraints: const BoxConstraints(minWidth: 26),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: t.mint, borderRadius: BorderRadius.circular(13)),
                  child: Text('$claimable', textAlign: TextAlign.center, style: AppType.label.copyWith(fontWeight: FontWeight.w800, color: AppColors.onPrimary)),
                ),
        ),
        chevron: true,
      ),
      PlainRow(
        key: const ValueKey('hub-inventory'),
        onTap: () => context.push(Routes.inventory),
        leading: Icon(Icons.backpack_outlined, color: t.textSecondary),
        leadingWidth: 40,
        title: 'Your things',
        detail: held == 0 ? 'Boosts, shields, titles and looks you own' : '$held item${held == 1 ? '' : 's'} ready to use',
      ),
    ]);
  }
}

/// The last achievements and the ones closest to being earned; the rest a tap away.
class _AchievementsPreview extends ConsumerWidget {
  const _AchievementsPreview();

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncBody(
        value: ref.watch(achievementsProvider),
        loading: const Padding(padding: EdgeInsets.only(top: 22), child: Skeleton(height: 320, radius: Radii.card)),
        builder: (list) {
          final claims = ref.watch(achievementClaimsProvider);
          final done = [...list.where((a) => a.unlockedAt != null)]..sort((a, b) {
              final due = ((claims[b.def.key]?.due ?? 0) > 0 ? 1 : 0) - ((claims[a.def.key]?.due ?? 0) > 0 ? 1 : 0);
              return due != 0 ? due : b.unlockedAt!.compareTo(a.unlockedAt!);
            });
          final close = [...list.where((a) => a.unlockedAt == null)]..sort((a, b) => b.progress.compareTo(a.progress));
          final last = done.take(3).toList();
          final shown = [...last, ...close.take(6 - last.length)];
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SectionLabel('Achievements',
                trailing: Text('${done.length} of ${list.length}',
                    key: const ValueKey('achievements-count'), style: AppType.bodyS.copyWith(color: context.tokens.textSecondary))),
            _AchievementGrid(shown),
            const SizedBox(height: 4),
            SButton(
              key: const ValueKey('achievements-all'),
              label: 'See all ${list.length}',
              variant: SButtonVariant.secondary,
              onPressed: () => context.push(Routes.achievements),
            ),
          ]);
        },
      );
}

class _AchievementGrid extends StatelessWidget {
  const _AchievementGrid(this.list);
  final List<AchievementState> list;

  @override
  Widget build(BuildContext context) => GridView.builder(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 10,
          mainAxisSpacing: 8,
          // The medal, two lines of name and one below: as tall as the text asks for.
          mainAxisExtent: 108 + MediaQuery.textScalerOf(context).scale(54),
        ),
        itemCount: list.length,
        itemBuilder: (_, i) => _AchievementTile(list[i]),
      );
}

/// Every achievement, by kind.
class AchievementsScreen extends ConsumerWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('Achievements')),
        body: AsyncBody(
          value: ref.watch(achievementsProvider),
          builder: (list) => ListView(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 32 + MediaQuery.paddingOf(context).bottom),
            children: [
              for (final cat in AchievementCategory.values)
                if (list.any((a) => a.def.category == cat)) ...[
                  SectionLabel(cat.label,
                      key: ValueKey('achievements-${cat.name}'),
                      trailing: Text('${list.where((a) => a.def.category == cat && a.unlockedAt != null).length} of ${list.where((a) => a.def.category == cat).length}',
                          style: AppType.bodyS.copyWith(color: context.tokens.textSecondary))),
                  _AchievementGrid([for (final a in list) if (a.def.category == cat) a]),
                ],
            ],
          ),
        ),
      );
}

Color achievementColor(AchievementDef d) => switch (d.level) {
      AchievementLevel.bronze => tierColors[Tier.bronze.index],
      AchievementLevel.silver => tierColors[Tier.silver.index],
      AchievementLevel.gold => tierColors[Tier.gold.index],
      null => switch (d.category) {
          AchievementCategory.consistency => AppColors.primary,
          AchievementCategory.strength => d.type == AchievementType.bestExerciseTier || d.type == AchievementType.overallTier
              ? tierColors[(d.threshold.toInt()).clamp(0, Tier.values.length - 1)]
              : AppColors.warning,
          AchievementCategory.volume => AppColors.streak,
          AchievementCategory.exploration => AppColors.accent,
          AchievementCategory.recovery => AppColors.green,
          AchievementCategory.program => AppColors.xp,
          AchievementCategory.cardio => AppColors.warning,
        },
    };

class _AchievementTile extends ConsumerWidget {
  const _AchievementTile(this.a);
  final AchievementState a;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unlocked = a.unlockedAt != null;
    final color = achievementColor(a.def);
    final claim = ref.watch(achievementClaimsProvider)[a.def.key];
    final due = claim?.due ?? 0;
    return InkWell(
      borderRadius: BorderRadius.circular(Radii.card),
      onTap: () => showAppDialog<void>(
        context: context,
        builder: (ctx) => Consumer(builder: (ctx, ref, _) {
          final c = ref.watch(achievementClaimsProvider)[a.def.key];
          return AlertDialog(
          icon: _Medallion(icon: achievementIcon(a.def.icon), color: color, unlocked: unlocked, progress: a.progress, size: 84),
          title: Text(a.def.title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(a.def.description, textAlign: TextAlign.center),
              if (a.def.family != null) ...[
                const SizedBox(height: 6),
                Text('${a.def.family} · ${a.def.level!.label}', style: AppType.bodyS.copyWith(color: AppColors.textSecondary)),
              ],
              const SizedBox(height: 12),
              unlocked
                  ? Text('Unlocked ${DateFormat('d MMM yyyy').format(a.unlockedAt!)}',
                      style: AppType.bodyS.copyWith(color: color, fontWeight: FontWeight.w800))
                  : Column(children: [
                      RrBar(progress: a.progress, color: color, trailing: '${(a.progress * 100).round()}%'),
                    ]),
              const SizedBox(height: 14),
              // The reward: by difficulty, claimed whenever you like once unlocked.
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                RarityTag(achievementRarity(a.def)),
                const SizedBox(width: 8),
                CreditAmount(achievementCredits(a.def)),
              ]),
              if (c != null && c.alreadyPaid > 0 && c.due > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('${c.alreadyPaid} paid when it unlocked: ${c.due} more to claim',
                      textAlign: TextAlign.center, style: AppType.caption.copyWith(color: AppColors.textSecondary)),
                ),
            ],
          ),
          actions: [
            if (unlocked && c != null)
              c.due > 0
                  ? FilledButton.icon(
                      key: ValueKey('achievement-claim-${a.def.key}'),
                      icon: const CoinIcon(size: 18),
                      label: Text('Claim ${c.due}'),
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        await runClaim(context, () => ref.read(rewardActionsProvider).claimAchievement(a.def, c), title: a.def.title);
                      },
                    )
                  : TextButton.icon(onPressed: null, icon: const Icon(Icons.check_rounded), label: const Text('Claimed')),
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Close')),
          ],
        );
        }),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Stack(clipBehavior: Clip.none, children: [
              Swap(id: unlocked, sized: false, alignment: Alignment.center, duration: Motion.medium, child: _Medallion(icon: achievementIcon(a.def.icon), color: color, unlocked: unlocked, progress: a.progress, size: 72)),
              Positioned(
                  right: -4,
                  top: -2,
                  child: PopBadge(child: due == 0 ? null : Container(
                    key: ValueKey('achievement-due-${a.def.key}'),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: AppColors.credit, borderRadius: BorderRadius.circular(10)),
                    child: Text('+$due', style: AppType.label.copyWith(fontSize: 12, fontWeight: FontWeight.w900, color: AppColors.onPrimary)),
                  )),
                ),
            ]),
            const SizedBox(height: 8),
            Text(
              a.def.title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppType.bodyS.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: unlocked ? AppColors.textPrimary : AppColors.textTertiary,
              ),
            ),
            if (a.def.level != null)
              Text(a.def.level!.label,
                  key: ValueKey('level-${a.def.key}'), style: AppType.label.copyWith(fontSize: 12, color: unlocked ? color : AppColors.textTertiary)),
            if (unlocked)
              Text(DateFormat('d MMM').format(a.unlockedAt!), style: AppType.bodyS.copyWith(fontSize: 12, color: AppColors.textSecondary)),
          ],
        ),
      ),
    );
  }
}

/// Hexagonal medallion. Unlocked: coloured, glowing, with the icon. Locked: dark silhouette with a
/// faint icon, a lock glyph and a progress arc around it.
class _Medallion extends StatelessWidget {
  const _Medallion({required this.icon, required this.color, required this.unlocked, required this.progress, required this.size});
  final IconData icon;
  final Color color;
  final bool unlocked;
  final double progress;
  final double size;

  @override
  Widget build(BuildContext context) {
    final hex = SizedBox(
      width: size * 0.82,
      height: size * 0.82,
      child: CustomPaint(
        painter: _HexPainter(color: unlocked ? color : AppColors.surfaceTop, lit: unlocked),
        child: Center(
          child: Icon(icon, size: size * 0.36, color: unlocked ? Colors.white : AppColors.textTertiary.withValues(alpha: 0.25)),
        ),
      ),
    );
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (!unlocked) ProgressRing(value: progress, color: color.withValues(alpha: 0.8), size: size, stroke: 3),
          hex,
          if (!unlocked)
            Positioned(
              right: size * 0.08,
              bottom: size * 0.06,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(color: AppColors.background, shape: BoxShape.circle),
                child: Icon(Icons.lock_rounded, size: size * 0.18, color: AppColors.textSecondary),
              ),
            ),
        ],
      ),
    );
  }
}

class _HexPainter extends CustomPainter {
  _HexPainter({required this.color, required this.lit});
  final Color color;
  final bool lit;

  Path _hex(Size s, double inset) {
    final c = s.center(Offset.zero);
    final r = s.shortestSide / 2 - inset;
    return Path()
      ..addPolygon([
        for (var i = 0; i < 6; i++) c + Offset(math.cos(math.pi / 3 * i - math.pi / 2), math.sin(math.pi / 3 * i - math.pi / 2)) * r,
      ], true);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final outer = _hex(size, 0);
    final hsl = HSLColor.fromColor(color);
    Color shade(double d) => hsl.withLightness((hsl.lightness + d).clamp(0.0, 1.0)).toColor();
    if (lit) {
      canvas.drawPath(outer, Paint()
        ..color = color.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
    }
    canvas.drawPath(
      outer,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: lit ? [shade(0.18), color, shade(-0.22)] : [shade(0.03), color, shade(-0.04)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      _hex(size, size.shortestSide * 0.1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = lit ? Colors.white.withValues(alpha: 0.35) : AppColors.outlineBright,
    );
    canvas.drawPath(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = lit ? shade(0.25) : AppColors.outline,
    );
  }

  @override
  bool shouldRepaint(covariant _HexPainter old) => old.color != color || old.lit != lit;
}


/// The top of Profile: the cover, the picture in its special border, the name and the title. Tap for My Card.
class _ProfileHeader extends ConsumerWidget {
  const _ProfileHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final look = ref.watch(profileLookProvider).value ?? const ProfileLook();
    final photo = ref.watch(profilePhotoPathProvider);
    return GestureDetector(
      key: const ValueKey('profile-header'),
      onTap: () => context.push(Routes.myCard),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.card),
        child: SizedBox(
          height: 148,
          child: Stack(children: [
            Positioned.fill(child: Swap(id: look.cover ?? '', fill: true, duration: Motion.medium, child: look.cover == null ? ColoredBox(color: AppColors.surfaceHigh) : CoverArt(id: look.cover!))),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [AppColors.background.withValues(alpha: 0.75), AppColors.background.withValues(alpha: 0.05)]),
                ),
              ),
            ),
            Positioned(
              left: 14,
              top: 0,
              bottom: 0,
              child: Row(children: [
                Swap(id: (photo, look.border), sized: false, alignment: Alignment.center, duration: Motion.medium, child: ProfileAvatar(size: 120, photoPath: photo, name: look.name, borderId: look.border)),
                const SizedBox(width: 10),
                Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(look.name ?? 'Add your name', style: AppType.displayL.copyWith(fontSize: 26, color: AppColors.textPrimary)),
                  Swap(id: look.title ?? '', child: look.title != null ? TitleText(look.title!, size: 16) : Text('Tap to make it yours', style: AppType.bodyS.copyWith(color: AppColors.textSecondary))),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
