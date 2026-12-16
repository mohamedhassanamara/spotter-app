import 'dart:convert';
import 'dart:math' as math;

import 'store_catalog.dart';

/// Deal of the day: one item off its price for the day, 10% to 50% in steps of 5%. Big discounts are rare: 10% about one day in
/// four, 50% about one day in a hundred ([dealWeights]).
abstract final class DealRules {
  static const steps = [10, 15, 20, 25, 30, 35, 40, 45, 50];

  /// Relative odds of each step (sum 100: they read as percent).
  static const dealWeights = [27, 21, 16, 12, 9, 6, 4.5, 3, 1.5];

  /// The discounted price, rounded to 5 credits (at least 5).
  static int priceAfter(int price, int percent) => math.max(5, (price * (100 - percent) / 100 / 5).round() * 5);

  /// A discount drawn with [dealWeights].
  static int rollPercent(math.Random rng) {
    final total = dealWeights.fold<double>(0, (a, b) => a + b);
    var x = rng.nextDouble() * total;
    for (var i = 0; i < steps.length; i++) {
      x -= dealWeights[i];
      if (x < 0) return steps[i];
    }
    return steps.first;
  }

  /// What can be on deal: themes, Spotter pieces and special Spotters for sale today that aren't owned (no boosts, shields,
  /// bundled tops, rank-locked or out-of-season items).
  static List<StoreItem> candidates(List<StoreItem> all, Set<String> owned, DateTime now) => [
        for (final i in all)
          if ((i.kind == StoreItemKind.theme || i.kind == StoreItemKind.cosmetic || i.kind == StoreItemKind.mascot) &&
              i.price > 0 &&
              i.bundledWith == null &&
              !i.hasRequirement &&
              !i.rewardOnly &&
              i.inSeason(now) &&
              !owned.contains(i.id))
            i,
      ];
}

/// Today's deal, kept in settings once drawn so buying something else doesn't move it.
class DealOfDay {
  const DealOfDay({required this.day, required this.itemId, required this.percent});

  /// yyyy-MM-dd.
  final String day;
  final String itemId;
  final int percent;

  /// The day's deal from [candidates] (null when there's nothing left to sell). The same day draws the same item and discount.
  static DealOfDay? draw(String day, int dayNumber, List<StoreItem> candidates) {
    if (candidates.isEmpty) return null;
    final rng = math.Random(dayNumber * 104729 + 7);
    final sorted = [...candidates]..sort((a, b) => a.id.compareTo(b.id));
    final item = sorted[rng.nextInt(sorted.length)];
    return DealOfDay(day: day, itemId: item.id, percent: DealRules.rollPercent(rng));
  }

  /// [item] at the deal's price (its [StoreItem.listPrice] keeps the full one).
  StoreItem apply(StoreItem item) => item.id == itemId ? item.discounted(DealRules.priceAfter(item.price, percent), percent) : item;

  String encode() => jsonEncode({'day': day, 'item': itemId, 'pct': percent});
  static DealOfDay? decode(String? s) {
    if (s == null) return null;
    try {
      final m = jsonDecode(s) as Map<String, dynamic>;
      return DealOfDay(day: m['day'] as String, itemId: m['item'] as String, percent: (m['pct'] as num).toInt());
    } catch (_) {
      return null;
    }
  }
}
