import '../../../core/domain/units.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/ui.dart';
import '../../../app_providers.dart';
import '../../../core/domain/gym.dart';
import '../../../core/domain/load_types.dart';
import '../../../core/domain/plates.dart';
import '../../../core/widgets/common.dart';

/// Settings → My gym equipment: the weights that exist. Every suggestion, warm-up and drop set
/// snaps to these (plus any weight you've logged on an exercise).
class GymEquipmentCard extends ConsumerWidget {
  const GymEquipmentCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = ref.watch(gymEquipmentProvider).value ?? GymEquipment.defaults;
    final repo = ref.read(gymRepositoryProvider);
    final catalog = ref.watch(catalogProvider).value ?? const {};
    final value = TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w700);
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(children: [
        ListTile(
          key: const ValueKey('gym-dumbbells'),
          title: const Text('Dumbbells'),
          subtitle: Text(GymEquipment.describeDumbbells(g.dumbbells)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () async {
            final text = await promptText(context,
                title: 'Dumbbells (kg)', initial: _dumbbellText(g.dumbbells), hint: '2.5-50/2.5  or  2.5, 5, 7.5, 10');
            if (text == null) return;
            final parsed = GymEquipment.parseDumbbells(text);
            if (parsed == null) {
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Use "from-to/step" or a list of weights')));
              return;
            }
            await repo.save(g.copyWith(dumbbells: parsed));
          },
        ),
        ListTile(
          key: const ValueKey('gym-plate'),
          title: const Text('Smallest plate'),
          subtitle: Text('One-sided plate machines (T-bar, pendulum) move in ${formatKg(g.smallestPlate)} $unitLabel steps; '
              'two-sided machines and barbells in ${formatKg(g.barbellStep)} $unitLabel (a pair)'),
          trailing: RollingText('${formatKg(g.smallestPlate)} $unitLabel', align: TextAlign.end, style: value),
          onTap: () async {
            final v = await promptWeight(context, title: 'Smallest plate', initial: g.smallestPlate);
            if (v != null && v > 0 && v <= 25) await repo.save(g.copyWith(smallestPlate: v));
          },
        ),
        ListTile(
          key: const ValueKey('gym-plates'),
          title: const Text('Plates I have'),
          subtitle: Text(_platesText(g.plates)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () async {
            final inv = await editPlates(context, g.plates);
            if (inv != null) await repo.save(g.copyWith(plates: inv));
          },
        ),
        ListTile(
          key: const ValueKey('gym-smith'),
          title: const Text('Smith machine bar'),
          subtitle: const Text('Counted only when you log it as part of the weight (Weight steps → bar counts)'),
          trailing: RollingText('${formatKg(g.smithBar)} $unitLabel', align: TextAlign.end, style: value),
          onTap: () async {
            final v = await promptWeight(context, title: 'Smith machine bar', initial: g.smithBar);
            if (v != null && v >= 0 && v <= 40) await repo.save(g.copyWith(smithBar: v));
          },
        ),
        ListTile(
          key: const ValueKey('gym-stack'),
          title: const Text('Machines and cables'),
          subtitle: Text('Default stack: first plate, step and add-on weights${g.stack.addOns.isEmpty ? '' : ' (+${g.stack.addOns.map(formatKg).join(', ')})'}. Override per exercise from its menu.'),
          trailing: RollingText('${formatKg(g.stack.start)} + ${formatKg(g.stack.step)} $unitLabel', align: TextAlign.end, style: value),
          onTap: () async {
            final spec = await editStack(context, title: 'Default machine / cable stack', initial: g.stack);
            if (spec != null) await repo.save(g.copyWith(stack: spec));
          },
        ),
        SmoothColumn(children: [for (final id in {...g.typeOverrides.keys, ...g.perExercise.keys})
          ListTile(
            key: ValueKey('gym-override-$id'),
            dense: true,
            leading: const Icon(Icons.tune_rounded, size: 20),
            title: Text(catalog[id]?.name ?? id),
            subtitle: Text(_overrideText(g, id)),
            trailing: IconButton(
              tooltip: 'Back to the default for this exercise',
              icon: const Icon(Icons.close_rounded),
              onPressed: () async {
                await repo.setStack(id, null);
                await repo.setLoadType(id, null);
              },
            ),
          )]),
      ]),
    );
  }

  static String _overrideText(GymEquipment g, String id) {
    final type = g.typeOverrides[id];
    final stack = g.perExercise[id];
    return [
      if (type != null) '${type.label}${g.stepFor(id, type) == null ? '' : ', ${formatKg(g.stepFor(id, type)!)} $unitLabel steps'}',
      if (stack != null && (type == null || type == LoadType.stack)) 'Stack ${formatKg(stack.start)} $unitLabel, then +${formatKg(stack.step)} $unitLabel',
    ].join(' · ');
  }

  static String _platesText(PlateInventory inv) {
    final have = inv.plates;
    if (have.isEmpty) return 'none';
    return '${have.map((p) => '${formatKg(p)}×${inv.countOf(p)}').join(', ')} · smallest ${formatKg(inv.smallest)} $unitLabel';
  }

  static String _dumbbellText(List<double> d) {
    if (d.length > 2) {
      final step = d[1] - d[0];
      final even = [for (var i = 1; i < d.length; i++) (d[i] - d[i - 1] - step).abs() < 0.01].every((x) => x);
      if (even) return '${formatKg(d.first)}-${formatKg(d.last)}/${formatKg(step)}';
    }
    return d.map(formatKg).join(', ');
  }
}

