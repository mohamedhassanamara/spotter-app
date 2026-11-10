import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../health_import/data/health_import_service.dart';
import '../data/cardio_health_source.dart';
import '../data/cardio_history_providers.dart';
import '../data/cardio_providers.dart';
import '../data/cardio_send.dart';
import '../data/cardio_session_repository.dart';
import '../domain/session_text.dart';
import '../domain/workout_match.dart';

/// "I finished, find my workout": looks in Apple Health for the workout recorded in the Workout app and links it to the session.
class CardioFindScreen extends ConsumerStatefulWidget {
  const CardioFindScreen({super.key, required this.id});
  final int id;

  @override
  ConsumerState<CardioFindScreen> createState() => _CardioFindScreenState();
}

class _CardioFindScreenState extends ConsumerState<CardioFindScreen> {
  CardioRecord? _rec;
  List<HealthWorkout>? _matches;
  List<HealthWorkout>? _all;
  var _picking = false;
  var _busy = false;
  var _searching = true;

  @override
  void initState() {
    super.initState();
    _search();
  }

  Future<void> _search() async {
    setState(() => _searching = true);
    final repo = ref.read(cardioSessionRepositoryProvider);
    final rec = await repo.byId(widget.id);
    if (rec == null || !mounted) return;
    final now = ref.read(clockProvider)();
    final started = await ref.read(cardioSendActionsProvider).startedNow(widget.id);
    final day = DateTime(rec.row.startedAt.year, rec.row.startedAt.month, rec.row.startedAt.day);
    final from = started ?? day;
    final to = started == null ? day.add(const Duration(days: 1)) : now.add(const Duration(minutes: 1));
    final all = await ref.read(cardioHealthSourceProvider).allWorkouts(now.subtract(const Duration(days: 14)), now.add(const Duration(hours: 1)));
    final linked = (await ref.read(healthImportProvider).links()).uuids.toSet();
    final matches = matchHealthWorkouts(candidates: all, linked: linked, modality: rec.modality, windowStart: from, windowEnd: to, plannedSeconds: rec.planned.seconds);
    if (!mounted) return;
    setState(() {
      _rec = rec;
      _matches = matches;
      _all = [for (final w in all) if (!linked.contains(w.id) && !w.isStrength) w]..sort((a, b) => b.start.compareTo(a.start));
      _searching = false;
    });
  }

  Future<void> _link(HealthWorkout w) async {
    setState(() => _busy = true);
    final id = await ref.read(healthImportProvider).linkToRecord(widget.id, w);
    if (!mounted) return;
    setState(() => _busy = false);
    if (id != null) {
      context.pushReplacement(Routes.cardioResult(id));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('That workout is linked already.')));
      _search();
    }
  }

  static String _line(HealthWorkout w) {
    final min = w.end.difference(w.start).inMinutes;
    return '${w.label} · $min min${w.avgHr == null ? '' : ' · avg ${w.avgHr!.round()} bpm'}';
  }

  @override
  Widget build(BuildContext context) {
    final rec = _rec;
    final matches = _matches ?? const <HealthWorkout>[];
    return Scaffold(
      appBar: AppBar(title: const Text('Find my workout'), leading: IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: () => context.pop())),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          if (rec != null) Text(sessionTitle(rec.planned), style: AppType.titleL),
          const SizedBox(height: 12),
          if (_searching)
            const Center(key: ValueKey('find-searching'), child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
          else if (_picking)
            ..._pickList()
          else if (matches.length == 1) ...[
            const Text('Found it:', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            AppCard(key: const ValueKey('find-one'), child: Text(_line(matches.first), style: AppType.title)),
            const SizedBox(height: 12),
            SButton(key: const ValueKey('find-link'), label: 'Link and see results', expand: true, busy: _busy, onPressed: _busy ? null : () => _link(matches.first)),
            _more(),
          ] else if (matches.length > 1) ...[
            const Text('Which one is it?', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            for (final w in matches) _tile(w, const ValueKey('find-many')),
            _more(),
          ] else ...[
            const Text('No matching workout in Health yet.', key: ValueKey('find-none'), style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text('Make sure the workout was ended on your Watch. Syncing to the iPhone can take a minute.', style: TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 12),
            SButton(key: const ValueKey('find-retry'), label: 'Retry', expand: true, onPressed: _search),
            _more(),
          ],
        ]),
      ),
    );
  }

  Widget _more() => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: SButton(key: const ValueKey('find-pick'), label: 'Pick from my Health workouts', variant: SButtonVariant.text, expand: true, compact: true, onPressed: () => setState(() => _picking = true)),
      );

  Widget _tile(HealthWorkout w, Key key) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: AppCard(
          key: ValueKey('${key is ValueKey ? key.value : ''}-${w.id}'),
          child: ListTile(contentPadding: EdgeInsets.zero, title: Text(_line(w)), subtitle: Text('${w.start.day}/${w.start.month} ${TimeOfDay.fromDateTime(w.start).format(context)}'), trailing: const Icon(Icons.chevron_right_rounded), onTap: _busy ? null : () => _link(w)),
        ),
      );

  List<Widget> _pickList() {
    final all = _all ?? const <HealthWorkout>[];
    return [
      const Text('Your Health workouts (last 14 days, not linked yet)', style: TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      if (all.isEmpty) const Text('Nothing to pick from.', key: ValueKey('find-pick-empty')),
      for (final w in all) _tile(w, const ValueKey('find-pick-item')),
    ];
  }
}
