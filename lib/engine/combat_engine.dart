import 'dart:math';

import '../models/alchemy_models.dart';
import '../models/enemy_models.dart';
import '../models/run_models.dart';
import 'reaction_resolver.dart';

enum CombatStatus { ongoing, victory, defeat }

class CombatEnemy {
  CombatEnemy({
    required this.index,
    required this.spec,
    required this.maxHp,
    required int startingShield,
    this.isSidekick = false,
  })  : hp = maxHp,
        shield = startingShield {
    if (spec.trait == EnemyTrait.flameHalo) {
      flameHaloActive = true;
    }
  }

  final int index;
  final EnemySpec spec;
  final int maxHp;
  final bool isSidekick;

  int hp;
  int shield;
  int soaked = 0;
  int oiled = 0;
  int burn = 0;
  int poison = 0;
  int chill = 0;
  bool frozen = false;
  int shocked = 0;
  int blighted = 0;
  int curse = 0;
  bool flameHaloActive = false;
  ElementType? adaptiveResist;
  int bonusAtkNextTurn = 0;
  bool bossInPhaseTwo = false;
  bool firstSingleHitEvadedThisTurn = false;
  int intentIndex = 0;

  bool get isAlive => hp > 0;

  Set<ElementType> get activeWeaknesses =>
      spec.activeWeaknesses(phaseTwo: bossInPhaseTwo);

  Set<ElementType> get activeResistances => {
        ...spec.activeResistances(phaseTwo: bossInPhaseTwo),
        ?adaptiveResist,
      };

  Set<ElementType> get activeImmunities =>
      spec.activeImmunities(phaseTwo: bossInPhaseTwo);

  EnemyCombatSnapshot snapshot() => EnemyCombatSnapshot(
        spec: spec,
        phaseTwo: bossInPhaseTwo,
        hp: hp,
        maxHp: maxHp,
        shield: shield,
        soaked: soaked,
        oiled: oiled,
        burn: burn,
        poison: poison,
        chill: chill,
        frozen: frozen,
        curse: curse,
        blighted: blighted,
        shocked: shocked,
        adaptiveResist: adaptiveResist,
        flameHaloActive: flameHaloActive,
        firstSingleHitEvadedThisTurn: firstSingleHitEvadedThisTurn,
      );

  EnemyIntent currentIntent(double dmgMult) {
    final list = (bossInPhaseTwo && spec.phaseTwoIntents.isNotEmpty)
        ? spec.phaseTwoIntents
        : spec.intents;
    final raw = list[intentIndex % list.length];
    final sidekickDmgMult = isSidekick ? 0.80 : 1.0;
    final scaled = raw.scaledBy(dmgMult * sidekickDmgMult);

    var bonus = bonusAtkNextTurn;
    if (spec.trait == EnemyTrait.emberMantle && burn > 0) bonus += 4;
    if (spec.trait == EnemyTrait.flameHalo && flameHaloActive) bonus += 5;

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
}

class SecondaryHitOutcome {
  const SecondaryHitOutcome({
    required this.enemyIndex,
    required this.damage,
    required this.isChainLightning,
    required this.killed,
    this.appliedBurn = 0,
    this.appliedPoison = 0,
    this.appliedShock = false,
    this.appliedBlight = false,
  });

  final int enemyIndex;
  final int damage;
  final bool isChainLightning;
  final bool killed;
  final int appliedBurn;
  final int appliedPoison;
  final bool appliedShock;
  final bool appliedBlight;
}

class CastExecutionResult {
  const CastExecutionResult({
    required this.plan,
    required this.primaryEnemyIndex,
    required this.primaryKilled,
    required this.secondaryHits,
    required this.totalDamageDealt,
  });

  final CastPlan plan;
  final int primaryEnemyIndex;
  final bool primaryKilled;
  final List<SecondaryHitOutcome> secondaryHits;
  final int totalDamageDealt;
}

class EnemyActionOutcome {
  const EnemyActionOutcome({
    required this.enemyIndex,
    required this.enemyNameTr,
    required this.burnTickDamage,
    required this.poisonTickDamage,
    required this.diedByDots,
    required this.wasFrozenSkipped,
    required this.intent,
    required this.hpLost,
    required this.shieldBlocked,
    required this.enemyShieldGained,
    required this.enemyHealedAmount,
    required this.poisonApplied,
    required this.ashSealedCoord,
    required this.traitEventTr,
  });

