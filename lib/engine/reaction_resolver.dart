import 'dart:collection';
import 'dart:math';

import '../models/alchemy_models.dart';

class ChainStep {
  const ChainStep({
    required this.order,
    required this.isReaction,
    this.itemCoord,
    this.itemSpecId,
    this.fromCoord,
    this.toCoord,
    this.reactionType,
    this.labelTr = '',
    this.damage = 0,
    this.piercingDamage = 0,
    this.shield = 0,
    this.heal = 0,
    this.burn = 0,
    this.poison = 0,
    this.chill = 0,
    this.weak = 0,
    this.curse = 0,
    this.shredsShield = false,
    this.aetherRefund = 0,
    this.pressureGain = 0,
    this.amplifiedByCatalyst = false,
  });

  final int order;
  final bool isReaction;
  final SatchelCoord? itemCoord;
  final String? itemSpecId;
  final SatchelCoord? fromCoord;
  final SatchelCoord? toCoord;
  final ReactionType? reactionType;
  final String labelTr;
  final int damage;
  final int piercingDamage;
  final int shield;
  final int heal;
  final int burn;
  final int poison;
  final int chill;
  final int weak;
  final int curse;
  final bool shredsShield;
  final int aetherRefund;
  final int pressureGain;
  final bool amplifiedByCatalyst;
}

class ChainPlan {
  const ChainPlan({
    required this.startCoord,
    required this.steps,
    required this.visitedCoords,
    required this.brokenSealCoords,
    required this.triggeredReactions,
    required this.totalDamage,
    required this.totalPiercingDamage,
    required this.totalShield,
    required this.totalHeal,
    required this.totalBurn,
    required this.totalPoison,
    required this.totalChill,
    required this.totalWeak,
    required this.totalCurse,
    required this.shredEnemyShield,
    required this.aetherRefund,
    required this.pressureGain,
    required this.isMagnumOpus,
  });

  final SatchelCoord? startCoord;
  final List<ChainStep> steps;
  final Set<SatchelCoord> visitedCoords;
  final Set<SatchelCoord> brokenSealCoords;
  final Set<ReactionType> triggeredReactions;

  final int totalDamage;
  final int totalPiercingDamage;
  final int totalShield;
  final int totalHeal;
  final int totalBurn;
  final int totalPoison;
  final int totalChill;
  final int totalWeak;
  final int totalCurse;
  final bool shredEnemyShield;
  final int aetherRefund;
  final int pressureGain;
  final bool isMagnumOpus;

  int get itemCount => visitedCoords.length;

  int get namedReactionCount =>
      triggeredReactions.where((r) => r != ReactionType.resonance).length;

  List<SatchelCoord> get activationOrder => steps
      .where((s) => !s.isReaction && s.itemCoord != null)
      .map((s) => s.itemCoord!)
      .toList(growable: false);
}

/// Pure deterministic wave/BFS reaction-chain planner.
/// Both live UI preview and animated combat resolution share this exact
/// ChainPlan, guaranteeing 100% fidelity between preview and execution.
class ReactionResolver {
  ReactionResolver._();

  static const int maxChainItems = 6;

