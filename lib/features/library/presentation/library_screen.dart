import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../core/ui/ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../domain/exercise_filter.dart';
import '../domain/exercise_info.dart';
import 'exercise_thumb.dart';
import '../../../core/domain/muscles.dart';
import '../../workout/data/routine_repository.dart' show RoutineWithExercises;
import '../domain/v2/library_meta.dart';

/// Exercise catalogue: search, filter, favorites. In [pickMode] tapping an exercise returns its id; with [several] taps tick exercises off
/// and the button returns all their ids, in the order they were ticked.
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key, this.pickMode = false, this.several = false, this.embedded = false});

  final bool pickMode;
  final bool several;

  /// Shown inside Train's "Library" segment: no app bar of its own.
  final bool embedded;

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final _search = TextEditingController();
  ExerciseFilter _filter = const ExerciseFilter();

  /// Counts the lists that fade over one another. A filter that leaves the rows on screen as they are keeps the list it has.
  int _list = 0;

  /// Ticked so far ([LibraryScreen.several]).
  final _picked = <String>[];
  Object? _filteredBy;
  List<String> _firstRows = const [];
  bool _atTop = true;

  int _listFor(List<ExerciseInfo> results) {
    final by = (_filter.muscle, _filter.equipment, _filter.favoritesOnly, _filter.inRoutinesOnly);
    final first = [for (final e in results.take(10)) e.id];
    if (_filteredBy != null && by != _filteredBy && !(_atTop && listEquals(first, _firstRows))) {
      _list++;
      _atTop = true;
    }
    _filteredBy = by;
    _firstRows = first;
    return _list;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _pickMuscle() async {
    final picked = await showAppSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _OptionSheet(
        title: 'Muscle',
        options: [for (final m in Muscle.values) (m.key, m.label)],
        selected: _filter.muscle?.key,
      ),
    );
    if (picked == null) return;
    setState(() => _filter = _filter.copyWith(muscle: () => picked.isEmpty ? null : Muscle.fromKey(picked)));
  }

  Future<void> _pickEquipment(Iterable<ExerciseInfo> listed) async {
    final values = <String>{for (final e in listed) equipmentLabelOf(e)}.toList()..sort();
    final picked = await showAppSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _OptionSheet(
        title: 'Equipment',
        options: [for (final v in values) (v, v)],
        selected: _filter.equipment,
      ),
    );
    if (picked == null) return;
    setState(() => _filter = _filter.copyWith(equipment: () => picked.isEmpty ? null : picked));
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    return Scaffold(
      appBar: widget.embedded ? null : AppBar(title: Text(widget.several ? 'Add exercises' : widget.pickMode ? 'Add exercise' : 'Library'), actions: [if (widget.several) IconButton(tooltip: 'Custom exercise', onPressed: () => context.push(Routes.newExercise), icon: const Icon(Icons.edit_note_rounded))]),
      // Inside the Train tab: lifted clear of the floating tab bar (the scaffold only knows about the home indicator).
      floatingActionButton: Padding(
        padding: EdgeInsets.only(bottom: (MediaQuery.paddingOf(context).bottom - MediaQuery.viewPaddingOf(context).bottom).clamp(0.0, double.infinity)),
        child: widget.several ? null : FloatingActionButton.extended(
          heroTag: widget.pickMode ? 'pick-custom' : 'library-custom',
          onPressed: () => context.push(Routes.newExercise),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Custom'),
        ),
      ),
      bottomNavigationBar: !widget.several
          ? null
          : Reveal(
              child: _picked.isEmpty
                  ? null
                  : SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                        child: SButton(
                          key: const ValueKey('add-picked'),
                          label: _picked.length == 1 ? 'Add 1 exercise' : 'Add ${_picked.length} exercises',
                          onPressed: () => context.pop([..._picked]),
                        ),
                      ),
                    ),
            ),
      body: AsyncBody<Map<String, ExerciseInfo>>(
        value: catalog,
        builder: (all) {
          // The review queue stays out of the library (unless it is one of mine); customs always show.
          final listed = [for (final e in all.values) if (e.isCustom || (LibraryMeta.of(e.id)?.listed ?? true)) e];
          final routineIds = {for (final r in ref.watch(routinesProvider).value ?? const <RoutineWithExercises>[]) ...r.exercises.map((x) => x.exerciseId)};
          final results = _filter.apply(listed, aliases: ref.watch(exerciseAliasesProvider).value ?? const {}, routineIds: routineIds);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: TextField(
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search ${listed.length} exercises',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: Swap(
                      id: _search.text.isEmpty,
                      sized: false,
                      alignment: Alignment.center,
                      child: _search.text.isEmpty
                          ? const SizedBox.square(dimension: 48)
                          : IconButton(
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () {
                                _search.clear();
                                setState(() => _filter = _filter.copyWith(query: ''));
                              },
                            ),
                    ),
                  ),
                  onChanged: (v) => setState(() => _filter = _filter.copyWith(query: v.trim())),
                ),
              ),
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    SChip(
                      label: const Text('Favorites'),
                      avatar: const Icon(Icons.star_rounded, size: 18),
                      selected: _filter.favoritesOnly,
                      onSelected: (v) => setState(() => _filter = _filter.copyWith(favoritesOnly: v)),
                    ),
                    const SizedBox(width: 8),
                    SChip(
                      key: const ValueKey('filter-in-routines'),
                      label: const Text('In my routines'),
                      avatar: const Icon(Icons.event_repeat_rounded, size: 18),
                      selected: _filter.inRoutinesOnly,
                      onSelected: (v) => setState(() => _filter = _filter.copyWith(inRoutinesOnly: v)),
                    ),
                    const SizedBox(width: 8),
                    SChip(
                      label: RollingText(_filter.muscle == null ? 'Muscle' : _filter.muscle!.label),
                      selected: _filter.muscle != null,
                      onSelected: (_) => _pickMuscle(),
                    ),
                    const SizedBox(width: 8),
                    SChip(
                      label: RollingText(_filter.equipment ?? 'Equipment'),
                      selected: _filter.equipment != null,
                      onSelected: (_) => _pickEquipment(listed),
                    ),
                    Reveal(
                      axis: Axis.horizontal,
                      child: !_filter.isActive
                          ? null
                          : Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: SChip(
                                label: const Text('Clear'),
                                avatar: const Icon(Icons.filter_alt_off_rounded, size: 18),
                                onPressed: () {
                                  _search.clear();
                                  setState(() => _filter = const ExerciseFilter());
                                },
                              ),
                            ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: RollingText(
                    '${results.length} ${results.length == 1 ? 'exercise' : 'exercises'}',
                    style: TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              Expanded(
                // A new filter is a new list and fades over the old one, unless what is on screen stays the same; while typing the rows
                // simply follow the keys.
                child: NotificationListener<ScrollUpdateNotification>(
                  onNotification: (n) {
                    if (n.metrics.axis == Axis.vertical) _atTop = n.metrics.pixels <= n.metrics.minScrollExtent;
                    return false;
                  },
                  child: Swap(
                  id: (results.isEmpty, _listFor(results)),
                  fill: true,
                  child: results.isEmpty
                    ? const EmptyState(
                        icon: Icons.search_off_rounded,
                        title: 'No matches',
                        message: 'Try another search or clear the filters. You can also create a custom exercise.',
                      )
                    : ListView.builder(
                        padding: EdgeInsets.only(bottom: 16 + MediaQuery.paddingOf(context).bottom),
                        itemCount: results.length,
                        itemBuilder: (context, i) => FadeSlideIn(
                          index: i,
                          enabled: _list == 0,
                          child: ExerciseListTile(
                          heroTag: widget.pickMode ? null : 'ex-hero-${results[i].id}',
                          alsoKnownAs: _filter.matchedAlias(results[i], ref.watch(exerciseAliasesProvider).value ?? const {}),
                          exercise: results[i],
                          trailing: widget.several ? _Tick(order: _picked.indexOf(results[i].id)) : null,
                          onTap: () => widget.several
                              ? setState(() {
                                  if (!_picked.remove(results[i].id)) _picked.add(results[i].id);
                                })
                              : widget.pickMode
                              ? context.pop(results[i].id)
                              : context.push(Routes.exercise(results[i].id)),
                          onFavorite: widget.several
                              ? null
                              : () => ref.read(exerciseRepositoryProvider).setFavorite(results[i].id, !results[i].isFavorite),
                        )),
                      ),
                ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// One exercise row with thumbnail and favorite toggle.
class ExerciseListTile extends StatelessWidget {
  const ExerciseListTile({super.key, required this.exercise, required this.onTap, this.onFavorite, this.trailing, this.heroTag, this.alsoKnownAs});

  final ExerciseInfo exercise;
  final String? heroTag;

  /// Another name the search matched ("also known as").
  final String? alsoKnownAs;
  final VoidCallback onTap;
  final VoidCallback? onFavorite;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final e = exercise;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            heroTag == null ? ExerciseThumb(exercise: e, size: 56) : Hero(tag: heroTag!, child: ExerciseThumb(exercise: e, size: 56)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis),
                  if (alsoKnownAs != null) Text('also known as $alsoKnownAs', key: ValueKey('aka-${e.id}'), style: TextStyle(color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text(
                    [_cap(e.muscleSummary), equipmentLabelOf(e), if (e.isCustom) 'Custom'].join(' · '),
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            ?trailing,
            if (onFavorite != null)
              IconButton(
                iconSize: 26,
                tooltip: e.isFavorite ? 'Remove favorite' : 'Add favorite',
                onPressed: onFavorite,
                icon: Bump(
                  trigger: e.isFavorite,
                  scale: 1.35,
                  child: Icon(e.isFavorite ? Icons.star_rounded : Icons.star_border_rounded, color: e.isFavorite ? AppColors.warning : AppColors.textSecondary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Ticked, and as which one: they are added in this order.
class _Tick extends StatelessWidget {
  const _Tick({required this.order});
  final int order;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens, on = order >= 0;
    return Semantics(
      checked: on,
      child: AnimatedContainer(
        duration: motion(context, Motion.fast),
        width: 28,
        height: 28,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, color: on ? t.mint : null, border: Border.all(color: on ? t.mint : t.textTertiary, width: 1.5)),
        child: on ? Text('${order + 1}', textScaler: TextScaler.noScaling, style: AppType.label.copyWith(color: t.onMint, letterSpacing: 0)) : null,
      ),
    );
  }
}

class _OptionSheet extends StatelessWidget {
  const _OptionSheet({required this.title, required this.options, required this.selected});
  final String title;
  final List<(String, String)> options;
  final String? selected;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
              child: Row(children: [
                Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
                if (selected != null) TextButton(onPressed: () => Navigator.of(context).pop(''), child: const Text('Any')),
                IconButton(key: const ValueKey('sheet-close'), tooltip: 'Close', onPressed: () => Navigator.of(context).pop(), icon: Icon(Icons.close_rounded, color: AppColors.textSecondary)),
              ]),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final (value, label) in options)
                    ListTile(
                      minTileHeight: 52,
                      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
                      trailing: value == selected ? Icon(Icons.check_rounded, color: AppColors.primary) : null,
                      onTap: () => Navigator.of(context).pop(value),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
