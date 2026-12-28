import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/theme/rarity_palette.dart';
import '../../../core/theme/theme_registry.dart';
import '../../companion/rig/mascot_pose.dart';
import '../../../core/ui/ui.dart';
import '../data/app_icon.dart';
import '../data/reward_providers.dart';
import '../data/store_providers.dart';
import '../domain/rewards.dart';
import '../domain/store_catalog.dart';
import 'app_icon_cards.dart';
import 'cosmetic_art.dart';
import 'profile_cosmetics.dart';
import 'purchase_flow.dart';
import 'reward_widgets.dart';
import 'store_widgets.dart';

// What the store and the inventory share: the row of categories, the card of an item and the stage its picture stands on.

/// A category of the store or the inventory: its name, the thing drawn on its tile, its color, and how many are owned (inventory).
typedef Shelf<T> = ({T id, String label, Widget art, Color color, int? count});

/// The categories as small tiles in a row to swipe through; part of the page, so they scroll away with it. The picked one is brought into view.
class ShelfBar<T extends Enum> extends StatefulWidget {
  const ShelfBar({super.key, required this.shelves, required this.picked, required this.onPick, required this.keyPrefix});
  final List<Shelf<T>> shelves;
  final T picked;
  final ValueChanged<T> onPick;
  final String keyPrefix;

  @override
  State<ShelfBar<T>> createState() => _ShelfBarState<T>();
}

class _ShelfBarState<T extends Enum> extends State<ShelfBar<T>> {
  final _keys = <T, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    _bringIn();
  }

  @override
  void didUpdateWidget(ShelfBar<T> old) {
    super.didUpdateWidget(old);
    if (old.picked != widget.picked) _bringIn();
  }

  void _bringIn() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final c = _keys[widget.picked]?.currentContext;
        if (c == null || !c.mounted) return;
        // Only this row moves, never the page around it.
        Scrollable.of(c).position.ensureVisible(c.findRenderObject()!, alignment: 0.5, duration: motion(context, Motion.medium), curve: Curves.easeOutCubic);
      });

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: context.tokens.screenMargin, vertical: 6),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (n, s) in widget.shelves.indexed)
              Padding(
                key: _keys[s.id] ??= GlobalKey(),
                padding: EdgeInsets.only(right: n == widget.shelves.length - 1 ? 0 : 8),
                child: _ShelfTile(key: ValueKey('${widget.keyPrefix}-${s.id.name}'), label: s.label, art: s.art, color: s.color, count: s.count, picked: widget.picked == s.id, onTap: () {
                  if (widget.picked == s.id) return;
                  Haptics.select();
                  widget.onPick(s.id);
                }),
              ),
          ]),
        ),
      );
}

class _ShelfTile extends StatelessWidget {
  const _ShelfTile({super.key, required this.label, required this.art, required this.color, required this.picked, required this.onTap, this.count});
  final String label;
  final Widget art;
  final Color color;
  final bool picked;
  final int? count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens, n = count ?? 0;
    return Semantics(
      selected: picked,
      child: Pressable(
        onTap: onTap,
        semanticLabel: n > 0 ? '$label, $n' : label,
        child: AnimatedContainer(
          duration: motion(context, Motion.medium),
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minWidth: 80),
          padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.alphaBlend(color.withValues(alpha: picked ? 0.34 : 0.07), t.card), Color.alphaBlend(color.withValues(alpha: picked ? 0.10 : 0), t.card)]),
            border: Border.all(color: picked ? color : t.hairline, width: 1.5),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            SizedBox(
              width: 56,
              height: 42,
              child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                AnimatedScale(
                  scale: picked ? 1.08 : 0.92,
                  duration: motion(context, Motion.medium),
                  curve: Curves.easeOutBack,
                  child: AnimatedOpacity(opacity: picked ? 1 : 0.8, duration: motion(context, Motion.medium), child: ExcludeSemantics(child: IgnorePointer(child: art))),
                ),
                if (n > 0)
                  Positioned(
                    top: -5,
                    right: -4,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 19),
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: picked ? color : t.raised, borderRadius: BorderRadius.circular(Radii.pill), border: Border.all(color: t.card, width: 1.5)),
                      child: Text('$n', textScaler: TextScaler.noScaling, style: AppType.label.copyWith(fontSize: 11, letterSpacing: 0, color: picked ? AppColors.background : t.text)),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 6),
            Text(label, maxLines: 1, style: AppType.caption.copyWith(fontSize: 12.5, fontWeight: picked ? FontWeight.w800 : FontWeight.w600, color: picked ? t.text : t.textSecondary)),
          ]),
        ),
      ),
    );
  }
}

