import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app_providers.dart' show clockProvider;
import '../../../core/db/database.dart' show StreakShield;
import '../../../core/ui/ui.dart';
import '../../../core/widgets/game_ui.dart' show GameCard, SectionLabel;
import '../../../router.dart';
import '../../companion/rig/mascot_pose.dart';
import '../../companion/rig/mascot_view.dart';
import '../data/reward_providers.dart';
import '../data/store_providers.dart';
import 'reward_widgets.dart';
import '../../companion/application/companion_controller.dart' show currentCompanionSettingsProvider;
import '../domain/daily_tasks.dart';
import '../domain/store_catalog.dart';
import 'coin_flight.dart';

final _nf = NumberFormat.decimalPattern();
String formatCredits(int n) => _nf.format(n);

/// The credit coin: a round amber disc with a bright rim and a "C" cut into it. Drawn, so it follows the theme.
class CoinIcon extends StatelessWidget {
  const CoinIcon({super.key, this.size = 18});
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(child: CustomPaint(size: Size.square(size), painter: CoinPainter(AppColors.credit)));
}

class CoinPainter extends CustomPainter {
  CoinPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = size.center(Offset.zero);
    canvas.drawCircle(c, r, Paint()..color = Color.lerp(color, AppColors.onPrimary, 0.25)!);
    canvas.drawCircle(c, r * 0.84, Paint()..color = color);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.22
      ..strokeCap = StrokeCap.round
      ..color = Color.lerp(color, AppColors.onPrimary, 0.45)!;
    canvas.drawArc(Rect.fromCircle(center: c, radius: r * 0.42), math.pi * 0.25, math.pi * 1.5, false, stroke);
  }

  @override
  bool shouldRepaint(CoinPainter old) => old.color != color;
}

/// "🪙 1,240": a price or a balance.
class CreditAmount extends StatelessWidget {
  const CreditAmount(this.amount, {super.key, this.style, this.coin = 16, this.animate = false});
  final int amount;
  final TextStyle? style;
  final double coin;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final s = style ?? AppType.bodyS.copyWith(fontWeight: FontWeight.w700, color: context.tokens.text, fontFeatures: AppType.tabular);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      CoinIcon(size: coin),
      const SizedBox(width: 5),
      animate ? RollingText(formatCredits(amount), style: s) : Text(formatCredits(amount), style: s),
    ]);
  }
}

/// Home's credits chip: the balance (and a running boost), opens the store.
class CreditsChip extends ConsumerWidget {
  const CreditsChip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balance = ref.watch(creditsBalanceProvider).value;
    final boost = ref.watch(activeBoostProvider);
    final t = context.tokens;
    return Pressable(
      key: const ValueKey('home-credits-chip'),
      onTap: () => context.push(Routes.store),
      haptic: true,
      semanticLabel: 'Store, ${balance ?? 0} credits',
      child: ValueListenableBuilder(
        valueListenable: CoinsToBalance.landed,
        builder: (_, landed, chip) => Bump(trigger: landed, child: chip!),
        child: Container(
        key: CoinsToBalance.chip,
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: t.raised, borderRadius: BorderRadius.circular(Radii.pill)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Reveal(
            axis: Axis.horizontal,
            child: boost == null ? null : Padding(padding: const EdgeInsets.only(right: 2), child: Icon(Icons.bolt_rounded, size: 18, color: AppColors.xp)),
          ),
          // Until the balance is known: the coin alone, never a wrong 0.
          Swap(
            id: balance != null,
            alignment: Alignment.centerLeft,
            child: balance == null ? const SizedBox(width: 44, child: Align(alignment: Alignment.centerLeft, child: CoinIcon(size: 16))) : ValueListenableBuilder(
                    // (Credits just claimed wait for their coins.)
                    valueListenable: CoinsToBalance.held,
                    builder: (_, held, _) => CreditAmount(math.max(0, balance - held), animate: true),
                  ),
          ),
        ]),
      ),
      ),
    );
  }
}

