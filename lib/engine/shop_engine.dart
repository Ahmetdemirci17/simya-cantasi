import 'dart:math';

import '../models/alchemy_models.dart';
import '../models/run_models.dart';

class ShopOffer {
  const ShopOffer({
    required this.specId,
    required this.price,
    this.purchased = false,
  });

  final String specId;
  final int price;
  final bool purchased;

  AlchemyItemSpec get spec => ItemCatalog.byId(specId);

  ShopOffer copyWith({bool? purchased}) => ShopOffer(
        specId: specId,
        price: price,
        purchased: purchased ?? this.purchased,
      );
}

enum MoveMergeResult {
  moved,
  swapped,
  merged,
  blocked,
}

class ShopEngine {
  ShopEngine._();

  static const int restCost = 20;
  static const int purifyCost = 45;

  static int rerollCost(RunState run) => 15 + run.rerollCount * 5;

  static List<ShopOffer> generateOffers({
    required int act,
    Random? random,
  }) {
    final rng = random ?? Random();
    final pool = List<AlchemyItemSpec>.of(ItemCatalog.all)..shuffle(rng);
    final selected = pool.take(4).toList();
    return selected
        .map(
          (spec) => ShopOffer(
            specId: spec.id,
            price: (spec.basePrice * (0.95 + act * 0.08)).round(),
          ),
        )
        .toList();
  }

  static List<AlchemyItemSpec> generateRewardChoices({Random? random}) {
    final rng = random ?? Random();
    final pool = List<AlchemyItemSpec>.of(ItemCatalog.all)..shuffle(rng);
    return pool.take(3).toList();
  }

  static List<RelicSpec> generateRelicChoices(
    RunState run, {
    Random? random,
  }) {
    final rng = random ?? Random();
    final remaining =
        RelicCatalog.all.where((r) => !run.hasRelic(r.id)).toList()
          ..shuffle(rng);
    return remaining.take(3).toList();
  }

  static bool buyOffer(RunState run, List<ShopOffer> offers, int index) {
    if (index < 0 || index >= offers.length) return false;
    final offer = offers[index];
    if (offer.purchased || run.gold < offer.price) return false;
    final empty = run.firstEmptySlot();
    if (empty == null) return false;

    run.gold -= offer.price;
    run.satchelItems.add(
      SatchelItem(
        uid: run.allocateUid(),
        specId: offer.specId,
        col: empty.col,
        row: empty.row,
      ),
    );
    offers[index] = offer.copyWith(purchased: true);
    return true;
  }

  static bool addRewardItem(RunState run, String specId) {
    // Auto-merge into an existing Tier 1 matching item if satchel is full
    final empty = run.firstEmptySlot();
    if (empty != null) {
      run.satchelItems.add(
        SatchelItem(
          uid: run.allocateUid(),
          specId: specId,
          col: empty.col,
          row: empty.row,
        ),
      );
      return true;
    }
    final mergeIdx = run.satchelItems
        .indexWhere((i) => i.specId == specId && i.tier == 1);
    if (mergeIdx >= 0) {
      run.satchelItems[mergeIdx] =
          run.satchelItems[mergeIdx].copyWith(tier: 2);
      return true;
    }
    return false;
  }

  /// Moves item at [from] to [to], swaps if occupied by different item,
  /// or MERGES (Damıtma: I→II→III) if identical specId & tier!
  static MoveMergeResult moveOrMerge(
    RunState run,
    SatchelCoord from,
    SatchelCoord to,
  ) {
    if (from == to || !from.isValid || !to.isValid) {
      return MoveMergeResult.blocked;
    }
    if (run.cursedTiles.contains(to) || run.cursedTiles.contains(from)) {
      return MoveMergeResult.blocked;
    }
    final idxA = run.satchelItems.indexWhere((i) => i.coord == from);
    if (idxA == -1) return MoveMergeResult.blocked;

    final idxB = run.satchelItems.indexWhere((i) => i.coord == to);
    if (idxB == -1) {
      run.satchelItems[idxA] =
          run.satchelItems[idxA].copyWith(col: to.col, row: to.row);
      return MoveMergeResult.moved;
    }

    final itemA = run.satchelItems[idxA];
    final itemB = run.satchelItems[idxB];
    if (itemA.canMergeWith(itemB)) {
      final upgraded = itemB.copyWith(tier: itemB.tier + 1);
      run.satchelItems[idxB] = upgraded;
      run.satchelItems.removeAt(idxA);
      run.score += upgraded.tier == 3 ? 120 : 50;
      return MoveMergeResult.merged;
    }

    // Swap positions
    run.satchelItems[idxA] = itemA.copyWith(col: to.col, row: to.row);
    run.satchelItems[idxB] = itemB.copyWith(col: from.col, row: from.row);
    return MoveMergeResult.swapped;
  }

  static int sellItem(RunState run, SatchelCoord coord) {
    if (run.satchelItems.length <= 1) return 0; // Keep at least 1 item
    final idx = run.satchelItems.indexWhere((i) => i.coord == coord);
    if (idx == -1) return 0;
    final val = run.satchelItems[idx].sellValue;
    run.satchelItems.removeAt(idx);
    run.gold += val;
    return val;
  }

  static bool restHeal(RunState run) {
    if (run.gold < restCost || run.hp >= run.maxHp) return false;
    run.gold -= restCost;
    final heal = (run.maxHp * 0.3).round();
    run.hp = min(run.maxHp, run.hp + heal);
    return true;
  }

  static bool purifyCursedTile(RunState run) {
    if (run.cursedTiles.isEmpty || run.gold < purifyCost) return false;
    run.gold -= purifyCost;
    run.cursedTiles.remove(run.cursedTiles.first);
    return true;
  }

  static bool upgradeRandomItem(RunState run, {Random? random}) {
    final rng = random ?? Random();
    final upgradable = <int>[];
    for (var i = 0; i < run.satchelItems.length; i++) {
      if (run.satchelItems[i].tier < 3) upgradable.add(i);
    }
    if (upgradable.isEmpty) return false;
    final pick = upgradable[rng.nextInt(upgradable.length)];
    final item = run.satchelItems[pick];
    run.satchelItems[pick] = item.copyWith(tier: item.tier + 1);
    return true;
  }
}
