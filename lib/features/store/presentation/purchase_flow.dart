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
import 'app_icon_cards.dart';
import 'coin_flight.dart';
import 'cosmetic_art.dart';
import 'how_to_earn_sheet.dart';
import 'item_cards.dart';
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
    case StoreItemKind.icon:
      return AppIconNow(i.id, size: size * 1.2);
    case StoreItemKind.boost:
    case StoreItemKind.shield:
      return ConsumableArt.of(i, size: size);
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
  if (!context.mounted) return true;
  final equip = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: false,
    barrierColor: AppColors.background.withValues(alpha: 0.92),
    transitionDuration: motion(context, Motion.medium),
    pageBuilder: (_, _, _) => UnlockMoment(subject: s, balance: s.price > 0 ? balance : null),
  );
  if (equip == true && s.item != null && context.mounted) await equipItem(ref, s.item!);
  return true;
}

/// Equips a theme or wears a cosmetic.
Future<void> equipItem(WidgetRef ref, StoreItem i) async {
  final actions = ref.read(storeActionsProvider);
  if (i.kind == StoreItemKind.theme) await actions.equipTheme(i.themeId!);
  if ((i.kind == StoreItemKind.cosmetic || i.kind == StoreItemKind.mascot) && i.slot != null) await actions.wear(i.slot!, i.id);
  if (i.kind == StoreItemKind.title || i.kind == StoreItemKind.cover || i.kind == StoreItemKind.border || i.kind == StoreItemKind.icon) await actions.equipProfile(i.kind, i.id);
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

/// The unlock moment: the price leaves your balance as coins that dive into the item; it lights up more with each one, and on the last it is
/// struck: burst, haptic, its name and the next step (equip now? / boost running / shield ready / enjoy it!), all on that frame. Under a
/// second; a tap gets there at once. Without a [balance] (a free unlock) there are no coins: the item is struck straight away.
class UnlockMoment extends StatefulWidget {
  const UnlockMoment({super.key, required this.subject, this.balance});
  final PurchaseSubject subject;

  /// What you had before paying.
  final int? balance;

  @override
  State<UnlockMoment> createState() => _UnlockMomentState();
}

class _UnlockMomentState extends State<UnlockMoment> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Duration(milliseconds: widget.balance == null ? 180 : 880));
  final _area = GlobalKey(), _purse = GlobalKey(), _item = GlobalKey();
  bool _done = false, _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted && !_done) setState(() => _done = true);
    });
    if (reduceMotion(context)) {
      _c.value = 1;
      _done = true;
      Haptics.celebrate();
    } else {
      _c.forward();
    }
  }

  void _skip() {
    if (!_done) _c.value = 1;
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
      StoreItemKind.boost => ('Boost running', 'Your next ${item!.boostWorkouts == 1 ? 'workout earns' : '${item.boostWorkouts} workouts earn'} ×${item.multiplier} XP.'),
      StoreItemKind.shield => ('Shield ready', 'It covers one missed day that would end your streak, by itself.'),
      StoreItemKind.title => ('Unlocked', '${s.name} can go under your name on Profile and My Card.'),
      StoreItemKind.cover => ('Unlocked', '${s.name} can be your Profile cover.'),
      StoreItemKind.border => ('Unlocked', '${s.name} can frame your picture on Profile and My Card.'),
      StoreItemKind.icon => ('Unlocked', '${s.name} can be Spotter\'s icon on your Home Screen.'),
    };
    return Scaffold(
      key: const ValueKey('unlock-moment'),
      backgroundColor: Colors.transparent,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _skip,
        child: CustomPaint(
        key: _area,
        foregroundPainter: widget.balance == null ? null : CoinFlightPainter(progress: _c, count: 11, size: 28, from: () => centerOf(_purse, _area), to: () => centerOf(_item, _area)),
        child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            // The purse: it counts down as the coins leave.
            SizedBox(
              height: 40,
              child: widget.balance == null
                  ? null
                  : AnimatedOpacity(
                      opacity: _done ? 0.55 : 1,
                      duration: motion(context, Motion.medium),
                      child: AnimatedBuilder(
                        animation: _c,
                        builder: (_, _) => Row(mainAxisSize: MainAxisSize.min, children: [
                          CoinIcon(key: _purse, size: 24),
                          const SizedBox(width: 8),
                          Text(
                            formatCredits(widget.balance! - (s.price * (_c.value / (1 - CoinFlightPainter.firstLands)).clamp(0.0, 1.0)).round()),
                            style: AppType.title.copyWith(fontSize: 20, fontFeatures: AppType.tabular),
                          ),
                        ]),
                      ),
                    ),
            ),
            const Spacer(),
            SizedBox(
              height: 260,
              child: Center(
                child: Burst(
                  trigger: _done && !reduceMotion(context) ? true : null,
                  power: BurstPower.medium,
                  radius: 170,
                  sparks: 34,
                  color: t.mint,
                  onImpact: Haptics.celebrate,
                  child: Bump(
                    trigger: _done,
                    scale: 1.22,
                    child: AnimatedBuilder(
                      animation: _c,
                      builder: (context, child) {
                        // Dim and small at first; every coin it takes makes it brighter, and shakes it a little.
                        final landed = widget.balance == null ? _c.value : CoinFlightPainter.landed(_c.value);
                        final gulp = landed > 0 && landed < 1 ? 0.03 * math.sin(landed * 11 * math.pi).abs() : 0.0;
                        return Opacity(opacity: 0.3 + 0.7 * landed, child: Transform.scale(scale: 0.8 + 0.2 * landed + gulp, child: child));
                      },
                      child: KeyedSubtree(key: _item, child: s.visual),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            AnimatedOpacity(
              opacity: _done ? 1 : 0,
              duration: motion(context, Motion.medium),
              child: Column(children: [
                Text(title, style: AppType.largeTitle),
                const SizedBox(height: 8),
                Text(line, textAlign: TextAlign.center, style: AppType.body.copyWith(color: t.textSecondary)),
              ]),
            ),
            const Spacer(),
            AnimatedOpacity(
              opacity: _done ? 1 : 0,
              duration: motion(context, Motion.medium),
              child: IgnorePointer(
                ignoring: !_done,
                child: Column(children: [
                  if (equippable) ...[
                    SButton(
                      key: const ValueKey('unlock-equip'),
                      label: switch (item.kind) {
                        StoreItemKind.theme || StoreItemKind.title || StoreItemKind.cover || StoreItemKind.border => 'Equip now',
                        StoreItemKind.mascot => 'Switch to it now',
                        StoreItemKind.icon => 'Use it now',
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
      ),
      ),
    );
  }
}

/// Owned without buying: Mint Dark, the free app icons, a free unlock once claimed.
bool isOwned(StoreItem i, Set<String> owned) => owned.contains(i.id) || (i.price == 0 && !i.freeUnlock && !i.rewardOnly && (i.kind == StoreItemKind.theme || i.kind == StoreItemKind.icon));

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
