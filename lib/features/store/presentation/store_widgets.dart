import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app_providers.dart' show clockProvider;
import '../../../core/ui/ui.dart';
import '../../../core/widgets/game_ui.dart' show GameCard;
import '../../../router.dart';
import '../../companion/rig/mascot_pose.dart';
import '../../companion/rig/mascot_view.dart';
import '../data/store_providers.dart';
import '../domain/store_catalog.dart';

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
      animate ? CountUpText(amount.toDouble(), style: s, format: (v) => formatCredits(v.round())) : Text(formatCredits(amount), style: s),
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
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: t.raised, borderRadius: BorderRadius.circular(Radii.pill)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (boost != null) ...[Icon(Icons.bolt_rounded, size: 18, color: AppColors.xp), const SizedBox(width: 2)],
          CreditAmount(balance ?? 0, animate: true),
        ]),
      ),
    );
  }
}

/// The state line of an item card: its price, "Owned", or "Equipped".
class ItemStateTag extends StatelessWidget {
  const ItemStateTag({super.key, required this.price, this.owned = false, this.equipped = false, this.locked});
  final int price;
  final bool owned, equipped;

  /// Why it can't be bought yet ("Diamond+", "December").
  final String? locked;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (equipped) return Pill('Equipped', icon: Icons.check_rounded, color: t.mint);
    if (owned) return Pill('Owned', color: t.textSecondary);
    if (locked != null) return Pill(locked!, icon: Icons.lock_outline_rounded, color: t.textSecondary);
    if (price == 0) return Pill('Free', color: t.mint);
    return CreditAmount(price);
  }
}

/// A theme in miniature, drawn from its own tokens and style flags (not the active theme): background, a card in its card style, a
/// primary button, a progress bar and the tab bar's active pill.
class ThemeSwatch extends StatelessWidget {
  const ThemeSwatch({super.key, required this.pack, this.height = 120});
  final ThemePack pack;
  final double height;

  @override
  Widget build(BuildContext context) {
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

/// Spotter wearing one cosmetic (the store's previews).
class CosmeticPreview extends StatelessWidget {
  const CosmeticPreview({super.key, required this.item, this.size = 96, this.base = MascotOutfit.none});
  final StoreItem item;
  final double size;
  final MascotOutfit base;

  static MascotOutfit wearing(MascotOutfit o, StoreItem item) => switch (item.slot) {
        CosmeticSlot.head => MascotOutfit(head: item.id, neck: o.neck, wrists: o.wrists, back: o.back, top: o.top),
        CosmeticSlot.neck => MascotOutfit(head: o.head, neck: item.id, wrists: o.wrists, back: o.back, top: o.top),
        CosmeticSlot.wrists => MascotOutfit(head: o.head, neck: o.neck, wrists: item.id, back: o.back, top: o.top),
        CosmeticSlot.back => MascotOutfit(head: o.head, neck: o.neck, wrists: o.wrists, back: item.id, top: o.top),
        CosmeticSlot.top => MascotOutfit(head: o.head, neck: o.neck, wrists: o.wrists, back: o.back, top: item.id),
        null => o,
      };

  @override
  Widget build(BuildContext context) =>
      MascotView(concept: MascotConcept.coach, state: MascotState.idle, size: size, animate: false, outfit: wearing(base, item));
}

/// On Home after a held streak shield was spent: which day it covered, until dismissed.
class ShieldUsedNotice extends ConsumerWidget {
  const ShieldUsedNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final used = ref.watch(unseenShieldUsesProvider);
    if (used.isEmpty) return const SizedBox.shrink();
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
    final balance = ref.watch(creditsBalanceProvider).value ?? 0;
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
            Text(extras.isEmpty ? 'Themes, Spotter gear, boosts and your own rewards' : extras.join(' · '),
                style: AppType.bodyS.copyWith(color: t.textSecondary)),
          ]),
        ),
        Text(formatCredits(balance), style: AppType.number.copyWith(color: t.text)),
        Icon(Icons.chevron_right_rounded, color: t.textTertiary),
      ]),
    );
  }
}
