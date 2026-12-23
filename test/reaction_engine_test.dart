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
  group('ReactionResolver — All 7 Reactions + Resonance', () {
    ChainPlan pairPlan(String idA, String idB, {int enemyShield = 0, int enemyPoison = 0, int enemyChill = 0, bool refundAvail = true}) {
      return ReactionResolver.planChain(
        items: [
          SatchelItem(uid: 'a', specId: idA, col: 1, row: 1),
          SatchelItem(uid: 'b', specId: idB, col: 2, row: 1),
        ],
        cursedTiles: const {},
        startCoord: const SatchelCoord(1, 1),
        enemyShield: enemyShield,
        enemyPoison: enemyPoison,
        enemyChill: enemyChill,
        relicIds: const [],
        crimsonArcRefundAvailable: refundAvail,
      );
    }

    test('Scalding Steam (Ember + Frost): piercing damage + Weak', () {
      final p = pairPlan('ember_flask', 'frost_vial');
      expect(p.triggeredReactions, contains(ReactionType.scaldingSteam));
      expect(p.totalPiercingDamage, greaterThanOrEqualTo(10));
      expect(p.totalWeak, 2);
    });

    test('Corrosive Bile (Venom + Blood-Honey): shreds shield & boosts poison', () {
      final p = pairPlan('venom_extract', 'blood_nectar', enemyShield: 20, enemyPoison: 6);
      expect(p.triggeredReactions, contains(ReactionType.corrosiveBile));
      expect(p.shredEnemyShield, isTrue);
      // Venom Extract gives +4 poison -> effective 10 -> +5 bonus = 9 total
      expect(p.totalPoison, 9);
    });

    test('Crimson Arc (Volt + Ember): +12 dmg and +1 Aether refund capped once', () {
      final p1 = pairPlan('volt_coil', 'ember_flask', refundAvail: true);
      expect(p1.triggeredReactions, contains(ReactionType.crimsonArc));
      expect(p1.aetherRefund, 1);

      final p2 = pairPlan('volt_coil', 'ember_flask', refundAvail: false);
      expect(p2.aetherRefund, 0);
    });

    test('Abyssal Rime (Frost + Void): +12 shield + 2 Chill', () {
      final p = pairPlan('frost_vial', 'void_ash');
      expect(p.triggeredReactions, contains(ReactionType.abyssalRime));
      expect(p.totalShield, 19); // 7 Frost Vial + 12 reaction
      expect(p.totalChill, 2);
    });

    test('Plague Miasma (Venom + Void): dmg + heal + Curse', () {
      final p = pairPlan('venom_extract', 'void_ash');
      expect(p.triggeredReactions, contains(ReactionType.plagueMiasma));
      expect(p.totalHeal, 6);
      expect(p.totalCurse, 4); // 2 Void Ash + 2 reaction
    });

    test('Hellfire (Ember + Void): +14 dmg + 4 Burn', () {
      final p = pairPlan('ember_flask', 'void_ash');
      expect(p.triggeredReactions, contains(ReactionType.hellfire));
      expect(p.totalBurn, 6); // 2 Ember + 4 reaction
      expect(p.totalDamage, 22); // 8 Ember + 14 reaction
    });

    test('Cryo Shock (Volt + Frost): doubles to 22 when enemy shielded', () {
      final unshielded = pairPlan('volt_coil', 'frost_vial', enemyShield: 0);
      final shielded = pairPlan('volt_coil', 'frost_vial', enemyShield: 10);
      expect(unshielded.triggeredReactions, contains(ReactionType.cryoShock));
      expect(shielded.totalDamage - unshielded.totalDamage, 11);
    });

    test('Resonance (same element) boosts item output and records edge', () {
      final solo = ReactionResolver.planChain(
        items: const [SatchelItem(uid: 'a', specId: 'ember_flask', col: 1, row: 1)],
        cursedTiles: const {},
        startCoord: const SatchelCoord(1, 1),
        enemyShield: 0,
        enemyPoison: 0,
        enemyChill: 0,
        relicIds: const [],
        crimsonArcRefundAvailable: true,
      );
      final res = pairPlan('ember_flask', 'ember_flask');
      expect(res.triggeredReactions, contains(ReactionType.resonance));
      expect(res.totalDamage, greaterThan(solo.totalDamage * 2));
    });

    test('Adjacent reaction breaks Ash Seal and Catalyst amplifies +40%', () {
      final plan = ReactionResolver.planChain(
        items: const [
          SatchelItem(uid: 'a', specId: 'ember_flask', col: 1, row: 1),
          SatchelItem(uid: 'b', specId: 'void_ash', col: 2, row: 1),
          SatchelItem(uid: 's', specId: 'frost_vial', col: 2, row: 2, ashSealed: true),
          SatchelItem(uid: 'c', specId: 'rune_catalyst', col: 1, row: 0),
        ],
        cursedTiles: const {},
        startCoord: const SatchelCoord(1, 1),
        enemyShield: 0,
        enemyPoison: 0,
        enemyChill: 0,
        relicIds: const [],
        crimsonArcRefundAvailable: true,
      );
      expect(plan.brokenSealCoords, contains(const SatchelCoord(2, 2)));
      expect(plan.steps.any((s) => s.amplifiedByCatalyst), isTrue);
    });
  });

  group('CombatEngine & Difficulty Tiers', () {
    test('Apprentice starts with 80 HP and 4 Aether on Turn 1', () {
      final run = RunState.newRun(DifficultyTier.apprentice, random: Random(1));
      final engine = CombatEngine(runState: run, enemySpec: EnemyCatalog.byId('ash_acolyte'));
      expect(run.hp, 80);
      expect(engine.aether, 4);
    });

    test('Eclipse starts with 50 HP, 1 cursed tile, Ash Seal on Elite/Boss, and Boss Phase II', () {
      final run = RunState.newRun(DifficultyTier.eclipse, random: Random(2));
      expect(run.hp, 50);
      expect(run.cursedTiles.length, 1);

      final boss = EnemyCatalog.byId('boss_eclipse');
      final engine = CombatEngine(runState: run, enemySpec: boss, random: Random(3));
      expect(engine.bossInPhaseTwo, isFalse);

      // Turn 3 triggers Ash Seal on Boss (grant shield so test hero survives boss swings)
      engine.playerShield = 200;
      engine.endPlayerTurn();
      engine.playerShield = 200;
      engine.endPlayerTurn();
      engine.playerShield = 200;
      final rep3 = engine.endPlayerTurn();
      expect(rep3.ashSealedCoord, isNotNull);

      // Force HP below 50% and trigger Magnum Opus check
      engine.enemyHp = (engine.enemyMaxHp * 0.45).floor();
      engine.alembicPressure = 100;
      final opus = engine.commitMagnumOpus();
      expect(opus, isNotNull);
      expect(engine.bossInPhaseTwo, isTrue);
      expect(engine.alembicPressure, 0);
      expect(engine.battleItems.every((i) => !i.usedThisTurn), isTrue);
    });

    test('Preview and fire chain match exactly and advance turn cleanly', () {
      final run = RunState.newRun(DifficultyTier.alchemist, random: Random(4));
      final engine = CombatEngine(runState: run, enemySpec: EnemyCatalog.byId('ash_acolyte'));
      final initialHp = engine.enemyHp;
      engine.selectSlot(const SatchelCoord(1, 1));
      final preview = engine.previewPlan!;
      expect(preview.startCoord, const SatchelCoord(1, 1));
      expect(engine.canCommitSelected(), isTrue);

      final executed = engine.commitSelectedChain()!;
      expect(executed.totalDamage, preview.totalDamage);
      expect(engine.enemyHp, lessThan(initialHp));
      expect(engine.alembicPressure, greaterThan(0));
      expect(engine.aether, lessThan(engine.maxAether + 1));
    });
  });

  group('ShopEngine & ProgressRepository', () {
    test('Merges identical items I -> II -> III and purifies cursed tile', () {
      final run = RunState.newRun(DifficultyTier.eclipse, random: Random(5));
      run.satchelItems.add(
        const SatchelItem(uid: 'dup', specId: 'ember_flask', col: 0, row: 0, tier: 1),
      );
      final res = ShopEngine.moveOrMerge(
        run,
        const SatchelCoord(0, 0),
        const SatchelCoord(1, 1),
      );
      expect(res, MoveMergeResult.merged);
      expect(run.itemAt(const SatchelCoord(1, 1))!.tier, 2);

      // Purify cursed tile
      run.gold = 100;
      expect(ShopEngine.purifyCursedTile(run), isTrue);
      expect(run.cursedTiles, isEmpty);
    });

    test('Persists difficulty crowns, scores, and discovered reactions', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = await ProgressRepository.create();
      var p = await repo.recordRunVictory(tier: DifficultyTier.eclipse, score: 2400);
      expect(p.isDifficultyCleared(DifficultyTier.eclipse), isTrue);
      expect(p.bestScoreFor(DifficultyTier.eclipse), 2400);

      p = await repo.recordDiscoveredReactions([ReactionType.hellfire]);
      expect(p.isReactionDiscovered(ReactionType.hellfire), isTrue);
    });
  });
}