  static ChainPlan planChain({
    required List<SatchelItem> items,
    required Set<SatchelCoord> cursedTiles,
    required SatchelCoord startCoord,
    required int enemyShield,
    required int enemyPoison,
    required int enemyChill,
    required List<String> relicIds,
    required bool crimsonArcRefundAvailable,
  }) {
    final byCoord = <SatchelCoord, SatchelItem>{
      for (final item in items) item.coord: item,
    };

    final start = byCoord[startCoord];
    if (start == null ||
        start.usedThisTurn ||
        start.ashSealed ||
        cursedTiles.contains(startCoord)) {
      return ChainPlan(
        startCoord: null,
        steps: const [],
        visitedCoords: const {},
        brokenSealCoords: const {},
        triggeredReactions: const {},
        totalDamage: 0,
        totalPiercingDamage: 0,
        totalShield: 0,
        totalHeal: 0,
        totalBurn: 0,
        totalPoison: 0,
        totalChill: 0,
        totalWeak: 0,
        totalCurse: 0,
        shredEnemyShield: false,
        aetherRefund: 0,
        pressureGain: 0,
        isMagnumOpus: false,
      );
    }

    final visitedOrder = <SatchelItem>[];
    final visitedSet = <SatchelCoord>{startCoord};
    final queue = Queue<SatchelItem>()..add(start);
    final reactionEdges = <(SatchelItem, SatchelItem, ReactionRecipe)>[];
    final seenEdges = <String>{};

    while (queue.isNotEmpty && visitedOrder.length < maxChainItems) {
      final current = queue.removeFirst();
      visitedOrder.add(current);

      for (final nCoord in current.coord.orthogonalNeighbors()) {
        if (cursedTiles.contains(nCoord)) continue;
        final neighbor = byCoord[nCoord];
        if (neighbor == null || neighbor.usedThisTurn || neighbor.ashSealed) {
          continue;
        }
        final dc = nCoord.col - current.col;
        final dr = nCoord.row - current.row;
        if (!current.spec.conduits.allowsDirection(dc, dr)) continue;

        final recipe =
            ReactionCatalog.forPair(current.spec.element, neighbor.spec.element);
        if (recipe == null) continue;

        final edgeKey = _edgeKey(current.coord, neighbor.coord);
        if (seenEdges.add(edgeKey)) {
          reactionEdges.add((current, neighbor, recipe));
        }

        if (!visitedSet.contains(nCoord) &&
            visitedSet.length < maxChainItems) {
          visitedSet.add(nCoord);
          queue.add(neighbor);
        }
      }
    }

    return _buildPlanFromItemsAndEdges(
      startCoord: startCoord,
      allItemsByCoord: byCoord,
      visitedOrder: visitedOrder,
      reactionEdges: reactionEdges,
      enemyShield: enemyShield,
      enemyPoison: enemyPoison,
      enemyChill: enemyChill,
      relicIds: relicIds,
      crimsonArcRefundAvailable: crimsonArcRefundAvailable,
      isMagnumOpus: false,
    );
  }

  /// Magnum Opus (Büyük Dönüşüm): Fires ALL compatible links across the entire
  /// satchel regardless of usedThisTurn (still skips ashSealed / cursed tiles).
  static ChainPlan planMagnumOpus({
    required List<SatchelItem> items,
    required Set<SatchelCoord> cursedTiles,
    required int enemyShield,
    required int enemyPoison,
    required int enemyChill,
    required List<String> relicIds,
    required bool crimsonArcRefundAvailable,
  }) {
    final byCoord = <SatchelCoord, SatchelItem>{
      for (final item in items) item.coord: item,
    };
    final activeItems = items
        .where((i) => !i.ashSealed && !cursedTiles.contains(i.coord))
        .toList();

    final reactionEdges = <(SatchelItem, SatchelItem, ReactionRecipe)>[];
    final seenEdges = <String>{};

    for (final a in activeItems) {
      for (final nCoord in a.coord.orthogonalNeighbors()) {
        final b = byCoord[nCoord];
        if (b == null || b.ashSealed || cursedTiles.contains(nCoord)) continue;
        final dc = nCoord.col - a.col;
        final dr = nCoord.row - a.row;
        if (!a.spec.conduits.allowsDirection(dc, dr)) continue;
        final recipe = ReactionCatalog.forPair(a.spec.element, b.spec.element);
        if (recipe == null) continue;
        if (seenEdges.add(_edgeKey(a.coord, b.coord))) {
          reactionEdges.add((a, b, recipe));
        }
      }
    }

    return _buildPlanFromItemsAndEdges(
      startCoord: activeItems.isNotEmpty ? activeItems.first.coord : null,
      allItemsByCoord: byCoord,
      visitedOrder: activeItems,
      reactionEdges: reactionEdges,
      enemyShield: enemyShield,
      enemyPoison: enemyPoison,
      enemyChill: enemyChill,
      relicIds: relicIds,
      crimsonArcRefundAvailable: crimsonArcRefundAvailable,
      isMagnumOpus: true,
    );
  }

