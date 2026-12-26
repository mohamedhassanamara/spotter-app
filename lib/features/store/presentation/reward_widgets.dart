import 'package:flutter/material.dart';

import '../../../core/theme/rarity_palette.dart';
import '../../../core/theme/theme_registry.dart';
import '../../../core/ui/ui.dart';
import '../data/claims_repository.dart';
import '../data/store_repository.dart';
import '../domain/rewards.dart';
import '../domain/store_catalog.dart';
import 'coin_flight.dart';
import 'store_widgets.dart';

Color rarityColor(Rarity r) => RarityPalette.colors[r.index];

/// "+350 XP  🪙 15": what a reward pays, compact.
class RewardChips extends StatelessWidget {
  const RewardChips(this.reward, {super.key, this.dim = false, this.size = 14});
  final RewardBundle reward;
  final bool dim;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final style = AppType.bodyS.copyWith(fontWeight: FontWeight.w800, fontSize: size, fontFeatures: AppType.tabular);
    return AnimatedOpacity(
      opacity: dim ? 0.45 : 1,
      duration: motion(context, Motion.quick),
      child: Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        if (reward.xp > 0)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.diamond_outlined, size: size + 2, color: AppColors.xp),
            const SizedBox(width: 3),
            Text('${reward.xp}', style: style.copyWith(color: AppColors.xp)),
          ]),
        if (reward.credits > 0) CreditAmount(reward.credits, coin: size, style: style.copyWith(color: t.text)),
        for (final i in reward.items) ConsumableBadge(i, size: size + 8),
        for (final u in reward.unlocks) Pill(StoreCatalog.nameOf(u, ThemeRegistry.all), icon: Icons.workspace_premium_rounded, color: AppColors.warning),
      ]),
    );
  }
}

/// A consumable's little icon (boost multiplier, shield).
class ConsumableBadge extends StatelessWidget {
  const ConsumableBadge(this.itemId, {super.key, this.size = 22, this.count});
  final String itemId;
  final double size;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final c = Consumable.byId(itemId);
    final color = c == null ? AppColors.textSecondary : rarityColor(c.rarity);
    final label = c == null
        ? '?'
        : c.isBoost
            ? '×${c.multiplier! == c.multiplier!.roundToDouble() ? c.multiplier!.toStringAsFixed(0) : c.multiplier}'
            : '';
    return Tooltip(
      message: c?.label ?? itemId,
      child: Container(
        height: size,
        padding: EdgeInsets.symmetric(horizontal: size * 0.25),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(size / 2), border: Border.all(color: color.withValues(alpha: 0.6))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(c?.isBoost ?? false ? Icons.bolt_rounded : Icons.shield_rounded, size: size * 0.62, color: color),
          if (label.isNotEmpty) Text(label, style: AppType.caption.copyWith(fontSize: size * 0.48, fontWeight: FontWeight.w900, color: color)),
          if (count != null) Text(' $count', style: AppType.caption.copyWith(fontSize: size * 0.48, fontWeight: FontWeight.w900, color: context.tokens.text)),
        ]),
      ),
    );
  }
}