/// The things drawn on the tiles, shared by both screens.
abstract final class ShelfArt {
  static Widget metal(IconData icon, Color c, {double size = 38}) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (b) => LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(c, AppColors.textPrimary, 0.6)!, c, Color.lerp(c, AppColors.background, 0.4)!]).createShader(b),
        child: Icon(icon, size: size, color: AppColors.textPrimary),
      );

  static Widget get spotters => SkinPreview(item: StoreCatalog.mascots.first, size: 46, animate: false);
  static Widget get gear => metal(Icons.fitness_center_rounded, AppColors.textSecondary);
  static Widget get boosts => ConsumableArt(color: AppColors.xp, boost: true, size: 42);
  static Widget get titles => metal(Icons.workspace_premium_rounded, AppColors.credit);
  static Widget get covers => ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox(width: 50, height: 33, child: CoverArt(id: StoreCatalog.covers.first.id, animate: false)));
  static Widget get borders => ProfileAvatar(size: 42, borderId: StoreCatalog.borders.first.id, animate: false);

  static Widget get icons => const AppIconPicture('plate_gold', size: 38);

  /// Four themes, a quarter of a disc each.
  static Widget get themes => const CustomPaint(size: Size.square(36), painter: _PalettePainter());
}

class _PalettePainter extends CustomPainter {
  const _PalettePainter();
  static const _ids = ['mint_dark', 'ocean', 'neon_arena', 'ember'];

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    for (final (i, id) in _ids.indexed) {
      canvas.drawArc(r, (i - 1) * math.pi / 2 + 0.05, math.pi / 2 - 0.1, true, Paint()..color = ThemeRegistry.byId(id).colors.primary);
    }
    canvas.drawCircle(r.center, size.width * 0.2, Paint()..color = AppColors.surface);
  }

  @override
  bool shouldRepaint(_PalettePainter old) => false;
}

/// What a category is, and how much of it is owned.
class ShelfIntro extends StatelessWidget {
  const ShelfIntro(this.text, {super.key, this.owned, this.of});
  final String text;
  final int? owned, of;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Text(text, style: AppType.caption.copyWith(color: t.textSecondary))),
        if (owned != null) ...[
          const SizedBox(width: 14),
          Text('$owned of $of', style: AppType.bodyS.copyWith(fontWeight: FontWeight.w800, color: owned == 0 ? t.textSecondary : t.mint, fontFeatures: AppType.tabular)),
        ],
      ]),
    );
  }
}

/// Two cards a row, both as tall as the taller one.
class ShelfGrid extends StatelessWidget {
  const ShelfGrid({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(children: [
        for (var i = 0; i < children.length; i += 2)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: children[i]),
                const SizedBox(width: 12),
                Expanded(child: i + 1 < children.length ? children[i + 1] : const SizedBox.shrink()),
              ]),
            ),
          ),
      ]);
}

/// The light an item stands in: its rarity's color from above, and a floor under it.
class Stage extends StatelessWidget {
  const Stage({super.key, required this.color, required this.child, this.floor = false});
  final Color color;
  final Widget child;
  final bool floor;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _StagePainter(color, context.tokens.raised, floor), child: child);
}

class _StagePainter extends CustomPainter {
  _StagePainter(this.color, this.base, this.floor);
  final Color color, base;
  final bool floor;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRect(r, Paint()..color = base.withValues(alpha: 0.55));
    canvas.drawRect(
        r,
        Paint()
          ..shader = RadialGradient(center: const Alignment(0, -0.1), radius: 0.85, colors: [color.withValues(alpha: 0.34), color.withValues(alpha: 0.10), color.withValues(alpha: 0)], stops: const [0, 0.55, 1])
              .createShader(r));
    if (!floor) return;
    final f = Rect.fromCenter(center: Offset(size.width / 2, size.height * 0.9), width: math.min(size.width, size.height) * 0.86, height: size.height * 0.13);
    canvas.drawOval(f, Paint()..color = color.withValues(alpha: 0.16));
    canvas.drawOval(
        f,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = color.withValues(alpha: 0.4));
  }

  @override
  bool shouldRepaint(_StagePainter old) => old.color != color || old.base != base || old.floor != floor;
}

/// Gear seen up close: the part of Spotter it is worn on fills the picture.
class GearCloseUp extends StatelessWidget {
  const GearCloseUp({super.key, required this.item, required this.size});
  final StoreItem item;
  final double size;

