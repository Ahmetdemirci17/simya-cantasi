import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simya_cantasi/engine/combat_engine.dart';
import 'package:simya_cantasi/engine/reaction_resolver.dart';
import 'package:simya_cantasi/engine/shop_engine.dart';
import 'package:simya_cantasi/models/achievement_models.dart';
import 'package:simya_cantasi/models/alchemy_models.dart';
import 'package:simya_cantasi/models/difficulty_config.dart';
import 'package:simya_cantasi/models/enemy_models.dart';
import 'package:simya_cantasi/models/hero_class.dart';
import 'package:simya_cantasi/models/run_models.dart';
import 'package:simya_cantasi/storage/progress_repository.dart';

void main() {
  EnemyCombatSnapshot neutralEnemy({
    String enemyId = 'ash_acolyte',
    int shield = 0,
    int soaked = 0,
    int oiled = 0,
    int burn = 0,
    int poison = 0,
    int chill = 0,
    bool frozen = false,
    int curse = 0,
    bool flameHaloActive = false,
    bool firstEvaded = false,
  }) {
    final spec = EnemyCatalog.byId(enemyId);
    return EnemyCombatSnapshot(
      spec: spec,
      phaseTwo: false,
      hp: spec.baseHp,
      maxHp: spec.baseHp,
      shield: shield,
      soaked: soaked,
      oiled: oiled,
      burn: burn,
      poison: poison,
      chill: chill,
      frozen: frozen,
      curse: curse,
      blighted: 0,
      shocked: 0,
      adaptiveResist: null,
      flameHaloActive: flameHaloActive,
      firstSingleHitEvadedThisTurn: firstEvaded,
    );
  }

  CastPlan planSingle(
    String specId, {
    required EnemyCombatSnapshot enemy,
    List<SatchelItem>? extraItems,
    List<String> relics = const [],
    bool plasmaAvail = true,
    int posSoFar = 0,
    HeroClassId heroClass = HeroClassId.plagueAlchemist,
    DailyMutator dailyMutator = DailyMutator.none,
  }) {
    final spec = ItemCatalog.byId(specId);
    final items = [
      SatchelItem(
        uid: 'main',
        specId: specId,
        col: 1,
        row: 1,
        charges: spec.defaultMaxCharges,
        maxCharges: spec.defaultMaxCharges,
      ),
      ...?extraItems,
    ];
    return ReactionResolver.planCast(
      items: items,
      cursedTiles: const {},
      coord: const SatchelCoord(1, 1),
      enemy: enemy,
      relicIds: relics,
      plasmaRefundAvailable: plasmaAvail,
      positiveReactionsThisTurn: posSoFar,
      heroClass: heroClass,
      dailyMutator: dailyMutator,
    )!;
  }

  group('ReactionResolver — 10 Positive Order-Dependent Combos', () {
    test('1. Water -> Electric triggers Electro-Shock (+bonus dmg + Shock + Chain)', () {
      final dry = planSingle('volt_coil', enemy: neutralEnemy(enemyId: 'rust_warden'));
      final wet = planSingle('volt_coil', enemy: neutralEnemy(enemyId: 'rust_warden', soaked: 2));
      expect(wet.triggeredReactions, contains(ReactionType.electroShock));
      expect(wet.appliesShock, isTrue);
      expect(wet.clearsSoaked, isTrue);
      expect(wet.chainShockToOthers, isTrue);
      expect(wet.totalDamage, greaterThan(dry.totalDamage + 15));
    });

    test('2. Water -> Frost triggers Solid Freeze (+8 Shield & Freeze)', () {
      final p = planSingle('frost_vial', enemy: neutralEnemy(soaked: 2));
      expect(p.triggeredReactions, contains(ReactionType.solidFreeze));
      expect(p.appliesFreeze, isTrue);
      expect(p.clearsSoaked, isTrue);
      expect(p.totalShield, 16);
    });

    test('3. Frozen/Chilled -> Fire triggers Thermal Shatter (piercing + half shield)', () {
      final p = planSingle(
        'ember_flask',
        enemy: neutralEnemy(enemyId: 'leech_harvester', frozen: true, shield: 20),
      );
      expect(p.triggeredReactions, contains(ReactionType.thermalShatter));
      expect(p.totalPiercingDamage, greaterThanOrEqualTo(16));
      expect(p.halvesEnemyShield, isTrue);
      expect(p.clearsChillAndFreeze, isTrue);
    });

    test('4. Oil -> Fire triggers Hellfire Blast (+dmg + 6 burn + AoE splash)', () {
      final p = planSingle(
        'ember_flask',
        enemy: neutralEnemy(enemyId: 'leech_harvester', oiled: 2),
      );
      expect(p.triggeredReactions, contains(ReactionType.hellfireBlast));
      expect(p.burnDelta, 9);
      expect(p.clearsOil, isTrue);
      expect(p.splashDamageRatio, greaterThan(0));
      expect(p.totalDamage, greaterThan(30));
    });

    test('5. Poison (>=3) -> Fire triggers Gas Detonation (2.5x poison burst + splash)', () {
      final p = planSingle(
        'ember_flask',
        enemy: neutralEnemy(enemyId: 'leech_harvester', poison: 8),
      );
      expect(p.triggeredReactions, contains(ReactionType.gasDetonation));
      expect(p.halvesPoison, isTrue);
      expect(p.burnDelta, 6);
      expect(p.splashDamageRatio, greaterThan(0));
      expect(p.totalDamage, greaterThan(40));
    });

    test('6. Oil -> Venom triggers Corrosive Bile (shreds shield even vs Venom-immune)', () {
      final p = planSingle(
        'venom_extract',
        enemy: neutralEnemy(enemyId: 'iron_maiden', oiled: 2, shield: 24),
      );
      expect(p.triggeredReactions, contains(ReactionType.corrosiveBile));
      expect(p.shredsAllShield, isTrue);
      expect(p.clearsOil, isTrue);
    });

    test('7. Water -> Venom triggers Toxic Mire (applies Blight anti-heal + splash)', () {
      final p = planSingle(
        'venom_extract',
        enemy: neutralEnemy(enemyId: 'leech_harvester', soaked: 2),
      );
      expect(p.triggeredReactions, contains(ReactionType.toxicMire));
      expect(p.appliesBlight, isTrue);
      expect(p.splashBlight, isTrue);
      expect(p.clearsSoaked, isTrue);
    });

    test('8. Shielded/Chilled -> Electric triggers Superconduct Arc (piercing + pressure)', () {
      final p = planSingle(
        'volt_coil',
        enemy: neutralEnemy(enemyId: 'slag_golem', shield: 20),
      );
      expect(p.triggeredReactions, contains(ReactionType.superconductArc));
      expect(p.totalPiercingDamage, greaterThanOrEqualTo(20));
    });

    test('9. Cursed + Positive Reaction triggers Forbidden Resonance (+35% & +5 Heal)', () {
      final uncursed = planSingle('volt_coil', enemy: neutralEnemy(soaked: 2, curse: 0));
      final cursed = planSingle('volt_coil', enemy: neutralEnemy(soaked: 2, curse: 2));
      expect(cursed.triggeredReactions, contains(ReactionType.electroShock));
      expect(cursed.triggeredReactions, contains(ReactionType.forbiddenResonance));
      expect(cursed.totalHeal, 5);
      expect(cursed.totalDamage, greaterThan(uncursed.totalDamage));
    });

    test('10. Burn -> Electric triggers Plasma Spark (+1 Aether once per turn)', () {
      final p1 = planSingle('volt_coil', enemy: neutralEnemy(burn: 3), plasmaAvail: true);
      expect(p1.triggeredReactions, contains(ReactionType.plasmaSpark));
      expect(p1.aetherRefund, 1);

      final p2 = planSingle('volt_coil', enemy: neutralEnemy(burn: 3), plasmaAvail: false);
      expect(p2.aetherRefund, 0);
    });
  });

  group('ReactionResolver — 4 Negative Anti-Synergies (Order Matters!)', () {
    test('1. Fire (Burn) -> Water triggers EXTINGUISH (erases Burn, -40% dmg, -15 pressure)', () {
      final normal = planSingle('tide_flask', enemy: neutralEnemy(enemyId: 'ash_acolyte', burn: 0));
      final ext = planSingle('tide_flask', enemy: neutralEnemy(enemyId: 'ash_acolyte', burn: 5));
      expect(ext.hasNegativeReaction, isTrue);
      expect(ext.triggeredReactions, contains(ReactionType.extinguish));
      expect(ext.clearsBurn, isTrue);
      expect(ext.pressureDelta, -15);
      expect(ext.totalPiercingDamage, lessThan(normal.totalPiercingDamage));
    });

    test('2. Oil -> Water triggers WASH OFF (erases Oil, -15 pressure)', () {
      final p = planSingle('cistern_water', enemy: neutralEnemy(oiled: 2));
      expect(p.hasNegativeReaction, isTrue);
      expect(p.triggeredReactions, contains(ReactionType.washOff));
      expect(p.clearsOil, isTrue);
      expect(p.pressureDelta, -15);
    });

    test('3. Oil -> Electric triggers INSULATION (-50% Volt dmg, -15 pressure)', () {
      final clean = planSingle('volt_coil', enemy: neutralEnemy(enemyId: 'ash_acolyte', oiled: 0));
      final ins = planSingle('volt_coil', enemy: neutralEnemy(enemyId: 'ash_acolyte', oiled: 2));
      expect(ins.hasNegativeReaction, isTrue);
      expect(ins.triggeredReactions, contains(ReactionType.insulation));
      expect(ins.totalDamage, lessThan(clean.totalDamage));
      expect(ins.pressureDelta, -15);
    });

    test('4. Frost (Chill) -> Venom triggers FROZEN VENOM (halves poison, -15 pressure)', () {
      final clean = planSingle('venom_extract', enemy: neutralEnemy(enemyId: 'rust_warden', chill: 0));
      final froz = planSingle('venom_extract', enemy: neutralEnemy(enemyId: 'rust_warden', chill: 2));
      expect(froz.hasNegativeReaction, isTrue);
      expect(froz.triggeredReactions, contains(ReactionType.frozenVenom));
      expect(froz.poisonDelta, lessThan(clean.poisonDelta));
      expect(froz.pressureDelta, -15);
    });
  });

  group('CombatEngine — 3 Actions, 3/3 Finite Charges & Master Synthesis', () {
    test('Flask shatters after exactly 3 uses and is permanently removed from RunState', () {
      final run = RunState.newRun(DifficultyTier.alchemist, random: Random(1));
      final engine = CombatEngine(runState: run, enemySpec: EnemyCatalog.byId('slag_golem'));
      expect(engine.aether, 3);
      expect(run.satchelItems.length, 6);
      expect(run.totalRemainingCharges, 18);

      for (var cast = 1; cast <= 3; cast++) {
        engine.selectSlot(const SatchelCoord(1, 1));
        final res = engine.commitSelectedCast()!;
        expect(res.plan.chargesBefore, 4 - cast);
        expect(res.plan.chargesAfter, 3 - cast);
        expect(res.plan.willShatterBottle, cast == 3);
      }

      expect(engine.aether, 0);
      expect(engine.battleItems.any((i) => i.coord == const SatchelCoord(1, 1)), isFalse);
      expect(run.satchelItems.any((i) => i.coord == const SatchelCoord(1, 1)), isFalse);
      expect(run.satchelItems.length, 5);
      expect(run.totalRemainingCharges, 15);
      expect(run.stats.bottlesShattered, 1);
    });

    test('Passive neighbor conduits boost cast WITHOUT consuming neighbor charges', () {
      final solo = planSingle('ember_flask', enemy: neutralEnemy(enemyId: 'leech_harvester'));
      final withNeighbors = planSingle(
        'ember_flask',
        enemy: neutralEnemy(enemyId: 'leech_harvester', oiled: 2),
        extraItems: const [
          SatchelItem(uid: 'n1', specId: 'sulfur_jar', col: 2, row: 1, charges: 3),
          SatchelItem(uid: 'cat', specId: 'rune_catalyst', col: 1, row: 0, charges: 3),
        ],
      );
      expect(withNeighbors.passiveResonanceNeighbors, 1);
      expect(withNeighbors.amplifiedByCatalyst, isTrue);
      expect(withNeighbors.totalDamage, greaterThan(solo.totalDamage * 2));
    });

    test('Master Synthesis triggers on 2nd positive reaction in same turn (Water -> Freeze -> Shatter!)', () {
      final run = RunState.newRun(DifficultyTier.alchemist, random: Random(2));
      final engine = CombatEngine(runState: run, enemySpec: EnemyCatalog.byId('boss_vespera'));

      engine.selectSlot(const SatchelCoord(1, 1)); // Cistern Water
      engine.commitSelectedCast();
      expect(engine.enemySoaked, 2);

      engine.selectSlot(const SatchelCoord(0, 2)); // Frost Vial -> Solid Freeze
      final r1 = engine.commitSelectedCast()!;
      expect(r1.plan.triggeredReactions, contains(ReactionType.solidFreeze));
      expect(engine.enemyFrozen, isTrue);
      expect(engine.positiveReactionsThisTurn, 1);

      engine.selectSlot(const SatchelCoord(0, 1)); // Ember Flask -> Thermal Shatter + Master Synthesis!
      final r2 = engine.commitSelectedCast()!;
      expect(r2.plan.triggeredReactions, contains(ReactionType.thermalShatter));
      expect(r2.plan.triggersMasterSynthesis, isTrue);
      expect(engine.masterSynthesisGoldEarned, 10);
      expect(run.stats.masterSyntheses, 1);
      expect(engine.alembicPressure, greaterThanOrEqualTo(70));
    });

    test('Emergency Spark prevents soft-lock when all bottles break (0 flasks)', () {
      final run = RunState.newRun(DifficultyTier.alchemist, random: Random(3));
      run.satchelItems.clear();
      final engine = CombatEngine(runState: run, enemySpec: EnemyCatalog.byId('ash_acolyte'));
      expect(engine.hasUsableFlask, isFalse);

      final beforeHp = engine.enemyHp;
      final spark = engine.commitEmergencySpark();
      expect(spark, isNotNull);
      expect(engine.enemyHp, beforeHp - 4);
      expect(engine.aether, 2);
    });

    test('Extinguish in live CombatEngine erases enemy Burn & drops Alembic Pressure', () {
      final run = RunState.newRun(DifficultyTier.alchemist, random: Random(4));
      final engine = CombatEngine(runState: run, enemySpec: EnemyCatalog.byId('rust_warden'));
      engine.alembicPressure = 30;

      engine.selectSlot(const SatchelCoord(0, 1)); // Ember Flask
      engine.commitSelectedCast();
      expect(engine.enemyBurn, greaterThan(0));
      final pressAfterFire = engine.alembicPressure;

      engine.selectSlot(const SatchelCoord(1, 1)); // Cistern Water -> Extinguish!
      final extRes = engine.commitSelectedCast()!;
      expect(extRes.plan.triggeredReactions, contains(ReactionType.extinguish));
      expect(engine.enemyBurn, 0);
      expect(engine.alembicPressure, pressAfterFire - 15);
      expect(run.stats.antiSynergiesTriggered, 1);
    });
  });

  group('v3.0 Multi-Enemy Combat (2v1 & 3v1), Chain Lightning & Rare Hybrid AoE', () {
    test('Multi-enemy pack spawns 2-3 targets, supports target switch & auto-switches on kill', () {
      final run = RunState.newRun(DifficultyTier.alchemist, random: Random(20));
      final engine = CombatEngine(
        runState: run,
        enemySpecs: [
          EnemyCatalog.byId('ash_acolyte'),
          EnemyCatalog.byId('rust_warden'),
          EnemyCatalog.byId('mercury_leech'),
        ],
      );
      expect(engine.enemies.length, 3);
      expect(engine.selectedTargetIndex, 0);

      engine.selectTarget(1);
      expect(engine.selectedTargetIndex, 1);
      expect(engine.selectedEnemy.spec.id, 'rust_warden');

      // Reduce target 1 to 1 HP and finish it -> selection should auto-jump to alive enemy!
      engine.enemies[1].hp = 1;
      engine.enemies[1].shield = 0;
      engine.selectSlot(const SatchelCoord(2, 1)); // Volt Coil
      final res = engine.commitSelectedCast()!;
      expect(res.primaryKilled, isTrue);
      expect(engine.enemies[1].isAlive, isFalse);
      expect(engine.selectedEnemy.isAlive, isTrue);
      expect(engine.status, CombatStatus.ongoing);
    });

    test('Water -> Electric triggers Chain Lightning across multiple wet enemies', () {
      final run = RunState.newRun(DifficultyTier.alchemist, random: Random(21));
      final engine = CombatEngine(
        runState: run,
        enemySpecs: [
          EnemyCatalog.byId('rust_warden'),
          EnemyCatalog.byId('ash_acolyte'),
        ],
      );
      // Both enemies are soaked
      engine.enemies[0].soaked = 2;
      engine.enemies[1].soaked = 2;
      final hp1Before = engine.enemies[1].hp;

      engine.selectTarget(0);
      engine.selectSlot(const SatchelCoord(2, 1)); // Volt Coil
      final res = engine.commitSelectedCast()!;

      expect(res.plan.triggeredReactions, contains(ReactionType.electroShock));
      expect(res.secondaryHits.length, 1);
      expect(res.secondaryHits.first.enemyIndex, 1);
      expect(res.secondaryHits.first.isChainLightning, isTrue);
      expect(res.secondaryHits.first.appliedShock, isTrue);
      expect(engine.enemies[1].hp, lessThan(hp1Before));
      expect(engine.enemies[1].shocked, greaterThan(0));
      expect(run.stats.multiTargetHits, greaterThanOrEqualTo(1));
    });

    test('Oil -> Fire Hellfire Blast splashes AoE fire & burn to adjacent enemies', () {
      final run = RunState.newRun(DifficultyTier.alchemist, random: Random(22));
      final engine = CombatEngine(
        runState: run,
        enemySpecs: [
          EnemyCatalog.byId('leech_harvester'),
          EnemyCatalog.byId('ash_acolyte'),
        ],
      );
      engine.enemies[0].oiled = 2;
      final hp1Before = engine.enemies[1].hp;

      engine.selectTarget(0);
      engine.selectSlot(const SatchelCoord(0, 1)); // Ember Flask
      final res = engine.commitSelectedCast()!;

      expect(res.plan.triggeredReactions, contains(ReactionType.hellfireBlast));
      expect(res.secondaryHits.length, 1);
      expect(engine.enemies[1].hp, lessThan(hp1Before));
      expect(engine.enemies[1].burn, greaterThan(0));
    });

    test('Rare Hybrid AoE Flask (Napalm Keg / Storm Cell) has 2/2 charges and hits ALL enemies', () {
      final run = RunState.newRun(DifficultyTier.alchemist, random: Random(23));
      final kegSpec = ItemCatalog.byId('napalm_keg');
      expect(kegSpec.isRareHybrid, isTrue);
      expect(kegSpec.isAoE, isTrue);
      expect(kegSpec.defaultMaxCharges, 2);

      run.satchelItems.add(
        const SatchelItem(
          uid: 'rare1',
          specId: 'napalm_keg',
          col: 3,
          row: 0,
          charges: 2,
          maxCharges: 2,
        ),
      );

      final engine = CombatEngine(
        runState: run,
        enemySpecs: [
          EnemyCatalog.byId('leech_harvester'),
          EnemyCatalog.byId('rust_warden'),
          EnemyCatalog.byId('ash_acolyte'),
        ],
      );

      engine.selectTarget(0);
      engine.selectSlot(const SatchelCoord(3, 0));
      final res = engine.commitSelectedCast()!;

      expect(res.plan.isAoECast, isTrue);
      expect(res.secondaryHits.length, 2);
      expect(engine.enemies[0].burn, greaterThan(0));
      expect(engine.enemies[1].burn, greaterThan(0));
      expect(engine.enemies[2].burn, greaterThan(0));
      expect(engine.enemies[1].oiled, greaterThan(0));
      expect(res.plan.chargesAfter, 1);
    });

    test('Magnum Opus hits all alive enemies in a 3v1 pack', () {
      final run = RunState.newRun(DifficultyTier.alchemist, random: Random(24));
      final engine = CombatEngine(
        runState: run,
        enemySpecs: [
          EnemyCatalog.byId('slag_golem'),
          EnemyCatalog.byId('rust_warden'),
          EnemyCatalog.byId('ash_acolyte'),
        ],
      );
      final hpsBefore = engine.enemies.map((e) => e.hp).toList();
      engine.alembicPressure = 100;
      final res = engine.commitMagnumOpus()!;

      expect(res.plan.isAoECast, isTrue);
      expect(res.secondaryHits.length, 2);
      for (var i = 0; i < 3; i++) {
        expect(engine.enemies[i].hp, lessThan(hpsBefore[i]));
      }
    });
  });

  group('v3.0 Playable Hero Classes & Active Blood Distill Skill', () {
    test('3 Hero Classes have distinct loadouts and Storm Clockmaker boosts Electro-Shock +25%', () {
      expect(HeroClassCatalog.all.length, 3);
      final plaguePlan = planSingle(
        'volt_coil',
        enemy: neutralEnemy(enemyId: 'rust_warden', soaked: 2),
        heroClass: HeroClassId.plagueAlchemist,
      );
      final stormPlan = planSingle(
        'volt_coil',
        enemy: neutralEnemy(enemyId: 'rust_warden', soaked: 2),
        heroClass: HeroClassId.stormClockmaker,
      );
      expect(stormPlan.totalDamage, greaterThan(plaguePlan.totalDamage));
      expect(stormPlan.pressureDelta, greaterThan(plaguePlan.pressureDelta));
    });

    test('Blood Surgeon active skill spends 6 HP -> +1 Charge to lowest bottle & +2 Curse (1/turn)', () {
      final run = RunState.newRun(
        DifficultyTier.alchemist,
        heroClass: HeroClassId.bloodSurgeon,
        random: Random(25),
      );
      expect(run.heroSpec.hasBloodDistillSkill, isTrue);
      final engine = CombatEngine(runState: run, enemySpec: EnemyCatalog.byId('slag_golem'));

      // Spend 1 charge on slot (0,1) so it becomes 2/3
      engine.selectSlot(const SatchelCoord(0, 1));
      engine.commitSelectedCast();
      expect(
        engine.battleItems.firstWhere((i) => i.coord == const SatchelCoord(0, 1)).charges,
        2,
      );

      final hpBefore = run.hp;
      expect(engine.canUseBloodDistill, isTrue);
      final msg = engine.useBloodDistill();
      expect(msg, isNotNull);
      expect(run.hp, hpBefore - 6);
      expect(engine.selectedEnemy.curse, 2);
      expect(
        engine.battleItems.firstWhere((i) => i.coord == const SatchelCoord(0, 1)).charges,
        3,
      );
      expect(run.itemAt(const SatchelCoord(0, 1))!.charges, 3);

      // Cannot use twice on same turn
      expect(engine.canUseBloodDistill, isFalse);
      expect(engine.useBloodDistill(), isNull);
    });
  });

  group('Enemy Diversity, Traits & Boss Phase II Swaps', () {
    test('Boss Malakor gains +10 Shield from Fire immunity; Water clears Flame Halo', () {
      final run = RunState.newRun(DifficultyTier.alchemist, random: Random(5));
      final engine = CombatEngine(runState: run, enemySpec: EnemyCatalog.byId('boss_malakor'));
      expect(engine.enemyFlameHaloActive, isTrue);
      final initShield = engine.enemyShield;

      engine.selectSlot(const SatchelCoord(0, 1)); // Ember Flask
      final fireRes = engine.commitSelectedCast()!;
      expect(fireRes.plan.affinity, ElementalAffinity.immunity);
      expect(engine.enemyShield, initShield + 10);

      engine.selectSlot(const SatchelCoord(1, 1)); // Cistern Water
      final waterRes = engine.commitSelectedCast()!;
      expect(waterRes.plan.clearsFlameHalo, isTrue);
      expect(engine.enemyFlameHaloActive, isFalse);
    });

    test('Mercury Leech heals +10 HP when hit by Water; Volt Automaton overcharges on Volt', () {
      final run = RunState.newRun(DifficultyTier.alchemist, random: Random(6));
      final leech = CombatEngine(runState: run, enemySpec: EnemyCatalog.byId('mercury_leech'));
      leech.enemyHp = 40;
      leech.selectSlot(const SatchelCoord(1, 1)); // Cistern Water
      leech.commitSelectedCast();
      expect(leech.enemyHp, 50);

      final auto = CombatEngine(runState: run, enemySpec: EnemyCatalog.byId('volt_automaton'));
      auto.selectSlot(const SatchelCoord(2, 1)); // Volt Coil
      auto.commitSelectedCast();
      expect(auto.enemyBonusAtkNextTurn, 7);
    });

    test('Solid Freeze skips regular enemy turn completely', () {
      final run = RunState.newRun(DifficultyTier.alchemist, random: Random(7));
      final engine = CombatEngine(runState: run, enemySpec: EnemyCatalog.byId('ash_acolyte'));
      engine.enemyFrozen = true;
      final hpBefore = run.hp;
      final rep = engine.endPlayerTurn();
      expect(rep.wasFrozenSkipped, isTrue);
      expect(run.hp, hpBefore);
    });

    test('Eclipse Boss Phase II flips weaknesses (Water/Volt -> Ember/Frost) & immunities', () {
      final run = RunState.newRun(DifficultyTier.eclipse, random: Random(8));
      final engine = CombatEngine(runState: run, enemySpec: EnemyCatalog.byId('boss_eclipse'));
      expect(engine.activeWeaknesses, contains(ElementType.water));
      expect(engine.activeImmunities, contains(ElementType.ember));

      engine.enemyHp = (engine.enemyMaxHp * 0.45).floor();
      engine.alembicPressure = 100;
      engine.commitMagnumOpus();

      expect(engine.bossInPhaseTwo, isTrue);
      expect(engine.activeWeaknesses, contains(ElementType.ember));
      expect(engine.activeImmunities, contains(ElementType.water));
    });
  });

  group('v3.0 Branching Act Map (DAG), Endless Abyss & Daily Challenge', () {
    test('5-row Branching DAG has 10 valid connected nodes leading to Row 4 Boss', () {
      final run = RunState.newRun(DifficultyTier.alchemist, seed: 42);
      expect(run.currentAct, 1);
      expect(run.actNodes.length, 10);
      expect(run.selectableNodeIds, {100});

      // Verify all expected node kinds exist on the Act map
      final kinds = run.actNodes.map((n) => n.kind).toSet();
      expect(kinds, containsAll([
        RunNodeKind.combat,
        RunNodeKind.duoCombat,
        RunNodeKind.altar,
        RunNodeKind.camp,
        RunNodeKind.treasure,
        RunNodeKind.elite,
        RunNodeKind.boss,
      ]));

      // Completing entry unlocks 3 row-1 branches
      run.completeNode(100);
      expect(run.selectableNodeIds, {101, 102, 103});

      // Walk a path to Act 1 Boss -> completing Boss auto-advances to Act 2!
      run.completeNode(101); // Duo -> {104, 105}
      expect(run.selectableNodeIds, {104, 105});
      run.completeNode(105); // Treasure -> {107, 108}
      run.completeNode(107); // Camp -> {109}
      expect(run.selectableNodeIds, {109});
      run.completeNode(109); // Act 1 Boss!
      expect(run.currentAct, 2);
      expect(run.selectableNodeIds, {200});
    });

    test('Endless Abyss activates Act 4+ scaling after Act 3 victory', () {
      final run = RunState.newRun(DifficultyTier.alchemist, seed: 77);
      // Advance to Act 3
      run.completeNode(109);
      run.completeNode(209);
      expect(run.currentAct, 3);
      run.completeNode(309);
      expect(run.isStandardRunVictory, isTrue);
      expect(run.endlessHpScale, 1.0);

      run.hp = 20;
      run.enterEndlessAbyss();
      expect(run.isEndless, isTrue);
      expect(run.currentAct, 4);
      expect(run.hp, greaterThan(20));
      expect(run.endlessHpScale, greaterThan(1.2));
      expect(run.endlessDmgScale, greaterThan(1.1));
      expect(run.endlessGoldScale, greaterThan(1.2));
      expect(run.selectableNodeIds, {400});
    });

    test('DailyChallengeInfo is deterministic for a date and thinGlass mutator applies 2/2 & +30% dmg', () {
      final d1 = DailyChallengeInfo.forDate(DateTime(2026, 12, 24));
      final d2 = DailyChallengeInfo.forDate(DateTime(2026, 12, 24));
      expect(d1.seed, d2.seed);
      expect(d1.dateKey, '2026-12-24');
      expect(d1.mutator, d2.mutator);
      expect(d1.heroClass, d2.heroClass);

      final thinInfo = DailyChallengeInfo(
        dateKey: '2026-12-24',
        seed: 20261224,
        mutator: DailyMutator.thinGlass,
        heroClass: HeroClassId.plagueAlchemist,
      );
      final run = RunState.newRun(DifficultyTier.alchemist, dailyInfo: thinInfo);
      expect(run.isDaily, isTrue);
      expect(run.satchelItems.every((i) => i.charges == 2 && i.maxCharges == 2), isTrue);

      final normalPlan = planSingle('ember_flask', enemy: neutralEnemy());
      final thinPlan = planSingle(
        'ember_flask',
        enemy: neutralEnemy(),
        dailyMutator: DailyMutator.thinGlass,
      );
      expect(thinPlan.totalDamage, greaterThan(normalPlan.totalDamage));
    });
  });

  group('ShopEngine — 6 Offers, Offer Lock, Rare Hybrids, Reroll & Camp Heal', () {
    test('Generates 6 offers including counter to upcoming enemy and Act 2+ Rare Hybrid', () {
      final malakor = EnemyCatalog.byId('boss_malakor');
      final offers = ShopEngine.generateOffers(
        act: 2,
        upcomingEnemy: malakor,
        random: Random(9),
      );
      expect(offers.length, 6);
      expect(offers.any((o) => malakor.weaknesses.contains(o.spec.element)), isTrue);
      expect(offers.any((o) => o.spec.isRareHybrid), isTrue);
    });

    test('Shop Offer Lock preserves locked slots across Reroll while refreshing unlocked slots', () {
      final run = RunState.newRun(DifficultyTier.alchemist, random: Random(30));
      final offers = ShopEngine.generateOffers(act: 2, run: run, random: Random(31));
      final lockedSpec0 = offers[0].specId;
      final lockedSpec2 = offers[2].specId;

      expect(ShopEngine.toggleLock(offers, 0), isTrue);
      expect(ShopEngine.toggleLock(offers, 2), isTrue);
      expect(offers[0].locked, isTrue);
      expect(offers[2].locked, isTrue);

      final rerolled = ShopEngine.rerollOffers(
        currentOffers: offers,
        act: 2,
        run: run,
        random: Random(99),
      );
      expect(rerolled.length, 6);
      expect(rerolled[0].specId, lockedSpec0);
      expect(rerolled[0].locked, isTrue);
      expect(rerolled[2].specId, lockedSpec2);
      expect(rerolled[2].locked, isTrue);
    });

    test('Per-shop reroll scales +5g and Merchant Seal grants free first reroll', () {
      final run = RunState.newRun(DifficultyTier.alchemist, random: Random(10));
      expect(ShopEngine.rerollCost(run, rerollsUsedInShop: 0), 10);
      expect(ShopEngine.rerollCost(run, rerollsUsedInShop: 1), 15);
      expect(ShopEngine.rerollCost(run, rerollsUsedInShop: 2), 20);

      run.relicIds.add('merchant_seal');
      expect(ShopEngine.rerollCost(run, rerollsUsedInShop: 0), 0);
      expect(ShopEngine.rerollCost(run, rerollsUsedInShop: 1), 10);
    });

    test('Crystal Stopper grants 4/4 (3/3 on Rare Hybrid); Distill Merge restores full charges', () {
      final run = RunState.newRun(DifficultyTier.eclipse, random: Random(11));
      run.relicIds.add('crystal_stopper');
      run.gold = 200;

      expect(ShopEngine.newBottleCharges(run, ItemCatalog.byId('napalm_keg')), 3);

      final offers = [const ShopOffer(specId: 'ember_flask', price: 18)];
      expect(ShopEngine.buyOffer(run, offers, 0), isTrue);
      final bought = run.satchelItems.last;
      expect(bought.charges, 4);
      expect(bought.maxCharges, 4);

      final origIdx = run.satchelItems.indexWhere((i) => i.coord == const SatchelCoord(0, 1));
      run.satchelItems[origIdx] = run.satchelItems[origIdx].copyWith(charges: 1);
      final res = ShopEngine.moveOrMerge(run, bought.coord, const SatchelCoord(0, 1));
      expect(res, MoveMergeResult.merged);
      final merged = run.itemAt(const SatchelCoord(0, 1))!;
      expect(merged.tier, 2);
      expect(merged.charges, 4);
      expect(merged.maxCharges, 4);
    });

    test('Camp free rest heals +40% Max HP cleanly', () {
      final run = RunState.newRun(DifficultyTier.alchemist, random: Random(12));
      run.hp = 20;
      final healed = ShopEngine.campRestHeal(run);
      expect(healed, (run.maxHp * 0.40).round());
      expect(run.hp, 20 + healed);
    });
  });

  group('v3.0 Auto-Save JSON Serialization & Achievements Persistence', () {
    test('RunState full JSON round-trip via ProgressRepository preserves entire state', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = await ProgressRepository.create();

      final run = RunState.newRun(
        DifficultyTier.forbiddenMaster,
        heroClass: HeroClassId.bloodSurgeon,
        seed: 12345,
      );
      run.gold = 142;
      run.hp = 47;
      run.relicIds.add('merchant_seal');
      run.completeNode(100);
      run.stats.reactionsTriggered = 9;
      run.stats.maxSingleTurnDamage = 72;
      run.stats.bestComboNameTr = 'Elektro-Şok';
      run.discoveredReactions = {ReactionType.electroShock, ReactionType.hellfireBlast};

      await repo.saveActiveRun(run);
      expect(repo.load().hasSavedRun, isTrue);

      final restored = repo.loadActiveRun();
      expect(restored, isNotNull);
      expect(restored!.heroClass, HeroClassId.bloodSurgeon);
      expect(restored.difficulty, DifficultyTier.forbiddenMaster);
      expect(restored.gold, 142);
      expect(restored.hp, 47);
      expect(restored.relicIds, contains('merchant_seal'));
      expect(restored.lastCompletedNodeId, 100);
      expect(restored.selectableNodeIds, {101, 102, 103});
      expect(restored.stats.maxSingleTurnDamage, 72);
      expect(restored.stats.bestComboNameTr, 'Elektro-Şok');
      expect(restored.discoveredReactions, contains(ReactionType.electroShock));

      await repo.clearActiveRun();
      expect(repo.load().hasSavedRun, isFalse);
      expect(repo.loadActiveRun(), isNull);
    });

    test('All 8 Achievements evaluate & persist alongside Endless, Daily & Audio/Haptics prefs', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = await ProgressRepository.create();

      final stats = RunStats(
        electroShocksTriggered: 2,
        maxSingleTurnDamage: 88,
        masterSyntheses: 3,
        bottlesShattered: 8,
        multiTargetHits: 4,
        lowHpBossKills: 1,
        enemiesDefeated: 12,
      );
      final unlocked = stats.evaluateUnlocked(
        difficulty: DifficultyTier.eclipse,
        runWon: true,
        currentAct: 4,
        isEndless: true,
      );
      expect(unlocked.length, 8);

      final newly = await repo.unlockAchievements(unlocked);
      expect(newly.length, 8);
      // Unlocking again returns empty list
      expect(await repo.unlockAchievements(unlocked), isEmpty);

      await repo.recordRunVictory(tier: DifficultyTier.eclipse, score: 4200);
      await repo.recordEndlessAct(5);
      await repo.recordDailyScore('2026-12-24', 1850);
      await repo.setMusicMuted(true);
      await repo.setHapticsEnabled(false);
      await repo.setTutorialCompleted(true);

      final p = repo.load();
      expect(p.isDifficultyCleared(DifficultyTier.eclipse), isTrue);
      expect(p.bestScoreFor(DifficultyTier.eclipse), 4200);
      expect(p.bestEndlessAct, 5);
      expect(p.dailyBestFor('2026-12-24'), 1850);
      expect(p.musicMuted, isTrue);
      expect(p.hapticsEnabled, isFalse);
      expect(p.tutorialCompleted, isTrue);
      expect(p.isAchievementUnlocked(AchievementId.swarmHunter), isTrue);
      expect(p.isAchievementUnlocked(AchievementId.endlessDescent), isTrue);
    });
  });
}
