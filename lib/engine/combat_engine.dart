import 'dart:math';

import '../models/alchemy_models.dart';
import '../models/enemy_models.dart';
import '../models/run_models.dart';
import 'reaction_resolver.dart';

enum CombatStatus { ongoing, victory, defeat }

class EnemyTurnReport {
  const EnemyTurnReport({
    required this.burnTickDamage,
    required this.poisonTickDamage,
    required this.enemyDefeatedByDots,
    required this.enemyIntent,
    required this.totalHpLost,
    required this.shieldBlocked,
    required this.shieldBroken,
    required this.enemyShieldGained,
    required this.poisonAppliedToPlayer,
    required this.ashSealedCoord,
  });

  final int burnTickDamage;
  final int poisonTickDamage;
  final bool enemyDefeatedByDots;
  final EnemyIntent enemyIntent;
  final int totalHpLost;
  final int shieldBlocked;
  final bool shieldBroken;
  final int enemyShieldGained;
  final int poisonAppliedToPlayer;
  final SatchelCoord? ashSealedCoord;
}

class CombatEngine {
  CombatEngine({
    required this.runState,
    required this.enemySpec,
    Random? random,
  }) : _rng = random ?? Random() {
    final diff = runState.diffConfig;
    enemyMaxHp = (enemySpec.baseHp * diff.enemyHpMultiplier).round();
    enemyHp = enemyMaxHp;
    enemyShield = (enemySpec.startingShield * diff.enemyHpMultiplier).round();
    maxAether = diff.baseAether;
    aether = maxAether +
        diff.firstTurnBonusAether +
        (runState.hasRelic('cracked_hourglass') ? 1 : 0);

    // Clone satchel items for combat turn flags (ashSeal/usedThisTurn live per battle)
    battleItems = runState.satchelItems
        .map((e) => e.copyWith(usedThisTurn: false, ashSealed: false))
        .toList();

    if (runState.hasRelic('plague_censer')) {
      enemyPoison = 3;
    }
  }

  final RunState runState;
  final EnemySpec enemySpec;
  final Random _rng;

  late final int enemyMaxHp;
  late int enemyHp;
  int enemyShield = 0;
  int enemyBurn = 0;
  int enemyPoison = 0;
  int enemyChill = 0;
  int enemyWeak = 0;
  int enemyCurse = 0;
  bool bossInPhaseTwo = false;

  int playerShield = 0;
  int playerPoison = 0;
  late int maxAether;
  late int aether;
  int freeSwapsRemaining = 1;
  int alembicPressure = 0;
  bool crimsonArcRefundedThisTurn = false;
  int turnNumber = 1;
  CombatStatus status = CombatStatus.ongoing;

  late List<SatchelItem> battleItems;
  SatchelCoord? selectedCoord;
  ChainPlan? previewPlan;
  int _intentIndex = 0;
  final Set<ReactionType> newlyDiscoveredReactions = {};

  EnemyIntent get currentIntent {
    final list = (bossInPhaseTwo && enemySpec.phaseTwoIntents.isNotEmpty)
        ? enemySpec.phaseTwoIntents
        : enemySpec.intents;
    final raw = list[_intentIndex % list.length];
    return raw.scaledBy(runState.diffConfig.enemyDmgMultiplier);
  }

  bool get isMagnumOpusReady => alembicPressure >= 100;

  void selectSlot(SatchelCoord coord) {
    if (status != CombatStatus.ongoing) return;
    if (selectedCoord == coord) {
      selectedCoord = null;
      previewPlan = null;
      return;
    }
    final plan = ReactionResolver.planChain(
      items: battleItems,
      cursedTiles: runState.cursedTiles,
      startCoord: coord,
      enemyShield: enemyShield,
      enemyPoison: enemyPoison,
      enemyChill: enemyChill,
      relicIds: runState.relicIds,
      crimsonArcRefundAvailable: !crimsonArcRefundedThisTurn,
    );
    if (plan.startCoord == null) {
      selectedCoord = null;
      previewPlan = null;
      return;
    }
    selectedCoord = coord;
    previewPlan = plan;
  }

  void clearSelection() {
    selectedCoord = null;
    previewPlan = null;
  }

  bool canCommitSelected() =>
      status == CombatStatus.ongoing &&
      previewPlan != null &&
      previewPlan!.startCoord != null &&
      aether >= 1;

  ChainPlan? commitSelectedChain() {
    if (!canCommitSelected()) return null;
    final plan = previewPlan!;
    aether -= 1;

    _applyPlan(plan, markUsed: true);
    selectedCoord = null;
    previewPlan = null;
    return plan;
  }