/// CLAIM / CLAIMED / a lock: the button on anything claimable.
class ClaimButton extends StatelessWidget {
  const ClaimButton({super.key, required this.claimable, required this.claimed, required this.onClaim, this.lockedLabel = 'Claim'});
  final bool claimable, claimed;
  final Future<void> Function() onClaim;
  final String lockedLabel;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    // The button turns into the "Claimed" mark in its own place, which is as wide as the mark from the start: the text next to it never
    // wraps anew.
    final mark = Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.check_rounded, size: 14, color: t.textSecondary),
      const SizedBox(width: 3),
      Text('Claimed', style: AppType.caption.copyWith(fontWeight: FontWeight.w700, color: t.textSecondary)),
    ]);
    return Stack(alignment: Alignment.centerRight, children: [
      if (!claimed) Visibility(visible: false, maintainSize: true, maintainAnimation: true, maintainState: true, child: mark),
      Swap(id: claimed, sized: false, alignment: Alignment.centerRight, child: Align(widthFactor: 1, heightFactor: 1, alignment: Alignment.centerRight, child: claimed ? mark : _button(context, t))),
    ]);
  }

  Widget _button(BuildContext context, SpotterTokens t) {
    // Not done yet: nothing to press, so nothing that looks like a button.
    if (!claimable) return const SizedBox(height: 36);
    return Pressable(
      onTap: claimable ? onClaim : null,
      haptic: true,
      semanticLabel: claimable ? 'Claim' : lockedLabel,
      child: AnimatedContainer(
        duration: motion(context, Motion.medium),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: claimable ? t.mint : t.raised,
          borderRadius: BorderRadius.circular(12),
          boxShadow: claimable ? [BoxShadow(color: t.mint.withValues(alpha: 0.45), blurRadius: 14)] : null,
        ),
        child: Swap(
          id: claimable ? 'Claim' : lockedLabel,
          alignment: Alignment.center,
          child: AnimatedDefaultTextStyle(
            duration: motion(context, Motion.medium),
            style: AppType.label.copyWith(fontWeight: FontWeight.w900, letterSpacing: 0.8, color: claimable ? t.onMint : t.textTertiary),
            child: Text(claimable ? 'Claim' : lockedLabel),
          ),
        ),
      ),
    );
  }
}

/// The little tile in front of something to do: its own icon, and a check once it is done.
class DoneTile extends StatelessWidget {
  const DoneTile({super.key, required this.done, required this.icon, required this.color, this.size = 32});
  final bool done;
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = done ? context.tokens.mint : color;
    return AnimatedContainer(
      duration: motion(context, Motion.medium),
      width: size,
      height: size,
      decoration: BoxDecoration(color: c.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(size * 0.28)),
      child: Swap(id: done, sized: false, alignment: Alignment.center, child: Center(child: Icon(done ? Icons.check_rounded : icon, size: size * 0.56, color: c))),
    );
  }
}

/// The name of something to claim: struck through (the line is drawn along it) once it is claimed.
class ClaimTitle extends StatelessWidget {
  const ClaimTitle(this.text, {super.key, required this.claimed});
  final String text;
  final bool claimed;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return FollowValue(
      value: claimed ? 1 : 0,
      duration: Motion.medium,
      builder: (context, v) => Text(
        text,
        style: AppType.bodyS.copyWith(
          fontWeight: FontWeight.w700,
          color: Color.lerp(t.text, t.textSecondary, v),
          decoration: v > 0 ? TextDecoration.lineThrough : null,
          decorationColor: t.textSecondary.withValues(alpha: v),
        ),
      ),
    );
  }
}

/// Runs a claim and shows what it gave (or why it couldn't).
/// [hero] stands in for the coin at the top (a season chest: closed until the burst). The credits then fly into Home's balance, if it is there.
Future<void> runClaim(BuildContext context, Future<RewardBundle> Function() claim, {String title = 'Reward claimed', Widget Function(bool open)? hero}) async {
  final flies = CoinsToBalance.reachable();
  try {
    final r = await claim();
    if (flies) CoinsToBalance.held.value += r.credits;
    if (!context.mounted || r.isEmpty) return CoinsToBalance.land();
    Offset? coin;
    await showRewardMoment(context, r, title: title, hero: hero, onClose: (at) => coin = at);
    final at = coin;
    at != null && CoinsToBalance.held.value > 0 && CoinsToBalance.reachable() ? CoinsToBalance.launch(at) : CoinsToBalance.land();
  } on ClaimRefusal catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
  } on StoreRefusal catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
  }
}

/// The "you got" sheet: once it is up, the coin (or the chest) is struck with the haptic, then every piece of the reward follows, one by one.
/// [onClose] gets the place of the coin on the screen when "Nice" is pressed.
Future<void> showRewardMoment(BuildContext context, RewardBundle r, {String title = 'Reward claimed', Widget Function(bool open)? hero, void Function(Offset at)? onClose}) =>
    showAppSheet<void>(context: context, builder: (_) => _RewardSheet(reward: r, title: title, hero: hero, onClose: onClose));

