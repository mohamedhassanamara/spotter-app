/// The coach's working notes in everyday words. The notes themselves (and the numbers in them) stay as the engine wrote them.
String plainWords(String line) {
  var s = line;
  s = s.replaceAllMapped(RegExp(r'@ RPE (\d+(?:\.\d+)?)'), (m) => 'at effort ${m[1]}');
  s = s.replaceAllMapped(RegExp(r'(\d) → (\d)'), (m) => '${m[1]} to ${m[2]}');
  for (final (from, to) in _words) {
    s = s.replaceAll(from, to);
  }
  return s;
}

final _words = <(Pattern, String)>[
  (RegExp(r'\be1RM\b'), 'best guess for one rep'),
  (' → ', ', so '),
  ('→ ', 'so '),
  ('calibration session', 'a first session to find your weight'),
  ('Progression frozen', 'Weight on hold'),
];
