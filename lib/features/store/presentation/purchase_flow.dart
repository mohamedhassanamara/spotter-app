import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/theme/theme_registry.dart';
import '../../../core/ui/ui.dart';
import '../data/credits_repository.dart';
import '../data/reward_providers.dart';
import '../data/store_providers.dart';
import '../data/store_repository.dart';
import '../domain/rewards.dart';
import '../domain/store_catalog.dart';
import 'cosmetic_art.dart';
import 'how_to_earn_sheet.dart';
import 'profile_cosmetics.dart';
import 'store_widgets.dart';

/// What a purchase is about, for the confirm sheet and the unlock moment.
class PurchaseSubject {
  const PurchaseSubject({required this.name, required this.price, required this.description, required this.visual, this.item, this.reward});
  final String name;
  final int price;
  final String description;
  final Widget visual;
  final StoreItem? item;
  final RealReward? reward;

  factory PurchaseSubject.item(StoreItem i) => PurchaseSubject(name: i.name, price: i.price, description: i.description, visual: itemVisual(i, size: 96), item: i);

  factory PurchaseSubject.reward(RealReward r) => PurchaseSubject(
        name: r.name,
        price: r.price,
        description: r.cooldownDays == null ? 'A real-life reward. Honor system.' : 'A real-life reward, at most once every ${r.cooldownDays} days. Honor system.',
        visual: Text(r.emoji, style: const TextStyle(fontSize: 64)),
        reward: r,
      );
}

/// An item's picture: a theme's swatch, Spotter wearing a cosmetic, or its emoji in a tinted circle.
Widget itemVisual(StoreItem i, {double size = 72}) {
  switch (i.kind) {
    case StoreItemKind.theme:
      return SizedBox(width: size * 1.6, child: ThemeSwatch(pack: ThemeRegistry.byId(i.themeId), height: size));
    case StoreItemKind.cosmetic:
      return CosmeticPreview(item: i, size: size);
    case StoreItemKind.mascot:
      return SkinPreview(item: i, size: size);
    case StoreItemKind.title:
      return TitlePlaque(i.id, width: size * 2);
    case StoreItemKind.cover:
      return ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(width: size * 2.2, height: size * 1.1, child: CoverArt(id: i.id)));
    case StoreItemKind.border:
      return ProfileAvatar(size: size * 1.2, borderId: i.id);
    case StoreItemKind.boost:
    case StoreItemKind.shield:
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: (i.kind == StoreItemKind.boost ? AppColors.xp : AppColors.streak).withValues(alpha: 0.16)),
        alignment: Alignment.center,
        child: Text(i.emoji, style: TextStyle(fontSize: size * 0.48)),
      );
  }
}

/// The whole purchase: confirm → the unlock moment → equip now? Returns true when bought.
Future<bool> runPurchase(BuildContext context, WidgetRef ref, PurchaseSubject s) async {
  final balance = ref.read(creditsBalanceProvider).value ?? 0;
  final ok = await showAppSheet<bool>(context: context, builder: (_) => _ConfirmSheet(subject: s, balance: balance));
  if (ok != true || !context.mounted) return false;
  try {
    if (s.item != null) {
      await ref.read(storeActionsProvider).buy(s.item!);
    } else {
      await ref.read(storeRepositoryProvider).redeem(s.reward!, at: ref.read(clockProvider)());
    }
  } on InsufficientCredits catch (e) {
    if (context.mounted) _snack(context, 'Not enough credits: ${formatCredits(e.price - e.balance)} more needed.');
    return false;
  } on StoreRefusal catch (e) {
    if (context.mounted) _snack(context, e.message);
    return false;
  }
  Haptics.celebrate();
  if (!context.mounted) return true;
  final equip = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: false,
    barrierColor: AppColors.background.withValues(alpha: 0.92),
    transitionDuration: motion(context, Motion.medium),
    pageBuilder: (_, _, _) => UnlockMoment(subject: s),
  );
  if (equip == true && s.item != null && context.mounted) await equipItem(ref, s.item!);
  return true;
}

/// Equips a theme or wears a cosmetic.
Future<void> equipItem(WidgetRef ref, StoreItem i) async {
  final actions = ref.read(storeActionsProvider);
  if (i.kind == StoreItemKind.theme) await actions.equipTheme(i.themeId!);
  if ((i.kind == StoreItemKind.cosmetic || i.kind == StoreItemKind.mascot) && i.slot != null) await actions.wear(i.slot!, i.id);
  if (i.kind == StoreItemKind.title || i.kind == StoreItemKind.cover || i.kind == StoreItemKind.border) await actions.equipProfile(i.kind, i.id);
}

