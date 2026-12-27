import 'dart:convert';
import 'dart:math' as math;

import 'companion.dart';

/// A line chosen for an event: the text with its placeholders filled, and its id (event.tone.index) so it is never said
/// twice in one workout.
class CompanionLine {
  const CompanionLine({required this.id, required this.text, required this.event, required this.tone});
  final String id, text;
  final CompanionEvent event;
  final CompanionTone tone;

  @override
  String toString() => text;
}

/// assets/companion/messages.json: `{event: {tone: [variants]}}`. Variants carry `{placeholders}` filled from real data.
class MessageLibrary {
  MessageLibrary(this._lines);

  factory MessageLibrary.parse(String json) {
    final raw = jsonDecode(json) as Map<String, dynamic>;
    final out = <CompanionEvent, Map<CompanionTone, List<String>>>{};
    for (final e in CompanionEvent.values) {
      final byTone = raw[e.name];
      if (byTone is! Map<String, dynamic>) continue;
      out[e] = {
        for (final t in CompanionTone.values)
          if (byTone[t.name] is List) t: [for (final v in byTone[t.name] as List<dynamic>) v as String],
      };
    }
    return MessageLibrary(out);
  }

  final Map<CompanionEvent, Map<CompanionTone, List<String>>> _lines;

  static final _placeholder = RegExp(r'\{(\w+)\}');

  List<String> variants(CompanionEvent e, CompanionTone t) => _lines[e]?[t] ?? const [];

  /// Every (event, tone) with lines.
  Iterable<(CompanionEvent, CompanionTone)> get keys sync* {
    for (final e in _lines.entries) {
      for (final t in e.value.keys) {
        yield (e.key, t);
      }
    }
  }

  /// Placeholder names used by [text].
  static Set<String> placeholdersOf(String text) => {for (final m in _placeholder.allMatches(text)) m.group(1)!};

  /// A variant for [e] in [tone] whose placeholders all have [values] and whose id isn't in [used]; null when none is left
  /// (Spotter stays quiet rather than repeat itself). [random] picks among the candidates.
  CompanionLine? pick(
    CompanionEvent e,
    CompanionTone tone, {
    Map<String, String> values = const {},
    Set<String> used = const {},
    math.Random? random,
  }) {
    final list = variants(e, tone);
    final candidates = <int>[
      for (var i = 0; i < list.length; i++)
        if (!used.contains(_id(e, tone, i)) && placeholdersOf(list[i]).every((p) => (values[p] ?? '').isNotEmpty)) i,
    ];
    if (candidates.isEmpty) return null;
    final i = candidates[(random ?? math.Random()).nextInt(candidates.length)];
    return CompanionLine(id: _id(e, tone, i), text: fill(list[i], values), event: e, tone: tone);
  }

  static String _id(CompanionEvent e, CompanionTone t, int i) => '${e.name}.${t.name}.$i';

  static String fill(String text, Map<String, String> values) => text
      .replaceAllMapped(_counted, (m) => values[m.group(1)!] == '1' ? '1 ${m.group(2)}' : m.group(0)!)
      .replaceAllMapped(_placeholder, (m) => values[m.group(1)!] ?? m.group(0)!);

  /// "{reps} reps" is "1 rep" when it is one.
  static final _counted = RegExp(r'\{(\w+)\} (rep|set|day|PR|minute|lift)s\b');
}
