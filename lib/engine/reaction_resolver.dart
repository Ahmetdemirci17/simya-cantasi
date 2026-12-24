import 'dart:math';
import 'dart:ui';

import '../models/alchemy_models.dart';
import '../models/enemy_models.dart';
import '../models/hero_class.dart';
import '../models/run_models.dart';

enum ElementalAffinity {
  neutral,
  weakness,
  resistance,
  immunity,
}

class EnemyCombatSnapshot {
  const EnemyCombatSnapshot({
    required this.spec,
    required this.phaseTwo,
    required this.hp,
    required this.maxHp,
    required this.shield,
    required this.soaked,
    required this.oiled,
    required this.burn,
    required this.poison,
    required this.chill,
    required this.frozen,
    required this.curse,
    required this.blighted,
    required this.shocked,
    required this.adaptiveResist,
    required this.flameHaloActive,
    required this.firstSingleHitEvadedThisTurn,
  });

  final EnemySpec spec;
  final bool phaseTwo;
  final int hp;
  final int maxHp;
  final int shield;
  final int soaked;
  final int oiled;
  final int burn;
  final int poison;
  final int chill;
  final bool frozen;
  final int curse;
  final int blighted;
  final int shocked;
  final ElementType? adaptiveResist;
  final bool flameHaloActive;
  final bool firstSingleHitEvadedThisTurn;

  ElementalAffinity affinityFor(ElementType elem) {
    if (spec.activeImmunities(phaseTwo: phaseTwo).contains(elem)) {
      return ElementalAffinity.immunity;
    }
    if (spec.activeWeaknesses(phaseTwo: phaseTwo).contains(elem)) {
      return ElementalAffinity.weakness;
    }
    if (spec.activeResistances(phaseTwo: phaseTwo).contains(elem) ||
        adaptiveResist == elem) {
      return ElementalAffinity.resistance;
    }
    return ElementalAffinity.neutral;
  }
}

class CastPlan {
  const CastPlan({
    required this.itemCoord,
    required this.itemUid,
    required this.itemSpecId,
    required this.element,
    required this.labelTr,
    this.isMagnumOpus = false,
    this.isEmergencySpark = false,
    this.isAoECast = false,
    this.chargesBefore = 0,
    this.chargesAfter = 0,
    this.willShatterBottle = false,
    this.affinity = ElementalAffinity.neutral,
    this.passiveResonanceNeighbors = 0,
    this.amplifiedByCatalyst = false,
    this.triggeredReactions = const [],
    this.totalDamage = 0,
    this.totalPiercingDamage = 0,
    this.totalShield = 0,
    this.totalHeal = 0,
    this.burnDelta = 0,
    this.poisonDelta = 0,
    this.chillDelta = 0,
    this.curseDelta = 0,
    this.soakedTurnsToSet = 0,
    this.oiledTurnsToSet = 0,
    this.appliesFreeze = false,
    this.appliesShock = false,
    this.appliesBlight = false,
    this.clearsBurn = false,
    this.clearsOil = false,
    this.clearsSoaked = false,
    this.clearsChillAndFreeze = false,
    this.halvesPoison = false,
    this.clearsFlameHalo = false,
    this.shredsAllShield = false,
    this.halvesEnemyShield = false,
    this.aetherRefund = 0,
    this.pressureDelta = 0,
    this.enemySelfHealOnImmune = 0,
    this.enemyBonusShieldOnTrait = 0,
    this.enemyOverchargeBonusAtk = 0,
    this.reflectedDamageToPlayer = 0,
    this.evadedBySwarm = false,
    this.breaksAshSeal = false,
    this.triggersMasterSynthesis = false,
    // Multi-enemy AoE & Chain propagation parameters
    this.chainShockToOthers = false,
    this.splashDamageRatio = 0.0,
    this.splashBurn = 0,
    this.splashPoison = 0,
    this.splashBlight = false,
    this.splashShock = false,
    this.splashSoakedTurns = 0,
    this.splashOiledTurns = 0,
    this.splashChill = 0,
    this.warningTr,
    this.headlineTr = '',
  });

