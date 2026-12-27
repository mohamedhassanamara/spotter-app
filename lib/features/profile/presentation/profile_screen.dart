
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/ui.dart';
import '../../../app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../store/data/reward_providers.dart';
import '../../store/presentation/my_card_screen.dart';
import '../../store/presentation/profile_cosmetics.dart';
import '../../store/presentation/progression_screens.dart';
import '../../store/presentation/season_screens.dart';
import '../../store/presentation/cosmetic_art.dart';
import '../../cardio/data/cardio_engine_providers.dart';
import '../../cardio/data/cardio_rewards.dart';
import '../../cardio/presentation/engine_orb.dart';
import '../../gamification/domain/streaks.dart';
import '../../gamification/presentation/level_borders_sheet.dart';
import '../../gamification/presentation/level_frame.dart';
import '../../ranks/domain/ranks.dart';
import '../../ranks/presentation/progress_screen.dart' show enterBodyweight;
import '../../ranks/presentation/rank_badge.dart';
import '../../../core/platform/platform_words.dart';
import 'achievements_screen.dart';

/// The Strength badge and the Engine orb side by side; "Hybrid Athlete" when strength is Platinum+ and the Engine Blaze+.
class _StrengthAndEngine extends StatelessWidget {
  const _StrengthAndEngine({required this.overall});
  final RankScore? overall;

  @override
  Widget build(BuildContext context) => OnceShown(height: 150, builder: (_) => _StrengthAndEngineCard(overall: overall));
}