/// What the logger's "Weight steps…" returns: how the exercise is loaded and, for a stack, its numbers.
class LoadChoice {
  const LoadChoice({required this.type, this.stack, this.reset = false, this.maxLoad, this.plate});
  final LoadType type;
  final StackSpec? stack;

  /// Plate-loaded setup: the sled / bar weight and whether it is part of the logged number (null = the defaults).
  final PlateSpec? plate;

  /// The exercise's heaviest load; null = unlimited.
  final double? maxLoad;

  /// Go back to the classification and the gym's default stack.
  final bool reset;
}

/// Weight steps for one exercise: stack / plate-loaded one side / plate-loaded both sides, and the stack's
/// first plate and step.
Future<LoadChoice?> editLoad(
  BuildContext context, {
  required String title,
  required LoadType current,
  required StackSpec stack,
  required double plate,
  double? maxLoad,
  PlateSpec? plateSpec,
}) =>
    showAppDialog<LoadChoice>(
      context: context,
      builder: (_) => _LoadDialog(title: title, current: current, stack: stack, plate: plate, maxLoad: maxLoad, plateSpec: plateSpec),
    );

class _LoadDialog extends StatefulWidget {
  const _LoadDialog({required this.title, required this.current, required this.stack, required this.plate, this.maxLoad, this.plateSpec});
  final double? maxLoad;
  final PlateSpec? plateSpec;
  final String title;
  final LoadType current;
  final StackSpec stack;
  final double plate;

  @override
  State<_LoadDialog> createState() => _LoadDialogState();
}

class _LoadDialogState extends State<_LoadDialog> {
  late LoadType _type = LoadType.pickable.contains(widget.current) ? widget.current : LoadType.stack;
  late final _start = TextEditingController(text: formatKg(widget.stack.start));
  late final _step = TextEditingController(text: formatKg(widget.stack.step));
  late final _max = TextEditingController(text: widget.maxLoad == null ? '' : formatKg(widget.maxLoad!));
  late final _addOns = TextEditingController(text: widget.stack.addOns.map(formatKg).join(', '));
  late final _base = TextEditingController(text: widget.plateSpec == null || widget.plateSpec!.base == 0 ? '' : formatKg(widget.plateSpec!.base));
  late bool _baseCounts = widget.plateSpec?.baseIncluded ?? false;

