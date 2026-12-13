import 'package:flutter/material.dart';

import '../../../core/ui/ui.dart';
import '../rig/mascot_pose.dart';
import '../rig/mascot_view.dart';

/// Debug: the mascot concepts, every state of each, a live stage with state buttons and speed / size controls.
class MascotLabScreen extends StatefulWidget {
  const MascotLabScreen({super.key, this.initialConcept = MascotConcept.blob});
  final MascotConcept initialConcept;

  @override
  State<MascotLabScreen> createState() => _MascotLabScreenState();
}

class _MascotLabScreenState extends State<MascotLabScreen> {
  late MascotConcept _concept = widget.initialConcept;
  MascotState _state = MascotState.idle;
  double _size = 160;
  double _speed = 1;
  bool _talking = false;

  static final _rank = tierColors[3]; // Gold

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      appBar: AppBar(title: const Text('Mascot lab')),
      body: ListView(
        key: const ValueKey('mascot-lab'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 48),
        children: [
          Wrap(spacing: 8, children: [
            for (final c in MascotConcept.values)
              SChip(
                key: ValueKey('concept-${c.name}'),
                label: Text(c.label),
                selected: c == _concept,
                onSelected: (_) => setState(() => _concept = c),
              ),
          ]),
          const SizedBox(height: 6),
          Text(_concept.blurb, style: t.bodyS.copyWith(color: t.textSecondary)),
          const SizedBox(height: 12),

          // Live stage.
          SCard(
            key: const ValueKey('mascot-stage'),
            child: Column(children: [
              SizedBox(
                height: 210,
                child: Center(
                  child: MascotView(concept: _concept, state: _state, size: _size, speed: _speed, rankColor: _rank, talking: _talking),
                ),
              ),
              Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
                for (final s in MascotState.values)
                  SChip(
                    key: ValueKey('state-${s.name}'),
                    label: Text(s.label),
                    selected: s == _state,
                    onSelected: (_) => setState(() => _state = s),
                  ),
              ]),
              const SizedBox(height: 4),
              SwitchListTile(
                key: const ValueKey('lab-talk'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text('Talking', style: t.bodyS),
                value: _talking,
                onChanged: (v) => setState(() => _talking = v),
              ),
              _slider('Size ${_size.round()} pt', _size, 32, 200, (v) => setState(() => _size = v)),
              _slider('Speed ${_speed.toStringAsFixed(2)}×', _speed, 0.25, 2, (v) => setState(() => _speed = v)),
            ]),
          ),
          const SizedBox(height: 16),

          Text('EVERY STATE', style: t.label),
          const SizedBox(height: 8),
          GridView.count(
            key: ValueKey('mascot-grid-${_concept.name}'),
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 0.86,
            children: [
              for (final s in MascotState.values)
                DecoratedBox(
                  key: ValueKey('mascot-state-${s.name}'),
                  decoration: BoxDecoration(color: t.card, borderRadius: BorderRadius.circular(t.chipRadius)),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    MascotView(concept: _concept, state: s, size: 84, animate: false, rankColor: _rank),
                    const SizedBox(height: 4),
                    Text(s.label, style: t.caption.copyWith(color: t.textSecondary)),
                  ]),
                ),
            ],
          ),
          const SizedBox(height: 16),

          Text('AT 32 PT (THE WORKOUT BUBBLE)', style: t.label),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in MascotState.values)
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: t.raised, shape: BoxShape.circle, border: Border.all(color: t.hairline)),
                child: MascotView(concept: _concept, state: s, size: 32, animate: false, rankColor: _rank),
              ),
          ]),
          const SizedBox(height: 16),

          Text('SIDE BY SIDE', style: t.label),
          const SizedBox(height: 8),
          for (final s in const [MascotState.idle, MascotState.hyped, MascotState.concerned])
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                SizedBox(width: 92, child: Text(s.label, style: t.bodyS, maxLines: 1)),
                for (final c in MascotConcept.values)
                  Expanded(child: MascotView(concept: c, state: s, size: 80, animate: false, rankColor: _rank)),
              ]),
            ),
        ],
      ),
    );
  }

  Widget _slider(String label, double value, double min, double max, ValueChanged<double> onChanged) => Row(children: [
        SizedBox(width: 96, child: Text(label, style: context.tokens.caption)),
        Expanded(child: Slider(value: value, min: min, max: max, onChanged: onChanged)),
      ]);
}
