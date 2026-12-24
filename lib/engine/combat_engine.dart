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
    required this.wasFrozenSkipped,
    required this.totalHpLost,
    required this.shieldBlocked,
    required this.shieldBroken,
    required this.enemyShieldGained,
    required this.enemyHealedAmount,
    required this.poisonAppliedToPlayer,
    required this.ashSealedCoord,
    required this.burnedBottleNameTr,
    required this.traitEventTr,
  });

  final int burnTickDamage;
  final int poisonTickDamage;
  final bool enemyDefeatedByDots;
  final EnemyIntent enemyIntent;
  final bool wasFrozenSkipped;
  final int totalHpLost;
  final int shieldBlocked;
  final bool shieldBroken;
  final int enemyShieldGained;
  final int enemyHealedAmount;
  final int poisonAppliedToPlayer;
  final SatchelCoord? ashSealedCoord;
  final String? burnedBottleNameTr;
  final String? traitEventTr;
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
    aether = maxAether + (runState.hasRelic('cracked_hourglass') ? 1 : 0);

    // Sync battleItems with persistent runState flasks (clear per-battle Ash Seals)
    battleItems = runState.satchelItems
        .where((e) => !e.isEmpty)
        .map((e) => e.copyWith(ashSealed: false))
        .toList();

    if (runState.hasRelic('plague_censer') &&
        !enemySpec.immunities.contains(ElementType.venom)) {
      enemyPoison = 3;
    }
    if (enemySpec.trait == EnemyTrait.flameHalo) {
      enemyFlameHaloActive = true;
    }
  }

  final RunState runState;
  final EnemySpec enemySpec;
  final Random _rng;

  late final int enemyMaxHp;
  late int enemyHp;
  int enemyShield = 0;

  // Enemy element primers & statuses
  int enemySoaked = 0;
  int enemyOiled = 0;
  int enemyBurn = 0;
  int enemyPoison = 0;
  int enemyChill = 0;
  bool enemyFrozen = false;
  int enemyShocked = 0;
  int enemyBlighted = 0;
  int enemyCurse = 0;
  bool enemyFlameHaloActive = false;
  ElementType? enemyAdaptiveResist;
  int enemyBonusAtkNextTurn = 0;
  bool bossInPhaseTwo = false;

  // Player combat resources (strictly 3 actions/turn baseline)
  int playerShield = 0;
  int playerPoison = 0;
  late int maxAether;
  late int aether;
  int freeSwapsRemaining = 1;
  int alembicPressure = 0;
  int positiveReactionsThisTurn = 0;
  bool plasmaRefundedThisTurn = false;
  bool firstSingleHitEvadedThisTurn = false;
  ElementType? lastElementUsedByPlayer;
  int masterSynthesisGoldEarned = 0;
  int turnNumber = 1;
  CombatStatus status = CombatStatus.ongoing;

  late List<SatchelItem> battleItems;
  SatchelCoord? selectedCoord;
  CastPlan? previewPlan;
  int _intentIndex = 0;
  final Set<ReactionType> newlyDiscoveredReactions = {};

  bool get hasUsableFlask => battleItems.any(
        (i) => !i.isEmpty && !i.ashSealed && !runState.cursedTiles.contains(i.coord),
      );

  bool get isMagnumOpusReady => alembicPressure >= 100;

  Set<ElementType> get activeWeaknesses =>
      enemySpec.activeWeaknesses(phaseTwo: bossInPhaseTwo);

  Set<ElementType> get activeResistances => {
        ...enemySpec.activeResistances(phaseTwo: bossInPhaseTwo),
        ?enemyAdaptiveResist,
      };

  Set<ElementType> get activeImmunities =>
      enemySpec.activeImmunities(phaseTwo: bossInPhaseTwo);

  EnemyCombatSnapshot snapshotEnemy() => EnemyCombatSnapshot(
        spec: enemySpec,
        phaseTwo: bossInPhaseTwo,
        hp: enemyHp,
        maxHp: enemyMaxHp,
        shield: enemyShield,
        soaked: enemySoaked,
        oiled: enemyOiled,
        burn: enemyBurn,
        poison: enemyPoison,
        chill: enemyChill,
        frozen: enemyFrozen,
        curse: enemyCurse,
        blighted: enemyBlighted,
        shocked: enemyShocked,
        adaptiveResist: enemyAdaptiveResist,
        flameHaloActive: enemyFlameHaloActive,
        firstSingleHitEvadedThisTurn: firstSingleHitEvadedThisTurn,
      );

  EnemyIntent get currentIntent {
    final list = (bossInPhaseTwo && enemySpec.phaseTwoIntents.isNotEmpty)
        ? enemySpec.phaseTwoIntents
        : enemySpec.intents;
    final raw = list[_intentIndex % list.length];
    final scaled = raw.scaledBy(runState.diffConfig.enemyDmgMultiplier);

    var bonus = enemyBonusAtkNextTurn;
    if (enemySpec.trait == EnemyTrait.emberMantle && enemyBurn > 0) {
      bonus += 4;
    }
    if (enemySpec.trait == EnemyTrait.flameHalo && enemyFlameHaloActive) {
      bonus += 5;
    }
    if (scaled.damage > 0 && bonus > 0) {
      return EnemyIntent(
        type: scaled.type,
        labelTr: scaled.labelTr,
        damage: scaled.damage + bonus,
        hits: scaled.hits,
        shield: scaled.shield,
        poison: scaled.poison,
        appliesAshSeal: scaled.appliesAshSeal,
      );
    }
    return scaled;
  }

  void selectSlot(SatchelCoord coord) {
    if (status != CombatStatus.ongoing) return;
    if (selectedCoord == coord) {
      selectedCoord = null;
      previewPlan = null;
      return;
    }
    final plan = ReactionResolver.planCast(
      items: battleItems,
      cursedTiles: runState.cursedTiles,
      coord: coord,
      enemy: snapshotEnemy(),
      relicIds: runState.relicIds,
      plasmaRefundAvailable: !plasmaRefundedThisTurn,
      positiveReactionsThisTurn: positiveReactionsThisTurn,
    );
    if (plan == null) {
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
      aether >= 1;

  CastPlan? commitSelectedCast() {
    if (!canCommitSelected()) return null;
    // Re-plan right before committing to guarantee fresh state
    final coord = selectedCoord!;
    final plan = ReactionResolver.planCast(
      items: battleItems,
      cursedTiles: runState.cursedTiles,
      coord: coord,
      enemy: snapshotEnemy(),
      relicIds: runState.relicIds,
      plasmaRefundAvailable: !plasmaRefundedThisTurn,
      positiveReactionsThisTurn: positiveReactionsThisTurn,
    );
    if (plan == null) return null;

    aether -= 1;
    _consumeBottleCharge(plan.itemUid!);
    _applyCastPlan(plan);

    selectedCoord = null;
    previewPlan = null;
    return plan;
  }

  /// Emergency 0-flask fallback so the game never soft-locks if every bottle breaks.
  CastPlan? commitEmergencySpark() {
    if (status != CombatStatus.ongoing || hasUsableFlask || aether < 1) {
      return null;
    }
    aether -= 1;
    final plan = ReactionResolver.planEmergencySpark();
    _applyCastPlan(plan);
    selectedCoord = null;
    previewPlan = null;
    return plan;
  }

  /// Magnum Opus (Büyük Dönüşüm): 0 Aether, 0 Charges!
  CastPlan? commitMagnumOpus() {
    if (status != CombatStatus.ongoing || !isMagnumOpusReady) return null;
    alembicPressure = 0;
    final plan = ReactionResolver.planMagnumOpus(
      items: battleItems,
      enemy: snapshotEnemy(),
      relicIds: runState.relicIds,
    );
    // Purify player poison & unseal all Ash Seals
    playerPoison = 0;
    battleItems = battleItems.map((i) => i.copyWith(ashSealed: false)).toList();
    _applyCastPlan(plan);
    selectedCoord = null;
    previewPlan = null;
    return plan;
  }

  void _consumeBottleCharge(String uid) {
    final nextBattle = <SatchelItem>[];
    for (final item in battleItems) {
      if (item.uid == uid) {
        final remaining = item.charges - 1;
        if (remaining > 0) {
          nextBattle.add(item.copyWith(charges: remaining));
        }
      } else {
        nextBattle.add(item);
      }
    }
    battleItems = nextBattle;

    // Persist finite charges permanently into RunState!
    final runIdx = runState.satchelItems.indexWhere((i) => i.uid == uid);
    if (runIdx >= 0) {
      final cur = runState.satchelItems[runIdx];
      final remaining = cur.charges - 1;
      if (remaining > 0) {
        runState.satchelItems[runIdx] = cur.copyWith(charges: remaining);
      } else {
        runState.satchelItems.removeAt(runIdx);
      }
    }
  }

  void _applyCastPlan(CastPlan plan) {
    if (plan.element != null && !plan.isMagnumOpus && !plan.isEmergencySpark) {
      lastElementUsedByPlayer = plan.element;
    }

    // Track newly discovered positive & negative reactions
    for (final r in plan.triggeredReactions) {
      if (!runState.discoveredReactions.contains(r)) {
        newlyDiscoveredReactions.add(r);
        runState.discoveredReactions = {
          ...runState.discoveredReactions,
          r,
        };
      }
    }

    if (plan.evadedBySwarm) {
      firstSingleHitEvadedThisTurn = true;
    }

    // Break an Ash Seal when triggering any positive reaction (or Magnum Opus)
    if (plan.breaksAshSeal) {
      final sealedIdx = battleItems.indexWhere((i) => i.ashSealed);
      if (sealedIdx >= 0) {
        battleItems[sealedIdx] = battleItems[sealedIdx].copyWith(ashSealed: false);
      }
    }

    // Status clears from sequential reactions / anti-synergies
    if (plan.clearsBurn) enemyBurn = 0;
    if (plan.clearsOil) enemyOiled = 0;
    if (plan.clearsSoaked) enemySoaked = 0;
    if (plan.clearsChillAndFreeze) {
      enemyChill = 0;
      enemyFrozen = false;
    }
    if (plan.halvesPoison) {
      enemyPoison = (enemyPoison / 2).floor();
    }
    if (plan.clearsFlameHalo) {
      enemyFlameHaloActive = false;
    }

    // Shield shredding BEFORE damage
    if (plan.shredsAllShield) {
      enemyShield = 0;
    } else if (plan.halvesEnemyShield && enemyShield > 0) {
      enemyShield = (enemyShield / 2).floor();
    }

    // Apply status deltas
    enemyBurn += plan.burnDelta;
    enemyPoison += plan.poisonDelta;
    enemyChill += plan.chillDelta;
    enemyCurse += plan.curseDelta;
    if (plan.soakedTurnsToSet > 0) {
      enemySoaked = max(enemySoaked, plan.soakedTurnsToSet);
    }
    if (plan.oiledTurnsToSet > 0) {
      enemyOiled = max(enemyOiled, plan.oiledTurnsToSet);
    }
    if (plan.appliesFreeze) enemyFrozen = true;
    if (plan.appliesShock) enemyShocked = max(enemyShocked, 1);
    if (plan.appliesBlight) enemyBlighted = max(enemyBlighted, 2);

    // Immunity / trait enemy responses
    if (plan.enemySelfHealOnImmune > 0) {
      enemyHp = min(enemyMaxHp, enemyHp + plan.enemySelfHealOnImmune);
    }
    if (plan.enemyBonusShieldOnTrait > 0) {
      enemyShield += plan.enemyBonusShieldOnTrait;
    }
    if (plan.enemyOverchargeBonusAtk > 0) {
      enemyBonusAtkNextTurn += plan.enemyOverchargeBonusAtk;
    }

    // Direct damage hits enemy shield first
    if (plan.totalDamage > 0) {
      final absorbed = min(enemyShield, plan.totalDamage);
      enemyShield -= absorbed;
      final hpHit = plan.totalDamage - absorbed;
      enemyHp = max(0, enemyHp - hpHit);
    }

    // Piercing damage ignores shield
    if (plan.totalPiercingDamage > 0) {
      enemyHp = max(0, enemyHp - plan.totalPiercingDamage);
    }

    // Player shield & heal
    playerShield += plan.totalShield;
    if (plan.totalHeal > 0) {
      runState.hp = min(runState.maxHp, runState.hp + plan.totalHeal);
    }

    // Reflected damage (Thorny Shell / Mirror Ward)
    if (plan.reflectedDamageToPlayer > 0) {
      final ref = plan.reflectedDamageToPlayer;
      final abs = min(playerShield, ref);
      playerShield -= abs;
      final rem = ref - abs;
      if (rem > 0) {
        runState.hp = max(0, runState.hp - rem);
      }
    }

    // Plasma Spark bonus Aether (once per turn)
    if (plan.aetherRefund > 0 && !plasmaRefundedThisTurn) {
      plasmaRefundedThisTurn = true;
      aether += plan.aetherRefund;
    }

    // Master Synthesis tracking (2+ positive reactions in 1 turn)
    if (plan.hasPositiveReaction) {
      positiveReactionsThisTurn++;
      if (plan.triggersMasterSynthesis) {
        masterSynthesisGoldEarned += 10;
      }
    }

    // Alembic Pressure (0..100, drops -15 on anti-synergy!)
    if (!plan.isMagnumOpus) {
      alembicPressure = (alembicPressure + plan.pressureDelta).clamp(0, 100);
    }

    // Check Boss Phase II transition (<= 50% HP on Eclipse or Eclipse boss itself)
    if (enemyHp > 0 &&
        enemySpec.isBoss &&
        enemySpec.phaseTwoIntents.isNotEmpty &&
        (runState.diffConfig.bossPhaseTwoEnabled ||
            enemySpec.trait == EnemyTrait.eclipseCycle) &&
        !bossInPhaseTwo &&
        enemyHp <= (enemyMaxHp * 0.5).ceil()) {
      bossInPhaseTwo = true;
      enemyShield += 24;
      _intentIndex = 0;
    }

    if (runState.hp <= 0) {
      status = CombatStatus.defeat;
    } else if (enemyHp <= 0) {
      _handleVictory();
    }
  }

  /// Swaps two satchel slots during combat (updates both battle & persistent satchel).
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
      final rIdx = runState.satchelItems.indexWhere((i) => i.uid == itemA!.uid);
      if (rIdx >= 0) {
        runState.satchelItems[rIdx] =
            runState.satchelItems[rIdx].copyWith(col: b.col, row: b.row);
      }
    }
    if (idxB >= 0) {
      battleItems[idxB] = battleItems[idxB].copyWith(col: a.col, row: a.row);
      final rIdx = runState.satchelItems.indexWhere((i) => i.uid == itemB!.uid);
      if (rIdx >= 0) {
        runState.satchelItems[rIdx] =
            runState.satchelItems[rIdx].copyWith(col: a.col, row: a.row);
      }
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
      final blightMult = enemyBlighted > 0 ? 1.35 : 1.0;
      poisonDmg = (enemyPoison * blightMult).round();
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
        wasFrozenSkipped: false,
        totalHpLost: 0,
        shieldBlocked: 0,
        shieldBroken: false,
        enemyShieldGained: 0,
        enemyHealedAmount: 0,
        poisonAppliedToPlayer: 0,
        ashSealedCoord: null,
        burnedBottleNameTr: null,
        traitEventTr: null,
      );
    }

    // 2. Check Freeze (Solid Freeze interrupts normal enemies; halves Elite/Boss!)
    var wasFrozenSkipped = false;
    var frozenDmgMult = 1.0;
    if (enemyFrozen) {
      if (!enemySpec.isBoss && !enemySpec.isElite) {
        wasFrozenSkipped = true;
      } else {
        frozenDmgMult = 0.50;
      }
      enemyFrozen = false;
    }

    final shockMult = enemyShocked > 0 ? 0.70 : 1.0;
    final chillMult = enemyChill > 0 ? 0.80 : 1.0;
    final dmgMult = frozenDmgMult * shockMult * chillMult;

    var hpLost = 0;
    var blocked = 0;
    var brokeShield = false;
    var shieldGained = 0;
    var poisonApplied = 0;
    var enemyHealed = 0;
    String? burnedBottleName;
    String? traitEvent;

    if (!wasFrozenSkipped) {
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

      // Shocked enemies cannot gain shield this turn!
      if (executedIntent.shield > 0 && enemyShocked == 0) {
        enemyShield += executedIntent.shield;
        shieldGained += executedIntent.shield;
      }

      if (executedIntent.poison > 0) {
        playerPoison += executedIntent.poison;
        poisonApplied += executedIntent.poison;
      }
    } else {
      traitEvent = 'DONDU! Düşman turunu kaybetti!';
    }

    // 3. End-of-turn Enemy Trait Triggers
    if (!wasFrozenSkipped) {
      switch (enemySpec.trait) {
        case EnemyTrait.bloodRegen:
          if (enemyBlighted > 0) {
            traitEvent = 'VEBA! Sülük Toplayıcı iyileşemedi!';
          } else {
            final amt = enemyBurn > 0 ? 5 : 10;
            enemyHp = min(enemyMaxHp, enemyHp + amt);
            enemyHealed += amt;
            traitEvent = 'Kan Emici: +$amt Can yeniledi!';
          }
        case EnemyTrait.heavyCrust:
          if (enemyShield > 0 && enemyShocked == 0) {
            enemyShield += 4;
            shieldGained += 4;
          }
        case EnemyTrait.flameHalo:
          if (turnNumber % 2 == 0 && !enemyFlameHaloActive) {
            enemyFlameHaloActive = true;
            traitEvent = 'Malakor Alev Halesi açtı (+5 Saldırı — Su ile söndür!)';
          }
        case EnemyTrait.venomTotem:
          if (turnNumber % 2 == 0) {
            playerPoison += 3;
            poisonApplied += 3;
            if (enemyShocked == 0) {
              enemyShield += 10;
              shieldGained += 10;
            }
            traitEvent = 'Zehirli Totem: +3 Zehir & +10 Kalkan!';
          }
        case EnemyTrait.adaptiveBrew:
          if (lastElementUsedByPlayer != null) {
            enemyAdaptiveResist = lastElementUsedByPlayer;
            traitEvent =
                'Vespera ${enemyAdaptiveResist!.labelTr} elementine 1 tur Direnç kazandı!';
          }
        case EnemyTrait.bottleBurner:
          if (turnNumber % 2 == 0 && battleItems.isNotEmpty) {
            final targets = battleItems.where((i) => i.charges > 0).toList();
            if (targets.isNotEmpty) {
              final pick = targets[_rng.nextInt(targets.length)];
              burnedBottleName = pick.spec.name;
              _consumeBottleCharge(pick.uid);
              traitEvent = 'Şişe Hırsızı: $burnedBottleName -1 Şarj yandı!';
            }
          }
        default:
          break;
      }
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
        turnNumber % 3 == 0 &&
        !wasFrozenSkipped) {
      final candidates = battleItems.where((i) => !i.ashSealed).toList();
      if (candidates.isNotEmpty) {
        final pick = candidates[_rng.nextInt(candidates.length)];
        battleItems = battleItems
            .map((i) => i.uid == pick.uid ? i.copyWith(ashSealed: true) : i)
            .toList();
        sealedCoord = pick.coord;
      }
    }

    // 4. Advance timers & prepare next player turn
    enemySoaked = max(0, enemySoaked - 1);
    enemyOiled = max(0, enemyOiled - 1);
    enemyChill = max(0, enemyChill - 1);
    enemyShocked = max(0, enemyShocked - 1);
    enemyBlighted = max(0, enemyBlighted - 1);
    enemyCurse = max(0, enemyCurse - 1);
    enemyBonusAtkNextTurn = 0;

    _intentIndex++;
    turnNumber++;

    if (runState.hp <= 0) {
      status = CombatStatus.defeat;
    } else {
      playerShield = 0;
      aether = maxAether;
      freeSwapsRemaining = 1;
      positiveReactionsThisTurn = 0;
      plasmaRefundedThisTurn = false;
      firstSingleHitEvadedThisTurn = false;
    }

    return EnemyTurnReport(
      burnTickDamage: burnDmg,
      poisonTickDamage: poisonDmg,
      enemyDefeatedByDots: false,
      enemyIntent: executedIntent,
      wasFrozenSkipped: wasFrozenSkipped,
      totalHpLost: hpLost,
      shieldBlocked: blocked,
      shieldBroken: brokeShield,
      enemyShieldGained: shieldGained,
      enemyHealedAmount: enemyHealed,
      poisonAppliedToPlayer: poisonApplied,
      ashSealedCoord: sealedCoord,
      burnedBottleNameTr: burnedBottleName,
      traitEventTr: traitEvent,
    );
  }

  void _handleVictory() {
    if (status == CombatStatus.victory) return;
    status = CombatStatus.victory;
    final diff = runState.diffConfig;
    final gold = (enemySpec.goldReward * diff.goldMultiplier).round() +
        masterSynthesisGoldEarned +
        (runState.hasRelic('blood_chalice') ? 10 : 0);
    runState.gold += gold;
    runState.score += (enemySpec.scoreValue * diff.scoreMultiplier).round() +
        masterSynthesisGoldEarned * 5;
    if (runState.hasRelic('blood_chalice')) {
      runState.hp = min(runState.maxHp, runState.hp + 8);
    }
  }
}