  ChainPlan? commitMagnumOpus() {
    if (status != CombatStatus.ongoing || !isMagnumOpusReady) return null;
    alembicPressure = 0;
    final plan = ReactionResolver.planMagnumOpus(
      items: battleItems,
      cursedTiles: runState.cursedTiles,
      enemyShield: enemyShield,
      enemyPoison: enemyPoison,
      enemyChill: enemyChill,
      relicIds: runState.relicIds,
      crimsonArcRefundAvailable: !crimsonArcRefundedThisTurn,
    );
    _applyPlan(plan, markUsed: false);
    // Refresh all items so player can chain again!
    battleItems = battleItems
        .map((i) => i.copyWith(usedThisTurn: false))
        .toList();
    selectedCoord = null;
    previewPlan = null;
    return plan;
  }

  void _applyPlan(ChainPlan plan, {required bool markUsed}) {
    if (markUsed) {
      battleItems = battleItems
          .map(
            (i) => plan.visitedCoords.contains(i.coord)
                ? i.copyWith(usedThisTurn: true)
                : i,
          )
          .toList();
    }

    // Break any Ash Seals touched by a reaction
    if (plan.brokenSealCoords.isNotEmpty) {
      battleItems = battleItems
          .map(
            (i) => plan.brokenSealCoords.contains(i.coord)
                ? i.copyWith(ashSealed: false)
                : i,
          )
          .toList();
    }

    for (final r in plan.triggeredReactions) {
      if (r != ReactionType.resonance) {
        if (!runState.discoveredReactions.contains(r)) {
          newlyDiscoveredReactions.add(r);
          runState.discoveredReactions = {
            ...runState.discoveredReactions,
            r,
          };
        }
      }
    }

    // Corrosive Bile shreds enemy shield BEFORE damage lands
    if (plan.shredEnemyShield) {
      enemyShield = 0;
    }

    // Status effects
    enemyBurn += plan.totalBurn;
    enemyPoison += plan.totalPoison;
    enemyChill += plan.totalChill;
    enemyWeak += plan.totalWeak;
    enemyCurse += plan.totalCurse;

    // Curse amplifies incoming direct/piercing damage by +25%
    final curseMult = enemyCurse > 0 ? 1.25 : 1.0;

    // Normal damage hits enemy shield first
    final dmg = (plan.totalDamage * curseMult).round();
    if (dmg > 0) {
      final absorbed = min(enemyShield, dmg);
      enemyShield -= absorbed;
      final hpHit = dmg - absorbed;
      enemyHp = max(0, enemyHp - hpHit);
    }

    // Piercing damage bypasses enemy shield completely
    final pierce = (plan.totalPiercingDamage * curseMult).round();
    if (pierce > 0) {
      enemyHp = max(0, enemyHp - pierce);
    }

    // Player shield & heal
    playerShield += plan.totalShield;
    if (plan.totalHeal > 0) {
      runState.hp = min(runState.maxHp, runState.hp + plan.totalHeal);
    }

    // Aether refund (Crimson Arc once per turn)
    if (plan.aetherRefund > 0 && !crimsonArcRefundedThisTurn) {
      crimsonArcRefundedThisTurn = true;
      aether += plan.aetherRefund;
    }

    // Alembic pressure (0..100)
    if (!plan.isMagnumOpus) {
      alembicPressure = min(100, alembicPressure + plan.pressureGain);
    }

    // Check Boss Phase II transition on Eclipse difficulty (<= 50% HP)
    if (enemyHp > 0 &&
        enemySpec.isBoss &&
        enemySpec.phaseTwoIntents.isNotEmpty &&
        runState.diffConfig.bossPhaseTwoEnabled &&
        !bossInPhaseTwo &&
        enemyHp <= (enemyMaxHp * 0.5).ceil()) {
      bossInPhaseTwo = true;
      enemyShield += 28;
      _intentIndex = 0;
    }

    if (enemyHp <= 0) {
      _handleVictory();
    }
  }

  /// Swaps two satchel slots during combat. Uses free swap first, else 1 Aether.
  bool swapSlots(SatchelCoord a, SatchelCoord b) {
    if (status != CombatStatus.ongoing || a == b) return false;
    if (runState.cursedTiles.contains(a) || runState.cursedTiles.contains(b)) {
      return false;
    }
    if (freeSwapsRemaining <= 0 && aether < 1) return false;

    final idxA = battleItems.indexWhere((i) => i.coord == a);
    final idxB = battleItems.indexWhere((i) => i.coord == b);
    if (idxA == -1 && idxB == -1) return false;

    final itemA = idxA >= 0 ? battleItems[idxA] : null;
    final itemB = idxB >= 0 ? battleItems[idxB] : null;
    if ((itemA?.ashSealed ?? false) || (itemB?.ashSealed ?? false)) {
      return false;
    }

    if (freeSwapsRemaining > 0) {
      freeSwapsRemaining--;
    } else {
      aether--;
    }

    if (idxA >= 0) {
      battleItems[idxA] = battleItems[idxA].copyWith(col: b.col, row: b.row);
    }
    if (idxB >= 0) {
      battleItems[idxB] = battleItems[idxB].copyWith(col: a.col, row: a.row);
    }
    selectedCoord = null;
    previewPlan = null;
    return true;
  }

