import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart' show clockProvider;
import '../../../core/theme/theme_registry.dart';
import '../../../core/ui/ui.dart';
import '../../../router.dart';
import '../data/store_providers.dart';
import '../domain/store_catalog.dart';
import 'store_widgets.dart';

/// Settings → Appearance: the themes owned, tap one to switch to it. The others are in the Store.
class AppearanceCard extends ConsumerWidget {
  const AppearanceCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owned = ref.watch(ownedItemsProvider).value ?? const <String>{};
    final themes = [for (final p in ThemeRegistry.all) if (StoreCatalog.themeItem(p).price == 0 || owned.contains(StoreCatalog.themeItem(p).id)) p];
    final equipped = ActiveTheme.equipped.id;
    final t = context.tokens;
    return Column(key: const ValueKey('appearance-card'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LayoutBuilder(builder: (context, c) {
        final w = (c.maxWidth - 12) / 2;
        return Wrap(spacing: 12, runSpacing: 18, children: [
          for (final p in themes)
            Pressable(
              key: ValueKey('appearance-${p.id}'),
              haptic: true,
              semanticLabel: '${p.name}${p.id == equipped ? ', on' : ''}',
              onTap: p.id == equipped ? null : () => ref.read(storeActionsProvider).equipTheme(p.id),
              child: SizedBox(
                width: w,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  AnimatedDecoration(
                    duration: motion(context, Motion.quick),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(21),
                      border: Border.all(color: p.id == equipped ? t.text : t.hairline.withValues(alpha: 0), width: 2),
                    ),
                    child: Padding(padding: const EdgeInsets.all(3), child: ThemeSwatch(pack: p, height: 116)),
                  ),
                  const SizedBox(height: 8),
                  Text(p.name, style: AppType.title.copyWith(fontSize: 16)),
                ]),
              ),
            ),
        ]);
      }),
      const SizedBox(height: 16),
      PlainRow(
        key: const ValueKey('appearance-store'),
        onTap: () => context.push(Routes.storeShelf('themes')),
        leading: Icon(Icons.storefront_outlined, color: t.textSecondary),
        leadingWidth: 42,
        title: 'More themes in the store',
      ),
    ]);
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
