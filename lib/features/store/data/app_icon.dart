import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../ranks/domain/ranks.dart';
import '../domain/store_catalog.dart';
import 'store_keys.dart';
import 'store_providers.dart';

/// The app's icon on the Home Screen: Spotter's own, or one of the sets that follow the overall rank ([StoreCatalog.appIcons]).
abstract final class AppIcons {
  /// Spotter's own icon, which shows no rank: for who is unranked, or picked it.
  static const main = 'spotter';

  /// The picture of icon set [itemId] at the overall rank [tier]: `plate_gold`. Unranked: Spotter's own icon.
  static String nameFor(String itemId, Tier? tier) => itemId == StoreCatalog.iconSpotter || tier == null ? main : '${itemId.split(':').last}_${tier.name}';

  static String asset(String name) => 'assets/app_icons/$name.webp';

  /// What is chosen, from the settings and what is owned: the rank plate unless something else was picked.
  static String chosen(String? setting, Set<String> owned) =>
      setting == StoreCatalog.iconSpotter || owned.contains(setting) ? setting! : StoreCatalog.iconPlate;
}

/// Tells the phone which icon to show (null: the main one). True when it took it. Null outside the real app (tests, the watch's
/// background run), where nothing changes: main.dart puts the real one in.
typedef SetAppIcon = Future<bool> Function(String? name);
final setAppIconProvider = Provider<SetAppIcon?>((ref) => null);

Future<bool> setPhoneIcon(String? name) async => await const MethodChannel('spotter/app_icon').invokeMethod<bool>('set', name) ?? false;

/// The icon set chosen (a store item's id).
final appIconChoiceProvider = Provider<String>((ref) => AppIcons.chosen(ref.watch(_appIconSettingProvider).value, ref.watch(ownedItemsProvider).value ?? const {}));
final _appIconSettingProvider = StreamProvider<String?>((ref) => ref.watch(databaseProvider).watchSettings().map((m) => m[StoreKeys.appIcon]).distinct());

/// Keeps the icon on the Home Screen at the overall rank. The phone interrupts to tell about a new icon (iOS) or may close the app
/// (Android), so it is only run on Home and when an icon is picked, and never during a workout.
class AppIconSync {
  AppIconSync(this._ref);
  final Ref _ref;
  String? _shown;

  Future<void> run() async {
    final set = _ref.read(setAppIconProvider);
    if (set == null) return;
    if (await _ref.read(sessionRepositoryProvider).loadActive() != null) return;
    final setting = await _ref.read(databaseProvider).getSetting(StoreKeys.appIcon);
    final choice = AppIcons.chosen(setting, await _ref.read(storeRepositoryProvider).owned());
    final name = AppIcons.nameFor(choice, (await _ref.read(ranksProvider.future)).overall?.tier);
    if (name == _shown) return;
    if (await set(name == AppIcons.main ? null : name)) _shown = name;
  }
}

final appIconSyncProvider = Provider((ref) => AppIconSync(ref));
