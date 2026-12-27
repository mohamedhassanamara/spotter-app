import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/theme/rarity_palette.dart';
import '../../../core/ui/ui.dart';
import '../domain/rewards.dart';
import '../domain/store_catalog.dart';
import 'cosmetic_art.dart';
import 'reward_widgets.dart';

/// A title in its rarity's colours ("Primed Lifter" under the name); mythic titles shimmer in the mythic sheen.
class TitleText extends StatelessWidget {
  const TitleText(this.titleId, {super.key, this.size = 18});
  final String titleId;
  final double size;

  @override
  Widget build(BuildContext context) {
    final item = StoreCatalog.titleById(titleId);
    if (item == null) return const SizedBox.shrink();
    final r = item.tierRarity;
    final style = AppType.title.copyWith(fontSize: size, fontWeight: FontWeight.w900, letterSpacing: 0.2, color: rarityColor(r));
    final text = Text(item.name, key: ValueKey('title-$titleId'), style: style, maxLines: 1, overflow: TextOverflow.ellipsis);
    if (r != Rarity.mythic) return text;
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (b) => const LinearGradient(colors: RarityPalette.mythicSheen).createShader(b),
      child: text,
    );
  }
}

/// The picture of a title in the store and inventory: its name on a rarity plaque.
class TitlePlaque extends StatelessWidget {
  const TitlePlaque(this.titleId, {super.key, this.width = 150});
  final String titleId;
  final double width;

  @override
  Widget build(BuildContext context) {
    final item = StoreCatalog.titleById(titleId);
    final r = item?.tierRarity ?? Rarity.common;
    final c = rarityColor(r);
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [c.withValues(alpha: 0.28), c.withValues(alpha: 0.08)]),
        border: Border.all(color: c.withValues(alpha: 0.7), width: 1.4),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.workspace_premium_rounded, color: c, size: 22),
        const SizedBox(height: 4),
        FittedBox(child: TitleText(titleId, size: 16)),
      ]),
    );
  }
}

/// The lifter's picture: the photo from My Card (or the first letter of the name, or a person), in the equipped special border.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.size, this.photoPath, this.name, this.borderId, this.animate = true});
  final double size;
  final String? photoPath, name, borderId;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final file = photoPath == null ? null : File(photoPath!);
    final Widget face = file != null && file.existsSync()
        ? Image.file(file, fit: BoxFit.cover, width: size, height: size, gaplessPlayback: true)
        : Container(
            color: t.raised,
            alignment: Alignment.center,
            child: name == null || name!.trim().isEmpty
                ? Icon(Icons.person_rounded, size: size * 0.42, color: t.textSecondary)
                : Text(name!.trim().characters.first.toUpperCase(), style: AppType.displayL.copyWith(fontSize: size * 0.3, color: t.text)),
          );
    return SpecialBorder(id: borderId ?? '', size: size, animate: animate, child: face);
  }
}