  final SatchelCoord? itemCoord;
  final String? itemUid;
  final String? itemSpecId;
  final ElementType? element;
  final String labelTr;
  final bool isMagnumOpus;
  final bool isEmergencySpark;
  final bool isAoECast;

  final int chargesBefore;
  final int chargesAfter;
  final bool willShatterBottle;

  final ElementalAffinity affinity;
  final int passiveResonanceNeighbors;
  final bool amplifiedByCatalyst;
  final List<ReactionType> triggeredReactions;

  final int totalDamage;
  final int totalPiercingDamage;
  final int totalShield;
  final int totalHeal;
  final int burnDelta;
  final int poisonDelta;
  final int chillDelta;
  final int curseDelta;
  final int soakedTurnsToSet;
  final int oiledTurnsToSet;

  final bool appliesFreeze;
  final bool appliesShock;
  final bool appliesBlight;
  final bool clearsBurn;
  final bool clearsOil;
  final bool clearsSoaked;
  final bool clearsChillAndFreeze;
  final bool halvesPoison;
  final bool clearsFlameHalo;
  final bool shredsAllShield;
  final bool halvesEnemyShield;

  final int aetherRefund;
  final int pressureDelta;
  final int enemySelfHealOnImmune;
  final int enemyBonusShieldOnTrait;
  final int enemyOverchargeBonusAtk;
  final int reflectedDamageToPlayer;
  final bool evadedBySwarm;
  final bool breaksAshSeal;
  final bool triggersMasterSynthesis;

  final bool chainShockToOthers;
  final double splashDamageRatio;
  final int splashBurn;
  final int splashPoison;
  final bool splashBlight;
  final bool splashShock;
  final int splashSoakedTurns;
  final int splashOiledTurns;
  final int splashChill;

  final String? warningTr;
  final String headlineTr;

  bool get hasPositiveReaction =>
      triggeredReactions.any((r) => !ReactionCatalog.byType(r).isNegative);

  bool get hasNegativeReaction =>
      triggeredReactions.any((r) => ReactionCatalog.byType(r).isNegative);

  bool get hitsMultipleEnemies =>
      isAoECast ||
      isMagnumOpus ||
      chainShockToOthers ||
      splashDamageRatio > 0 ||
      splashPoison > 0 ||
      splashBlight;
}

/// Pure deterministic single-flask sequential alchemy resolver with multi-enemy
/// chain/AoE propagation, hero class passives, and Daily Mutator scaling.
class ReactionResolver {
  ReactionResolver._();

