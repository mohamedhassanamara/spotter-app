import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/library/domain/name_tokens.dart';
import 'package:spotter/features/tutorials/domain/youtube.dart';

void main() {
  group('YouTube links', () {
    test('all common link shapes, with timestamps', () {
      expect(parseYouTubeLink('https://www.youtube.com/watch?v=dQw4w9WgXcQ'), const YouTubeRef('dQw4w9WgXcQ'));
      expect(parseYouTubeLink('https://youtu.be/dQw4w9WgXcQ?t=90'), const YouTubeRef('dQw4w9WgXcQ', startSeconds: 90));
      expect(parseYouTubeLink('youtube.com/watch?v=dQw4w9WgXcQ&t=1m30s'), const YouTubeRef('dQw4w9WgXcQ', startSeconds: 90));
      expect(parseYouTubeLink('https://m.youtube.com/shorts/dQw4w9WgXcQ'), const YouTubeRef('dQw4w9WgXcQ'));
      expect(parseYouTubeLink('https://www.youtube.com/embed/dQw4w9WgXcQ?start=12'), const YouTubeRef('dQw4w9WgXcQ', startSeconds: 12));
      expect(parseYouTubeLink('dQw4w9WgXcQ'), const YouTubeRef('dQw4w9WgXcQ'));
    });

    test('rejects non-YouTube input', () {
      expect(parseYouTubeLink('https://vimeo.com/123'), isNull);
      expect(parseYouTubeLink('https://youtube.com/watch?v=short'), isNull);
      expect(parseYouTubeLink('bench press'), isNull);
    });

    test('timestamps', () {
      expect(parseTimestamp('90'), 90);
      expect(parseTimestamp('90s'), 90);
      expect(parseTimestamp('1m30s'), 90);
      expect(parseTimestamp('1h2m3s'), 3723);
      expect(parseTimestamp('1:30'), 90);
      expect(parseTimestamp('1:02:03'), 3723);
      expect(parseTimestamp('soon'), isNull);
      expect(formatTimestamp(90), '1:30');
      expect(formatTimestamp(3723), '1:02:03');
    });
  });

  test('exercise names as comparable words', () {
    expect(NameTokens.of('Pullups'), ['pull', 'up']);
    expect(NameTokens.of('Barbell Bench Press - Medium Grip'), ['barbell', 'bench', 'press']);
    expect(NameTokens.of('Dumbbell Flyes'), ['dumbbell', 'fly']);
    expect(NameTokens.of('Standing Military Press'), ['standing', 'shoulder', 'press']);
  });
}