/// The state line of an item card: its price, "Owned", or "Equipped".
class ItemStateTag extends StatelessWidget {
  const ItemStateTag({super.key, required this.price, this.owned = false, this.equipped = false, this.locked, this.listPrice, this.requirements});
  final int price;

  /// On deal: the full price, struck through before [price].
  final int? listPrice;
  final bool owned, equipped;

  /// Why it can't be bought yet ("Diamond+", "December").
  final String? locked;

  /// A level and rank lock, one line each (label, met): shown in full instead of a cut-off pill.
  final List<(String, bool)>? requirements;

  @override
  Widget build(BuildContext context) => Swap(id: (equipped, owned, locked, price, listPrice, requirements?.length), child: _tag(context));

  Widget _tag(BuildContext context) {
    final t = context.tokens;
    if (equipped) return Pill('Equipped', icon: Icons.check_rounded, color: t.mint);
    if (owned) return Pill('Owned', color: t.textSecondary);
    if (requirements != null && requirements!.isNotEmpty) return RequirementLines(requirements!);
    if (locked != null) return Pill(locked!, icon: Icons.lock_outline_rounded, color: t.textSecondary);
    if (price == 0) return Pill('Free', color: t.mint);
    if (listPrice != null) return DealPrice(price: price, listPrice: listPrice!);
    return CreditAmount(price);
  }
}

/// A deal's price: the full price struck through, then the deal price.
class DealPrice extends StatelessWidget {
  const DealPrice({super.key, required this.price, required this.listPrice, this.big = false});
  final int price, listPrice;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Text(
        formatCredits(listPrice),
        style: (big ? AppType.body : AppType.caption).copyWith(color: t.textSecondary, decoration: TextDecoration.lineThrough, decorationColor: t.textSecondary, fontFeatures: AppType.tabular),
      ),
      const SizedBox(width: 6),
      CreditAmount(price, coin: big ? 20 : 16, style: big ? AppType.title.copyWith(color: AppColors.credit, fontFeatures: AppType.tabular) : AppType.bodyS.copyWith(fontWeight: FontWeight.w800, color: AppColors.credit, fontFeatures: AppType.tabular)),
    ]);
  }
}

/// The deal's "−30%" badge.
class DealBadge extends StatelessWidget {
  const DealBadge(this.percent, {super.key, this.big = false});
  final int percent;
  final bool big;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: big ? 9 : 6, vertical: big ? 4 : 2),
        decoration: BoxDecoration(color: context.tokens.danger, borderRadius: BorderRadius.circular(big ? 8 : 6)),
        child: Text('−$percent%', style: AppType.label.copyWith(fontSize: big ? 13 : 10, color: AppColors.onPrimary, fontWeight: FontWeight.w900)),
      );
}

/// A theme in miniature, drawn from its own tokens and style flags (not the active theme): background, a card in its card style, a
/// primary button, a progress bar and the tab bar's active pill.
class ThemeSwatch extends StatelessWidget {
  const ThemeSwatch({super.key, required this.pack, this.height = 120, this.cycle = true});
  final ThemePack pack;
  final double height;

  /// A legendary theme plays its gradient through (off: drawn as it is).
  final bool cycle;

