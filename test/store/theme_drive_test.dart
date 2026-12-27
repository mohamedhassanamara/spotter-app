import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/theme/active_theme.dart';
import 'package:spotter/core/theme/theme_pack.dart';

/// A legendary theme on screen follows its drive (sets done, the hour, the streak); other drives and plain themes leave it alone; the
/// store preview can pin a point of the gradient.
void main() {
  ThemePack load(String id) => ThemePack.fromJson(jsonDecode(File('assets/themes/$id.json').readAsStringSync()) as Map<String, dynamic>);
  tearDown(ActiveTheme.reset);

  test('the equipped legendary theme moves with its drive only', () {
    final aurora = load('aurora');
    expect(aurora.gradient!.drive, DynamicDrive.workout);
    ActiveTheme.equip(aurora);
    final start = ActiveTheme.pack.colors.primary;
    ActiveTheme.setDrive(DynamicDrive.streak, 1);
    expect(ActiveTheme.pack.colors.primary, start, reason: 'not its drive');
    ActiveTheme.setDrive(DynamicDrive.workout, 1);
    expect(ActiveTheme.pack.colors.primary, aurora.at(1).colors.primary);
    expect(ActiveTheme.pack.colors.primary, isNot(start));
    expect(ActiveTheme.previewing, isFalse);
  });

  test('the preview pins a point of the gradient, and gives the equipped theme back', () {
    final inferno = load('inferno');
    ActiveTheme.preview(inferno, at: 1);
    expect(ActiveTheme.pack.colors.primary, inferno.at(1).colors.primary);
    expect(ActiveTheme.previewing, isTrue);
    ActiveTheme.endPreview();
    expect(ActiveTheme.pack.id, 'mint_dark');
  });

  test('the time of day loops: midnight looks like midnight', () {
    final solar = load('solar_cycle');
    expect(solar.at(0).colors.primary, solar.at(1).colors.primary);
    expect(solar.at(0.5).colors.primary, isNot(solar.at(0).colors.primary));
  });
}
