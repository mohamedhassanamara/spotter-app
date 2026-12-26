import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/db/database.dart' show StreakShield;
import '../../../core/theme/rarity_palette.dart';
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
        child: CoinTarget(child: Container(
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
      )),
      ),
    );
  }
}

/// The state line of an item card: its price, "Owned", or "Equipped".
class ItemStateTag extends StatelessWidget {
  const ItemStateTag({super.key, required this.price, this.owned = false, this.equipped = false, this.locked, this.listPrice, this.requirements, this.fill = false});
  final int price;

  /// Takes the whole width, so a price fading into a shorter word is never squeezed.
  final bool fill;

  /// On deal: the full price, struck through before [price].
  final int? listPrice;
  final bool owned, equipped;

  /// Why it can't be bought yet ("Diamond+", "December").
  final String? locked;

  /// A level and rank lock, one line each (label, met): shown in full instead of a cut-off pill.
  final List<(String, bool)>? requirements;

  @override
  Widget build(BuildContext context) => Swap(id: (equipped, owned, locked, price, listPrice, requirements?.length), child: fill ? Align(alignment: Alignment.centerLeft, child: _tag(context)) : _tag(context));

  Widget _tag(BuildContext context) {
    final t = context.tokens;
    if (equipped) return Text('On', style: AppType.bodyS.copyWith(fontWeight: FontWeight.w700, color: t.text));
    if (owned) return Text('Yours', style: AppType.bodyS.copyWith(color: t.textSecondary));
    if (requirements != null && requirements!.isNotEmpty) return RequirementLines(requirements!);
    if (locked != null) return Pill(locked!, icon: Icons.lock_outline_rounded, color: t.textSecondary);
    if (price == 0) return Text('Free', style: AppType.bodyS.copyWith(fontWeight: FontWeight.w700, color: t.text));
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

/// The lit tile things of the store stand on: a soft light from above, and a floor.
class ItemStage extends StatelessWidget {
  const ItemStage({super.key, required this.height, required this.child, this.color});
  final double height;
  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final light = color ?? t.text;
    return Container(
      height: height,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: RadialGradient(center: const Alignment(0, -0.5), radius: 0.95, colors: [Color.alphaBlend(light.withValues(alpha: color == null ? 0.10 : 0.20), t.raised), t.raised, t.card]),
      ),
      alignment: Alignment.center,
      child: child,
    );
  }
}

/// A theme as a pair of weight plates in its colors, on its own background: the front one is the color of work, the one behind is its
/// surface. A theme that moves moves here too.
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
          child: IgnorePointer(child: ClipRRect(borderRadius: BorderRadius.circular(18), child: MythicEffectLayer(effect: pack.effect, colors: pack.colors, contained: true))),
        ),
      ]);
    }
    if (cycle && pack.gradient != null) return _CyclingSwatch(pack: pack, height: height);
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _PlatesPainter(pack.colors, pack.gradient?.primaries ?? const [])),
      ),
    );
  }
}

class _PlatesPainter extends CustomPainter {
  _PlatesPainter(this.c, this.stops);
  final ThemeColors c;
  final List<Color> stops;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = math.min(size.height * 0.40, size.width * 0.34);
    final front = Offset(size.width / 2 + r * 0.22, size.height / 2), back = front.translate(-r * 0.62, 0);
    canvas.drawRect(rect, Paint()..color = c.background);
    canvas.drawRect(rect, Paint()..shader = RadialGradient(colors: [c.primary.withValues(alpha: 0.22), c.primary.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: front, radius: r * 2.1)));
    _plate(canvas, back, r * 0.92, c.surfaceTop, const []);
    canvas.drawCircle(front.translate(-r * 0.05, r * 0.06), r * 1.02, Paint()..color = c.background.withValues(alpha: 0.55)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.1));
    _plate(canvas, front, r, c.primary, stops);
  }

  void _plate(Canvas canvas, Offset o, double r, Color color, List<Color> sweep) {
    final box = Rect.fromCircle(center: o, radius: r);
    Color shade(double by) => Color.lerp(color, by < 0 ? PlatePalette.shade : PlatePalette.light, by.abs())!;
    // The rubber, lit from the top left.
    canvas.drawCircle(o, r, Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [shade(0.16), color, shade(-0.28)]).createShader(box));
    if (sweep.length > 1) canvas.drawCircle(o, r, Paint()..shader = SweepGradient(colors: [...sweep, sweep.first]).createShader(box));
    Paint line(Color k, double w) => Paint()..style = PaintingStyle.stroke..strokeWidth = r * w..color = k;
    canvas.drawCircle(o, r * 0.965, line(shade(0.35).withValues(alpha: 0.55), 0.025));
    // The groove between the rim and the face, and the raised ring around the middle.
    canvas.drawCircle(o, r * 0.80, line(shade(-0.45).withValues(alpha: 0.7), 0.035));
    canvas.drawCircle(o, r * 0.775, line(shade(0.3).withValues(alpha: 0.35), 0.015));
    // The steel disc, its bolts and the hole for the bar.
    final steel = Rect.fromCircle(center: o, radius: r * 0.42);
    canvas.drawCircle(o, r * 0.45, Paint()..color = shade(-0.5).withValues(alpha: 0.6));
    canvas.drawCircle(o, r * 0.42, Paint()..shader = const SweepGradient(colors: PlatePalette.steel).createShader(steel));
    for (var i = 0; i < 6; i++) {
      final a = math.pi / 3 * i + math.pi / 6;
      canvas.drawCircle(o + Offset(math.cos(a), math.sin(a)) * r * 0.31, r * 0.032, Paint()..color = PlatePalette.bolt);
    }
    canvas.drawCircle(o, r * 0.18, Paint()..color = PlatePalette.bore);
    canvas.drawCircle(o, r * 0.145, Paint()..color = c.background);
  }

  @override
  bool shouldRepaint(_PlatesPainter old) => old.c != c || old.stops != stops;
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
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => ThemeSwatch(pack: widget.pack.at(_c.value), height: widget.height, cycle: false),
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
        SectionLabel("Today's tasks", trailing: RollingText('$done of ${tasks.length}', style: AppType.bodyS.copyWith(color: t.textSecondary, fontWeight: FontWeight.w700))),
        Padding(
          padding: EdgeInsets.zero,
          child: Rows(children: [
            for (final task in tasks)
              Padding(
                key: ValueKey('daily-task-${task.kind.name}'),
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(children: [
                  DoneTile(done: task.done, icon: _icon(task.kind), color: t.textSecondary, size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      ClaimTitle(task.kind.title, claimed: task.claimed),
                      const SizedBox(height: 3),
                      RewardChips(task.reward, dim: task.claimed, size: 14),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  ClaimButton(
                    key: ValueKey('daily-claim-${task.kind.name}'),
                    claimable: task.claimable,
                    claimed: task.claimed,
                    lockedLabel: '',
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