  @override
  void dispose() {
    _start.dispose();
    _step.dispose();
    _max.dispose();
    _addOns.dispose();
    _base.dispose();
    super.dispose();
  }

  void _save() {
    StackSpec? spec;
    if (_type == LoadType.stack) {
      final a = double.tryParse(_start.text.replaceAll(',', '.')), b = double.tryParse(_step.text.replaceAll(',', '.'));
      if (a == null || b == null || a < 0 || b <= 0) return;
      final addOns = parseAddOns(_addOns.text);
      if (addOns == null) return;
      spec = StackSpec(start: Units.stored(a), step: Units.stored(b), addOns: addOns);
    }
    PlateSpec? plate;
    if (_type == LoadType.plateOneSide || _type == LoadType.plateBothSides) {
      final base = _base.text.trim().isEmpty ? 0.0 : double.tryParse(_base.text.replaceAll(',', '.'));
      if (base == null || base < 0) return;
      plate = PlateSpec(twoSided: _type == LoadType.plateBothSides, base: Units.stored(base), baseIncluded: _baseCounts);
    }
    final maxText = _max.text.replaceAll(',', '.').trim();
    final maxLoad = maxText.isEmpty ? null : double.tryParse(maxText);
    if (maxText.isNotEmpty && (maxLoad == null || maxLoad <= 0)) return;
    Navigator.of(context).pop(LoadChoice(type: _type, stack: spec, maxLoad: maxLoad == null ? null : Units.stored(maxLoad), plate: plate));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            RadioGroup<LoadType>(
              groupValue: _type,
              onChanged: (v) => setState(() => _type = v ?? _type),
              child: Column(children: [
                for (final t in LoadType.pickable)
                  RadioListTile<LoadType>(
                    key: ValueKey('load-${t.name}'),
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: t,
                    title: Text(t.label),
                    subtitle: Text(switch (t) {
                      LoadType.plateOneSide => 'One loading horn: ${formatKg(widget.plate)} $unitLabel steps (one plate)',
                      LoadType.plateBothSides => 'Plates on both sides: ${formatKg(widget.plate * 2)} $unitLabel steps (a pair)',
                      _ => 'Pin machine or cable: you set the first plate and the step',
                    }),
                  ),
              ]),
            ),
            Reveal(child: _type != LoadType.stack ? null : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(
                key: const ValueKey('stack-start'),
                controller: _start,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: 'First plate ($unitLabel)'),
              ),
              TextField(
                key: const ValueKey('stack-step'),
                controller: _step,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: 'Step ($unitLabel)'),
              ),
              TextField(
                key: const ValueKey('stack-addons'),
                controller: _addOns,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: 'Add-on weights ($unitLabel, optional)', helperText: 'A small plate on top of the stack, e.g. 1.25, 2.5'),
              ),
            ])),
            Reveal(child: _type != LoadType.plateOneSide && _type != LoadType.plateBothSides ? null : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(
                key: const ValueKey('plate-base'),
                controller: _base,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: 'Sled / base weight ($unitLabel, optional)'),
              ),
              SwitchListTile(
                key: const ValueKey('plate-base-counts'),
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text('The base weight is part of the number I log'),
                subtitle: const Text('Off = plates only (the "How to log" convention)'),
                value: _baseCounts,
                onChanged: (v) => setState(() => _baseCounts = v),
              ),
            ])),
            TextField(
              key: const ValueKey('max-load'),
              controller: _max,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: 'Max load ($unitLabel, optional)', helperText: 'Empty = unlimited. Suggestions never go above it.'),
            ),
          ]),
        ),
        actions: [
          TextButton(
            key: const ValueKey('load-reset'),
            onPressed: () => Navigator.of(context).pop(LoadChoice(type: widget.current, reset: true)),
            child: const Text('Use default'),
          ),
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          FilledButton(key: const ValueKey('stack-save'), onPressed: _save, child: const Text('Save')),
        ],
      );
}