  static CastPlan? planCast({
    required List<SatchelItem> items,
    required Set<SatchelCoord> cursedTiles,
    required SatchelCoord coord,
    required EnemyCombatSnapshot enemy,
    required List<String> relicIds,
    required bool plasmaRefundAvailable,
    required int positiveReactionsThisTurn,
    HeroClassId heroClass = HeroClassId.plagueAlchemist,
    DailyMutator dailyMutator = DailyMutator.none,
  }) {
    final byCoord = <SatchelCoord, SatchelItem>{
      for (final item in items) item.coord: item,
    };
    final item = byCoord[coord];
    if (item == null ||
        item.isEmpty ||
        item.ashSealed ||
        cursedTiles.contains(coord)) {
      return null;
    }

    final spec = item.spec;
    final elem = spec.element;
    final affinity = enemy.affinityFor(elem);
    final heroSpec = HeroClassCatalog.byId(heroClass);

    final hasCinder = relicIds.contains('crimson_cinder');
    final hasSilverAlembic = relicIds.contains('silver_alembic');
    final hasMortar = relicIds.contains('obsidian_mortar');
    final hasFrostLens = relicIds.contains('frost_lens');
    final hasGloves = relicIds.contains('alchemist_gloves');

    // 1. Passive 4x4 Satchel Conduit Synergy (neighbors NEVER spend charges!)
    var sameElemNeighbors = 0;
    var catalystAmp = spec.isCatalyst;
    var venomOilNeighbors = 0;
    for (final nc in coord.orthogonalNeighbors()) {
      if (cursedTiles.contains(nc)) continue;
      final n = byCoord[nc];
      if (n == null || n.ashSealed || n.isEmpty) continue;
      final dc = nc.col - coord.col;
      final dr = nc.row - coord.row;
      final connected = spec.conduits.allowsDirection(dc, dr) ||
          n.spec.conduits.allowsDirection(-dc, -dr);
      if (!connected) continue;
      if (n.spec.element == elem) sameElemNeighbors++;
      if (n.spec.isCatalyst) catalystAmp = true;
      if (n.spec.element == ElementType.venom ||
          n.spec.element == ElementType.oil) {
        venomOilNeighbors++;
      }
    }

    final thinGlassDmgMult = dailyMutator == DailyMutator.thinGlass ? 1.30 : 1.0;
    final passiveMult = 1.0 + sameElemNeighbors * 0.15;
    final itemMult = item.tierMultiplier * passiveMult * thinGlassDmgMult;
    final reactionAmp = (catalystAmp ? 1.35 : 1.0) * thinGlassDmgMult;

    // 2. Base item outputs
    var baseDmg = (spec.damage * itemMult).round();
    var basePierce = (spec.piercingDamage * itemMult).round();
    var shield = (spec.shield * item.tierMultiplier * passiveMult).round();
    var heal = (spec.heal * item.tierMultiplier * passiveMult).round();
    var burn = (spec.burn * item.tierMultiplier * passiveMult).round();
    var poison = (spec.poison * item.tierMultiplier * passiveMult).round();
    var chill = spec.chill;
    var curse = spec.curse;
    var soakedSet = spec.soakedTurns;
    var oiledSet = spec.oiledTurns;
    var pressure = spec.pressureGain;

    if (spec.bonusIfSoakedOrShielded > 0 &&
        (enemy.soaked > 0 || enemy.shield > 0)) {
      baseDmg += (spec.bonusIfSoakedOrShielded * itemMult).round();
    }
    if (spec.bonusPoisonPerNeighbor > 0 && venomOilNeighbors > 0) {
      poison += (venomOilNeighbors * spec.bonusPoisonPerNeighbor * item.tierMultiplier)
          .round();
    }
    if (spec.leechIfPoisonedHeal > 0 && enemy.poison > 0) {
      heal += (spec.leechIfPoisonedHeal * item.tierMultiplier).round();
      shield += (spec.leechIfPoisonedShield * item.tierMultiplier).round();
    }

    // 3. Check Negative Anti-Synergies FIRST
    final triggered = <ReactionType>[];
    var clearsBurn = false;
    var clearsOil = false;
    var clearsSoaked = false;
    var clearsChillAndFreeze = false;
    var halvesPoison = false;
    var clearsFlameHalo = false;
    var shredsAllShield = false;
    var halvesEnemyShield = false;
    var appliesFreeze = false;
    var appliesShock = spec.appliesShock;
    var appliesBlight = spec.appliesBlight;
    var aetherRefund = 0;

    var rxDmg = 0;
    var rxPierce = 0;
    var rxShield = 0;
    var rxHeal = 0;
    var rxBurn = 0;
    var rxPoison = 0;
    var rxPressure = 0;

    // Multi-enemy propagation defaults
    var chainShock = false;
    var splashRatio = spec.isAoE ? 1.0 : 0.0;
    var splashBurn = spec.isAoE ? burn : 0;
    var splashPoison = spec.isAoE ? poison : 0;
    var splashBlight = spec.isAoE && spec.appliesBlight;
    var splashShock = spec.isAoE && spec.appliesShock;
    var splashSoaked = spec.isAoE ? spec.soakedTurns : 0;
    var splashOiled = spec.isAoE ? spec.oiledTurns : 0;
    var splashChill = spec.isAoE ? spec.chill : 0;

    String? warningTr;
    var isNegative = false;

    if (elem == ElementType.water &&
        enemy.burn > 0 &&
        affinity != ElementalAffinity.immunity) {
      isNegative = true;
      triggered.add(ReactionType.extinguish);
      clearsBurn = true;
      baseDmg = (baseDmg * 0.60).round();
      basePierce = (basePierce * 0.60).round();
      pressure = -15;
      warningTr = '⚠ SÖNME! Yanık silinir (-%40 Hsr, -15 İmbik)';
    } else if (elem == ElementType.water &&
        enemy.oiled > 0 &&
        affinity != ElementalAffinity.immunity) {
      isNegative = true;
      triggered.add(ReactionType.washOff);
      clearsOil = true;
      soakedSet = 1;
      baseDmg = (baseDmg * 0.70).round();
      pressure = -15;
      warningTr = '⚠ YIKANMA! Yağ akıp gider (-15 İmbik)';
    } else if (elem == ElementType.volt &&
        enemy.oiled > 0 &&
        affinity != ElementalAffinity.immunity) {
      isNegative = true;
      triggered.add(ReactionType.insulation);
      baseDmg = (baseDmg * 0.50).round();
      pressure = -15;
      warningTr = '⚠ YALITIM! Yağ elektriği keser (-%50 Hsr, -15 İmbik)';
    } else if (elem == ElementType.venom &&
        (enemy.chill > 0 || enemy.frozen) &&
        affinity != ElementalAffinity.immunity) {
      isNegative = true;
      triggered.add(ReactionType.frozenVenom);
      poison = (poison * 0.50).floor();
      baseDmg = (baseDmg * 0.75).round();
      pressure = -15;
      warningTr = '⚠ DONUK DAMAR! Zehir yükü yarıya düşer (-15 İmbik)';
    }

    // 4. Positive Order-Dependent Reactions
    if (!isNegative) {
      switch (elem) {
        case ElementType.volt:
          if (affinity != ElementalAffinity.immunity) {
            if (enemy.soaked > 0) {
              triggered.add(ReactionType.electroShock);
              rxDmg += (15 * reactionAmp * heroSpec.voltReactionBonusMult).round();
              appliesShock = true;
              clearsSoaked = true;
              chainShock = true;
              rxPressure += 14 + (heroSpec.voltReactionBonusMult > 1.0 ? 10 : 0);
            } else if (enemy.burn > 0) {
              triggered.add(ReactionType.plasmaSpark);
              rxDmg += (10 * reactionAmp).round();
              if (plasmaRefundAvailable) aetherRefund = 1;
              rxPressure += 12;
            } else if (enemy.chill > 0 || enemy.frozen || enemy.shield > 0) {
              triggered.add(ReactionType.superconductArc);
              rxPierce += (13 * reactionAmp * heroSpec.voltReactionBonusMult).round();
              rxPressure += 15 + (heroSpec.voltReactionBonusMult > 1.0 ? 10 : 0);
            }
          }
        case ElementType.frost:
          if (affinity != ElementalAffinity.immunity && enemy.soaked > 0) {
            triggered.add(ReactionType.solidFreeze);
            appliesFreeze = true;
            rxShield += (8 * reactionAmp).round();
            clearsSoaked = true;
            rxPressure += 14;
          }
        case ElementType.ember:
          if (affinity != ElementalAffinity.immunity) {
            if (enemy.frozen || enemy.chill > 0) {
              triggered.add(ReactionType.thermalShatter);
              rxPierce += (16 * reactionAmp).round();
              halvesEnemyShield = true;
              clearsChillAndFreeze = true;
              rxPressure += 15;
            } else if (enemy.oiled > 0) {
              triggered.add(ReactionType.hellfireBlast);
              rxDmg += (16 * reactionAmp).round();
              rxBurn += (6 * reactionAmp).round();
              clearsOil = true;
              splashRatio = max(splashRatio, 0.60);
              splashBurn = max(splashBurn, 3);
              rxPressure += 15;
            } else if (enemy.poison >= 3) {
              triggered.add(ReactionType.gasDetonation);
              rxDmg += ((enemy.poison * 2.5) * reactionAmp).round();
              rxBurn += 3;
              halvesPoison = true;
              splashRatio = max(splashRatio, 0.50);
              splashPoison = max(splashPoison, 2);
              rxPressure += 15;
            }
          }
        case ElementType.venom:
          if (enemy.oiled > 0) {
            triggered.add(ReactionType.corrosiveBile);
            shredsAllShield = true;
            clearsOil = true;
            if (affinity != ElementalAffinity.immunity) {
              final bonusP = max(4, (enemy.poison * 0.6).ceil());
              rxPoison += (bonusP * reactionAmp).round();
            }
            rxPressure += 14;
          } else if (enemy.soaked > 0) {
            triggered.add(ReactionType.toxicMire);
            appliesBlight = true;
            clearsSoaked = true;
            splashBlight = true;
            splashPoison = max(splashPoison, 2);
            if (affinity != ElementalAffinity.immunity) {
              rxPoison += (4 * reactionAmp).round();
            }
            rxPressure += 13;
          }
        case ElementType.water:
          if (enemy.spec.trait == EnemyTrait.flameHalo &&
              enemy.flameHaloActive) {
            clearsFlameHalo = true;
            rxPierce += 8;
            rxPressure += 12;
          }
        case ElementType.oil:
        case ElementType.bloodVoid:
          break;
      }

      final hasPos = triggered.isNotEmpty;
      if (hasPos && enemy.curse > 0) {
        triggered.add(ReactionType.forbiddenResonance);
        rxDmg = (rxDmg * 1.35).round();
        rxPierce = (rxPierce * 1.35).round();
        rxHeal += 5;
        rxPressure += 8;
      }

      if (hasPos && hasMortar) {
        if (rxPierce > 0) {
          rxPierce += 4;
        } else {
          rxDmg += 4;
        }
      }
    }

    // 5. Elemental Affinity & Enemy Immunity Responses
    var enemySelfHeal = 0;
    var enemyBonusShield = 0;
    var enemyOvercharge = 0;

    final affinityMult = switch (affinity) {
      ElementalAffinity.weakness => 1.60,
      ElementalAffinity.resistance => 0.50,
      ElementalAffinity.immunity => 0.0,
      ElementalAffinity.neutral => 1.0,
    };

    if (affinity == ElementalAffinity.immunity) {
      baseDmg = 0;
      basePierce = 0;
      burn = 0;
      poison = 0;
      chill = 0;
      soakedSet = 0;
      oiledSet = 0;
      if (enemy.spec.trait == EnemyTrait.liquidBody &&
          elem == ElementType.water) {
        enemySelfHeal = 10;
        warningTr = '⚠ BAĞIŞIK! Cıva Sülüğü sudan +10 Can yeniler!';
      } else if (enemy.spec.trait == EnemyTrait.flameHalo &&
          elem == ElementType.ember) {
        enemyBonusShield = 10;
        warningTr = '⚠ BAĞIŞIK! Malakor ateşten +10 Kalkan kazanır!';
      } else if (enemy.spec.trait == EnemyTrait.overchargeCoil &&
          elem == ElementType.volt) {
        enemyOvercharge = 7;
        warningTr = '⚠ BAĞIŞIK! Kukla elektrikle +7 saldırı yüklenir!';
      } else {
        warningTr ??= '⚠ BAĞIŞIK! ${elem.labelTr} hasarı işlemez!';
      }
    } else {
      baseDmg = (baseDmg * affinityMult).round();
      basePierce = (basePierce * affinityMult).round();
      if (rxDmg > 0) rxDmg = (rxDmg * affinityMult).round();
      if (rxPierce > 0) rxPierce = (rxPierce * affinityMult).round();
    }

    // 6. Curse amplifies direct & piercing damage by +25%
    final curseMult = enemy.curse > 0 ? 1.25 : 1.0;
    var totalDmg = ((baseDmg + rxDmg) * curseMult).round();
    var totalPierce = ((basePierce + rxPierce) * curseMult).round();

    // 7. Enemy Trait Modifiers
    final hasPosReaction =
        triggered.any((r) => !ReactionCatalog.byType(r).isNegative);
    var evaded = false;
    var reflected = 0;

    if (enemy.spec.trait == EnemyTrait.ironPlating &&
        enemy.shield > 0 &&
        !shredsAllShield &&
        totalDmg > 0) {
      totalDmg = (totalDmg * 0.65).round();
    }

    if (enemy.spec.trait == EnemyTrait.evasiveSwarm &&
        !enemy.firstSingleHitEvadedThisTurn &&
        !hasPosReaction &&
        (totalDmg > 0 || totalPierce > 0)) {
      evaded = true;
      totalDmg = (totalDmg * 0.5).round();
      totalPierce = (totalPierce * 0.5).round();
    }

    if (enemy.spec.trait == EnemyTrait.thornyShell &&
        enemy.shield > 0 &&
        !shredsAllShield &&
        totalDmg > 0 &&
        totalPierce == 0) {
      reflected += 3;
    }

    if (enemy.spec.trait == EnemyTrait.frostWard &&
        affinity != ElementalAffinity.weakness &&
        !hasPosReaction &&
        affinity != ElementalAffinity.immunity) {
      enemyBonusShield += 6;
    }

    if (enemy.spec.trait == EnemyTrait.mirrorWard &&
        affinity != ElementalAffinity.weakness &&
        totalDmg > 0) {
      reflected += max(2, (totalDmg * 0.25).round());
    }

    // 8. Relics, Hero Class Passive & Master Synthesis
    var totalBurn = burn + rxBurn;
    final totalPoison = poison + rxPoison;
    if (hasCinder && totalBurn > 0) {
      totalBurn = (totalBurn * 1.5).ceil();
    }

    var totalShield = shield + rxShield;
    final totalHeal = heal + rxHeal;

    final triggersMasterSynth =
        hasPosReaction && positiveReactionsThisTurn == 1;
    var totalPressure = isNegative ? pressure : (pressure + rxPressure);
    if (totalPressure > 0) {
      var pMult = heroSpec.pressureBonusMult;
      if (hasSilverAlembic) pMult *= 1.30;
      totalPressure = (totalPressure * pMult).round();
    }
    if (triggersMasterSynth) {
      totalPressure += 25;
      totalShield += hasGloves ? 20 : 10;
    }

    if (hasFrostLens && totalShield > 0) {
      totalShield = (totalShield * 1.25).round();
    }

    final headlineParts = <String>[];
    if (triggered.isNotEmpty) {
      headlineParts.add(
        triggered.map((t) => ReactionCatalog.byType(t).nameTr).join(' + '),
      );
    } else if (spec.isAoE) {
      headlineParts.add('ALAN: ${spec.name}');
    } else if (clearsFlameHalo) {
      headlineParts.add('Alev Halesi Söndürüldü!');
    } else {
      headlineParts.add('${spec.name} ${item.tierRoman}');
    }
    if (triggersMasterSynth) {
      headlineParts.add('USTA SENTEZ!');
    }

    return CastPlan(
      itemCoord: coord,
      itemUid: item.uid,
      itemSpecId: item.specId,
      element: elem,
      labelTr: '${spec.name} ${item.tierRoman}',
      isAoECast: spec.isAoE,
      chargesBefore: item.charges,
      chargesAfter: max(0, item.charges - 1),
      willShatterBottle: item.charges <= 1,
      affinity: affinity,
      passiveResonanceNeighbors: sameElemNeighbors,
      amplifiedByCatalyst: catalystAmp,
      triggeredReactions: triggered,
      totalDamage: totalDmg,
      totalPiercingDamage: totalPierce,
      totalShield: totalShield,
      totalHeal: totalHeal,
      burnDelta: totalBurn,
      poisonDelta: totalPoison,
      chillDelta: chill,
      curseDelta: curse,
      soakedTurnsToSet: soakedSet,
      oiledTurnsToSet: oiledSet,
      appliesFreeze: appliesFreeze,
      appliesShock: appliesShock,
      appliesBlight: appliesBlight,
      clearsBurn: clearsBurn,
      clearsOil: clearsOil,
      clearsSoaked: clearsSoaked,
      clearsChillAndFreeze: clearsChillAndFreeze,
      halvesPoison: halvesPoison,
      clearsFlameHalo: clearsFlameHalo,
      shredsAllShield: shredsAllShield,
      halvesEnemyShield: halvesEnemyShield,
      aetherRefund: aetherRefund,
      pressureDelta: totalPressure,
      enemySelfHealOnImmune: enemySelfHeal,
      enemyBonusShieldOnTrait: enemyBonusShield,
      enemyOverchargeBonusAtk: enemyOvercharge,
      reflectedDamageToPlayer: reflected,
      evadedBySwarm: evaded,
      breaksAshSeal: hasPosReaction,
      triggersMasterSynthesis: triggersMasterSynth,
      chainShockToOthers: chainShock,
      splashDamageRatio: splashRatio,
      splashBurn: splashBurn,
      splashPoison: splashPoison,
      splashBlight: splashBlight,
      splashShock: splashShock,
      splashSoakedTurns: splashSoaked,
      splashOiledTurns: splashOiled,
      splashChill: splashChill,
      warningTr: warningTr,
      headlineTr: headlineParts.join(' • '),
    );
  }