  EnemyTurnReport endPlayerTurn() {
    selectedCoord = null;
    previewPlan = null;

    // 1. Tick Burn & Poison on enemy
    var burnDmg = 0;
    if (enemyBurn > 0) {
      burnDmg = enemyBurn;
      enemyHp = max(0, enemyHp - burnDmg);
      enemyBurn = max(0, enemyBurn - 1);
    }
    var poisonDmg = 0;
    if (enemyPoison > 0 && enemyHp > 0) {
      poisonDmg = enemyPoison;
      enemyHp = max(0, enemyHp - poisonDmg);
      enemyPoison = max(0, enemyPoison - 1);
    }

    final executedIntent = currentIntent;

    if (enemyHp <= 0) {
      _handleVictory();
      return EnemyTurnReport(
        burnTickDamage: burnDmg,
        poisonTickDamage: poisonDmg,
        enemyDefeatedByDots: true,
        enemyIntent: executedIntent,
        totalHpLost: 0,
        shieldBlocked: 0,
        shieldBroken: false,
        enemyShieldGained: 0,
        poisonAppliedToPlayer: 0,
        ashSealedCoord: null,
      );
    }

    // 2. Execute enemy telegraphed intent
    final weakMult = enemyWeak > 0 ? 0.75 : 1.0;
    final chillMult = enemyChill > 0 ? 0.80 : 1.0;
    final dmgMult = weakMult * chillMult;

    var hpLost = 0;
    var blocked = 0;
    var brokeShield = false;
    if (executedIntent.damage > 0) {
      for (var h = 0; h < executedIntent.hits; h++) {
        final hitDmg = max(1, (executedIntent.damage * dmgMult).round());
        final abs = min(playerShield, hitDmg);
        playerShield -= abs;
        blocked += abs;
        if (abs > 0 && playerShield == 0 && hitDmg > abs) {
          brokeShield = true;
        }
        final rem = hitDmg - abs;
        if (rem > 0) {
          runState.hp = max(0, runState.hp - rem);
          hpLost += rem;
        }
      }
    }

    if (executedIntent.shield > 0) {
      enemyShield += executedIntent.shield;
    }

    if (executedIntent.poison > 0) {
      playerPoison += executedIntent.poison;
    }

    // Player poison tick at end of turn
    if (playerPoison > 0 && runState.hp > 0) {
      final pDmg = playerPoison;
      runState.hp = max(0, runState.hp - pDmg);
      hpLost += pDmg;
      playerPoison = max(0, playerPoison - 1);
    }

    // Difficulty III & IV Mechanic: Ash Seal on Elites/Bosses every 3rd turn
    SatchelCoord? sealedCoord;
    if (runState.diffConfig.enablesAshSeal &&
        (enemySpec.isElite || enemySpec.isBoss) &&
        turnNumber % 3 == 0) {
      final candidates = battleItems.where((i) => !i.ashSealed).toList();
      if (candidates.isNotEmpty) {
        final pick = candidates[_rng.nextInt(candidates.length)];
        battleItems = battleItems
            .map((i) => i.uid == pick.uid ? i.copyWith(ashSealed: true) : i)
            .toList();
        sealedCoord = pick.coord;
      }
    }

    // 3. Advance debuffs & prepare next player turn
    enemyWeak = max(0, enemyWeak - 1);
    enemyChill = max(0, enemyChill - 1);
    enemyCurse = max(0, enemyCurse - 1);
    _intentIndex++;
    turnNumber++;

    if (runState.hp <= 0) {
      status = CombatStatus.defeat;
    } else {
      playerShield = 0;
      aether = maxAether;
      freeSwapsRemaining = 1;
      crimsonArcRefundedThisTurn = false;
      battleItems = battleItems
          .map((i) => i.copyWith(usedThisTurn: false))
          .toList();
    }

    return EnemyTurnReport(
      burnTickDamage: burnDmg,
      poisonTickDamage: poisonDmg,
      enemyDefeatedByDots: false,
      enemyIntent: executedIntent,
      totalHpLost: hpLost,
      shieldBlocked: blocked,
      shieldBroken: brokeShield,
      enemyShieldGained: executedIntent.shield,
      poisonAppliedToPlayer: executedIntent.poison,
      ashSealedCoord: sealedCoord,
    );
  }

  void _handleVictory() {
    if (status == CombatStatus.victory) return;
    status = CombatStatus.victory;
    final diff = runState.diffConfig;
    final gold = (enemySpec.goldReward * diff.goldMultiplier).round();
    runState.gold += gold;
    runState.score += (enemySpec.scoreValue * diff.scoreMultiplier).round();
    if (runState.hasRelic('blood_chalice')) {
      runState.hp = min(runState.maxHp, runState.hp + 7);
    }
  }
}
