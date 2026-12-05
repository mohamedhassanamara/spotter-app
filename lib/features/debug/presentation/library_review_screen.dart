import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/domain/muscles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/overlays.dart';
import '../../library/data/exercise_repository.dart';
import '../../library/domain/exercise_filter.dart';
import '../../library/domain/exercise_info.dart';
import '../../library/domain/v2/library_meta.dart';
import '../../library/domain/v2/library_muscles.dart' show datasetWordsFor;
import '../../library/presentation/exercise_thumb.dart';
import '../../tutorials/data/media_repository.dart';
import '../../tutorials/presentation/exercise_demo.dart';

/// Saves Library review fixes (by media id) on the device and applies them at once: the name and muscles in the exercises
/// table, the GIF in media_matches, and [LibraryMeta] in memory. Export gives tool/library/overrides.json, which every
/// library rebuild applies, so a fix survives rebuilds.
class LibraryFixes {
  LibraryFixes(this._db);
  final AppDatabase _db;

  Future<Map<String, LibraryFix>> load() async => LibraryFix.parseAll(await _db.getSetting(LibraryMeta.fixesKey));

  /// Borrowed-demo choices made on this device (custom id → media id, or null = keep the silhouette).
  Future<Map<String, String?>> loadBorrowed() async => LibraryFix.parseBorrowed(await _db.getSetting(LibraryMeta.fixesKey));

  Future<void> save(LibraryItem item, LibraryFix fix, {required DateTime now}) async {
    final all = await load();
    if (fix.isEmpty) {
      all.remove(item.media);
    } else {
      all[item.media] = fix;
    }
    await _db.putSetting(LibraryMeta.fixesKey, LibraryFix.exportAll(all, borrowed: await loadBorrowed()));
    // From the asset again with every fix (so clearing one restores the original), then the row.
    await ExerciseRepository.loadLibraryMeta(_db, force: true);
    final fresh = LibraryMeta.of(item.id)!;
    await (_db.update(_db.exercises)..where((t) => t.id.equals(fresh.id))).write(ExercisesCompanion(
      name: Value(fresh.name),
      primaryMuscles: Value(jsonEncode(datasetWordsFor(fresh.targets.primary))),
      secondaryMuscles: Value(jsonEncode(datasetWordsFor(fresh.targets.secondary.difference(fresh.targets.primary)))),
    ));
    await MediaRepository(_db).refresh(fresh.id, now: now);
  }

  /// Approves [media] as the borrowed demo of the custom exercise [customId], or keeps the silhouette (null). Only the
  /// demo changes: the custom's id, history, muscles and ranks stay.
  Future<void> saveBorrowed(String customId, String? media) async {
    final borrowed = await loadBorrowed()..[customId] = media;
    await _db.putSetting(LibraryMeta.fixesKey, LibraryFix.exportAll(await load(), borrowed: borrowed));
    await ExerciseRepository.loadLibraryMeta(_db, force: true);
  }

  Future<String> export() async => LibraryFix.exportAll(await load(), borrowed: await loadBorrowed());
}

enum _Tab { routines, fallbacks, queue }

/// Settings → Debug → Library review: my routine exercises (in routine order) and the review queue, with quick fixes.
class LibraryReviewScreen extends ConsumerStatefulWidget {
  const LibraryReviewScreen({super.key});

  @override
  ConsumerState<LibraryReviewScreen> createState() => _LibraryReviewScreenState();
}

