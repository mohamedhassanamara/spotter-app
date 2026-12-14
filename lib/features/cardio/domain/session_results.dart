/// How the user rated a finished session (plain feedback, it changes nothing else).
enum SessionRating {
  easy('Easy'),
  justRight('Just right'),
  hard('Hard'),
  couldntFinish('Couldn\'t finish');

  const SessionRating(this.label);
  final String label;

  /// The face on the rating buttons and in session details.
  String get emoji => switch (this) {
        SessionRating.easy => '😌',
        SessionRating.justRight => '🙂',
        SessionRating.hard => '😮‍💨',
        SessionRating.couldntFinish => '😵',
      };

  static SessionRating? fromName(String? n) {
    for (final r in values) {
      if (r.name == n) return r;
    }
    return null;
  }
}