  final int enemyIndex;
  final String enemyNameTr;
  final int burnTickDamage;
  final int poisonTickDamage;
  final bool diedByDots;
  final bool wasFrozenSkipped;
  final EnemyIntent intent;
  final int hpLost;
  final int shieldBlocked;
  final int enemyShieldGained;
  final int enemyHealedAmount;
  final int poisonApplied;
  final SatchelCoord? ashSealedCoord;
  final String? traitEventTr;
}

class EnemyTurnReport {
  const EnemyTurnReport({
    required this.outcomes,
    required this.allEnemiesDefeatedByDots,
    required this.totalHpLost,
    required this.totalShieldBlocked,
    required this.ashSealedCoord,
    required this.summaryEventTr,
  });

  final List<EnemyActionOutcome> outcomes;
  final bool allEnemiesDefeatedByDots;
  final int totalHpLost;
  final int totalShieldBlocked;
  final SatchelCoord? ashSealedCoord;
  final String? summaryEventTr;

  bool get enemyDefeatedByDots => allEnemiesDefeatedByDots;
  bool get wasFrozenSkipped =>
      outcomes.isNotEmpty && outcomes.every((o) => o.wasFrozenSkipped);
  int get shieldBlocked => totalShieldBlocked;
  int get enemyShieldGained =>
      outcomes.fold(0, (sum, o) => sum + o.enemyShieldGained);
  int get enemyHealedAmount =>
      outcomes.fold(0, (sum, o) => sum + o.enemyHealedAmount);
  String? get traitEventTr => summaryEventTr;
}

class CombatEngine {
  CombatEngine({
    required this.runState,
    List<EnemySpec>? enemySpecs,
    EnemySpec? enemySpec,
    Random? random,
  }) : _rng = random ?? Random() {
    final specs = enemySpecs ?? (enemySpec != null ? [enemySpec] : [EnemyCatalog.all.first]);
    final diff = runState.diffConfig;
    final stormHpMult =
        runState.dailyMutator == DailyMutator.stormNight ? 1.20 : 1.0;

    enemies = <CombatEnemy>[];
    for (var i = 0; i < specs.length; i++) {
      final sp = specs[i];
      final isSidekick = specs.length >= 2 && i > 0;
      final sidekickHpMult = isSidekick ? 0.68 : 1.0;
      final maxHp = (sp.baseHp *
              diff.enemyHpMultiplier *
              runState.endlessHpScale *
              stormHpMult *
              sidekickHpMult)
          .round();
      final startShield = (sp.startingShield *
              diff.enemyHpMultiplier *
              runState.endlessHpScale *
              sidekickHpMult)
          .round();
      final ce = CombatEnemy(
        index: i,
        spec: sp,
        maxHp: max(18, maxHp),
        startingShield: startShield,
        isSidekick: isSidekick,
      );
      if (runState.hasRelic('plague_censer') &&
          !sp.immunities.contains(ElementType.venom)) {
        ce.poison = 3;
      }
      if (runState.dailyMutator == DailyMutator.stormNight &&
          !sp.immunities.contains(ElementType.water)) {
        ce.soaked = 3;
      }
      enemies.add(ce);
    }

    maxAether = diff.baseAether;
    aether = maxAether + (runState.hasRelic('cracked_hourglass') ? 1 : 0);
    freeSwapsRemaining = 1 + runState.heroSpec.extraFreeSwapsFirstTurn;

    if (runState.dailyMutator == DailyMutator.cursedBounty) {
      alembicPressure = 25;
    }

    battleItems = runState.satchelItems
        .where((e) => !e.isEmpty)
        .map((e) => e.copyWith(ashSealed: false))
        .toList();
  }

  final RunState runState;
  final Random _rng;

  late final List<CombatEnemy> enemies;
  int selectedTargetIndex = 0;

  // Player combat state
  int playerShield = 0;
  int playerPoison = 0;
  late int maxAether;
  late int aether;
  int freeSwapsRemaining = 1;
  int alembicPressure = 0;
  int positiveReactionsThisTurn = 0;
  bool plasmaRefundedThisTurn = false;
  bool bloodDistillUsedThisTurn = false;
  ElementType? lastElementUsedByPlayer;
  int masterSynthesisGoldEarned = 0;
  int turnDamageAccumulated = 0;
  int turnNumber = 1;
  CombatStatus status = CombatStatus.ongoing;

  late List<SatchelItem> battleItems;
  SatchelCoord? selectedCoord;
  CastPlan? previewPlan;
  final Set<ReactionType> newlyDiscoveredReactions = {};

  CombatEnemy get selectedEnemy {
    if (selectedTargetIndex >= 0 &&
        selectedTargetIndex < enemies.length &&
        enemies[selectedTargetIndex].isAlive) {
      return enemies[selectedTargetIndex];
    }
    final firstAlive = enemies.indexWhere((e) => e.isAlive);
    if (firstAlive >= 0) {
      selectedTargetIndex = firstAlive;
      return enemies[firstAlive];
    }
    return enemies.first;
  }

  List<CombatEnemy> get livingEnemies =>
      enemies.where((e) => e.isAlive).toList(growable: false);