  /// Magnum Opus (Büyük Dönüşüm): 0 Aether, 0 Charges — hits ALL living enemies!
  static CastPlan planMagnumOpus({
    required List<SatchelItem> items,
    required EnemyCombatSnapshot enemy,
    required List<String> relicIds,
  }) {
    final distinctElements = items
        .where((i) => !i.isEmpty && !i.ashSealed)
        .map((i) => i.spec.element)
        .toSet()
        .length;
    final hasFrostLens = relicIds.contains('frost_lens');
    final curseMult = enemy.curse > 0 ? 1.25 : 1.0;

    final pierce = ((16 + distinctElements * 7) * curseMult).round();
    final shield = hasFrostLens ? 19 : 15;

    return CastPlan(
      itemCoord: null,
      itemUid: null,
      itemSpecId: null,
      element: ElementType.bloodVoid,
      labelTr: 'Büyük Dönüşüm',
      isMagnumOpus: true,
      isAoECast: true,
      totalPiercingDamage: pierce,
      totalShield: shield,
      curseDelta: 2,
      halvesEnemyShield: true,
      breaksAshSeal: true,
      splashDamageRatio: 1.0,
      headlineTr: 'BÜYÜK DÖNÜŞÜM! ($distinctElements Element • ALAN)',
    );
  }

