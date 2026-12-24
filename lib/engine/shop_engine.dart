import 'dart:math';

import '../models/alchemy_models.dart';
import '../models/enemy_models.dart';
import '../models/run_models.dart';

class ShopOffer {
  const ShopOffer({
    required this.specId,
    required this.price,
    this.purchased = false,
    this.locked = false,
  });

  final String specId;
  final int price;
  final bool purchased;
  final bool locked;

  AlchemyItemSpec get spec => ItemCatalog.byId(specId);

  ShopOffer copyWith({bool? purchased, bool? locked}) => ShopOffer(
        specId: specId,
        price: price,
        purchased: purchased ?? this.purchased,
        locked: locked ?? this.locked,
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

  static int rerollCost(RunState run, {required int rerollsUsedInShop}) {
    if (rerollsUsedInShop == 0 && run.hasRelic('merchant_seal')) {
      return 0;
    }
    final paidCount = run.hasRelic('merchant_seal')
        ? max(0, rerollsUsedInShop - 1)
        : rerollsUsedInShop;
    final baseCost = run.dailyMutator == DailyMutator.generousLantern
        ? 5
        : run.diffConfig.baseRerollCost;
    return baseCost + paidCount * 5;
  }

  static int priceForSpec(AlchemyItemSpec spec, int act, {RunState? run}) {
    final discount =
        run?.dailyMutator == DailyMutator.generousLantern ? 0.80 : 1.0;
    final actFactor = 0.94 + min(act, 5) * 0.06;
    return max(10, (spec.basePrice * actFactor * discount).round());
  }

  /// Generates 6 varied flasks (including occasional Rare Hybrid AoE flasks)
  /// and guarantees at least 1 counter to the upcoming enemy's weakness.
  static List<ShopOffer> generateOffers({
    required int act,
    EnemySpec? upcomingEnemy,
    RunState? run,
    Random? random,
  }) {
    final rng = random ?? Random();
    final selected = <AlchemyItemSpec>[];
    final usedIds = <String>{};

    // 1. Guarantee at least 1 weakness-counter flask for the upcoming threat
    if (upcomingEnemy != null && upcomingEnemy.weaknesses.isNotEmpty) {
      final weakPool = ItemCatalog.standard
          .where((spec) => upcomingEnemy.weaknesses.contains(spec.element))
          .toList()
        ..shuffle(rng);
      if (weakPool.isNotEmpty) {
        selected.add(weakPool.first);
        usedIds.add(weakPool.first.id);
      }
    }

    // 2. Include 1 Rare Hybrid AoE Flask (55% chance in Act 1, guaranteed in Act 2+!)
    if (act >= 2 || rng.nextDouble() < 0.55) {
      final hybrids = List<AlchemyItemSpec>.of(ItemCatalog.rareHybrids)
        ..shuffle(rng);
      selected.add(hybrids.first);
      usedIds.add(hybrids.first.id);
    }

    // 3. Fill remaining slots with elemental diversity
    final remaining = ItemCatalog.standard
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
            price: priceForSpec(spec, act, run: run),
          ),
        )
        .toList();
  }

  /// Toggles lock on an unpurchased offer so it survives Reroll!
  static bool toggleLock(List<ShopOffer> offers, int index) {
    if (index < 0 || index >= offers.length) return false;
    final offer = offers[index];
    if (offer.purchased) return false;
    offers[index] = offer.copyWith(locked: !offer.locked);
    return true;
  }

  /// Rerolls ONLY unlocked offers while preserving locked slots in place!
  static List<ShopOffer> rerollOffers({
    required List<ShopOffer> currentOffers,
    required int act,
    required RunState run,
    EnemySpec? upcomingEnemy,
    Random? random,
  }) {
    final fresh = generateOffers(
      act: act,
      upcomingEnemy: upcomingEnemy,
      run: run,
      random: random,
    );
    final result = <ShopOffer>[];
    var freshIdx = 0;
    for (var i = 0; i < currentOffers.length; i++) {
      final cur = currentOffers[i];
      if (cur.locked && !cur.purchased) {
        result.add(cur);
      } else {
        // Avoid duplicating an already-locked spec if possible
        final lockedIds = currentOffers
            .where((o) => o.locked && !o.purchased)
            .map((o) => o.specId)
            .toSet();
        ShopOffer replacement = fresh[freshIdx % fresh.length];
        for (var tries = 0; tries < fresh.length; tries++) {
          final cand = fresh[(freshIdx + tries) % fresh.length];
          if (!lockedIds.contains(cand.specId)) {
            replacement = cand;
            freshIdx = (freshIdx + tries + 1) % fresh.length;
            break;
          }
        }
        result.add(replacement);
      }
    }
    return result;
  }

  static List<AlchemyItemSpec> generateRewardChoices({Random? random}) {
    final rng = random ?? Random();
    final pool = List<AlchemyItemSpec>.of(ItemCatalog.standard)..shuffle(rng);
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

  static int newBottleCharges(RunState run, [AlchemyItemSpec? spec]) {
    var base = spec?.defaultMaxCharges ?? 3;
    if (run.dailyMutator == DailyMutator.thinGlass) {
      base = min(base, 2);
    }
    if (run.hasRelic('crystal_stopper')) {
      base += 1;
    }
    return base;
  }

  static bool buyOffer(RunState run, List<ShopOffer> offers, int index) {
    if (index < 0 || index >= offers.length) return false;
    final offer = offers[index];
    if (offer.purchased || run.gold < offer.price) return false;
    final empty = run.firstEmptySlot();
    if (empty == null) return false;

    final ch = newBottleCharges(run, offer.spec);
    run.gold -= offer.price;
    run.stats.goldSpent += offer.price;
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
    offers[index] = offer.copyWith(purchased: true, locked: false);
    return true;
  }

  static bool addRewardItem(RunState run, String specId) {
    final spec = ItemCatalog.byId(specId);
    final ch = newBottleCharges(run, spec);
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

    run.satchelItems[idxA] = itemA.copyWith(col: to.col, row: to.row);
    run.satchelItems[idxB] = itemB.copyWith(col: from.col, row: from.row);
    return MoveMergeResult.swapped;
  }

  static int sellItem(RunState run, SatchelCoord coord) {
    if (run.satchelItems.length <= 1) return 0;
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
    run.stats.goldSpent += restCost;
    final heal = (run.maxHp * 0.35).round();
    run.hp = min(run.maxHp, run.hp + heal);
    return true;
  }

  /// Free Lantern Camp heal (+40% Max HP)
  static int campRestHeal(RunState run) {
    final before = run.hp;
    final heal = (run.maxHp * 0.40).round();
    run.hp = min(run.maxHp, run.hp + heal);
    return run.hp - before;
  }

  static bool purifyCursedTile(RunState run) {
    if (run.cursedTiles.isEmpty || run.gold < purifyCost) return false;
    run.gold -= purifyCost;
    run.stats.goldSpent += purifyCost;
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
