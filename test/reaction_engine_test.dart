import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simya_cantasi/engine/combat_engine.dart';
import 'package:simya_cantasi/engine/reaction_resolver.dart';
import 'package:simya_cantasi/engine/shop_engine.dart';
import 'package:simya_cantasi/models/alchemy_models.dart';
import 'package:simya_cantasi/models/difficulty_config.dart';
import 'package:simya_cantasi/models/enemy_models.dart';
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
  }) {
    final items = [
      SatchelItem(uid: 'main', specId: specId, col: 1, row: 1, charges: 3, maxCharges: 3),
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
    )!;
  }

  group('ReactionResolver v2.0 — 10 Positive Order-Dependent Combos', () {
    test('1. Water -> Electric triggers Electro-Shock (+bonus dmg + Shock)', () {
      final dry = planSingle('volt_coil', enemy: neutralEnemy(enemyId: 'rust_warden'));
      final wet = planSingle('volt_coil', enemy: neutralEnemy(enemyId: 'rust_warden', soaked: 2));
      expect(wet.triggeredReactions, contains(ReactionType.electroShock));
      expect(wet.appliesShock, isTrue);
      expect(wet.clearsSoaked, isTrue);
      expect(wet.totalDamage, greaterThan(dry.totalDamage + 15));
    });

    test('2. Water -> Frost triggers Solid Freeze (+8 Shield & Freeze)', () {
      final p = planSingle('frost_vial', enemy: neutralEnemy(soaked: 2));
      expect(p.triggeredReactions, contains(ReactionType.solidFreeze));
      expect(p.appliesFreeze, isTrue);
      expect(p.clearsSoaked, isTrue);
      expect(p.totalShield, 16); // 8 Frost Vial + 8 Solid Freeze
    });

    test('3. Frozen/Chilled -> Fire triggers Thermal Shatter (piercing + half shield)', () {
      final p = planSingle('ember_flask', enemy: neutralEnemy(enemyId: 'leech_harvester', frozen: true, shield: 20));
      expect(p.triggeredReactions, contains(ReactionType.thermalShatter));
      expect(p.totalPiercingDamage, greaterThanOrEqualTo(16));
      expect(p.halvesEnemyShield, isTrue);
      expect(p.clearsChillAndFreeze, isTrue);
    });

    test('4. Oil -> Fire triggers Hellfire Blast (+dmg + 6 burn)', () {
      final p = planSingle('ember_flask', enemy: neutralEnemy(enemyId: 'leech_harvester', oiled: 2));
      expect(p.triggeredReactions, contains(ReactionType.hellfireBlast));
      expect(p.burnDelta, 9); // 3 base + 6 reaction
      expect(p.clearsOil, isTrue);
      expect(p.totalDamage, greaterThan(30)); // Weakness x1.6 on (8+16)
    });

    test('5. Poison (>=3) -> Fire triggers Gas Detonation (2.5x poison burst)', () {
      final p = planSingle('ember_flask', enemy: neutralEnemy(enemyId: 'leech_harvester', poison: 8));
      expect(p.triggeredReactions, contains(ReactionType.gasDetonation));
      expect(p.halvesPoison, isTrue);
      expect(p.burnDelta, 6); // 3 base + 3 detonation
      expect(p.totalDamage, greaterThan(40)); // (8 + 20) * 1.6
    });

    test('6. Oil -> Venom triggers Corrosive Bile (shreds shield even vs Venom-immune)', () {
      final p = planSingle('venom_extract', enemy: neutralEnemy(enemyId: 'iron_maiden', oiled: 2, shield: 24));
      expect(p.triggeredReactions, contains(ReactionType.corrosiveBile));
      expect(p.shredsAllShield, isTrue);
      expect(p.clearsOil, isTrue);
    });

    test('7. Water -> Venom triggers Toxic Mire (applies Blight anti-heal)', () {
      final p = planSingle('venom_extract', enemy: neutralEnemy(enemyId: 'leech_harvester', soaked: 2));
      expect(p.triggeredReactions, contains(ReactionType.toxicMire));
      expect(p.appliesBlight, isTrue);
      expect(p.clearsSoaked, isTrue);
    });

    test('8. Shielded/Chilled -> Electric triggers Superconduct Arc (piercing + pressure)', () {
      final p = planSingle('volt_coil', enemy: neutralEnemy(enemyId: 'slag_golem', shield: 20));
      expect(p.triggeredReactions, contains(ReactionType.superconductArc));
      expect(p.totalPiercingDamage, greaterThanOrEqualTo(20)); // 13 * 1.6 weakness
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

  group('ReactionResolver v2.0 — 4 Negative Anti-Synergies (Order Matters!)', () {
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

  group('CombatEngine v2.0 — 3 Actions, 3/3 Finite Charges & Master Synthesis', () {
    test('Flask shatters after exactly 3 uses and is permanently removed from RunState', () {
      final run = RunState.newRun(DifficultyTier.alchemist, random: Random(1));
      final engine = CombatEngine(runState: run, enemySpec: EnemyCatalog.byId('slag_golem'));
      expect(engine.aether, 3);
      expect(run.satchelItems.length, 6);
      expect(run.totalRemainingCharges, 18);

      // Use Cistern Water at (1,1) three times across Turn 1 (3 actions = 3 casts)
      for (var cast = 1; cast <= 3; cast++) {
        engine.selectSlot(const SatchelCoord(1, 1));
        final plan = engine.commitSelectedCast()!;
        expect(plan.chargesBefore, 4 - cast);
        expect(plan.chargesAfter, 3 - cast);
        expect(plan.willShatterBottle, cast == 3);
      }

      expect(engine.aether, 0);
      expect(engine.battleItems.any((i) => i.coord == const SatchelCoord(1, 1)), isFalse);
      expect(run.satchelItems.any((i) => i.coord == const SatchelCoord(1, 1)), isFalse);
      expect(run.satchelItems.length, 5);
      expect(run.totalRemainingCharges, 15);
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

      // 1. Cistern Water (1,1) -> Soaks Vespera
      engine.selectSlot(const SatchelCoord(1, 1));
      engine.commitSelectedCast();
      expect(engine.enemySoaked, 2);

      // 2. Frost Vial (0,2) -> Solid Freeze (Positive Reaction #1)
      engine.selectSlot(const SatchelCoord(0, 2));
      final r1 = engine.commitSelectedCast()!;
      expect(r1.triggeredReactions, contains(ReactionType.solidFreeze));
      expect(engine.enemyFrozen, isTrue);
      expect(engine.positiveReactionsThisTurn, 1);

      // 3. Ember Flask (0,1) -> Thermal Shatter (Positive Reaction #2 => MASTER SYNTHESIS!)
      engine.selectSlot(const SatchelCoord(0, 1));
      final r2 = engine.commitSelectedCast()!;
      expect(r2.triggeredReactions, contains(ReactionType.thermalShatter));
      expect(r2.triggersMasterSynthesis, isTrue);
      expect(engine.masterSynthesisGoldEarned, 10);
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

      // Cast Ember Flask (0,1) -> applies Burn
      engine.selectSlot(const SatchelCoord(0, 1));
      engine.commitSelectedCast();
      expect(engine.enemyBurn, greaterThan(0));
      final pressAfterFire = engine.alembicPressure;

      // Carelessly pour Cistern Water (1,1) -> EXTINGUISH!
      engine.selectSlot(const SatchelCoord(1, 1));
      final extPlan = engine.commitSelectedCast()!;
      expect(extPlan.triggeredReactions, contains(ReactionType.extinguish));
      expect(engine.enemyBurn, 0);
      expect(engine.alembicPressure, pressAfterFire - 15);
    });
  });

  group('Enemy Diversity, Traits & Boss Phase II Swaps', () {
    test('Boss Malakor gains +10 Shield from Fire immunity; Water clears Flame Halo', () {
      final run = RunState.newRun(DifficultyTier.alchemist, random: Random(5));
      final engine = CombatEngine(runState: run, enemySpec: EnemyCatalog.byId('boss_malakor'));
      expect(engine.enemyFlameHaloActive, isTrue);
      final initShield = engine.enemyShield;

      // Throwing Fire at Malakor gives him +10 Shield and 0 dmg!
      engine.selectSlot(const SatchelCoord(0, 1));
      final firePlan = engine.commitSelectedCast()!;
      expect(firePlan.affinity, ElementalAffinity.immunity);
      expect(engine.enemyShield, initShield + 10);

      // Throwing Water extinguishes Flame Halo!
      engine.selectSlot(const SatchelCoord(1, 1));
      final waterPlan = engine.commitSelectedCast()!;
      expect(waterPlan.clearsFlameHalo, isTrue);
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

      // Push below 50% HP and cast Magnum Opus
      engine.enemyHp = (engine.enemyMaxHp * 0.45).floor();
      engine.alembicPressure = 100;
      engine.commitMagnumOpus();

      expect(engine.bossInPhaseTwo, isTrue);
      expect(engine.activeWeaknesses, contains(ElementType.ember));
      expect(engine.activeImmunities, contains(ElementType.water));
    });
  });

  group('ShopEngine v2.0 — 6 Offers, Per-Shop Reroll, Relics & Merge Refill', () {
    test('Generates 6 offers including at least 1 counter to upcoming enemy weakness', () {
      final malakor = EnemyCatalog.byId('boss_malakor'); // Weak to Water & Frost
      final offers = ShopEngine.generateOffers(
        act: 1,
        upcomingEnemy: malakor,
        random: Random(9),
      );
      expect(offers.length, 6);
      expect(
        offers.any((o) => malakor.weaknesses.contains(o.spec.element)),
        isTrue,
      );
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

    test('Crystal Stopper grants 4/4 charges; Distill Merge restores full charges', () {
      final run = RunState.newRun(DifficultyTier.eclipse, random: Random(11));
      run.relicIds.add('crystal_stopper');
      run.gold = 200;

      final offers = [const ShopOffer(specId: 'ember_flask', price: 18)];
      expect(ShopEngine.buyOffer(run, offers, 0), isTrue);
      final bought = run.satchelItems.last;
      expect(bought.charges, 4);
      expect(bought.maxCharges, 4);

      // Drain original Ember Flask at (0,1) down to 1/3, then merge with fresh one -> full 4/4 Tier II!
      final origIdx = run.satchelItems.indexWhere((i) => i.coord == const SatchelCoord(0, 1));
      run.satchelItems[origIdx] = run.satchelItems[origIdx].copyWith(charges: 1);
      final res = ShopEngine.moveOrMerge(run, bought.coord, const SatchelCoord(0, 1));
      expect(res, MoveMergeResult.merged);
      final merged = run.itemAt(const SatchelCoord(0, 1))!;
      expect(merged.tier, 2);
      expect(merged.charges, 4);
      expect(merged.maxCharges, 4);
    });

    test('ProgressRepository persists crowns, scores, and positive/negative reactions', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = await ProgressRepository.create();
      var p = await repo.recordRunVictory(tier: DifficultyTier.eclipse, score: 3100);
      expect(p.isDifficultyCleared(DifficultyTier.eclipse), isTrue);
      expect(p.bestScoreFor(DifficultyTier.eclipse), 3100);

      p = await repo.recordDiscoveredReactions([
        ReactionType.electroShock,
        ReactionType.extinguish,
      ]);
      expect(p.isReactionDiscovered(ReactionType.electroShock), isTrue);
      expect(p.isReactionDiscovered(ReactionType.extinguish), isTrue);
    });
  });
}