  @override
  Widget build(BuildContext context) {
    // How far in, and where on the character (-1 to 1 from its middle).
    final (zoom, at) = switch (item.slot) {
      CosmeticSlot.head => (1.5, const Alignment(0, -0.75)),
      CosmeticSlot.ears => (1.5, const Alignment(0, -0.45)),
      CosmeticSlot.neck => (1.75, const Alignment(0, 0.45)),
      CosmeticSlot.shoulder || CosmeticSlot.wrists || CosmeticSlot.top || CosmeticSlot.waist => (1.6, const Alignment(0, 0.62)),
      CosmeticSlot.hand => (1.7, const Alignment(-0.6, 0.65)),
      CosmeticSlot.grip => (1.7, const Alignment(0.6, 0.65)),
      CosmeticSlot.knees || CosmeticSlot.feet => (1.75, const Alignment(0, 1)),
      _ => (1.0, Alignment.center),
    };
    return Transform.scale(scale: zoom, alignment: at, child: CosmeticPreview(item: item, size: size));
  }
}

/// A boost or a shield: the drawn bolt or shield in its rarity's metal, with what it multiplies.
class ConsumableArt extends StatelessWidget {
  const ConsumableArt({super.key, required this.color, required this.boost, this.multiplier, this.size = 72});

  factory ConsumableArt.of(StoreItem i, {double size = 72}) => ConsumableArt(color: stageColor(i), boost: i.kind == StoreItemKind.boost, multiplier: i.multiplier, size: size);

  final Color color;
  final bool boost;
  final double? multiplier;
  final double size;

  @override
  Widget build(BuildContext context) {
    final light = Color.lerp(color, AppColors.textPrimary, 0.55)!, dark = Color.lerp(color, AppColors.background, 0.45)!;
    final m = multiplier;
    return SizedBox.square(
      dimension: size,
      child: Stack(alignment: Alignment.center, children: [
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (b) => LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [light, color, dark]).createShader(b),
          child: Icon(boost ? Icons.bolt_rounded : Icons.shield_rounded, size: size, color: AppColors.textPrimary),
        ),
        if (m != null)
          Positioned(
            right: 0,
            bottom: size * 0.08,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: size * 0.09, vertical: size * 0.02),
              decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(size), border: Border.all(color: color, width: 1.4)),
              child: Text('×${m % 1 == 0 ? m.toInt() : m}', textScaler: TextScaler.noScaling, style: AppType.title.copyWith(fontSize: size * 0.22, height: 1.2, color: light)),
            ),
          ),
      ]),
    );
  }
}

/// The color an item is lit in.
Color stageColor(StoreItem i) => switch (i.kind) {
      StoreItemKind.theme => ThemeRegistry.byId(i.themeId).colors.primary,
      StoreItemKind.boost => rarityColor(Consumable.byId(i.id)?.rarity ?? i.tierRarity),
      StoreItemKind.shield => AppColors.hold,
      _ => rarityColor(i.tierRarity),
    };

/// The picture of an item on a card: covers and themes to the edges, the rest on its stage.
class ItemStage extends ConsumerWidget {
  const ItemStage(this.item, {super.key, this.height = stageHeight, this.dim = false, this.closeUp = true});
  final StoreItem item;
  final double height;

  /// Not to be had yet.
  final bool dim;

  /// Gear up close; otherwise the whole Spotter wearing it, where there is room.
  final bool closeUp;

  static const stageHeight = 116.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i = item, h = height;
    final look = i.kind == StoreItemKind.border ? ref.watch(profileLookProvider).value : null;
    final onFloor = i.kind == StoreItemKind.cosmetic && i.slot == null || i.kind == StoreItemKind.mascot;
    final Widget art = switch (i.kind) {
      StoreItemKind.theme => Padding(padding: const EdgeInsets.fromLTRB(8, 8, 8, 0), child: ThemeSwatch(pack: ThemeRegistry.byId(i.themeId), height: h - 8)),
      // Covers and borders stand still in a list (many at once, all glow); they move where one is looked at on its own.
      StoreItemKind.cover => SizedBox.expand(child: CoverArt(id: i.id, animate: false)),
      StoreItemKind.cosmetic => Center(child: closeUp ? GearCloseUp(item: i, size: h) : CosmeticPreview(item: i, size: h * 0.94)),
      StoreItemKind.mascot => Center(child: SkinPreview(item: i, size: h * 0.92)),
      StoreItemKind.title => Center(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: TitlePlaque(i.id, width: 150))),
      StoreItemKind.border => Center(child: ProfileAvatar(size: h * 0.86, borderId: i.id, photoPath: look?.photo, name: look?.name, animate: false)),
      StoreItemKind.icon => Center(child: AppIconNow(i.id, size: h * 0.74)),
      StoreItemKind.boost || StoreItemKind.shield => Center(child: ConsumableArt.of(i, size: h * 0.66)),
    };
    return SizedBox(
      height: h,
      width: double.infinity,
      child: ClipRect(child: Stage(color: stageColor(i), floor: onFloor, child: AnimatedOpacity(opacity: dim ? 0.5 : 1, duration: motion(context, Motion.medium), child: art))),
    );
  }
}