  static CastPlan planEmergencySpark() {
    return const CastPlan(
      itemCoord: null,
      itemUid: null,
      itemSpecId: null,
      element: null,
      labelTr: 'Kırık Şişe Kıvılcımı',
      isEmergencySpark: true,
      totalDamage: 4,
      pressureDelta: 6,
      headlineTr: 'Kırık Şişe Kıvılcımı (4 Hsr)',
    );
  }

  static List<(SatchelCoord, SatchelCoord, Color)> findPassiveConduitLinks({
    required List<SatchelItem> items,
    required Set<SatchelCoord> cursedTiles,
  }) {
    final byCoord = <SatchelCoord, SatchelItem>{
      for (final item in items) item.coord: item,
    };
    final seen = <String>{};
    final links = <(SatchelCoord, SatchelCoord, Color)>[];

    for (final a in items) {
      if (a.ashSealed || a.isEmpty || cursedTiles.contains(a.coord)) continue;
      for (final nCoord in a.coord.orthogonalNeighbors()) {
        final b = byCoord[nCoord];
        if (b == null || b.ashSealed || b.isEmpty || cursedTiles.contains(nCoord)) {
          continue;
        }
        final dc = nCoord.col - a.col;
        final dr = nCoord.row - a.row;
        final connected = a.spec.conduits.allowsDirection(dc, dr) ||
            b.spec.conduits.allowsDirection(-dc, -dr);
        if (!connected) continue;

        final sameElem = a.spec.element == b.spec.element;
        final hasCatalyst = a.spec.isCatalyst || b.spec.isCatalyst;
        if (!sameElem && !hasCatalyst) continue;

        final key = _edgeKey(a.coord, b.coord);
        if (seen.add(key)) {
          final color = hasCatalyst
              ? const Color(0xFF8AE0C8)
              : a.spec.element.color;
          links.add((a.coord, b.coord, color));
        }
      }
    }
    return links;
  }

  static String _edgeKey(SatchelCoord a, SatchelCoord b) {
    final ia = a.row * 4 + a.col;
    final ib = b.row * 4 + b.col;
    return ia < ib ? '$ia-$ib' : '$ib-$ia';
  }
}
