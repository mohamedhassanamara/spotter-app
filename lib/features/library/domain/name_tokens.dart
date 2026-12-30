/// Exercise names as comparable words: plurals, "pull-up" spellings and stop-words out of the way.
abstract final class NameTokens {
  static const _phrases = {
    'pull-up': 'pull up',
    'pullup': 'pull up',
    'pullups': 'pull up',
    'chin-up': 'chin up',
    'chinup': 'chin up',
    'push-up': 'push up',
    'pushup': 'push up',
    'pushups': 'push up',
    'sit-up': 'sit up',
    'situp': 'sit up',
    'e-z': 'ez',
    'dumbell': 'dumbbell',
    'skullcrusher': 'skull crusher',
    'pushdown': 'pushdown',
    'hamstring curl': 'leg curl',
    'butterfly': 'machine seated fly',
    'pec deck': 'machine seated fly',
    'leverage': 'machine',
    'lever': 'machine',
    'military press': 'shoulder press',
    'overhead press': 'shoulder press',
    'hip thrust': 'hip thrust',
    'romanian deadlift': 'romanian deadlift',
    'stiff-legged': 'stiff leg',
    'stiff legged': 'stiff leg',
  };

  // Longest first, so "pullups" isn't half-replaced by "pullup".
  static final _phrasesLongestFirst = _phrases.entries.toList()..sort((a, b) => b.key.length.compareTo(a.key.length));

  static const _singular = {
    'ups': 'up',
    'flyes': 'fly',
    'flys': 'fly',
    'flies': 'fly',
    'raises': 'raise',
    'curls': 'curl',
    'extensions': 'extension',
    'rows': 'row',
    'presses': 'press',
    'squats': 'squat',
    'lunges': 'lunge',
    'deadlifts': 'deadlift',
    'crunches': 'crunch',
    'dips': 'dip',
    'shrugs': 'shrug',
    'kickbacks': 'kickback',
    'pulldowns': 'pulldown',
    'pushdowns': 'pushdown',
    'calves': 'calf',
    'dumbbells': 'dumbbell',
    'kettlebells': 'kettlebell',
  };

  static const _stop = {'the', 'a', 'an', 'with', 'on', 'of', 'to', 'and', 'version', 'medium', 'grip', 'v', 'exercise', 'iso'};

  static List<String> of(String name) {
    var s = name.toLowerCase();
    for (final e in _phrasesLongestFirst) {
      s = s.replaceAll(e.key, e.value);
    }
    s = s.replaceAll(RegExp(r'[^a-z0-9 ]'), ' ');
    final out = <String>[];
    for (var t in s.split(RegExp(r'\s+'))) {
      if (t.isEmpty || _stop.contains(t)) continue;
      t = _singular[t] ?? t;
      if (t.length > 4 && t.endsWith('s') && !t.endsWith('ss')) t = t.substring(0, t.length - 1);
      out.add(t);
    }
    return out;
  }
}