/// PREMIUM, LEGENDARY, MYTHIC…: only what stands out says so.
class ItemRibbon extends StatelessWidget {
  const ItemRibbon(this.item, {super.key});
  final StoreItem item;

  @override
  Widget build(BuildContext context) {
    final i = item, r = i.tierRarity;
    if (i.freeUnlock) return FreeUnlockTag(key: ValueKey('free-unlock-${i.id}'));
    final name = i.kind == StoreItemKind.theme && ThemeRegistry.byId(i.themeId).premium ? 'Premium' : r.label;
    if (i.consumable || r.index < Rarity.epic.index && name != 'Premium') return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        gradient: r == Rarity.mythic ? const LinearGradient(colors: RarityPalette.mythicSheen) : null,
        color: r == Rarity.mythic ? null : rarityColor(r),
      ),
      child: Text(name.toUpperCase(), style: AppType.label.copyWith(fontSize: 9.5, fontWeight: FontWeight.w900, letterSpacing: 0.8, color: AppColors.onPrimary)),
    );
  }
}

/// The foot of a card: what a tap does. A price fills up as the balance gets near it.
class ItemAction extends ConsumerWidget {
  const ItemAction(this.item, {super.key, this.owned = false, this.equipped = false, this.locks, this.busy});
  final StoreItem item;
  final bool owned, equipped;
  final List<(String, bool)>? locks;

  /// Why it can't be bought right now ("Full").
  final String? busy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locks = this.locks;
    if (!owned && locks != null && locks.isNotEmpty) return Align(alignment: Alignment.centerLeft, child: RequirementLines(locks));
    final balance = ref.watch(creditsBalanceProvider).value;
    return Swap(id: (equipped, owned, busy, item.price), child: _bar(context, balance));
  }

  Widget _bar(BuildContext context, int? balance) {
    final t = context.tokens;
    final text = AppType.bodyS.copyWith(fontWeight: FontWeight.w800);
    Widget row(String s, Color c, [IconData? icon]) => Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 16, color: c), const SizedBox(width: 5)],
          Flexible(child: Text(s, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.copyWith(color: c))),
        ]);
    final paid = !owned && busy == null && item.price > 0;
    final near = !paid || balance == null ? 0.0 : (balance / item.price).clamp(0.0, 1.0);
    final canBuy = paid && near >= 1;
    final (Color bg, Widget label) = equipped
        ? (t.mint.withValues(alpha: 0.16), row('Equipped', t.mint, Icons.check_rounded))
        : owned
            ? (t.raised, row('Equip', t.mint))
            : busy != null
                ? (t.raised, row(busy!, t.textSecondary))
                : item.price == 0
                    ? (t.mint, row('Get it free', t.onMint))
                    : (
                        t.raised,
                        item.listPrice != null
                            ? DealPrice(price: item.price, listPrice: item.listPrice!)
                            : CreditAmount(item.price, style: text.copyWith(color: canBuy ? AppColors.credit : t.textSecondary, fontFeatures: AppType.tabular)),
                      );
    return Semantics(
      label: paid && !canBuy && balance != null ? '${formatCredits(item.price - balance)} credits more needed' : null,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(alignment: Alignment.center, children: [
          Positioned.fill(child: ColoredBox(color: bg)),
          if (paid)
            Positioned.fill(
              child: FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: near, child: ColoredBox(color: AppColors.credit.withValues(alpha: canBuy ? 0.2 : 0.11))),
            ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36, minWidth: double.infinity),
            child: Center(heightFactor: 1, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7), child: FittedBox(fit: BoxFit.scaleDown, child: label))),
          ),
        ]),
      ),
    );
  }
}

/// One item: its picture on a stage, its name, what it gives, and what a tap does.
class ItemCard extends StatelessWidget {
  const ItemCard({super.key, required this.item, required this.onTap, this.owned = false, this.equipped = false, this.locks, this.note, this.busy});
  final StoreItem item;
  final VoidCallback? onTap;
  final bool owned, equipped;
  final List<(String, bool)>? locks;

