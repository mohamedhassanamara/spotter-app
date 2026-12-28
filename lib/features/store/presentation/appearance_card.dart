import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart' show clockProvider;
import '../../../core/theme/theme_registry.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart' show AppCard;
import '../../../router.dart';
import '../data/app_icon.dart';
import '../data/store_providers.dart';
import '../domain/store_catalog.dart';
import 'app_icon_cards.dart';
import 'purchase_flow.dart' show isOwned;
import 'store_screen.dart' show StoreShelf;
import 'store_widgets.dart';

/// Settings → Appearance: the themes owned, tap one to switch to it. The others are in the Store.
class AppearanceCard extends ConsumerWidget {
  const AppearanceCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owned = ref.watch(ownedItemsProvider).value ?? const <String>{};
    final themes = [for (final p in ThemeRegistry.all) if (isOwned(StoreCatalog.themeItem(p), owned)) p];
    final equipped = ActiveTheme.equipped.id;
    final t = context.tokens;
    return AppCard(
      key: const ValueKey('appearance-card'),
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          height: 128,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: themes.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final p = themes[i];
              final on = p.id == equipped;
              return Pressable(
                key: ValueKey('appearance-${p.id}'),
                haptic: true,
                semanticLabel: '${p.name}${on ? ', equipped' : ''}',
                onTap: on ? null : () => ref.read(storeActionsProvider).equipTheme(p.id),
                child: SizedBox(
                  width: 92,
                  child: Column(children: [
                    AnimatedDecoration(
                      duration: motion(context, Motion.quick),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: on ? AppColors.primary : t.hairline, width: on ? 2.5 : 1),
                      ),
                      child: Padding(padding: const EdgeInsets.all(2), child: ThemeSwatch(pack: p, height: 90)),
                    ),
                    const SizedBox(height: 6),
                    Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.caption.copyWith(fontWeight: on ? FontWeight.w700 : FontWeight.w500)),
                  ]),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 4),
        TextButton.icon(
          key: const ValueKey('appearance-store'),
          onPressed: () => context.push(Routes.store),
          icon: const Icon(Icons.storefront_rounded),
          label: const Text('More themes in the Store'),
        ),
        Pressable(
          key: const ValueKey('appearance-icon'),
          onTap: () => context.push(Routes.storeAt(StoreShelf.icons.name)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
            child: Row(children: [
              AppIconNow(ref.watch(appIconChoiceProvider), size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('App icon', style: TextStyle(fontWeight: FontWeight.w600)),
                  Text(StoreCatalog.appIcons.firstWhere((i) => i.id == ref.watch(appIconChoiceProvider)).name, style: AppType.caption.copyWith(color: t.textSecondary)),
                ]),
              ),
              Icon(Icons.chevron_right_rounded, color: t.textSecondary),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Settings → Debug (debug builds only): set the credits balance. The change is one 'adjust' row in the ledger, like any other.
Future<void> editBalanceDebug(BuildContext context, WidgetRef ref) async {
  assert(kDebugMode);
  final balance = await ref.read(creditsRepositoryProvider).balance();
  if (!context.mounted) return;
  final ctrl = TextEditingController(text: '$balance');
  final target = await showAppDialog<int>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Credits balance'),
      content: TextField(
        key: const ValueKey('debug-balance-field'),
        controller: ctrl,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        TextButton(key: const ValueKey('debug-balance-save'), onPressed: () => Navigator.pop(c, int.tryParse(ctrl.text)), child: const Text('Set')),
      ],
    ),
  );
  ctrl.dispose();
  if (target == null) return;
  await ref.read(creditsRepositoryProvider).debugAdjustTo(target, ref.read(clockProvider)());
  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Balance set to ${formatCredits(target)}')));
}