void _snack(BuildContext context, String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

class _ConfirmSheet extends StatelessWidget {
  const _ConfirmSheet({required this.subject, required this.balance});
  final PurchaseSubject subject;
  final int balance;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final after = balance - subject.price;
    final short = after < 0;
    return AppSheet(children: [
      Center(child: subject.visual),
      const SizedBox(height: 16),
      Text(subject.name, textAlign: TextAlign.center, style: AppType.titleL.copyWith(fontSize: 22)),
      const SizedBox(height: 6),
      Text(subject.description, textAlign: TextAlign.center, style: AppType.bodyS.copyWith(color: t.textSecondary)),
      const SizedBox(height: 18),
      SCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(children: [
          if (subject.item?.listPrice != null) ...[
            _line(context, 'Deal of the day', DealBadge(subject.item!.percentOff)),
            const SizedBox(height: 8),
            _line(context, 'Price', DealPrice(price: subject.price, listPrice: subject.item!.listPrice!)),
          ] else
            _line(context, 'Price', CreditAmount(subject.price)),
          const SizedBox(height: 8),
          _line(context, 'Your balance', CreditAmount(balance)),
          const Divider(height: 20),
          _line(
            context,
            short ? 'Still needed' : 'After',
            CreditAmount(short ? -after : after, style: AppType.bodyS.copyWith(fontWeight: FontWeight.w700, color: short ? t.danger : t.text)),
          ),
        ]),
      ),
      const SizedBox(height: 18),
      if (short) ...[
        SButton(label: 'How to earn credits', icon: Icons.info_outline_rounded, variant: SButtonVariant.secondary, onPressed: () => showHowToEarn(context)),
      ] else
        SButton(
          key: const ValueKey('purchase-confirm'),
          label: subject.price == 0 ? 'Get it' : 'Buy for ${formatCredits(subject.price)}',
          onPressed: () => Navigator.of(context).pop(true),
        ),
      const SizedBox(height: 8),
      SButton(label: 'Not now', variant: SButtonVariant.text, onPressed: () => Navigator.of(context).pop(false)),
    ]);
  }

  Widget _line(BuildContext context, String label, Widget value) =>
      Row(children: [Text(label, style: AppType.bodyS.copyWith(color: context.tokens.textSecondary)), const Spacer(), value]);
}

/// The unlock moment: coins fly in from the top and are swallowed by the item, which pops in with the theme's celebration; then
/// the next step (equip now? / boost running / shield ready / enjoy it!).
class UnlockMoment extends StatefulWidget {
  const UnlockMoment({super.key, required this.subject});
  final PurchaseSubject subject;

  @override
  State<UnlockMoment> createState() => _UnlockMomentState();
}