  @override
  Widget build(BuildContext context) {
    // A mythic theme shows its living effect in miniature over the swatch.
    if (cycle && pack.effect != MythicEffect.none) {
      return Stack(children: [
        _CyclingSwatch(pack: pack, height: height),
        Positioned.fill(
          child: IgnorePointer(child: ClipRRect(borderRadius: BorderRadius.circular(14), child: MythicEffectLayer(effect: pack.effect, colors: pack.colors, contained: true))),
        ),
      ]);
    }
    if (cycle && pack.gradient != null) return _CyclingSwatch(pack: pack, height: height);
    final c = pack.colors;
    final card = pack.card;
    final r = (card.radius / 2.4).clamp(3.0, 10.0);
    final cardDeco = BoxDecoration(
      color: card.surface == CardSurface.glass ? c.surface.withValues(alpha: 0.85) : c.surface,
      gradient: card.surface == CardSurface.sheen
          ? LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.alphaBlend(c.cardLight, c.surfaceHigh), c.surface])
          : null,
      borderRadius: BorderRadius.circular(r),
      border: Border.all(
        color: switch (card.border) { CardBorder.bold => c.outlineBright, CardBorder.none => c.surface, _ => c.cardEdge },
        width: card.border == CardBorder.bold ? 1.2 : 0.8,
      ),
      boxShadow: card.shadow == CardShadow.glow ? [BoxShadow(color: c.primary.withValues(alpha: 0.25), blurRadius: 8)] : null,
    );
    final navR = pack.nav.look == NavLook.pill ? 99.0 : (pack.nav.radius / 3).clamp(3.0, 12.0);
    return Container(
      height: height,
      decoration: BoxDecoration(color: c.background, borderRadius: BorderRadius.circular(14)),
      padding: const EdgeInsets.all(10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: Container(
            decoration: cardDeco,
            padding: const EdgeInsets.all(8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Row(children: [
                Container(width: 26, height: 6, decoration: BoxDecoration(color: c.textPrimary, borderRadius: BorderRadius.circular(3))),
                const SizedBox(width: 6),
                Container(width: 16, height: 6, decoration: BoxDecoration(color: c.textSecondary, borderRadius: BorderRadius.circular(3))),
              ]),
              Container(
                height: 5,
                decoration: BoxDecoration(color: c.surfaceTop, borderRadius: BorderRadius.circular(pack.bar == BarStyle.square ? 1 : 3)),
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: 0.62,
                  child: Container(
                    decoration: BoxDecoration(
                      color: c.primary,
                      borderRadius: BorderRadius.circular(pack.bar == BarStyle.square ? 1 : 3),
                      boxShadow: pack.bar == BarStyle.glow ? [BoxShadow(color: c.primary.withValues(alpha: 0.7), blurRadius: 6)] : null,
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          height: 16,
          decoration: BoxDecoration(
            color: pack.nav.look == NavLook.neon ? c.background : c.surfaceHigh,
            borderRadius: BorderRadius.circular(navR),
            border: pack.nav.look == NavLook.neon ? Border.all(color: c.primary, width: 0.8) : null,
          ),
          padding: const EdgeInsets.all(3),
          // The active pill shrinks first when the swatch is small (Settings → Appearance).
          child: Row(children: [
            Flexible(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 34),
                decoration: BoxDecoration(
                  color: pack.nav.look == NavLook.neon ? null : c.primary,
                  border: pack.nav.look == NavLook.neon ? Border.all(color: c.primary, width: 0.8) : null,
                  borderRadius: BorderRadius.circular(navR),
                ),
              ),
            ),
            const Spacer(),
            for (var i = 0; i < 3; i++) Container(width: 6, height: 6, margin: const EdgeInsets.only(left: 6), decoration: BoxDecoration(color: c.textSecondary, shape: BoxShape.circle)),
          ]),
        ),
      ]),
    );
  }
}

/// A legendary theme's swatch: its colors loop through the gradient (still under Reduce Motion), with the gradient as a strip below.
class _CyclingSwatch extends StatefulWidget {
  const _CyclingSwatch({required this.pack, required this.height});
  final ThemePack pack;
  final double height;

  @override
  State<_CyclingSwatch> createState() => _CyclingSwatchState();
}

class _CyclingSwatchState extends State<_CyclingSwatch> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 6));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: !(widget.pack.gradient?.loop ?? false));
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stops = widget.pack.gradient!.primaries;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Stack(children: [
        ThemeSwatch(pack: widget.pack.at(_c.value), height: widget.height, cycle: false),
        Positioned(
          left: 10,
          right: 10,
          bottom: 3,
          child: Container(height: 3, decoration: BoxDecoration(borderRadius: BorderRadius.circular(2), gradient: LinearGradient(colors: stops.length < 2 ? [...stops, ...stops] : stops))),
        ),
      ]),
    );
  }
}