class _StrengthAndEngineCard extends ConsumerWidget {
  const _StrengthAndEngineCard({required this.overall});
  final RankScore? overall;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final engine = ref.watch(engineRankProvider);
    final hybrid = ref.watch(hybridAthleteProvider);
    return AppCard(
      key: const ValueKey('profile-strength-engine'),
      onTap: () => context.go(Routes.cardioEngine),
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          Column(children: [
            RankBadge(score: overall, size: BadgeSize.small, width: 70, animate: false),
            const SizedBox(height: 6),
            Text('Strength', style: AppType.label.copyWith(color: AppColors.textSecondary)),
            RollingText(overall?.label ?? 'Unranked', textKey: const ValueKey('profile-strength-name'), style: const TextStyle(fontWeight: FontWeight.w800)),
          ]),
          Container(width: 1, height: 90, color: AppColors.outline),
          Column(children: [
            SizedBox.square(
              dimension: 84,
              child: Swap(
                id: engine?.tier ?? 'none',
                sized: false,
                alignment: Alignment.center,
                child: engine == null ? Center(child: Icon(Icons.local_fire_department_outlined, size: 40, color: AppColors.textTertiary)) : EngineOrb(rank: engine, size: 84, gauge: false),
              ),
            ),
            const SizedBox(height: 6),
            Text('Engine', style: AppType.label.copyWith(color: AppColors.textSecondary)),
            RollingText(engine?.name ?? 'No Engine yet', textKey: const ValueKey('profile-engine-name'), style: const TextStyle(fontWeight: FontWeight.w800)),
          ]),
        ]),
        Reveal(
          child: !hybrid
              ? null
              : Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Chip(key: const ValueKey('hybrid-title'), avatar: Icon(Icons.workspace_premium_rounded, size: 18, color: AppColors.warning), label: const Text('Hybrid Athlete')),
                ),
        ),
      ]),
    );
  }
}

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final level = ref.watch(levelProvider);
    final days = ref.watch(dayStreakProvider);
    final history = ref.watch(historyProvider).value;
    final thisWeek = history == null ? 0 : sessionsThisWeek(history, ref.watch(clockProvider)());
    final discipline = ref.watch(disciplineProvider);
    final bw = ref.watch(latestBodyWeightProvider).value;
    final overall = ref.watch(ranksProvider).value?.overall;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          IconButton(
            iconSize: 28,
            tooltip: 'Settings',
            onPressed: () => context.push(Routes.settings),
            icon: const Icon(Icons.settings_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          const _ProfileHeader(),
          const SizedBox(height: 12),
          const _RewardsHub(),
          const SizedBox(height: 12),
          // Level
          GameCard(
            accent: AppColors.xp,
            glow: true,
            child: Row(
              children: [
                // The level border around the badge changes as the level grows; tap it to see them all.
                GestureDetector(
                  key: const ValueKey('profile-level-border'),
                  onTap: () => showLevelBordersSheet(context, level: level.level),
                  child: LevelFrame(
                    level: level.level,
                    size: 104,
                    childSize: 75,
                    child: LevelBadge(level: level.level, size: 75, label: true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RollingText('Level ${level.level}', style: AppType.titleL),
                      const SizedBox(height: 10),
                      RrBar(progress: level.progress, color: AppColors.xp, trailing: '${(level.progress * 100).round()}%'),
                      const SizedBox(height: 6),
                      RollingText('${level.xpIntoLevel} / ${level.xpForNext} XP to level ${level.level + 1}',
                          style: AppType.bodyS.copyWith(color: AppColors.textSecondary, fontFeatures: AppType.tabular)),
                      RollingText('${NumberFormat.decimalPattern().format(level.totalXp)} XP total',
                          style: AppType.bodyS.copyWith(fontFamily: AppType.display, fontWeight: FontWeight.w800, color: AppColors.xp)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const LevelRewardsCard(),
          const SizedBox(height: 12),
          SeasonCard(onTap: () => context.push(Routes.season)),
          const SizedBox(height: 12),
          const AchievementsCard(),
          const SizedBox(height: 12),
          // Streak + this week: two cards of the same height.
          IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StatTile(
                        label: 'Streak',
                        value: '${days?.days ?? 0} days',
                        icon: Icons.local_fire_department_rounded,
                        color: AppColors.warning,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Longest: ${days?.longestDays ?? 0} days',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StatTile(
                        label: 'This week',
                        value: '$thisWeek',
                        icon: Icons.event_available_rounded,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'session${thisWeek == 1 ? '' : 's'} since Monday',
                        key: const ValueKey('profile-sessions-this-week'),
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          ),
          const SizedBox(height: 12),
          // Bodyweight + overall rank
          AppCard(
            padding: const EdgeInsets.fromLTRB(18, 14, 12, 14),
            onTap: () => enterBodyweight(context, ref),
            child: Row(
              children: [
                Icon(Icons.monitor_weight_outlined, size: 28, color: AppColors.textSecondary),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RollingText(
                        bw == null ? 'Bodyweight not set' : '${bw.kg.toStringAsFixed(1)} kg',
                        style: AppType.number.copyWith(fontSize: 20),
                      ),
                      Text(
                        bw == null
                            ? 'Tap to enter — needed for ranks'
                            : '${bw.source == 'health' ? PlatformWords.health : 'Manual'} · ${DateFormat('d MMM').format(bw.measuredAt)} · tap to update',
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                RankBadge(score: overall, size: BadgeSize.small, width: 44, animate: false),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _StrengthAndEngine(overall: overall),
          const SizedBox(height: 12),
          _DisciplineCard(pct: discipline),
        ],
      ),
    );
  }
}

class _DisciplineCard extends StatelessWidget {
  const _DisciplineCard({required this.pct});
  final double? pct;

  @override
  Widget build(BuildContext context) {
    final p = pct;
    final color = p == null
        ? AppColors.textSecondary
        : p >= 85
            ? AppColors.green
            : p >= 70
                ? AppColors.yellow
                : AppColors.red;
    final verdict = p == null
        ? 'Log sets with a suggestion to measure it.'
        : p >= 85
            ? 'Mostly on the suggestion.'
            : p >= 70
                ? 'Often a different weight than suggested.'
                : 'Mostly your own weights.';
    return GameCard(
      accent: p == null ? null : color,
      child: Row(
        children: [
          ProgressRing(
            value: (p ?? 0) / 100,
            color: color,
            size: 64,
            stroke: 6,
            child: Icon(Icons.gps_fixed_rounded, size: 26, color: color),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('DISCIPLINE', style: AppType.label.copyWith(color: AppColors.textSecondary)),
                const SizedBox(height: 2),
                RollingText(p == null ? '—' : '${p.round()}%', style: AppType.displayL.copyWith(color: color)),
                Text('How often your sets follow the plan, last 30 days. For your information only.',
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                const SizedBox(height: 4),
                Text(verdict, style: const TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ],
      ),
    );
  }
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
          height: 170,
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
                  Swap(id: look.title ?? '', child: look.title != null ? TitleText(look.title!, size: 16) : Text('No title yet', style: AppType.bodyS.copyWith(color: AppColors.textSecondary))),
                  const SizedBox(height: 8),
                  Row(children: [
                    Icon(Icons.badge_outlined, size: 16, color: AppColors.textSecondary),
                    const SizedBox(width: 4),
                    Text('My Card', style: AppType.bodyS.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w700)),
                  ]),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Quick ways in: the store, the inventory, the season, My Card. A dot when something waits to be claimed.
class _RewardsHub extends ConsumerWidget {
  const _RewardsHub();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final claimable = ref.watch(claimableCountProvider);
    final held = (ref.watch(inventoryProvider).value ?? const []).length;
    Widget tile(String key, IconData icon, Color color, String label, VoidCallback onTap, {int? badge, String? note}) => Expanded(
          child: InkWell(
            key: ValueKey('hub-$key'),
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(children: [
                Stack(clipBehavior: Clip.none, children: [
                  Icon(icon, size: 40, color: color),
                  if (badge != null)
                    Positioned(
                      right: -8,
                      top: -4,
                      child: PopBadge(child: badge == 0 ? null : Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(color: AppColors.danger, borderRadius: BorderRadius.circular(8)),
                        child: Text('$badge', style: AppType.label.copyWith(fontSize: 10, color: AppColors.textPrimary)),
                      )),
                    ),
                ]),
                const SizedBox(height: 6),
                Text(label, style: AppType.bodyS.copyWith(fontWeight: FontWeight.w700)),
                // A quiet count under the label (held items are not a to-do, so no red badge).
                if (note != null) Text(note, key: ValueKey('hub-$key-note'), style: AppType.caption.copyWith(fontSize: 11, color: context.tokens.textSecondary)),
              ]),
            ),
          ),
        );
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      tile('store', Icons.storefront_rounded, AppColors.xp, 'Store', () => context.push(Routes.store)),
      tile('inventory', Icons.backpack_rounded, AppColors.streak, 'Inventory', () => context.push(Routes.inventory), note: held == 0 ? null : '$held item${held == 1 ? '' : 's'}'),
      tile('season', Icons.inventory_2_rounded, AppColors.credit, 'Season', () => context.push(Routes.season)),
      tile('rewards', Icons.redeem_rounded, AppColors.danger, 'Rewards', () => showLevelRewards(context), badge: claimable),
    ]);
  }
}
