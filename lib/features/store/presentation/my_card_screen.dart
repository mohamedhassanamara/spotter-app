import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../gamification/presentation/fire_streak.dart';
import '../../../app_providers.dart';
import '../../../core/theme/theme_registry.dart';
import '../../../core/ui/ui.dart';
import '../../gamification/presentation/level_frame.dart';
import '../../ranks/presentation/rank_badge.dart';
import '../../../router.dart';
import '../data/reward_providers.dart';
import '../data/store_keys.dart';
import '../data/store_providers.dart';
import '../domain/store_catalog.dart';
import 'cosmetic_art.dart';
import 'profile_cosmetics.dart';

/// The documents folder (the photo is stored by file name: the folder's path changes between installs).
final documentsDirProvider = FutureProvider<String>((ref) async => (await getApplicationDocumentsDirectory()).path);

/// The My Card photo's full path, or null.
final profilePhotoPathProvider = Provider<String?>((ref) {
  final name = ref.watch(profileLookProvider).value?.photo;
  final dir = ref.watch(documentsDirProvider).value;
  if (name == null || dir == null) return null;
  return name.startsWith('/') ? name : '$dir/$name';
});

/// My Card: a card to save or share, with a photo from the gallery, the name, the title, the special border, the cover, the streak,
/// the level and the overall rank.
class MyCardScreen extends ConsumerStatefulWidget {
  const MyCardScreen({super.key});

  @override
  ConsumerState<MyCardScreen> createState() => _MyCardScreenState();
}

class _MyCardScreenState extends ConsumerState<MyCardScreen> {
  final _cardKey = GlobalKey();
  bool _busy = false;

  Future<void> _pickPhoto() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1200, imageQuality: 88);
    if (picked == null) return;
    final dir = await getApplicationDocumentsDirectory();
    final name = 'profile_photo_${DateTime.now().millisecondsSinceEpoch}.jpg';
    await File(picked.path).copy('${dir.path}/$name');
    final old = ref.read(profileLookProvider).value?.photo;
    await ref.read(rewardActionsProvider).setProfile(StoreKeys.profilePhoto, name);
    if (old != null && !old.startsWith('/')) {
      final f = File('${dir.path}/$old');
      if (f.existsSync()) await f.delete();
    }
  }

  Future<void> _editName() async {
    final c = TextEditingController(text: ref.read(profileLookProvider).value?.name ?? '');
    final name = await showAppDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Your name'),
        content: TextField(key: const ValueKey('my-card-name-field'), controller: c, autofocus: true, textCapitalization: TextCapitalization.words, maxLength: 24),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(c.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    if (name == null) return;
    await ref.read(rewardActionsProvider).setProfile(StoreKeys.profileName, name.isEmpty ? null : name);
  }

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      final boundary = _cardKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/spotter-card.png');
      await file.writeAsBytes(bytes!.buffer.asUint8List(), flush: true);
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final look = ref.watch(profileLookProvider).value ?? const ProfileLook();
    final owned = ref.watch(ownedItemsProvider).value ?? const <String>{};
    List<StoreItem> ownedOf(StoreItemKind k) => [
          for (final id in owned)
            if (StoreCatalog.byId(id, ThemeRegistry.all) case final i? when i.kind == k) i,
        ];
    final actions = ref.read(storeActionsProvider);
    return Scaffold(
      key: const ValueKey('my-card-screen'),
      appBar: AppBar(title: const Text('My Card')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(t.screenMargin, 4, t.screenMargin, 32 + MediaQuery.paddingOf(context).bottom),
        children: [
          Center(child: RepaintBoundary(key: _cardKey, child: const ProfileCard(width: 320))),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: SButton(key: const ValueKey('my-card-photo'), label: look.photo == null ? 'Add photo' : 'Change photo', icon: Icons.photo_library_rounded, compact: true, variant: SButtonVariant.secondary, onPressed: _pickPhoto)),
            const SizedBox(width: 10),
            Expanded(child: SButton(key: const ValueKey('my-card-name'), label: look.name == null ? 'Add name' : 'Edit name', icon: Icons.edit_rounded, compact: true, variant: SButtonVariant.secondary, onPressed: _editName)),
          ]),
          const SizedBox(height: 10),
          SButton(key: const ValueKey('my-card-share'), label: 'Save or share image', icon: Icons.ios_share_rounded, busy: _busy, onPressed: _share),
          const SizedBox(height: 20),
          _Picker(
            label: 'Title',
            items: ownedOf(StoreItemKind.title),
            selected: look.title,
            onSelect: (id) => actions.equipProfile(StoreItemKind.title, id),
            visual: (i) => TitleText(i.id, size: 14),
          ),
          _Picker(
            label: 'Frame',
            items: ownedOf(StoreItemKind.border),
            selected: look.border,
            onSelect: (id) => actions.equipProfile(StoreItemKind.border, id),
            visual: (i) => SpecialBorder(id: i.id, size: 40, animate: false, child: ColoredBox(color: t.raised)),
          ),
          _Picker(
            label: 'Cover',
            items: ownedOf(StoreItemKind.cover),
            selected: look.cover,
            onSelect: (id) => actions.equipProfile(StoreItemKind.cover, id),
            visual: (i) => ClipRRect(borderRadius: BorderRadius.circular(6), child: SizedBox(width: 56, height: 32, child: CoverArt(id: i.id, animate: false))),
          ),
          const SizedBox(height: 6),
          PlainRow(
            key: const ValueKey('my-card-store'),
            onTap: () => context.push(Routes.storeShelf('card')),
            leading: Icon(Icons.storefront_outlined, color: t.textSecondary),
            leadingWidth: 42,
            title: 'Covers, frames and titles',
            detail: 'In the store, and from levels and seasons',
          ),
        ],
      ),
    );
  }
}

