import '../../../core/diagnostics/error_log.dart';

/// The message that goes out: the words, then the two facts every report needs.
String feedbackText(String words, {required String version, required String system}) =>
    '${words.trim()}\n\n· Spotter Beta $version\n· $system'.trimLeft();

/// The last [max] errors as text, newest first, with the folders of the phone taken out (they carry ids, and help nobody).
String feedbackLog(List<ErrorEntry> entries, {int max = 20}) {
  final folders = RegExp(r'(?:file://)?/(?:private/)?(?:var|Users|data)/[^\s:)]*/');
  return entries.reversed.take(max).map((e) => e.format().replaceAll(folders, '')).join('\n\n');
}