  /// Returns every active compatible pair currently adjacent in the satchel
  /// (used by UI painter to render subtle glowing synergy links).
  static List<(SatchelCoord, SatchelCoord, ReactionRecipe)> findAllActiveLinks({
    required List<SatchelItem> items,
    required Set<SatchelCoord> cursedTiles,
    bool includeUsed = false,
  }) {
    final byCoord = <SatchelCoord, SatchelItem>{
      for (final item in items) item.coord: item,
    };
    final seen = <String>{};
    final links = <(SatchelCoord, SatchelCoord, ReactionRecipe)>[];

    for (final a in items) {
      if (a.ashSealed || cursedTiles.contains(a.coord)) continue;
      if (!includeUsed && a.usedThisTurn) continue;
      for (final nCoord in a.coord.orthogonalNeighbors()) {
        final b = byCoord[nCoord];
        if (b == null || b.ashSealed || cursedTiles.contains(nCoord)) continue;
        if (!includeUsed && b.usedThisTurn) continue;
        final dc = nCoord.col - a.col;
        final dr = nCoord.row - a.row;
        final reverseOk = b.spec.conduits.allowsDirection(-dc, -dr);
        if (!a.spec.conduits.allowsDirection(dc, dr) && !reverseOk) continue;
        final recipe = ReactionCatalog.forPair(a.spec.element, b.spec.element);
        if (recipe == null) continue;
        if (seen.add(_edgeKey(a.coord, b.coord))) {
          links.add((a.coord, b.coord, recipe));
        }
      }
    }
    return links;
  }