/// Two numbers: the stack's first plate and its step (the gym-wide default stack in Settings).
Future<StackSpec?> editStack(BuildContext context, {required String title, required StackSpec initial}) async {
  final start = TextEditingController(text: formatKg(initial.start));
  final step = TextEditingController(text: formatKg(initial.step));
  final addOns = TextEditingController(text: initial.addOns.map(formatKg).join(', '));
  final ok = await showAppDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(
          controller: start,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: 'First plate ($unitLabel)'),
        ),
        TextField(
          controller: step,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: 'Step ($unitLabel)'),
        ),
        TextField(
          key: const ValueKey('stack-addons-default'),
          controller: addOns,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: 'Add-on weights ($unitLabel, optional)', helperText: 'e.g. 1.25, 2.5'),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Save')),
      ],
    ),
  );
  final a = double.tryParse(start.text.replaceAll(',', '.')), b = double.tryParse(step.text.replaceAll(',', '.'));
  final extra = parseAddOns(addOns.text);
  if (ok != true || a == null || b == null || a < 0 || b <= 0 || extra == null) return null;
  return StackSpec(start: Units.stored(a), step: Units.stored(b), addOns: extra);
}

/// "1.25, 2.5" → [1.25, 2.5]; empty → []; anything else → null.
List<double>? parseAddOns(String text) {
  final parts = text.split(RegExp(r'[,\s]+')).where((p) => p.isNotEmpty);
  final out = <double>[];
  for (final p in parts) {
    final v = double.tryParse(p.replaceAll(',', '.'));
    if (v == null || v <= 0 || v > (Units.lb ? 25 : 10)) return null;
    out.add(Units.stored(v));
  }
  return out.toSet().toList()..sort();
}

/// How many of each plate the gym has (20, 15, 10, 5, 2.5, 1.25 kg by default); a count of 0 means that plate doesn't exist.
Future<PlateInventory?> editPlates(BuildContext context, PlateInventory current) => showAppDialog<PlateInventory>(
      context: context,
      builder: (_) => _PlatesDialog(current: current),
    );

class _PlatesDialog extends StatefulWidget {
  const _PlatesDialog({required this.current});
  final PlateInventory current;

  @override
  State<_PlatesDialog> createState() => _PlatesDialogState();
}

class _PlatesDialogState extends State<_PlatesDialog> {
  late final Map<double, int> _counts = {
    for (final p in [20.0, 15.0, 10.0, 5.0, 2.5, 1.25]) p: widget.current.countOf(p),
    for (final e in widget.current.counts.entries) e.key: e.value,
  };

  @override
  Widget build(BuildContext context) {
    final plates = _counts.keys.toList()..sort((a, b) => b.compareTo(a));
    return AlertDialog(
      title: const Text('Plates I have'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('How many of each plate the gym has in total. Two-sided machines and barbells use half of them on each side.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          for (final p in plates)
            Row(children: [
              Expanded(child: Text('${formatKg(p)} $unitLabel')),
              IconButton(
                key: ValueKey('plate-minus-${formatKg(p)}'),
                icon: const Icon(Icons.remove_circle_outline_rounded),
                onPressed: (_counts[p] ?? 0) > 0 ? () => setState(() => _counts[p] = _counts[p]! - 1) : null,
              ),
              SizedBox(width: 28, child: RollingText('${_counts[p]}', align: TextAlign.center, textKey: ValueKey('plate-count-${formatKg(p)}'))),
              IconButton(
                key: ValueKey('plate-plus-${formatKg(p)}'),
                icon: const Icon(Icons.add_circle_outline_rounded),
                onPressed: () => setState(() => _counts[p] = _counts[p]! + 1),
              ),
            ]),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(
          key: const ValueKey('plates-save'),
          onPressed: () {
            if (_counts.values.every((c) => c <= 0)) return;
            Navigator.of(context).pop(PlateInventory(Map.of(_counts)));
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
