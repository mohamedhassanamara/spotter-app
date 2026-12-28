import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/ui/ui.dart';
import '../../ranks/domain/ranks.dart';
import '../data/app_icon.dart';
import '../domain/store_catalog.dart';
import 'item_cards.dart';

/// An app icon as it looks on the Home Screen.
class AppIconPicture extends StatelessWidget {
  const AppIconPicture(this.name, {super.key, required this.size});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) => ClipRSuperellipse(
        borderRadius: BorderRadius.circular(size * 0.3),
        child: Image.asset(AppIcons.asset(name), width: size, height: size, filterQuality: FilterQuality.medium, gaplessPlayback: true, excludeFromSemantics: true),
      );
}

/// Icon set [itemId] as it would look now, at the overall rank.
class AppIconNow extends ConsumerWidget {
  const AppIconNow(this.itemId, {super.key, required this.size});
  final String itemId;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppIconPicture(AppIcons.nameFor(itemId, ref.watch(ranksProvider).value?.overall?.tier), size: size);
}

/// An icon set: how it looks at your rank, and under it all nine it goes through. A tap uses it, or buys it.
class AppIconCard extends ConsumerWidget {
  const AppIconCard({super.key, required this.item, required this.onTap, this.owned = false, this.equipped = false});
  final StoreItem item;
  final VoidCallback onTap;
  final bool owned, equipped;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final now = ref.watch(ranksProvider).value?.overall?.tier;
    return SCard(
      onTap: onTap,
      accent: equipped ? t.mint : null,
      semanticLabel: item.name,
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AppIconNow(item.id, size: 92),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(item.name, style: AppType.title.copyWith(fontSize: 17)),
                if (!owned) ItemRibbon(item),
              ]),
              const SizedBox(height: 3),
              Text(item.description, style: AppType.caption.copyWith(color: t.textSecondary)),
            ]),
          ),
        ]),
        if (item.id != StoreCatalog.iconSpotter) ...[
          const SizedBox(height: 14),
          Row(spacing: 5, children: [
            for (final tier in Tier.values)
              Expanded(
                child: Column(children: [
                  LayoutBuilder(builder: (_, box) => AppIconPicture(AppIcons.nameFor(item.id, tier), size: box.maxWidth)),
                  const SizedBox(height: 5),
                  // Where you are now.
                  Container(height: 3, decoration: BoxDecoration(color: tier == now ? t.mint : Colors.transparent, borderRadius: BorderRadius.circular(2))),
                ]),
              ),
          ]),
        ],
        const SizedBox(height: 10),
        ItemAction(item, owned: owned, equipped: equipped),
      ]),
    );
  }
}
