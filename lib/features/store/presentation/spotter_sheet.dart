import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../companion/application/companion_controller.dart';
import '../../../core/ui/ui.dart';
import '../../../router.dart';
import '../../companion/presentation/spotter_settings_card.dart';
import '../../companion/rig/mascot_pose.dart';
import '../../companion/rig/mascot_view.dart';
import '../data/store_providers.dart';
import '../domain/store_catalog.dart';
import 'store_widgets.dart';

/// Tap Spotter on Home: everything about it in one sheet. The character, the special Spotter and the gear it wears (owned
/// ones, a tap to switch), what they add, how chatty it is.
Future<void> showSpotterSheet(BuildContext context) => showAppSheet(context: context, builder: (_) => const SpotterSheet());

class SpotterSheet extends ConsumerWidget {
  const SpotterSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final concept = ref.watch(currentCompanionSettingsProvider).character;
    final owned = ref.watch(ownedItemsProvider).value ?? const <String>{};
    final worn = ref.watch(equippedCosmeticsProvider).value ?? const {};
    final skinId = worn[CosmeticSlot.skin];
    final skin = StoreCatalog.mascots.where((m) => m.id == skinId).firstOrNull;
    final gear = GearBonus.total([for (final e in worn.entries) if (e.key != CosmeticSlot.skin) e.value]);
    final skins = [for (final m in StoreCatalog.mascots) if (owned.contains(m.id)) m];
    final pieces = [for (final c in StoreCatalog.cosmetics) if (owned.contains(c.id)) c];
    final wearing = outfitOf(worn, withSkin: false);
    final actions = ref.read(storeActionsProvider);

    Widget label(String text) => Padding(padding: const EdgeInsets.fromLTRB(4, 18, 4, 8), child: Text(text, style: t.label));

    return AppSheet(
      key: const ValueKey('spotter-sheet'),
      title: 'Your Spotter',
      children: [
        Row(children: [
          MascotView(concept: concept, state: MascotState.hyped, size: 112, outfit: wearing.withSkin(skinId)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              RollingText(skin?.name ?? concept.label, style: AppType.title),
              const SizedBox(height: 6),
              Swap(id: skin?.perk == null ? '' : skinId!, child: skin?.perk == null ? const SizedBox(width: double.infinity) : _Bonus(key: const ValueKey('spotter-sheet-perk'), title: skin!.perk!.label, text: skin.perk!.blurb)),
              _Bonus(
                key: const ValueKey('spotter-sheet-gear'),
                title: 'Gear',
                text: gear.isEmpty ? 'No bonus yet: wear pieces for a little extra XP or credits.' : '${gear.label} a workout',
              ),
            ]),
          ),
        ]),
        label('Special spotter'),
        SizedBox(
          height: 104,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            _Pick(
              key: const ValueKey('sheet-skin-none'),
              selected: skinId == null,
              label: 'Original',
              onTap: () => actions.wear(CosmeticSlot.skin, null),
              child: MascotView(concept: concept, state: MascotState.idle, size: 62, animate: false, outfit: wearing),
            ),
            for (final m in skins)
              _Pick(
                key: ValueKey('sheet-skin-${m.id}'),
                selected: skinId == m.id,
                label: m.name.replaceAll(' Spotter', ''),
                onTap: () => actions.wear(CosmeticSlot.skin, skinId == m.id ? null : m.id),
                child: MascotView(concept: concept, state: MascotState.idle, size: 62, animate: false, outfit: wearing.withSkin(m.id)),
              ),
          ]),
        ),
        if (skins.isEmpty)
          Padding(padding: const EdgeInsets.fromLTRB(4, 6, 4, 0), child: Text('Special Spotters come from the store, each with a power.', style: t.caption.copyWith(color: t.textSecondary))),
        label('GEAR'),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Swap(id: skinId != null, child: Text(
            skinId != null
                ? 'Hidden while a special Spotter is on, so its look stays whole. The bonuses still count.'
                : 'One piece per spot: wear them all at once.',
            key: const ValueKey('sheet-gear-note'),
            style: t.caption.copyWith(color: t.textSecondary),
          )),
        ),
        if (pieces.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text('No pieces yet. Hats, chains, capes and more are in the store.', style: t.caption.copyWith(color: t.textSecondary)))
        else
          SizedBox(
            height: 104,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final c in pieces)
                _Pick(
                  key: ValueKey('sheet-gear-${c.id}'),
                  selected: worn[c.slot] == c.id,
                  label: StoreCatalog.gear[c.id]?.label ?? c.name,
                  onTap: () => actions.wear(c.slot!, worn[c.slot] == c.id ? null : c.id),
                  child: CosmeticPreview(item: c, size: 62, concept: concept),
                ),
            ]),
          ),
        const SizedBox(height: 8),
        SButton(
          key: const ValueKey('sheet-open-store'),
          label: 'More in the store',
          icon: Icons.storefront_rounded,
          variant: SButtonVariant.secondary,
          onPressed: () {
            Navigator.of(context).pop();
            context.push(Routes.store);
          },
        ),
        label('Settings'),
        const SpotterSettingsCard(),
      ],
    );
  }
}

class _Bonus extends StatelessWidget {
  const _Bonus({super.key, required this.title, required this.text});
  final String title, text;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 2), child: Icon(Icons.auto_awesome_rounded, size: 13, color: AppColors.credit)),
        const SizedBox(width: 4),
        Expanded(
          child: Text.rich(
            TextSpan(children: [TextSpan(text: '$title. ', style: const TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: text)]),
            style: t.caption.copyWith(color: t.text),
          ),
        ),
      ]),
    );
  }
}

/// One choice in a row: a small Spotter, a caption, a mint outline when worn.
class _Pick extends StatelessWidget {
  const _Pick({super.key, required this.selected, required this.label, required this.onTap, required this.child});
  final bool selected;
  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Pressable(
        onTap: () {
          Haptics.select();
          onTap();
        },
        child: AnimatedContainer(
          duration: motion(context, Motion.fast),
          width: 84,
          margin: const EdgeInsets.only(right: 8),
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          decoration: BoxDecoration(
            color: selected ? t.mint.withValues(alpha: 0.12) : t.raised,
            borderRadius: BorderRadius.circular(t.chipRadius),
            border: Border.all(color: selected ? t.mint : t.hairline, width: selected ? 2 : 1),
          ),
          child: Column(children: [
            child,
            const SizedBox(height: 4),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: t.caption.copyWith(fontSize: 12, color: selected ? t.text : t.textSecondary)),
          ]),
        ),
      ),
    );
  }
}
