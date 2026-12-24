import 'dart:math';

import '../models/alchemy_models.dart';
import '../models/enemy_models.dart';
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

  static const int restCost = 18;
  static const int purifyCost = 40;
  static const int offersPerShop = 6;

  /// Reroll cost resets on every new shop visit!
  /// Merchant Seal relic makes the first reroll in each shop FREE (0g).
  static int rerollCost(RunState run, {required int rerollsUsedInShop}) {
    if (rerollsUsedInShop == 0 && run.hasRelic('merchant_seal')) {
      return 0;
    }
    final paidCount = run.hasRelic('merchant_seal')
        ? max(0, rerollsUsedInShop - 1)
        : rerollsUsedInShop;
    return run.diffConfig.baseRerollCost + paidCount * 5;
  }

  /// Generates 6 varied flasks for the shop. Guarantees at least 1 flask
  /// matching the upcoming enemy's elemental weakness so scouting + reroll
  /// always yields tactical options.
  static List<ShopOffer> generateOffers({
    required int act,
    EnemySpec? upcomingEnemy,
    Random? random,
  }) {
    final rng = random ?? Random();
    final selected = <AlchemyItemSpec>[];
    final usedIds = <String>{};

    // Guarantee at least 1 weakness-counter flask for the upcoming threat
    if (upcomingEnemy != null && upcomingEnemy.weaknesses.isNotEmpty) {
      final weakPool = ItemCatalog.all
          .where((spec) => upcomingEnemy.weaknesses.contains(spec.element))
          .toList()
        ..shuffle(rng);
      if (weakPool.isNotEmpty) {
        selected.add(weakPool.first);
        usedIds.add(weakPool.first.id);
      }
    }

    // Prefer elemental diversity for remaining slots
    final remaining = ItemCatalog.all
        .where((spec) => !usedIds.contains(spec.id))
        .toList()
      ..shuffle(rng);
    for (final spec in remaining) {
      if (selected.length >= offersPerShop) break;
      final elemCount =
          selected.where((s) => s.element == spec.element).length;
      if (elemCount < 2) {
        selected.add(spec);
        usedIds.add(spec.id);
      }
    }
    for (final spec in remaining) {
      if (selected.length >= offersPerShop) break;
      if (usedIds.add(spec.id)) selected.add(spec);
    }

    selected.shuffle(rng);
    return selected
        .map(
          (spec) => ShopOffer(
            specId: spec.id,
            price: (spec.basePrice * (0.94 + act * 0.06)).round(),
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

  static int newBottleCharges(RunState run) =>
      run.hasRelic('crystal_stopper') ? 4 : 3;

  static bool buyOffer(RunState run, List<ShopOffer> offers, int index) {
    if (index < 0 || index >= offers.length) return false;
    final offer = offers[index];
    if (offer.purchased || run.gold < offer.price) return false;
    final empty = run.firstEmptySlot();
    if (empty == null) return false;

    final ch = newBottleCharges(run);
    run.gold -= offer.price;
    run.satchelItems.add(
      SatchelItem(
        uid: run.allocateUid(),
        specId: offer.specId,
        col: empty.col,
        row: empty.row,
        charges: ch,
        maxCharges: ch,
      ),
    );
    offers[index] = offer.copyWith(purchased: true);
    return true;
  }

  static bool addRewardItem(RunState run, String specId) {
    final ch = newBottleCharges(run);
    final empty = run.firstEmptySlot();
    if (empty != null) {
      run.satchelItems.add(
        SatchelItem(
          uid: run.allocateUid(),
          specId: specId,
          col: empty.col,
          row: empty.row,
          charges: ch,
          maxCharges: ch,
        ),
      );
      return true;
    }
    // Auto-merge into an existing Tier 1 matching bottle & refill charges if satchel is full
    final mergeIdx = run.satchelItems
        .indexWhere((i) => i.specId == specId && i.tier == 1);
    if (mergeIdx >= 0) {
      final old = run.satchelItems[mergeIdx];
      run.satchelItems[mergeIdx] = old.copyWith(
        tier: 2,
        charges: old.maxCharges,
      );
      return true;
    }
    return false;
  }

  /// Moves item at [from] to [to], swaps if occupied by different item,
  /// or MERGES (Damıtma: I→II→III) if identical specId & tier — restoring full
  /// charges (3/3 or 4/4) on the distilled bottle!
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
      final fullMax = max(itemA.maxCharges, itemB.maxCharges);
      final upgraded = itemB.copyWith(
        tier: itemB.tier + 1,
        charges: fullMax,
        maxCharges: fullMax,
      );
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
    if (run.satchelItems.length <= 1) return 0; // Keep at least 1 bottle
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
    final heal = (run.maxHp * 0.35).round();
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
    run.satchelItems[pick] = item.copyWith(
      tier: item.tier + 1,
      charges: item.maxCharges,
    );
    return true;
  }

  /// Refills +1 charge on every bottle currently in the satchel (up to maxCharges).
  static int refillAllChargesByOne(RunState run) {
    var refilled = 0;
    for (var i = 0; i < run.satchelItems.length; i++) {
      final item = run.satchelItems[i];
      if (item.charges < item.maxCharges) {
        run.satchelItems[i] = item.copyWith(charges: item.charges + 1);
        refilled++;
      }
    }
    return refilled;
  }
}