  static ChainPlan _buildPlanFromItemsAndEdges({
    required SatchelCoord? startCoord,
    required Map<SatchelCoord, SatchelItem> allItemsByCoord,
    required List<SatchelItem> visitedOrder,
    required List<(SatchelItem, SatchelItem, ReactionRecipe)> reactionEdges,
    required int enemyShield,
    required int enemyPoison,
    required int enemyChill,
    required List<String> relicIds,
    required bool crimsonArcRefundAvailable,
    required bool isMagnumOpus,
  }) {
    final hasCinder = relicIds.contains('crimson_cinder');
    final hasSilverAlembic = relicIds.contains('silver_alembic');
    final hasMortar = relicIds.contains('obsidian_mortar');
    final hasFrostLens = relicIds.contains('frost_lens');
    final hasGloves = relicIds.contains('alchemist_gloves');

    final steps = <ChainStep>[];
    final visitedCoords = visitedOrder.map((e) => e.coord).toSet();
    final brokenSeals = <SatchelCoord>{};
    final triggeredReactions = <ReactionType>{};

    // Determine which coords touch a Resonance edge (+30% item boost)
    final resonantCoords = <SatchelCoord>{};
    for (final (a, b, recipe) in reactionEdges) {
      if (recipe.type == ReactionType.resonance) {
        resonantCoords.add(a.coord);
        resonantCoords.add(b.coord);
      }
    }

    var totalDmg = 0;
    var totalPierce = 0;
    var totalShield = 0;
    var totalHeal = 0;
    var totalBurn = 0;
    var totalPoison = 0;
    var totalChill = 0;
    var totalWeak = 0;
    var totalCurse = 0;
    var shredShield = false;
    var aetherRefund = 0;
    var pressureGain = 0;
    var refundUsedInPlan = !crimsonArcRefundAvailable;
    var order = 1;

    final chainLen = visitedOrder.length;

    // 1. Item activations
    for (var i = 0; i < visitedOrder.length; i++) {
      final item = visitedOrder[i];
      final spec = item.spec;
      final resBoost = resonantCoords.contains(item.coord) ? 1.3 : 1.0;
      final mult = item.tierMultiplier * resBoost;

      var dmg = (spec.damage * mult).round();
      var pierce = (spec.piercingDamage * mult).round();
      var shd = (spec.shield * mult).round();
      var heal = (spec.heal * mult).round();
      var burn = (spec.burn * mult).round();
      var poison = (spec.poison * mult).round();
      final chill = spec.chill;
      final curse = spec.curse;
      var press = spec.pressureGain;

      if (spec.chainDoubleBurn && i > 0) {
        burn *= 2;
      }
      if (spec.bonusPoisonPerNeighbor > 0) {
        var matching = 0;
        for (final nc in item.coord.orthogonalNeighbors()) {
          final n = allItemsByCoord[nc];
          if (n != null &&
              (n.spec.element == ElementType.venom ||
                  n.spec.element == ElementType.bloodHoney)) {
            matching++;
          }
        }
        poison += (matching * spec.bonusPoisonPerNeighbor * mult).round();
      }
      if (spec.bonusVoltOnChain > 0 && chainLen >= 2) {
        dmg += (spec.bonusVoltOnChain * mult).round();
      }
      if (spec.bonusVoltPerChainStep > 0 && chainLen >= 2) {
        dmg += ((chainLen - 1) * spec.bonusVoltPerChainStep * mult).round();
      }
      final enemyWillBePoisoned = (enemyPoison + totalPoison) > 0;
      if (spec.leechIfPoisonedHeal > 0 && enemyWillBePoisoned) {
        heal += (spec.leechIfPoisonedHeal * mult).round();
        shd += (spec.leechIfPoisonedShield * mult).round();
      }

      if (hasCinder && burn > 0) burn = (burn * 1.5).ceil();
      if (hasFrostLens && shd > 0) shd = (shd * 1.2).round();
      if (hasSilverAlembic) press = (press * 1.25).round();

      totalDmg += dmg;
      totalPierce += pierce;
      totalShield += shd;
      totalHeal += heal;
      totalBurn += burn;
      totalPoison += poison;
      totalChill += chill;
      totalCurse += curse;
      pressureGain += press;

      steps.add(
        ChainStep(
          order: order++,
          isReaction: false,
          itemCoord: item.coord,
          itemSpecId: item.specId,
          labelTr: '${spec.name} ${item.tierRoman}',
          damage: dmg,
          piercingDamage: pierce,
          shield: shd,
          heal: heal,
          burn: burn,
          poison: poison,
          chill: chill,
          curse: curse,
          pressureGain: press,
        ),
      );
    }

    // 2. Reaction edges
    for (final (a, b, recipe) in reactionEdges) {
      triggeredReactions.add(recipe.type);

      // Any reaction adjacent to an Ash-Sealed tile breaks its iron seal!
      if (recipe.type != ReactionType.resonance) {
        for (final end in [a.coord, b.coord]) {
          for (final nc in end.orthogonalNeighbors()) {
            final target = allItemsByCoord[nc];
            if (target != null && target.ashSealed) {
              brokenSeals.add(nc);
            }
          }
        }
      }

      if (recipe.type == ReactionType.resonance) {
        final press = hasSilverAlembic ? 10 : 8;
        pressureGain += press;
        steps.add(
          ChainStep(
            order: order++,
            isReaction: true,
            fromCoord: a.coord,
            toCoord: b.coord,
            reactionType: ReactionType.resonance,
            labelTr: recipe.nameTr,
            pressureGain: press,
          ),
        );
        continue;
      }

      // Check if an adjacent Rune Catalyst amplifies this reaction (+40%)
      var catalystAmp = false;
      for (final end in [a.coord, b.coord]) {
        if (allItemsByCoord[end]?.spec.isCatalyst ?? false) {
          catalystAmp = true;
        }
        for (final nc in end.orthogonalNeighbors()) {
          final n = allItemsByCoord[nc];
          if (n != null && !n.ashSealed && n.spec.isCatalyst) {
            catalystAmp = true;
          }
        }
      }
      final amp = catalystAmp ? 1.4 : 1.0;

      var dmg = 0;
      var pierce = 0;
      var shd = 0;
      var heal = 0;
      var burn = 0;
      var poison = 0;
      var chill = 0;
      var weak = 0;
      var curse = 0;
      var shreds = false;
      var refund = 0;
      var press = hasSilverAlembic ? 15 : 12;

      switch (recipe.type) {
        case ReactionType.scaldingSteam:
          pierce = (10 * amp).round();
          weak = 2;
        case ReactionType.corrosiveBile:
          shreds = true;
          final effectivePoison = enemyPoison + totalPoison;
          poison = max(3, (effectivePoison * 0.5).ceil());
          poison = (poison * amp).round();
        case ReactionType.crimsonArc:
          dmg = (12 * amp).round();
          if (!refundUsedInPlan) {
            refund = 1;
            refundUsedInPlan = true;
          }
        case ReactionType.abyssalRime:
          shd = (12 * amp).round();
          chill = 2;
        case ReactionType.plagueMiasma:
          dmg = (8 * amp).round();
          heal = (6 * amp).round();
          curse = 2;
        case ReactionType.hellfire:
          dmg = (14 * amp).round();
          burn = (4 * amp).round();
        case ReactionType.cryoShock:
          final crit = (enemyShield > 0 && !shredShield) ||
              (enemyChill + totalChill) > 0;
          dmg = ((crit ? 22 : 11) * amp).round();
        case ReactionType.resonance:
          break;
      }

      if (hasMortar && (dmg > 0 || pierce > 0)) {
        if (pierce > 0) {
          pierce += 3;
        } else {
          dmg += 3;
        }
      }
      if (hasCinder && burn > 0) burn = (burn * 1.5).ceil();
      if (hasFrostLens && shd > 0) shd = (shd * 1.2).round();
      if (catalystAmp) press = (press * 1.25).round();

      totalDmg += dmg;
      totalPierce += pierce;
      totalShield += shd;
      totalHeal += heal;
      totalBurn += burn;
      totalPoison += poison;
      totalChill += chill;
      totalWeak += weak;
      totalCurse += curse;
      if (shreds) shredShield = true;
      aetherRefund += refund;
      pressureGain += press;

      steps.add(
        ChainStep(
          order: order++,
          isReaction: true,
          fromCoord: a.coord,
          toCoord: b.coord,
          reactionType: recipe.type,
          labelTr: recipe.nameTr,
          damage: dmg,
          piercingDamage: pierce,
          shield: shd,
          heal: heal,
          burn: burn,
          poison: poison,
          chill: chill,
          weak: weak,
          curse: curse,
          shredsShield: shreds,
          aetherRefund: refund,
          pressureGain: press,
          amplifiedByCatalyst: catalystAmp,
        ),
      );
    }

    // Relic: Simyacı Eldiveni grants +6 Shield on 3+ item chain
    if (hasGloves && chainLen >= 3) {
      totalShield += hasFrostLens ? 7 : 6;
    }

    return ChainPlan(
      startCoord: startCoord,
      steps: steps,
      visitedCoords: visitedCoords,
      brokenSealCoords: brokenSeals,
      triggeredReactions: triggeredReactions,
      totalDamage: totalDmg,
      totalPiercingDamage: totalPierce,
      totalShield: totalShield,
      totalHeal: totalHeal,
      totalBurn: totalBurn,
      totalPoison: totalPoison,
      totalChill: totalChill,
      totalWeak: totalWeak,
      totalCurse: totalCurse,
      shredEnemyShield: shredShield,
      aetherRefund: aetherRefund,
      pressureGain: pressureGain,
      isMagnumOpus: isMagnumOpus,
    );
  }

  static String _edgeKey(SatchelCoord a, SatchelCoord b) {
    final ia = a.row * 4 + a.col;
    final ib = b.row * 4 + b.col;
    return ia < ib ? '$ia-$ib' : '$ib-$ia';
  }
}