class _UnlockMomentState extends State<UnlockMoment> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  bool _done = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (reduceMotion(context)) {
        _c.value = 1;
        setState(() => _done = true);
      } else {
        _c.forward().whenComplete(() {
          if (mounted) setState(() => _done = true);
        });
      }
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.subject;
    final t = context.tokens;
    final item = s.item;
    final equippable = item != null && !item.consumable;
    final (String title, String line) = switch (item?.kind) {
      null => ('Enjoy it!', '${s.name} is yours. It\'s in your reward history.'),
      StoreItemKind.theme => ('Unlocked', '${s.name} is yours. Switch any time in Settings → Appearance.'),
      StoreItemKind.cosmetic => ('Unlocked', 'Spotter can wear it now.'),
      StoreItemKind.mascot => ('Unlocked', '${s.name} is yours. ${item!.perk?.label ?? ''}: ${item.perk?.blurb ?? ''}'),
      StoreItemKind.boost => ('Boost running', item!.boostWorkouts != null ? 'Your next ${item.boostWorkouts} workouts earn ×${item.multiplier} XP.' : '×${item.multiplier?.toStringAsFixed(0)} XP for the next ${item.boostHours} hours.'),
      StoreItemKind.shield => ('Shield ready', 'It covers one missed day that would end your streak, by itself.'),
      StoreItemKind.title => ('Unlocked', '${s.name} can go under your name on Profile and My Card.'),
      StoreItemKind.cover => ('Unlocked', '${s.name} can be your Profile cover.'),
      StoreItemKind.border => ('Unlocked', '${s.name} can frame your picture on Profile and My Card.'),
    };
    return Scaffold(
      key: const ValueKey('unlock-moment'),
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            const Spacer(),
            SizedBox(
              height: 260,
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, _) {
                  final v = _c.value;
                  final pop = Curves.easeOutBack.transform(((v - 0.55) / 0.45).clamp(0.0, 1.0));
                  return Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                    // The item: small and dim while the coins arrive, then it pops and the theme's burst plays.
                    Opacity(
                      opacity: (0.25 + 0.75 * pop).clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: 0.6 + 0.4 * pop,
                        child: Burst(trigger: v > 0.55 ? 1 : null, radius: 120, sparks: 18, color: t.mint, child: s.visual),
                      ),
                    ),
                    // Coins: from the top, along gentle arcs, into the item.
                    for (var i = 0; i < 9; i++) _coin(i, v),
                  ]);
                },
              ),
            ),
            const SizedBox(height: 18),
            AnimatedOpacity(
              opacity: _done ? 1 : 0,
              duration: Motion.medium,
              child: Column(children: [
                Text(title, style: AppType.largeTitle),
                const SizedBox(height: 8),
                Text(line, textAlign: TextAlign.center, style: AppType.body.copyWith(color: t.textSecondary)),
              ]),
            ),
            const Spacer(),
            AnimatedOpacity(
              opacity: _done ? 1 : 0,
              duration: Motion.medium,
              child: IgnorePointer(
                ignoring: !_done,
                child: Column(children: [
                  if (equippable) ...[
                    SButton(
                      key: const ValueKey('unlock-equip'),
                      label: switch (item.kind) {
                        StoreItemKind.theme || StoreItemKind.title || StoreItemKind.cover || StoreItemKind.border => 'Equip now',
                        StoreItemKind.mascot => 'Switch to it now',
                        _ => 'Wear it now',
                      },
                      onPressed: () => Navigator.of(context).pop(true),
                    ),
                    const SizedBox(height: 8),
                    SButton(key: const ValueKey('unlock-later'), label: 'Later', variant: SButtonVariant.secondary, onPressed: () => Navigator.of(context).pop(false)),
                  ] else
                    SButton(key: const ValueKey('unlock-done'), label: 'Done', onPressed: () => Navigator.of(context).pop(false)),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _coin(int i, double v) {
    final start = i * 0.045;
    final p = ((v - start) / 0.5).clamp(0.0, 1.0);
    if (p <= 0 || p >= 1) return const SizedBox.shrink();
    final e = Curves.easeInCubic.transform(p);
    final side = (i.isEven ? 1 : -1) * (40.0 + 14 * (i % 4));
    final x = side * math.sin(math.pi * e) * 0.9;
    final y = -260 + 260 * e;
    return Transform.translate(
      offset: Offset(x, y),
      child: Opacity(opacity: 1 - e * 0.3, child: Transform.scale(scale: 1 - e * 0.45, child: const CoinIcon(size: 26))),
    );
  }
}


/// Owned without buying: Mint Dark, a free unlock once claimed.
bool isOwned(StoreItem i, Set<String> owned) => owned.contains(i.id) || (i.price == 0 && !i.freeUnlock && !i.rewardOnly && i.kind == StoreItemKind.theme);

/// Why [i] can't be had yet, or null: "Level 40 · overall Platinum".
String? lockReason(WidgetRef ref, StoreItem i, {bool short = false}) {
  if (!i.hasRequirement) return null;
  final level = ref.read(levelProvider).level;
  final tier = ref.read(ranksProvider).value?.overall?.tier.index;
  return i.meetsRequirement(level: level, overallTier: tier) ? null : (short ? requirementShort(i) : requirementText(i));
}

/// A locked item's requirements, one per line ("Level 30" and "Platinum rank"), each with whether it is met. Null when nothing locks it.
List<(String, bool)>? lockParts(WidgetRef ref, StoreItem i) {
  if (lockReason(ref, i) == null) return null;
  final level = ref.read(levelProvider).level;
  final tier = ref.read(ranksProvider).value?.overall?.tier.index;
  return [
    if (i.minLevel != null) ('Level ${i.minLevel}', level >= i.minLevel!),
    if (i.minOverallTier != null) ('${tierLabelOf(i.minOverallTier!)} rank', tier != null && tier >= i.minOverallTier!),
  ];
}

/// Claims a free unlock (level and rank met) with its unlock moment. Returns true when claimed.
Future<bool> runFreeUnlock(BuildContext context, WidgetRef ref, StoreItem i) async {
  try {
    await ref.read(rewardActionsProvider).unlockFree(i);
  } on StoreRefusal catch (e) {
    if (context.mounted) _snack(context, e.message);
    return false;
  }
  Haptics.celebrate();
  if (!context.mounted) return true;
  final equip = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: false,
    barrierColor: AppColors.background.withValues(alpha: 0.92),
    transitionDuration: motion(context, Motion.medium),
    pageBuilder: (_, _, _) => UnlockMoment(subject: PurchaseSubject.item(i)),
  );
  if (equip == true && context.mounted) await equipItem(ref, i);
  return true;
}

/// The store's tap on an item: locked → why; owned → equip (or take off); a free unlock → claim; else buy.
Future<void> acquireOrEquip(BuildContext context, WidgetRef ref, StoreItem i, {required bool equipped}) async {
  final owned = isOwned(i, ref.read(ownedItemsProvider).value ?? const {});
  if (owned) {
    Haptics.select();
    final a = ref.read(storeActionsProvider);
    if (i.kind == StoreItemKind.title || i.kind == StoreItemKind.cover || i.kind == StoreItemKind.border) {
      await a.equipProfile(i.kind, equipped ? null : i.id);
    } else if (i.slot != null) {
      await a.wear(i.slot!, equipped ? null : i.id);
    } else {
      await equipItem(ref, i);
    }
    return;
  }
  final lock = lockReason(ref, i);
  if (lock != null) {
    _snack(context, '${i.tierRarity == Rarity.mythic ? 'Mythic' : 'Locked'}: reach $lock first.');
    return;
  }
  if (i.freeUnlock) {
    await runFreeUnlock(context, ref, i);
  } else {
    await runPurchase(context, ref, PurchaseSubject.item(i));
  }
}
