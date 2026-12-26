import 'package:flutter/material.dart';
import '../../../core/ui/ui.dart';

import '../../../core/domain/weight_step.dart';

enum KeypadField { kg, reps }

/// The cell the keypad is editing.
class KeypadTarget {
  const KeypadTarget(this.setId, this.field);
  final int setId;
  final KeypadField field;

  @override
  bool operator ==(Object other) => other is KeypadTarget && other.setId == setId && other.field == field;

  @override
  int get hashCode => Object.hash(setId, field);
}

/// The set table and the keypad are one tap region: a tap anywhere else closes the keypad.
const Object keypadTapGroup = 'workout-keypad-region';

/// Text being typed into a KG/REPS cell. Pure, so the keypad rules are unit-testable.
class KeypadBuffer {
  KeypadBuffer({required this.field, this.text = ''});

  final KeypadField field;
  String text;

  bool get isEmpty => text.isEmpty || text == '-';

  double? get value => isEmpty ? null : double.tryParse(text);

  void digit(String d) {
    if (field == KeypadField.reps && text.replaceAll('-', '').length >= 3) return;
    if (field == KeypadField.kg) {
      final dot = text.indexOf('.');
      if (dot >= 0 && text.length - dot > 2) return; // two decimals at most (1.25 plates)
    }
    text = text == '0' ? d : '$text$d';
  }

  void dot() {
    if (field == KeypadField.reps || text.contains('.')) return;
    text = isEmpty ? '${text == '-' ? '-' : ''}0.' : '$text.';
  }

  void backspace() {
    if (text.isNotEmpty) text = text.substring(0, text.length - 1);
  }

  /// ± on the keypad: reps by one; kg by [increment] (the exercise's step, the same number the button label shows),
  /// from what's typed or [fallback] (the cell's value). Float noise is cleaned (never 0.30000000000000004); never above
  /// the machine's [maxLoad], never below 0 unless [allowNegative] (assisted lifts).
  void step(int direction, {required double increment, required double fallback, double? maxLoad, bool allowNegative = false}) {
    final base = value ?? fallback;
    if (field != KeypadField.kg) return set((base + direction).clamp(0, 999).toDouble());
    set(stepWeight(base, direction, increment, cap: maxLoad, allowNegative: allowNegative || base < 0));
  }

  void set(double v) {
    text = field == KeypadField.kg ? formatPlain(cleanWeight(v)) : '${v.round()}';
  }

  void toggleSign() {
    if (field != KeypadField.kg) return;
    text = text.startsWith('-') ? text.substring(1) : '-$text';
  }

  /// Exact value for storage: kg as typed (no display rounding).
  static String formatPlain(double v) {
    if (v == v.roundToDouble()) return v.toStringAsFixed(0);
    return v.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
  }
}

/// Liftoff-style number pad for KG/REPS: digits, decimal point, backspace, ± equipment increment,
/// Copy (PREV or the set above), +/− sign for assisted lifts, NEXT (KG → REPS → next set) and hide.
class WorkoutKeypad extends StatelessWidget {
  const WorkoutKeypad({
    super.key,
    required this.field,
    required this.increment,
    this.unit = WeightUnit.kg,
    this.onStepLongPress,
    required this.signToggle,
    required this.onDigit,
    required this.onDot,
    required this.onBackspace,
    required this.onStep,
    required this.onCopy,
    required this.onSign,
    required this.onNext,
    required this.onHide,
  });

  final KeypadField field;
  final double increment;
  final WeightUnit unit;

  /// Long-press on − / +: opens the step picker.
  final VoidCallback? onStepLongPress;
  final bool signToggle;
  final ValueChanged<String> onDigit;
  final VoidCallback onDot;
  final VoidCallback onBackspace;
  final ValueChanged<int> onStep;
  final VoidCallback onCopy;
  final VoidCallback onSign;
  final VoidCallback onNext;
  final VoidCallback onHide;

  @override
  Widget build(BuildContext context) {
    // Large rounded keys on the raised surface; every press scales down and gives a light haptic.
    // [style]: normal (raised), pill (± increments), secondary (Copy, +/−), accent (Next, chalk). [changes]: the key is different for
    // KG and REPS, and cross-fades between the two.
    Widget key(String label, VoidCallback? onTap, {Key? k, bool accent = false, IconData? icon, bool dim = false, bool pill = false, bool changes = false, VoidCallback? onLong}) {
      final t = context.tokens;
      final fg = onTap == null ? t.textTertiary : (accent ? t.onAction : (dim ? t.textSecondary : t.text));
      final face = icon != null
          ? Icon(icon, color: fg)
          : Text(label, style: AppType.number.copyWith(fontWeight: FontWeight.w700, fontSize: label.length > 2 ? 18 : 28, color: fg));
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Pressable(
            key: k,
            onTap: onTap,
            onLongPress: onLong,
            haptic: onTap != null,
            semanticLabel: label.isEmpty ? null : label,
            child: AnimatedContainer(
              duration: motion(context, Motion.fast),
              height: 54,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: accent ? t.action : (dim ? t.track : t.raised),
                borderRadius: BorderRadius.circular(pill ? 27 : 16),
              ),
              child: changes ? Swap(id: (label, onTap == null), sized: false, alignment: Alignment.center, duration: Motion.fast, child: face) : face,
            ),
          ),
        ),
      );
    }

    Widget digit(String d) => key(d, () => onDigit(d), k: ValueKey('key-$d'));

    return TapRegion(
      groupId: keypadTapGroup,
      child: Container(
      key: const ValueKey('workout-keypad'),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 4),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: Column(children: [
                Row(children: [digit('1'), digit('2'), digit('3')]),
                Row(children: [digit('4'), digit('5'), digit('6')]),
                Row(children: [digit('7'), digit('8'), digit('9')]),
                Row(children: [
                  key('.', field == KeypadField.kg ? onDot : null, k: const ValueKey('key-dot'), changes: true),
                  digit('0'),
                  key('', onBackspace, icon: Icons.backspace_outlined, k: const ValueKey('key-backspace')),
                ]),
              ]),
            ),
            Expanded(
              flex: 2,
              child: Column(children: [
                Row(children: [
                  key(field == KeypadField.kg ? stepLabel(increment, -1, unit: unit) : '−1', () => onStep(-1),
                      k: const ValueKey('key-minus-inc'), pill: true, changes: true, onLong: field == KeypadField.kg ? onStepLongPress : null),
                  key(field == KeypadField.kg ? stepLabel(increment, 1, unit: unit) : '+1', () => onStep(1),
                      k: const ValueKey('key-plus-inc'), pill: true, changes: true, onLong: field == KeypadField.kg ? onStepLongPress : null),
                ]),
                Row(children: [
                  key('Copy', onCopy, k: const ValueKey('key-copy'), dim: true),
                  key('+/−', signToggle && field == KeypadField.kg ? onSign : null, k: const ValueKey('key-sign'), dim: true, changes: true),
                ]),
                Row(children: [key('Next', onNext, k: const ValueKey('key-next'), accent: true)]),
                Row(children: [key('', onHide, icon: Icons.keyboard_hide_rounded, k: const ValueKey('key-hide'))]),
              ]),
            ),
          ],
        ),
      ),
      ),
    );
  }
}
