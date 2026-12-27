import 'package:flutter/services.dart' show rootBundle;

/// Where the app's text assets come from, and what this build may show.
///
/// The build people install carries only original or openly licensed content: no training programme of anyone else's, no
/// third-party animations (see LICENSES.md). The tests still exercise the programme code with the owner's private files, which
/// stay in the repository but out of the bundle: `test/flutter_test_config.dart` points [ownerFile] at them.
abstract final class Content {
  /// Reads one of the owner's files that are not in the bundle. Null in every build.
  static Future<String> Function(String path)? ownerFile;

  /// Asset [path], or null when this build does not carry it.
  static Future<String?> ownerText(String path) async => ownerFile == null ? null : await ownerFile!(path);

  static Future<String> text(String path) => rootBundle.loadString(path);

  /// The exercise animations and stills belong to Gym visual. They are shown while the app is being judged by its
  /// owner. Before anyone else gets a build: a licence, or build with --dart-define=GYM_VISUAL_LICENSED=false and take them out of pubspec.yaml.
  static bool gymVisualLicensed = const bool.fromEnvironment('GYM_VISUAL_LICENSED', defaultValue: true);
}