class _LibraryReviewScreenState extends ConsumerState<LibraryReviewScreen> {
  _Tab _tab = _Tab.routines;

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider).value ?? const <String, ExerciseInfo>{};
    final routines = ref.watch(routinesProvider).value ?? const [];
    final routineIds = <String>{
      for (final r in routines)
        for (final e in r.exercises) e.exerciseId,
    }.toList();
    final queue = [for (final i in LibraryMeta.items) if (i.inReview) i]..sort((a, b) => a.name.compareTo(b.name));
    // Fallbacks (customs with borrowed-demo candidates): the ones in my routines first, then by name.
    final fallbacks = [for (final id in LibraryMeta.customsWithCandidates) if (catalog[id] != null) id]
      ..sort((a, b) {
        final r = (routineIds.contains(a) ? 0 : 1).compareTo(routineIds.contains(b) ? 0 : 1);
        return r != 0 ? r : catalog[a]!.name.compareTo(catalog[b]!.name);
      });
    final ids = switch (_tab) { _Tab.routines => routineIds, _Tab.fallbacks => fallbacks, _Tab.queue => [for (final i in queue) i.id] };
    return Scaffold(
      appBar: AppBar(
        title: const Text('Library review'),
        actions: [
          IconButton(
            key: const ValueKey('library-review-export'),
            tooltip: 'Copy fixes (tool/library/overrides.json)',
            icon: const Icon(Icons.copy_all_rounded),
            onPressed: () async {
              final json = await LibraryFixes(ref.read(databaseProvider)).export();
              await Clipboard.setData(ClipboardData(text: json));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fixes copied: paste into tool/library/overrides.json')));
              }
            },
          ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: SegmentedButton<_Tab>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: _Tab.routines, label: Text('Routines (${routineIds.length})')),
              ButtonSegment(value: _Tab.fallbacks, label: Text('Fallbacks (${fallbacks.length})', key: const ValueKey('library-review-fallbacks'))),
              ButtonSegment(value: _Tab.queue, label: Text('Queue (${queue.length})')),
            ],
            selected: {_tab},
            onSelectionChanged: (s) => setState(() => _tab = s.first),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: ids.length,
            itemBuilder: (context, i) {
              final info = catalog[ids[i]];
              if (info == null) return const SizedBox.shrink();
              final item = info.isCustom ? null : LibraryMeta.of(info.id);
              final candidates = LibraryMeta.candidatesFor(info.id);
              final borrowed = LibraryMeta.borrowedFor(info.id);
              return ListTile(
                key: ValueKey('review-${info.id}'),
                leading: ExerciseThumb(exercise: info, size: 52),
                title: Text(info.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                  [
                    info.muscleSummary,
                    equipmentLabelOf(info),
                    if (item != null) item.load.label else 'Custom',
                    if (item == null && borrowed != null) 'Similar movement: ${borrowed.name}',
                    if (item == null && borrowed == null && candidates.isNotEmpty) '${candidates.length} demo candidates',
                    if (item != null && item.inReview) '⚠ ${item.review.first}',
                    if (item != null && item.rejectGif) 'GIF rejected',
                  ].join(' · '),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                ),
                onTap: item != null
                    ? () => _openFixes(info, item)
                    : candidates.isNotEmpty
                        ? () => _openBorrow(info, candidates)
                        : null,
              );
            },
          ),
        ),
      ]),
    );
  }

  Future<void> _openFixes(ExerciseInfo info, LibraryItem item) async {
    final db = ref.read(databaseProvider);
    final fixes = LibraryFixes(db);
    final current = (await fixes.load())[item.media] ?? const LibraryFix();
    if (!mounted) return;
    Future<void> apply(LibraryFix fix) async {
      await fixes.save(item, fix, now: ref.read(clockProvider)());
      ref.invalidate(mediaMatchProvider(item.id));
      ref.read(libraryRevisionProvider.notifier).bump();
      if (mounted) setState(() {});
    }

    await showAppSheet<void>(
      context: context,
      builder: (ctx) => AppSheet(
        title: item.name,
        subtitle: [
          'Dataset: ${item.sourceName} (${item.sourceEquipment})',
          if (item.aliases.isNotEmpty) 'Aliases: ${item.aliases.join(', ')}',
          'Muscles: ${item.targets.ranked.map((m) => '${m.key.label} ${m.value}').join(', ')}',
          'Load: ${item.load.label}',
          if (item.handAuthored) 'Hand-authored muscles win in the app',
          if (item.review.isNotEmpty) 'Review: ${item.review.join('; ')}',
        ].join('\n'),
        children: [
          Center(child: SizedBox(width: 220, child: ExerciseDemo(exerciseId: item.id, targets: info.targets, compact: true))),
          ListTile(
            leading: const Icon(Icons.edit_rounded),
            title: const Text('Rename'),
            onTap: () async {
              final name = await _askName(ctx, item.name);
              if (name != null && name.trim().isNotEmpty) await apply(current.copyWith(name: name.trim()));
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
          ),
          ListTile(
            leading: const Icon(Icons.accessibility_new_rounded),
            title: const Text('Primary muscle'),
            subtitle: Text(current.primary?.label ?? item.targets.ranked.firstOrNull?.key.label ?? '–'),
            onTap: () async {
              final m = await showAppSheet<Muscle>(
                context: ctx,
                builder: (c) => AppSheet(title: 'Primary muscle', children: [
                  for (final m in Muscle.values) ListTile(title: Text(m.label), onTap: () => Navigator.of(c).pop(m)),
                ]),
              );
              if (m != null) await apply(current.copyWith(primary: m, approve: true));
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
          ),
          ListTile(
            leading: Icon(item.rejectGif ? Icons.image_rounded : Icons.hide_image_rounded),
            title: Text(item.rejectGif ? 'Restore GIF' : 'Reject GIF (silhouette)'),
            onTap: () async {
              await apply(LibraryFix(name: current.name, primary: current.primary, rejectGif: !item.rejectGif, approve: current.approve));
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
          ),
          if (item.review.isNotEmpty)
            ListTile(
              leading: Icon(item.approved ? Icons.undo_rounded : Icons.check_circle_outline_rounded),
              title: Text(item.approved ? 'Back to the review queue' : 'Approve as is'),
              onTap: () async {
                await apply(LibraryFix(name: current.name, primary: current.primary, rejectGif: current.rejectGif, approve: !item.approved));
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
          if (!current.isEmpty)
            ListTile(
              leading: const Icon(Icons.restore_rounded),
              title: const Text('Clear my fixes'),
              onTap: () async {
                await apply(const LibraryFix());
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
        ],
      ),
    );
  }

  /// A fallback (custom) exercise: approve one similar library exercise as its demo, or keep the silhouette. Nothing is
  /// shown until approved; the choice goes into the fixes export (overrides.json → borrowed_demos).
  Future<void> _openBorrow(ExerciseInfo info, List<BorrowCandidate> candidates) async {
    final fixes = LibraryFixes(ref.read(databaseProvider));
    Future<void> choose(BuildContext ctx, String? media) async {
      await fixes.saveBorrowed(info.id, media);
      ref.read(libraryRevisionProvider.notifier).bump();
      if (mounted) setState(() {});
      if (ctx.mounted) Navigator.of(ctx).pop();
    }

    final current = LibraryMeta.borrowedFor(info.id)?.media;
    await showAppSheet<void>(
      context: context,
      builder: (ctx) => AppSheet(
        title: info.name,
        subtitle: 'Custom exercise. A borrowed demo only shows a similar movement\'s animation on its page, labeled '
            '"Similar movement"; its id, history, muscles and ranks never change.',
        children: [
          for (final c in candidates)
            if (LibraryMeta.byMedia(c.media) case final lib?)
              ListTile(
                key: ValueKey('borrow-${c.media}'),
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset(LibraryMeta.thumbAsset(lib), width: 56, height: 56, fit: BoxFit.cover),
                ),
                title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${(c.score * 100).round()}% · ${c.why}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                trailing: Icon(current == c.media ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                    color: current == c.media ? AppColors.accent : AppColors.textSecondary),
                onTap: () => choose(ctx, c.media),
              ),
          ListTile(
            key: const ValueKey('borrow-none'),
            leading: const Icon(Icons.accessibility_new_rounded),
            title: const Text('Keep the silhouette'),
            trailing: Icon(current == null ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                color: current == null ? AppColors.accent : AppColors.textSecondary),
            onTap: () => choose(ctx, null),
          ),
        ],
      ),
    );
  }

  Future<String?> _askName(BuildContext context, String name) {
    final c = TextEditingController(text: name);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename'),
        content: TextField(controller: c, autofocus: true, textCapitalization: TextCapitalization.words),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(c.text), child: const Text('Save')),
        ],
      ),
    ).whenComplete(c.dispose);
  }
}