  bool get isMultiEnemy => enemies.length > 1;
  bool get hasAnyBoss => enemies.any((e) => e.spec.isBoss);
  bool get hasAnyElite => enemies.any((e) => e.spec.isElite);

  // Convenience proxies targeting selectedEnemy
  EnemySpec get enemySpec => selectedEnemy.spec;
  int get enemyMaxHp => selectedEnemy.maxHp;
  int get enemyHp => selectedEnemy.hp;
  set enemyHp(int v) => selectedEnemy.hp = v;
  int get enemyShield => selectedEnemy.shield;
  set enemyShield(int v) => selectedEnemy.shield = v;
  int get enemySoaked => selectedEnemy.soaked;
  int get enemyOiled => selectedEnemy.oiled;
  int get enemyBurn => selectedEnemy.burn;
  int get enemyPoison => selectedEnemy.poison;
  int get enemyChill => selectedEnemy.chill;
  bool get enemyFrozen => selectedEnemy.frozen;
  set enemyFrozen(bool v) => selectedEnemy.frozen = v;
  int get enemyShocked => selectedEnemy.shocked;
  int get enemyBlighted => selectedEnemy.blighted;
  int get enemyCurse => selectedEnemy.curse;
  bool get enemyFlameHaloActive => selectedEnemy.flameHaloActive;
  int get enemyBonusAtkNextTurn => selectedEnemy.bonusAtkNextTurn;
  bool get bossInPhaseTwo => selectedEnemy.bossInPhaseTwo;
  Set<ElementType> get activeWeaknesses => selectedEnemy.activeWeaknesses;
  Set<ElementType> get activeResistances => selectedEnemy.activeResistances;
  Set<ElementType> get activeImmunities => selectedEnemy.activeImmunities;

  double get _effectiveEnemyDmgMult {
    final mutMult =
        runState.dailyMutator == DailyMutator.generousLantern ? 1.15 : 1.0;
    return runState.diffConfig.enemyDmgMultiplier *
        runState.endlessDmgScale *
        mutMult;
  }

  EnemyIntent intentFor(CombatEnemy enemy) =>
      enemy.currentIntent(_effectiveEnemyDmgMult);

  EnemyIntent get currentIntent => intentFor(selectedEnemy);

  bool get hasUsableFlask => battleItems.any(
        (i) =>
            !i.isEmpty &&
            !i.ashSealed &&
            !runState.cursedTiles.contains(i.coord),
      );

  bool get isMagnumOpusReady => alembicPressure >= 100;

  bool get canUseBloodDistill =>
      status == CombatStatus.ongoing &&
      runState.heroSpec.hasBloodDistillSkill &&
      !bloodDistillUsedThisTurn &&
      runState.hp > 6 &&
      battleItems.isNotEmpty;

  void selectTarget(int index) {
    if (index < 0 || index >= enemies.length || !enemies[index].isAlive) return;
    selectedTargetIndex = index;
    if (selectedCoord != null) {
      previewPlan = ReactionResolver.planCast(
        items: battleItems,
        cursedTiles: runState.cursedTiles,
        coord: selectedCoord!,
        enemy: selectedEnemy.snapshot(),
        relicIds: runState.relicIds,
        plasmaRefundAvailable: !plasmaRefundedThisTurn,
        positiveReactionsThisTurn: positiveReactionsThisTurn,
        heroClass: runState.heroClass,
        dailyMutator: runState.dailyMutator,
      );
    }
  }