/// Spotter wearing one cosmetic (the store's previews).
/// A piece of gear on the lifter's own Spotter (whichever character is picked), over what it already wears ([base]).
class CosmeticPreview extends ConsumerWidget {
  const CosmeticPreview({super.key, required this.item, this.size = 96, this.base = MascotOutfit.none, this.concept});
  final StoreItem item;
  final double size;
  final MascotOutfit base;

  /// The character to show; null: the one picked in the Spotter settings.
  final MascotConcept? concept;

  static MascotOutfit wearing(MascotOutfit o, StoreItem item) => switch (item.slot) {
        CosmeticSlot.skin => o.withSkin(item.id),
        CosmeticSlot.top => o.withTop(item.id),
        null => o,
        _ => o.withGear(item.id),
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) => MascotView(
        concept: concept ?? ref.watch(currentCompanionSettingsProvider).character,
        state: MascotState.idle,
        size: size,
        animate: item.mythic,
        outfit: wearing(base, item),
      );
}

/// A special Spotter: the lifter's own character in that skin, alive (its aura moves).
class SkinPreview extends ConsumerWidget {
  const SkinPreview({super.key, required this.item, this.size = 96, this.state = MascotState.idle});
  final StoreItem item;
  final double size;
  final MascotState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final concept = ref.watch(currentCompanionSettingsProvider).character;
    return MascotView(concept: concept, state: state, size: size, outfit: MascotOutfit(skin: item.id));
  }
}

/// On Home when the Tycoon Spotter collected credits for the time away, until dismissed.
class AwayIncomeNotice extends ConsumerWidget {
  const AwayIncomeNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final earned = ref.watch(awayIncomeProvider);
    return Reveal(child: earned <= 0 ? null : _card(ref, earned));
  }

  Widget _card(WidgetRef ref, int earned) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: GameCard(
        key: const ValueKey('away-income-notice'),
        accent: AppColors.credit,
        child: Row(children: [
          const CoinIcon(size: 28),
          const SizedBox(width: 12),
          Expanded(child: Text('Your Tycoon Spotter earned ${formatCredits(earned)} credits while you were away.')),
          IconButton(
            key: const ValueKey('away-income-ok'),
            tooltip: 'Dismiss',
            icon: const Icon(Icons.close_rounded),
            onPressed: () => ref.read(awayIncomeProvider.notifier).clear(),
          ),
        ]),
      ),
    );
  }
}

/// On Home after a held streak shield was spent: which day it covered, until dismissed.
class ShieldUsedNotice extends ConsumerWidget {
  const ShieldUsedNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final used = ref.watch(unseenShieldUsesProvider);
    return Reveal(child: used.isEmpty ? null : _card(ref, used));
  }

  Widget _card(WidgetRef ref, List<StreakShield> used) {
    final days = [for (final s in used) DateFormat('EEEE d MMM').format(DateTime.parse(s.usedForDay!))].join(', ');
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: GameCard(
        key: const ValueKey('shield-used-notice'),
        accent: AppColors.hold,
        child: Row(children: [
          Icon(Icons.shield_rounded, color: AppColors.hold, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              used.length == 1 ? 'A streak shield covered $days. Your streak is safe.' : '${used.length} streak shields covered $days. Your streak is safe.',
            ),
          ),
          IconButton(
            key: const ValueKey('shield-notice-ok'),
            tooltip: 'Dismiss',
            icon: const Icon(Icons.close_rounded),
            onPressed: () => ref.read(storeRepositoryProvider).markShieldNoticesSeen(),
          ),
        ]),
      ),
    );
  }
}