class _RewardSheet extends StatefulWidget {
  const _RewardSheet({required this.reward, required this.title, this.hero, this.onClose});
  final RewardBundle reward;
  final String title;
  final Widget Function(bool open)? hero;
  final void Function(Offset at)? onClose;

  @override
  State<_RewardSheet> createState() => _RewardSheetState();
}

class _RewardSheetState extends State<_RewardSheet> {
  final _coin = GlobalKey();
  bool _open = false;

  void _hit() {
    Haptics.celebrate();
    if (mounted) setState(() => _open = true);
  }

  void _close() {
    final box = _coin.currentContext?.findRenderObject();
    if (box is RenderBox && box.hasSize) widget.onClose?.call(box.localToGlobal(box.size.center(Offset.zero)));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.reward, hero = widget.hero;
    final lines = [
      if (r.xp > 0) _line(context, Icon(Icons.diamond_outlined, color: AppColors.xp), '+${r.xp} XP'),
      if (r.credits > 0) _line(context, const CoinIcon(size: 22), '+${formatCredits(r.credits)} credits'),
      for (final i in r.items) _line(context, ConsumableBadge(i), '${Consumable.byId(i)?.label ?? i} · in your inventory'),
      for (final u in r.unlocks) _line(context, Icon(Icons.workspace_premium_rounded, color: AppColors.warning), '${StoreCatalog.nameOf(u, ThemeRegistry.all)} · unlocked'),
    ];
    // The burst waits for the sheet to be up: before that nobody sees it.
    const up = Duration(milliseconds: 240);
    return AppSheet(children: [
      const SizedBox(height: 8),
      Center(
        child: hero != null
            ? Burst(
                playOnBuild: true,
                delay: up + const Duration(milliseconds: 160),
                power: BurstPower.medium,
                color: AppColors.credit,
                radius: 130,
                sparks: 30,
                onImpact: _hit,
                child: KeyedSubtree(key: _coin, child: Bump(trigger: _open, scale: 1.25, child: hero(_open))),
              )
            : Strike(
                delay: up,
                power: BurstPower.medium,
                color: AppColors.credit,
                radius: 104,
                sparks: 22,
                onImpact: _hit,
                child: Container(
                  key: _coin,
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.credit.withValues(alpha: 0.16)),
                  alignment: Alignment.center,
                  child: const CoinIcon(size: 50),
                ),
              ),
      ),
      const SizedBox(height: 16),
      Text(widget.title, key: const ValueKey('reward-moment'), textAlign: TextAlign.center, style: AppType.titleL.copyWith(fontSize: 22)),
      const SizedBox(height: 14),
      for (final (i, l) in lines.indexed) FadeUp(delay: up + Duration(milliseconds: 160 + 70 * i.clamp(0, 6)), child: l),
      const SizedBox(height: 16),
      SButton(key: const ValueKey('reward-moment-done'), label: 'Nice', onPressed: _close),
    ]);
  }
}

Widget _line(BuildContext context, Widget icon, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        SizedBox(width: 40, child: Center(child: icon)),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: AppType.body.copyWith(fontWeight: FontWeight.w700))),
      ]),
    );

/// A small rarity label: COMMON, RARE … MYTHIC.
/// "FREE UNLOCK": an item claimed for free once its level and rank are reached (same look as the store cards' badge).
class FreeUnlockTag extends StatelessWidget {
  const FreeUnlockTag({super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), color: AppColors.primary),
        child: Text('Free unlock', style: AppType.label.copyWith(fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 0.8, color: AppColors.onPrimary)),
      );
}

class RarityTag extends StatelessWidget {
  const RarityTag(this.rarity, {super.key});
  final Rarity rarity;

  @override
  Widget build(BuildContext context) {
    final c = rarityColor(rarity);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        gradient: rarity == Rarity.mythic ? const LinearGradient(colors: RarityPalette.mythicSheen) : null,
        color: rarity == Rarity.mythic ? null : c.withValues(alpha: 0.18),
      ),
      child: Text(rarity.label,
          style: AppType.label.copyWith(fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 0.8, color: rarity == Rarity.mythic ? AppColors.onPrimary : c)),
    );
  }
}
