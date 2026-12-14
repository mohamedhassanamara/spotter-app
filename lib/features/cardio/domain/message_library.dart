import 'dart:convert';
import 'dart:math' as math;

/// Bundled coaching text. No AI: messages come from `assets/cardio_messages.json`, keyed by
/// result category × session type × trend, each with at least three variants.
class CardioMessage {
  const CardioMessage({required this.category, required this.sessionType, required this.trend, required this.text});
  final String category;
  final String sessionType;
  final String trend;
  final String text;

  String get key => '$category|$sessionType|$trend';

  /// {placeholder} names in the text.
  Set<String> get placeholders => {for (final m in RegExp(r'\{(\w+)\}').allMatches(text)) m.group(1)!};
}

class PickedMessage {
  const PickedMessage(this.text, this.groupKey, this.index);
  final String text;
  final String groupKey;
  final int index;
}

class MessageLibrary {
  MessageLibrary(this.messages);

  final List<CardioMessage> messages;

  factory MessageLibrary.fromJson(String json) {
    final data = jsonDecode(json) as Map<String, Object?>;
    return MessageLibrary([
      for (final m in (data['messages']! as List<Object?>).cast<Map<String, Object?>>())
        CardioMessage(
          category: m['category']! as String,
          sessionType: (m['sessionType'] as String?) ?? 'any',
          trend: (m['trend'] as String?) ?? 'any',
          text: m['text']! as String,
        ),
    ]);
  }

  /// Groups from the most to the least specific: (type, trend) → (type, any) → (any, trend) → (any, any).
  List<List<CardioMessage>> _groups(String category, String type, String trend) {
    List<CardioMessage> g(String t, String tr) => [for (final m in messages) if (m.category == category && m.sessionType == t && m.trend == tr) m];
    return [g(type, trend), g(type, 'any'), g('any', trend), g('any', 'any')].where((x) => x.isNotEmpty).toList();
  }

  /// Picks a message for [category]. [vars] fill the {placeholders}; variants whose placeholders are not all
  /// supplied are skipped. [lastIndex] is the index picked last time for the same group: it is never
  /// picked twice in a row when the group has another variant.
  PickedMessage? pick(
    String category, {
    String type = 'any',
    String trend = 'any',
    Map<String, Object> vars = const {},
    Map<String, int> lastIndex = const {},
    math.Random? random,
  }) {
    final rng = random ?? math.Random();
    for (final group in _groups(category, type, trend)) {
      final usable = [for (var i = 0; i < group.length; i++) if (vars.keys.toSet().containsAll(group[i].placeholders)) i];
      if (usable.isEmpty) continue;
      final key = group.first.key;
      final last = lastIndex[key];
      var options = usable.where((i) => i != last).toList();
      if (options.isEmpty) options = usable;
      final i = options[rng.nextInt(options.length)];
      return PickedMessage(fill(group[i].text, vars), key, i);
    }
    return null;
  }

  static String fill(String text, Map<String, Object> vars) =>
      text.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) => '${vars[m.group(1)] ?? ''}').replaceAll(RegExp(r'\s+'), ' ').replaceAll(' .', '.').trim();
}