  /// Kan Cerrahı active class skill: spend 6 HP -> +1 Charge to lowest-charge
  /// bottle (or +15 Pressure if all full) & apply +2 Curse to selected target!
  String? useBloodDistill() {
    if (!canUseBloodDistill) return null;
    bloodDistillUsedThisTurn = true;
    runState.hp = max(1, runState.hp - 6);
    selectedEnemy.curse += 2;

    // Pick lowest-charge bottle below maxCharges
    SatchelItem? candidate;
    for (final item in battleItems) {
      if (item.charges < item.maxCharges) {
        if (candidate == null || item.charges < candidate.charges) {
          candidate = item;
        }
      }
    }

    if (candidate != null) {
      final uid = candidate.uid;
      battleItems = battleItems
          .map((i) => i.uid == uid ? i.copyWith(charges: i.charges + 1) : i)
          .toList();
      final rIdx = runState.satchelItems.indexWhere((i) => i.uid == uid);
      if (rIdx >= 0) {
        runState.satchelItems[rIdx] = runState.satchelItems[rIdx]
            .copyWith(charges: runState.satchelItems[rIdx].charges + 1);
      }
      return 'Kan Damıtma: ${candidate.spec.shortName} +1 Şarj & +2 Lanet!';
    }

    alembicPressure = min(100, alembicPressure + 18);
    return 'Kan Damıtma: +18 İmbik & +2 Lanet!';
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
      enemy: selectedEnemy.snapshot(),
      relicIds: runState.relicIds,
      plasmaRefundAvailable: !plasmaRefundedThisTurn,
      positiveReactionsThisTurn: positiveReactionsThisTurn,
      heroClass: runState.heroClass,
      dailyMutator: runState.dailyMutator,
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

  CastExecutionResult? commitSelectedCast() {
    if (!canCommitSelected()) return null;
    final coord = selectedCoord!;
    final target = selectedEnemy;
    final plan = ReactionResolver.planCast(
      items: battleItems,
      cursedTiles: runState.cursedTiles,
      coord: coord,
      enemy: target.snapshot(),
      relicIds: runState.relicIds,
      plasmaRefundAvailable: !plasmaRefundedThisTurn,
      positiveReactionsThisTurn: positiveReactionsThisTurn,
      heroClass: runState.heroClass,
      dailyMutator: runState.dailyMutator,
    );
    if (plan == null) return null;

    aether -= 1;
    final shattered = _consumeBottleCharge(plan.itemUid!);
    if (shattered) {
      runState.stats.bottlesShattered++;
    }
    final res = _applyCastPlan(plan, target);

    selectedCoord = null;
    previewPlan = null;
    return res;
  }

  CastExecutionResult? commitEmergencySpark() {
    if (status != CombatStatus.ongoing || hasUsableFlask || aether < 1) {
      return null;
    }
    aether -= 1;
    final plan = ReactionResolver.planEmergencySpark();
    final res = _applyCastPlan(plan, selectedEnemy);
    selectedCoord = null;
    previewPlan = null;
    return res;
  }

  CastExecutionResult? commitMagnumOpus() {
    if (status != CombatStatus.ongoing || !isMagnumOpusReady) return null;
    alembicPressure = 0;
    final target = selectedEnemy;
    final plan = ReactionResolver.planMagnumOpus(
      items: battleItems,
      enemy: target.snapshot(),
      relicIds: runState.relicIds,
    );
    playerPoison = 0;
    battleItems = battleItems.map((i) => i.copyWith(ashSealed: false)).toList();
    final res = _applyCastPlan(plan, target);
    selectedCoord = null;
    previewPlan = null;
    return res;
  }

  /// Returns true if the bottle shattered (reached 0 charges).
  bool _consumeBottleCharge(String uid) {
    var shattered = false;
    final nextBattle = <SatchelItem>[];
    for (final item in battleItems) {
      if (item.uid == uid) {
        final remaining = item.charges - 1;
        if (remaining > 0) {
          nextBattle.add(item.copyWith(charges: remaining));
        } else {
          shattered = true;
        }
      } else {
        nextBattle.add(item);
      }
    }
    battleItems = nextBattle;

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
    return shattered;
  }

  CastExecutionResult _applyCastPlan(CastPlan plan, CombatEnemy target) {
    if (plan.element != null && !plan.isMagnumOpus && !plan.isEmergencySpark) {
      lastElementUsedByPlayer = plan.element;
    }

    for (final r in plan.triggeredReactions) {
      if (!runState.discoveredReactions.contains(r)) {
        newlyDiscoveredReactions.add(r);
        runState.discoveredReactions = {
          ...runState.discoveredReactions,
          r,
        };
      }
      final recipe = ReactionCatalog.byType(r);
      if (recipe.isNegative) {
        runState.stats.antiSynergiesTriggered++;
      } else {
        runState.stats.reactionsTriggered++;
        if (r == ReactionType.electroShock) {
          runState.stats.electroShocksTriggered++;
        }
        runState.stats.bestComboNameTr = recipe.nameTr;
      }
    }

    if (plan.evadedBySwarm) {
      target.firstSingleHitEvadedThisTurn = true;
    }

    if (plan.breaksAshSeal) {
      final sealedIdx = battleItems.indexWhere((i) => i.ashSealed);
      if (sealedIdx >= 0) {
        battleItems[sealedIdx] =
            battleItems[sealedIdx].copyWith(ashSealed: false);
      }
    }

    // Status clears on primary target
    if (plan.clearsBurn) target.burn = 0;
    if (plan.clearsOil) target.oiled = 0;
    if (plan.clearsSoaked) target.soaked = 0;
    if (plan.clearsChillAndFreeze) {
      target.chill = 0;
      target.frozen = false;
    }
    if (plan.halvesPoison) target.poison = (target.poison / 2).floor();
    if (plan.clearsFlameHalo) target.flameHaloActive = false;

    if (plan.shredsAllShield) {
      target.shield = 0;
    } else if (plan.halvesEnemyShield && target.shield > 0) {
      target.shield = (target.shield / 2).floor();
    }

    // Apply primary status deltas
    target.burn += plan.burnDelta;
    target.poison += plan.poisonDelta;
    target.chill += plan.chillDelta;
    target.curse += plan.curseDelta;
    if (plan.soakedTurnsToSet > 0) {
      target.soaked = max(target.soaked, plan.soakedTurnsToSet);
    }
    if (plan.oiledTurnsToSet > 0) {
      target.oiled = max(target.oiled, plan.oiledTurnsToSet);
    }
    if (plan.appliesFreeze) target.frozen = true;
    if (plan.appliesShock) target.shocked = max(target.shocked, 1);
    if (plan.appliesBlight) target.blighted = max(target.blighted, 2);

    if (plan.enemySelfHealOnImmune > 0) {
      target.hp = min(target.maxHp, target.hp + plan.enemySelfHealOnImmune);
    }
    if (plan.enemyBonusShieldOnTrait > 0) {
      target.shield += plan.enemyBonusShieldOnTrait;
    }
    if (plan.enemyOverchargeBonusAtk > 0) {
      target.bonusAtkNextTurn += plan.enemyOverchargeBonusAtk;
    }

    var totalDmgDealt = 0;
    final wasAliveBefore = target.isAlive;

    if (plan.totalDamage > 0) {
      final absorbed = min(target.shield, plan.totalDamage);
      target.shield -= absorbed;
      final hpHit = plan.totalDamage - absorbed;
      target.hp = max(0, target.hp - hpHit);
      totalDmgDealt += plan.totalDamage;
    }
    if (plan.totalPiercingDamage > 0) {
      target.hp = max(0, target.hp - plan.totalPiercingDamage);
      totalDmgDealt += plan.totalPiercingDamage;
    }

    final primaryKilled = wasAliveBefore && !target.isAlive;
    if (primaryKilled) {
      runState.stats.enemiesDefeated++;
      if (target.spec.isBoss && runState.hp <= 12) {
        runState.stats.lowHpBossKills++;
      }
    }

    // Multi-Enemy Chain Lightning & AoE Propagation!
    final secondaryHits = <SecondaryHitOutcome>[];
    if (plan.hitsMultipleEnemies) {
      final basePrimaryTotal = plan.totalDamage + plan.totalPiercingDamage;
      for (final other in enemies) {
        if (other.index == target.index || !other.isAlive) continue;

        final aff = plan.element != null
            ? other.snapshot().affinityFor(plan.element!)
            : ElementalAffinity.neutral;
        final affMult = switch (aff) {
          ElementalAffinity.weakness => 1.45,
          ElementalAffinity.resistance => 0.55,
          ElementalAffinity.immunity => 0.0,
          ElementalAffinity.neutral => 1.0,
        };

        var secDmg = 0;
        var isChain = false;
        var secBurn = 0;
        var secPoison = 0;
        var secShock = false;
        var secBlight = false;

        if (plan.isMagnumOpus) {
          secDmg = plan.totalPiercingDamage;
          other.hp = max(0, other.hp - secDmg);
          if (other.shield > 0) other.shield = (other.shield / 2).floor();
          other.curse += 2;
        } else if (plan.chainShockToOthers) {
          isChain = true;
          final ratio = other.soaked > 0 ? 0.75 : 0.35;
          secDmg = (basePrimaryTotal * ratio * affMult).round();
          if (other.soaked > 0) {
            other.soaked = 0;
            other.shocked = max(other.shocked, 1);
            secShock = true;
          }
          final abs = min(other.shield, secDmg);
          other.shield -= abs;
          other.hp = max(0, other.hp - (secDmg - abs));
        } else if (plan.isAoECast) {
          final isPierce = plan.totalPiercingDamage > 0;
          secDmg = ((isPierce ? plan.totalPiercingDamage : plan.totalDamage) * affMult).round();
          if (isPierce) {
            other.hp = max(0, other.hp - secDmg);
          } else {
            final abs = min(other.shield, secDmg);
            other.shield -= abs;
            other.hp = max(0, other.hp - (secDmg - abs));
          }
          if (aff != ElementalAffinity.immunity) {
            if (plan.splashBurn > 0) {
              other.burn += plan.splashBurn;
              secBurn = plan.splashBurn;
            }
            if (plan.splashPoison > 0) {
              other.poison += plan.splashPoison;
              secPoison = plan.splashPoison;
            }
            if (plan.splashSoakedTurns > 0) {
              other.soaked = max(other.soaked, plan.splashSoakedTurns);
            }
            if (plan.splashOiledTurns > 0) {
              other.oiled = max(other.oiled, plan.splashOiledTurns);
            }
            if (plan.splashChill > 0) other.chill += plan.splashChill;
          }
          if (plan.splashBlight) {
            other.blighted = max(other.blighted, 2);
            secBlight = true;
          }
          if (plan.splashShock) {
            other.shocked = max(other.shocked, 1);
            secShock = true;
          }
        } else {
          // Reaction AoE splash (Hellfire Blast, Gas Detonation, Toxic Mire)
          if (plan.splashDamageRatio > 0) {
            // Bonus detonation if other enemy is ALSO Oiled during Hellfire!
            final bonusOil = (plan.triggeredReactions.contains(ReactionType.hellfireBlast) &&
                    other.oiled > 0)
                ? 10
                : 0;
            if (bonusOil > 0) other.oiled = 0;
            secDmg = ((basePrimaryTotal * plan.splashDamageRatio + bonusOil) * affMult).round();
            final abs = min(other.shield, secDmg);
            other.shield -= abs;
            other.hp = max(0, other.hp - (secDmg - abs));
          }
          if (plan.splashBurn > 0 && aff != ElementalAffinity.immunity) {
            other.burn += plan.splashBurn;
            secBurn = plan.splashBurn;
          }
          if (plan.splashPoison > 0 && aff != ElementalAffinity.immunity) {
            other.poison += plan.splashPoison;
            secPoison = plan.splashPoison;
          }
          if (plan.splashBlight) {
            other.blighted = max(other.blighted, 1);
            secBlight = true;
          }
        }

        final secKilled = !other.isAlive;
        if (secKilled) {
          runState.stats.enemiesDefeated++;
        }
        totalDmgDealt += secDmg;
        secondaryHits.add(
          SecondaryHitOutcome(
            enemyIndex: other.index,
            damage: secDmg,
            isChainLightning: isChain,
            killed: secKilled,
            appliedBurn: secBurn,
            appliedPoison: secPoison,
            appliedShock: secShock,
            appliedBlight: secBlight,
          ),
        );
      }

      if (secondaryHits.isNotEmpty) {
        runState.stats.multiTargetHits++;
      }
    }

    // Track single-turn max damage stat
    turnDamageAccumulated += totalDmgDealt;
    if (turnDamageAccumulated > runState.stats.maxSingleTurnDamage) {
      runState.stats.maxSingleTurnDamage = turnDamageAccumulated;
    }

    // Player shield, heal & reflect
    playerShield += plan.totalShield;
    if (plan.totalHeal > 0) {
      runState.hp = min(runState.maxHp, runState.hp + plan.totalHeal);
    }
    if (plan.reflectedDamageToPlayer > 0) {
      final ref = plan.reflectedDamageToPlayer;
      final abs = min(playerShield, ref);
      playerShield -= abs;
      final rem = ref - abs;
      if (rem > 0) {
        runState.hp = max(0, runState.hp - rem);
      }
    }

    if (plan.aetherRefund > 0 && !plasmaRefundedThisTurn) {
      plasmaRefundedThisTurn = true;
      aether += plan.aetherRefund;
    }

    if (plan.hasPositiveReaction) {
      positiveReactionsThisTurn++;
      if (plan.triggersMasterSynthesis) {
        masterSynthesisGoldEarned += 10;
        runState.stats.masterSyntheses++;
      }
    }

    if (!plan.isMagnumOpus) {
      alembicPressure = (alembicPressure + plan.pressureDelta).clamp(0, 100);
    }

    // Check Boss Phase II transition on all living bosses
    for (final e in livingEnemies) {
      if (e.spec.isBoss &&
          e.spec.phaseTwoIntents.isNotEmpty &&
          (runState.diffConfig.bossPhaseTwoEnabled ||
              e.spec.trait == EnemyTrait.eclipseCycle) &&
          !e.bossInPhaseTwo &&
          e.hp <= (e.maxHp * 0.5).ceil()) {
        e.bossInPhaseTwo = true;
        e.shield += 24;
        e.intentIndex = 0;
      }
    }

    // Auto-switch target if primary enemy died
    if (!target.isAlive) {
      final nextAlive = enemies.indexWhere((e) => e.isAlive);
      if (nextAlive >= 0) selectedTargetIndex = nextAlive;
    }

    if (runState.hp <= 0) {
      status = CombatStatus.defeat;
    } else if (livingEnemies.isEmpty) {
      _handleVictory();
    }

    return CastExecutionResult(
      plan: plan,
      primaryEnemyIndex: target.index,
      primaryKilled: primaryKilled,
      secondaryHits: secondaryHits,
      totalDamageDealt: totalDmgDealt,
    );
  }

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

    final outcomes = <EnemyActionOutcome>[];
    var totalHpLost = 0;
    var totalBlocked = 0;
    SatchelCoord? sealedCoord;
    String? summaryEvent;

    for (final e in enemies) {
      if (!e.isAlive) continue;

      // 1. Burn & Poison DoT ticks
      var burnDmg = 0;
      if (e.burn > 0) {
        burnDmg = e.burn;
        e.hp = max(0, e.hp - burnDmg);
        e.burn = max(0, e.burn - 1);
      }
      var poisonDmg = 0;
      if (e.poison > 0 && e.hp > 0) {
        final blightMult = e.blighted > 0 ? 1.35 : 1.0;
        poisonDmg = (e.poison * blightMult).round();
        e.hp = max(0, e.hp - poisonDmg);
        e.poison = max(0, e.poison - 1);
      }

      final executedIntent = intentFor(e);

      if (!e.isAlive) {
        runState.stats.enemiesDefeated++;
        outcomes.add(
          EnemyActionOutcome(
            enemyIndex: e.index,
            enemyNameTr: e.spec.nameTr,
            burnTickDamage: burnDmg,
            poisonTickDamage: poisonDmg,
            diedByDots: true,
            wasFrozenSkipped: false,
            intent: executedIntent,
            hpLost: 0,
            shieldBlocked: 0,
            enemyShieldGained: 0,
            enemyHealedAmount: 0,
            poisonApplied: 0,
            ashSealedCoord: null,
            traitEventTr: null,
          ),
        );
        continue;
      }

      // 2. Freeze check
      var wasFrozenSkipped = false;
      var frozenDmgMult = 1.0;
      if (e.frozen) {
        if (!e.spec.isBoss && !e.spec.isElite) {
          wasFrozenSkipped = true;
        } else {
          frozenDmgMult = 0.50;
        }
        e.frozen = false;
      }

      final shockMult = e.shocked > 0 ? 0.70 : 1.0;
      final chillMult = e.chill > 0 ? 0.80 : 1.0;
      final dmgMult = frozenDmgMult * shockMult * chillMult;

      var hpLost = 0;
      var blocked = 0;
      var shieldGained = 0;
      var poisonApplied = 0;
      var enemyHealed = 0;
      String? traitEvent;

      if (!wasFrozenSkipped) {
        if (executedIntent.damage > 0) {
          for (var h = 0; h < executedIntent.hits; h++) {
            final hitDmg = max(1, (executedIntent.damage * dmgMult).round());
            final abs = min(playerShield, hitDmg);
            playerShield -= abs;
            blocked += abs;
            final rem = hitDmg - abs;
            if (rem > 0) {
              runState.hp = max(0, runState.hp - rem);
              hpLost += rem;
            }
          }
        }
        if (executedIntent.shield > 0 && e.shocked == 0) {
          e.shield += executedIntent.shield;
          shieldGained += executedIntent.shield;
        }
        if (executedIntent.poison > 0) {
          playerPoison += executedIntent.poison;
          poisonApplied += executedIntent.poison;
        }

        // 3. End-of-turn Enemy Trait
        switch (e.spec.trait) {
          case EnemyTrait.bloodRegen:
            if (e.blighted > 0) {
              traitEvent = 'VEBA! ${e.spec.nameTr} iyileşemedi!';
            } else {
              final amt = e.burn > 0 ? 5 : 10;
              e.hp = min(e.maxHp, e.hp + amt);
              enemyHealed += amt;
              traitEvent = '${e.spec.nameTr}: +$amt Can yeniledi!';
            }
          case EnemyTrait.heavyCrust:
            if (e.shield > 0 && e.shocked == 0) {
              e.shield += 4;
              shieldGained += 4;
            }
          case EnemyTrait.flameHalo:
            if (turnNumber % 2 == 0 && !e.flameHaloActive) {
              e.flameHaloActive = true;
              traitEvent = 'Malakor Alev Halesi açtı (Su ile söndür!)';
            }
          case EnemyTrait.venomTotem:
            if (turnNumber % 2 == 0) {
              playerPoison += 3;
              poisonApplied += 3;
              if (e.shocked == 0) {
                e.shield += 10;
                shieldGained += 10;
              }
              traitEvent = 'Zehirli Totem: +3 Zehir & +10 Kalkan!';
            }
          case EnemyTrait.adaptiveBrew:
            if (lastElementUsedByPlayer != null) {
              e.adaptiveResist = lastElementUsedByPlayer;
              traitEvent =
                  'Vespera ${e.adaptiveResist!.labelTr} direnci kazandı!';
            }
          case EnemyTrait.bottleBurner:
            if (turnNumber % 2 == 0 && battleItems.isNotEmpty) {
              final targets = battleItems.where((i) => i.charges > 0).toList();
              if (targets.isNotEmpty) {
                final pick = targets[_rng.nextInt(targets.length)];
                _consumeBottleCharge(pick.uid);
                traitEvent = 'Şişe Hırsızı: ${pick.spec.shortName} -1 Şarj!';
              }
            }
          default:
            break;
        }
      } else {
        traitEvent = '${e.spec.nameTr} DONDU!';
      }

      // Ash Seal on Elites/Bosses every 3rd turn (Diff III & IV)
      SatchelCoord? eSeal;
      if (runState.diffConfig.enablesAshSeal &&
          (e.spec.isElite || e.spec.isBoss) &&
          turnNumber % 3 == 0 &&
          !wasFrozenSkipped &&
          sealedCoord == null) {
        final candidates = battleItems.where((i) => !i.ashSealed).toList();
        if (candidates.isNotEmpty) {
          final pick = candidates[_rng.nextInt(candidates.length)];
          battleItems = battleItems
              .map((i) => i.uid == pick.uid ? i.copyWith(ashSealed: true) : i)
              .toList();
          eSeal = pick.coord;
          sealedCoord = eSeal;
        }
      }

      totalHpLost += hpLost;
      totalBlocked += blocked;
      if (traitEvent != null) summaryEvent = traitEvent;

      // Advance enemy timers
      e.soaked = max(0, e.soaked - 1);
      e.oiled = max(0, e.oiled - 1);
      e.chill = max(0, e.chill - 1);
      e.shocked = max(0, e.shocked - 1);
      e.blighted = max(0, e.blighted - 1);
      e.curse = max(0, e.curse - 1);
      e.bonusAtkNextTurn = 0;
      e.firstSingleHitEvadedThisTurn = false;
      e.intentIndex++;

      outcomes.add(
        EnemyActionOutcome(
          enemyIndex: e.index,
          enemyNameTr: e.spec.nameTr,
          burnTickDamage: burnDmg,
          poisonTickDamage: poisonDmg,
          diedByDots: false,
          wasFrozenSkipped: wasFrozenSkipped,
          intent: executedIntent,
          hpLost: hpLost,
          shieldBlocked: blocked,
          enemyShieldGained: shieldGained,
          enemyHealedAmount: enemyHealed,
          poisonApplied: poisonApplied,
          ashSealedCoord: eSeal,
          traitEventTr: traitEvent,
        ),
      );
    }

    if (livingEnemies.isEmpty) {
      _handleVictory();
      return EnemyTurnReport(
        outcomes: outcomes,
        allEnemiesDefeatedByDots: true,
        totalHpLost: totalHpLost,
        totalShieldBlocked: totalBlocked,
        ashSealedCoord: sealedCoord,
        summaryEventTr: summaryEvent,
      );
    }

    // Ensure selected target is alive
    if (!enemies[selectedTargetIndex].isAlive) {
      selectedTargetIndex = enemies.indexWhere((e) => e.isAlive);
    }

    // Player poison tick at end of turn
    if (playerPoison > 0 && runState.hp > 0) {
      final pDmg = playerPoison;
      runState.hp = max(0, runState.hp - pDmg);
      totalHpLost += pDmg;
      playerPoison = max(0, playerPoison - 1);
    }

    turnNumber++;

    if (runState.hp <= 0) {
      status = CombatStatus.defeat;
    } else {
      playerShield = 0;
      aether = maxAether;
      freeSwapsRemaining = 1;
      positiveReactionsThisTurn = 0;
      plasmaRefundedThisTurn = false;
      bloodDistillUsedThisTurn = false;
      turnDamageAccumulated = 0;
    }

    return EnemyTurnReport(
      outcomes: outcomes,
      allEnemiesDefeatedByDots: false,
      totalHpLost: totalHpLost,
      totalShieldBlocked: totalBlocked,
      ashSealedCoord: sealedCoord,
      summaryEventTr: summaryEvent,
    );
  }

  void _handleVictory() {
    if (status == CombatStatus.victory) return;
    status = CombatStatus.victory;
    final diff = runState.diffConfig;
    final thinGlassGoldMult =
        runState.dailyMutator == DailyMutator.thinGlass ? 1.50 : 1.0;

    var baseGold = 0;
    var baseScore = 0;
    for (final e in enemies) {
      final share = e.isSidekick ? 0.45 : 1.0;
      baseGold += (e.spec.goldReward * share).round();
      baseScore += (e.spec.scoreValue * share).round();
    }

    final gold = (baseGold *
                diff.goldMultiplier *
                runState.endlessGoldScale *
                thinGlassGoldMult)
            .round() +
        masterSynthesisGoldEarned +
        (runState.hasRelic('blood_chalice') ? 10 : 0);

    runState.gold += gold;
    runState.score += (baseScore * diff.scoreMultiplier).round() +
        masterSynthesisGoldEarned * 5;
    if (runState.hasRelic('blood_chalice')) {
      runState.hp = min(runState.maxHp, runState.hp + 8);
    }
  }
}
