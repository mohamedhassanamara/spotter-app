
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
import '../../ranks/presentation/ladder_pill.dart';
import '../../ranks/presentation/rank_badge.dart';
import '../../../core/platform/platform_words.dart';
import '../../store/data/store_providers.dart' show creditsBalanceProvider;
import 'achievements_screen.dart';
import 'hub_art.dart';

/// The Strength badge and the Engine orb side by side; "Hybrid Athlete" when strength is Platinum+ and the Engine Blaze+.
class _StrengthAndEngine extends StatelessWidget {
  const _StrengthAndEngine({required this.overall});
  final RankScore? overall;

  @override
  Widget build(BuildContext context) => OnceShown(height: 210, builder: (_) => _StrengthAndEngineCard(overall: overall));
}

class _StrengthAndEngineCard extends ConsumerWidget {
  const _StrengthAndEngineCard({required this.overall});
  final RankScore? overall;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final engine = ref.watch(engineRankProvider);
    final hybrid = ref.watch(hybridAthleteProvider);
    // One half each: its badge, its name, and a tap for its own ladder.
    Widget half({required String id, required String label, required String name, required Widget art, required String ladder}) => Expanded(
          child: Pressable(
            key: ValueKey('profile-$id-ladder'),
            semanticLabel: '$label: $name. See the ladder',
            onTap: () => context.push(ladder),
            child: Column(children: [
              SizedBox(height: 96, child: Center(child: art)),
              const SizedBox(height: 6),
              Text(label, style: AppType.label.copyWith(color: AppColors.textSecondary)),
              RollingText(name, textKey: ValueKey('profile-$id-name'), style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              const FittedBox(fit: BoxFit.scaleDown, child: LadderPill()),
            ]),
          ),
        );
    return AppCard(
      key: const ValueKey('profile-strength-engine'),
      child: Column(children: [
        Row(children: [
          half(
            id: 'strength',
            label: 'Strength',
            name: overall?.label ?? 'Unranked',
            ladder: Routes.ladderFrom('profile-badge'),
            art: Hero(tag: 'profile-badge', flightShuttleBuilder: rankBadgeFlight, child: RankBadge(score: overall, size: BadgeSize.small, width: 70, animate: false)),
          ),
          Container(width: 1, height: 120, color: AppColors.outline),
          half(
            id: 'engine',
            label: 'Engine',
            name: engine?.name ?? 'No Engine yet',
            ladder: Routes.engineLadderFrom('profile-orb'),
            art: Swap(
              id: engine?.tier ?? 'none',
              sized: false,
              alignment: Alignment.center,
              child: engine == null ? Icon(Icons.local_fire_department_outlined, size: 40, color: AppColors.textTertiary) : Hero(tag: 'profile-orb', child: EngineOrb(rank: engine, size: 92, gauge: false)),
            ),
          ),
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
          _StrengthAndEngine(overall: overall),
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
          // Bodyweight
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
                Icon(Icons.chevron_right_rounded, color: AppColors.textTertiary),
              ],
            ),
          ),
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

/// The four shortcuts, two by two: what it is, and what is in it right now.
class _RewardsHub extends ConsumerWidget {
  const _RewardsHub();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final levels = ref.watch(levelCheckpointsProvider).where((c) => c.claimable).length;
    final chests = ref.watch(pastSeasonsProvider).fold<int>(0, (a, s) => a + s.claimableCount);
    final held = ref.watch(inventoryProvider).value?.length;
    final credits = ref.watch(creditsBalanceProvider).value;
    final season = ref.watch(currentSeasonProvider);
    final metal = season == null ? 0 : (season.nextChest ?? season.chests.last).index;
    Widget row(Widget a, Widget b) => Row(children: [Expanded(child: a), const SizedBox(width: 10), Expanded(child: b)]);
    return Column(children: [
      row(
        _HubTile(id: 'store', art: const HubArt(HubObject.store), label: 'Store', note: credits == null ? '' : '${NumberFormat.decimalPattern().format(credits)} credits', onTap: () => context.push(Routes.store)),
        _HubTile(id: 'inventory', art: const HubArt(HubObject.backpack), label: 'Inventory', note: held == null ? '' : held == 0 ? 'Empty' : '$held item${held == 1 ? '' : 's'}', onTap: () => context.push(Routes.inventory)),
      ),
      const SizedBox(height: 10),
      row(
        _HubTile(
          id: 'season',
          art: ChestArt(color: chestColor(metal), size: 46),
          label: 'Season',
          note: chests > 0 ? '$chests to open' : '${season?.count ?? 0} day${season?.count == 1 ? '' : 's'}',
          ready: chests > 0,
          onTap: () => context.push(Routes.season),
        ),
        _HubTile(id: 'rewards', art: const HubArt(HubObject.gift), label: 'Rewards', note: levels > 0 ? '$levels to claim' : 'By level', ready: levels > 0, onTap: () => showLevelRewards(context)),
      ),
    ]);
  }
}

class _HubTile extends StatelessWidget {
  const _HubTile({required this.id, required this.art, required this.label, required this.note, required this.onTap, this.ready = false});
  final String id, label, note;
  final Widget art;
  final VoidCallback onTap;

  /// Something waits inside: the note turns mint.
  final bool ready;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SCard(
      key: ValueKey('hub-$id'),
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
      onTap: onTap,
      semanticLabel: '$label, $note',
      child: Row(children: [
        art,
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: AppType.body.copyWith(fontWeight: FontWeight.w700))),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(note, key: ValueKey('hub-$id-note'), style: AppType.caption.copyWith(color: ready ? t.mint : t.textSecondary, fontWeight: ready ? FontWeight.w700 : null, fontFeatures: AppType.tabular)),
            ),
          ]),
        ),
      ]),
    );
  }
}