/// Profile's way into the Store: the balance, and what is running (a boost, held shields).
class StoreEntryCard extends ConsumerWidget {
  const StoreEntryCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balance = ref.watch(creditsBalanceProvider).value;
    final boost = ref.watch(activeBoostProvider);
    final shields = ref.watch(heldShieldsProvider);
    final now = ref.watch(clockProvider)();
    final t = context.tokens;
    final extras = [
      if (boost != null) 'Boost ${boost.remainingLabel(now)}',
      if (shields > 0) '$shields shield${shields == 1 ? '' : 's'} held',
    ];
    return GameCard(
      key: const ValueKey('profile-store'),
      accent: AppColors.credit,
      onTap: () => context.push(Routes.store),
      child: Row(children: [
        const CoinIcon(size: 36),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Store', style: AppType.title),
            const SizedBox(height: 2),
            Swap(
              id: extras.join(' · '),
              child: Text(extras.isEmpty ? 'Themes, Spotter gear, boosts and your own rewards' : extras.join(' · '), style: AppType.bodyS.copyWith(color: t.textSecondary)),
            ),
          ]),
        ),
        RollingText(balance == null ? ' ' : formatCredits(balance), align: TextAlign.end, style: AppType.number.copyWith(color: t.text)),
        Icon(Icons.chevron_right_rounded, color: t.textTertiary),
      ]),
    );
  }
}


/// Home: today's three tasks, done inside a workout. Each pays a little XP and a few credits, claimed here.
class DailyTasksCard extends ConsumerWidget {
  const DailyTasksCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final tasks = ref.watch(dailyTasksProvider);
    final done = tasks.where((x) => x.done).length;
    return Column(
      key: const ValueKey('daily-tasks'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel("Today's tasks", trailing: RollingText('$done/${tasks.length} done', style: AppType.bodyS.copyWith(color: t.textSecondary, fontWeight: FontWeight.w700))),
        GameCard(
          padding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
          child: Column(children: [
            for (final task in tasks)
              Padding(
                key: ValueKey('daily-task-${task.kind.name}'),
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [
                  DoneTile(done: task.done, icon: _icon(task.kind), color: AppColors.credit),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      ClaimTitle(task.kind.title, claimed: task.claimed),
                      const SizedBox(height: 3),
                      RewardChips(task.reward, dim: task.claimed, size: 12),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  ClaimButton(
                    key: ValueKey('daily-claim-${task.kind.name}'),
                    claimable: task.claimable,
                    claimed: task.claimed,
                    lockedLabel: 'TO DO',
                    onClaim: () => runClaim(context, () => ref.read(rewardActionsProvider).claimDaily(task), title: 'Task reward'),
                  ),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 4),
      ],
    );
  }

  static IconData _icon(DailyTaskKind k) => switch (k) {
        DailyTaskKind.warmup => Icons.local_fire_department_outlined,
        DailyTaskKind.regions => Icons.accessibility_new_rounded,
        DailyTaskKind.quick => Icons.timer_outlined,
        DailyTaskKind.logEffort => Icons.edit_note_rounded,
        DailyTaskKind.topOfRange => Icons.vertical_align_top_rounded,
        DailyTaskKind.toFailure => Icons.bolt_rounded,
        DailyTaskKind.pr => Icons.emoji_events_outlined,
      };
}

/// "🔒 Level 30 / ✓ Platinum": each requirement of a locked item on its own line, ticked when met.
class RequirementLines extends StatelessWidget {
  const RequirementLines(this.parts, {super.key});
  final List<(String, bool)> parts;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      for (final (label, met) in parts)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 1),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(met ? Icons.check_circle_rounded : Icons.lock_outline_rounded, size: 14, color: met ? t.mint : t.textSecondary),
            const SizedBox(width: 5),
            Flexible(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.bodyS.copyWith(fontWeight: FontWeight.w800, color: met ? t.mint : t.textSecondary)),
            ),
          ]),
        ),
    ]);
  }
}