  /// A line under the name: a piece's small bonus.
  final String? note;
  final String? busy;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens, locked = !owned && locks != null;
    return SCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      accent: equipped ? t.mint : (item.mythic ? rarityColor(Rarity.mythic) : null),
      semanticLabel: item.name,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ClipRRect(
          borderRadius: BorderRadius.vertical(top: Radius.circular(t.cardRadius - 1)),
          child: Stack(children: [
            ItemStage(item, dim: locked),
            if (item.listPrice != null && !owned) Positioned(top: 8, left: 8, child: DealBadge(item.percentOff)),
            if (!owned) Positioned(top: 8, right: 8, child: ItemRibbon(item)),
          ]),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.title.copyWith(fontSize: 15)),
              if (note != null) ...[
                const SizedBox(height: 2),
                Text(note!, key: ValueKey('gear-bonus-${item.id}'), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.caption.copyWith(fontSize: 12, color: item.kind == StoreItemKind.cosmetic ? AppColors.credit : t.textSecondary)),
              ],
              const Spacer(),
              const SizedBox(height: 10),
              ItemAction(item, owned: owned, equipped: equipped, locks: locks, busy: busy),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// A special Spotter, with room for its power.
class SpotterCard extends StatelessWidget {
  const SpotterCard({super.key, required this.item, required this.onTap, this.owned = false, this.equipped = false, this.locks});
  final StoreItem item;
  final VoidCallback onTap;
  final bool owned, equipped;
  final List<(String, bool)>? locks;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens, m = item, perk = item.perk, c = stageColor(item);
    return SCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      accent: equipped ? t.mint : c,
      semanticLabel: m.name,
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ClipRRect(
            borderRadius: BorderRadius.horizontal(left: Radius.circular(t.cardRadius - 1)),
            child: SizedBox(
              width: 128,
              child: Stage(
                color: c,
                child: Center(child: AnimatedOpacity(opacity: !owned && locks != null ? 0.6 : 1, duration: motion(context, Motion.medium), child: SkinPreview(item: m, size: 118, state: equipped ? MascotState.hyped : MascotState.idle))),
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisAlignment: MainAxisAlignment.center, children: [
                Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(m.name, style: AppType.title.copyWith(fontSize: 17)),
                  if (!owned) ItemRibbon(m),
                  if (!owned && m.listPrice != null) DealBadge(m.percentOff),
                ]),
                const SizedBox(height: 3),
                Text(m.description, style: AppType.caption.copyWith(color: t.textSecondary)),
                if (perk != null) ...[
                  const SizedBox(height: 8),
                  Text.rich(TextSpan(children: [
                    TextSpan(text: '${perk.label}. ', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.credit)),
                    TextSpan(text: perk.blurb),
                  ]), style: AppType.caption.copyWith(color: t.text)),
                ],
                const SizedBox(height: 10),
                ItemAction(m, owned: owned, equipped: equipped, locks: locks),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Which items are on right now, whatever their kind.
bool Function(StoreItem) equippedNow(WidgetRef ref) {
  final look = ref.watch(profileLookProvider).value ?? const ProfileLook();
  final worn = ref.watch(equippedCosmeticsProvider).value ?? const {};
  final icon = ref.watch(appIconChoiceProvider);
  return (i) => switch (i.kind) {
        StoreItemKind.title => look.title == i.id,
        StoreItemKind.cover => look.cover == i.id,
        StoreItemKind.border => look.border == i.id,
        StoreItemKind.icon => icon == i.id,
        StoreItemKind.theme => ActiveTheme.equipped.id == i.themeId,
        StoreItemKind.cosmetic || StoreItemKind.mascot => i.slot != null && worn[i.slot] == i.id,
        _ => false,
      };
}

/// An item's card with its state read here. [onTap] null: buy it, claim it, put it on or take it off.
class LiveItemCard extends ConsumerWidget {
  const LiveItemCard(this.item, {super.key, this.onTap});
  final StoreItem item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(levelProvider);
    ref.watch(ranksProvider);
    final owned = isOwned(item, ref.watch(ownedItemsProvider).value ?? const {}), on = equippedNow(ref)(item);
    final locks = owned ? null : lockParts(ref, item);
    void tap() => acquireOrEquip(context, ref, item, equipped: on);
    if (item.kind == StoreItemKind.mascot) return SpotterCard(item: item, owned: owned, equipped: on, locks: locks, onTap: onTap ?? tap);
    if (item.kind == StoreItemKind.icon) return AppIconCard(item: item, owned: owned, equipped: on, onTap: onTap ?? tap);
    return ItemCard(item: item, owned: owned, equipped: on, locks: locks, note: StoreCatalog.gear[item.id]?.label, onTap: onTap ?? tap);
  }
}