class _Picker extends StatelessWidget {
  const _Picker({required this.label, required this.items, required this.selected, required this.onSelect, required this.visual});
  final String label;
  final List<StoreItem> items;
  final String? selected;
  final Future<void> Function(String? id) onSelect;
  final Widget Function(StoreItem) visual;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    // Nothing of this kind yet: no empty heading.
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: AppType.title),
        const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _PickChip(
              selected: selected == null,
              onTap: () => onSelect(null),
              child: Text('None', style: AppType.bodyS.copyWith(fontWeight: FontWeight.w700, color: t.text)),
            ),
            for (final i in items)
              _PickChip(
                key: ValueKey('my-card-pick-${i.id}'),
                selected: selected == i.id,
                onTap: () => onSelect(selected == i.id ? null : i.id),
                child: visual(i),
              ),
          ]),
      ]),
    );
  }
}

/// A picker option: the item drawn as it really looks, on a see-through tint when chosen (never a solid fill that fights a
/// coloured title).
class _PickChip extends StatelessWidget {
  const _PickChip({super.key, required this.selected, required this.onTap, required this.child});
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Pressable(
      onTap: onTap,
      haptic: true,
      child: AnimatedContainer(
        duration: motion(context, Motion.fast),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? t.mint.withValues(alpha: 0.12) : t.raised.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? t.mint.withValues(alpha: 0.8) : AppColors.outline, width: selected ? 1.5 : 1),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Reveal(axis: Axis.horizontal, child: selected ? Padding(padding: const EdgeInsets.only(right: 6), child: Icon(Icons.check_rounded, size: 16, color: t.mint)) : null),
          child,
        ]),
      ),
    );
  }
}

/// The card itself (also the Profile header's look): the cover, the photo in its border, the name and title, the streak, level and
/// overall rank.
class ProfileCard extends ConsumerWidget {
  const ProfileCard({super.key, required this.width});
  final double width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final look = ref.watch(profileLookProvider).value ?? const ProfileLook();
    final photo = ref.watch(profilePhotoPathProvider);
    final streak = ref.watch(dayStreakProvider);
    final level = ref.watch(levelProvider);
    final overall = ref.watch(ranksProvider).value?.overall;
    final h = width * 1.25;
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: SizedBox(
        width: width,
        height: h,
        child: Stack(children: [
          Positioned.fill(child: Swap(id: look.cover ?? '', fill: true, duration: Motion.medium, child: look.cover == null ? DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(center: const Alignment(0, -0.45), radius: 0.9, colors: [Color.alphaBlend(t.mint.withValues(alpha: 0.55), t.raised), Color.alphaBlend(t.mint.withValues(alpha: 0.14), t.raised), t.card]))) : CoverArt(id: look.cover!))),
          // Shade the lower half so the text reads on any cover.
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.25, 0.62, 1],
                  colors: [AppColors.background.withValues(alpha: 0), AppColors.background.withValues(alpha: 0.75), AppColors.background.withValues(alpha: 0.95)],
                ),
              ),
            ),
          ),
          Positioned(
            top: 18,
            left: 0,
            right: 0,
            child: Center(child: Swap(id: (photo, look.border), sized: false, alignment: Alignment.center, duration: Motion.medium, child: ProfileAvatar(size: width * 0.52, photoPath: photo, name: look.name, borderId: look.border))),
          ),
          Positioned(
            left: 18,
            right: 18,
            bottom: 18,
            child: Column(children: [
              RollingText(look.name ?? 'Lifter', align: TextAlign.center, textKey: const ValueKey('card-name'), style: AppType.displayL.copyWith(fontSize: 30, color: AppColors.textPrimary)),
              Swap(id: look.title ?? '', alignment: Alignment.bottomCenter, child: look.title == null ? const SizedBox.shrink() : TitleText(look.title!, size: 18)),
              const SizedBox(height: 14),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                _Stat(icon: StreakIcon(days: streak?.days ?? 0, size: 32), value: '${streak?.days ?? 0}', label: 'day streak'),
                _Stat(icon: LevelFrame(level: level.level, size: 34, childSize: 24, child: LevelBadge(level: level.level, size: 24)), value: '${level.level}', label: 'level'),
                _Stat(icon: RankBadge(score: overall, size: BadgeSize.small, width: 30, animate: false), value: overall?.tier.label ?? '—', label: 'rank'),
              ]),
              const SizedBox(height: 10),
              Text('Spotter', style: AppType.label.copyWith(letterSpacing: 3, color: AppColors.textSecondary)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value, required this.label});
  final Widget icon;
  final String value, label;

  @override
  Widget build(BuildContext context) => Column(children: [
        SizedBox(height: 36, child: Center(child: icon)),
        const SizedBox(height: 4),
        Text(value, style: AppType.title.copyWith(fontSize: 18, color: AppColors.textPrimary)),
        Text(label, style: AppType.caption.copyWith(color: AppColors.textSecondary)),
      ]);
}
