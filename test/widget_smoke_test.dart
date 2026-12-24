import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simya_cantasi/audio/sound_manager.dart';
import 'package:simya_cantasi/main.dart';
import 'package:simya_cantasi/models/difficulty_config.dart';
import 'package:simya_cantasi/models/enemy_models.dart';
import 'package:simya_cantasi/models/hero_class.dart';
import 'package:simya_cantasi/models/run_models.dart';
import 'package:simya_cantasi/storage/progress_repository.dart';
import 'package:simya_cantasi/theme/grimoire_theme.dart';
import 'package:simya_cantasi/ui/altar_event_screen.dart';
import 'package:simya_cantasi/ui/camp_screen.dart';
import 'package:simya_cantasi/ui/combat_screen.dart';
import 'package:simya_cantasi/ui/shop_screen.dart';

void main() {
  Future<ProgressRepository> createRepo() async {
    SharedPreferences.setMockInitialValues({});
    return ProgressRepository.create();
  }

  void setMobileViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('MainMenu (3 Classes, Daily, Audio/Haptics), Grimoire (5 tabs) & Branching Map render on 390x844', (tester) async {
    setMobileViewport(tester);

    final repo = await createRepo();
    final sound = SoundManager(enabled: false);

    await tester.pumpWidget(SimyaCantasiApp(repository: repo, soundManager: sound));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('SİMYA ÇANTASI'), findsOneWidget);
    expect(find.byKey(const Key('btn_music_menu')), findsOneWidget);
    expect(find.byKey(const Key('btn_haptics_menu')), findsOneWidget);
    expect(find.byKey(const Key('btn_daily_run')), findsOneWidget);

    // Select Storm Clockmaker class
    await tester.ensureVisible(find.byKey(const Key('class_storm_clockmaker')));
    await tester.tap(find.byKey(const Key('class_storm_clockmaker')));
    await tester.pump();
    expect(find.textContaining('Tesla Dinamosu'), findsOneWidget);

    // Open Grimoire -> 5 tabs including Başarımlar & 19 Şişeler
    await tester.ensureVisible(find.byKey(const Key('btn_grimoire')));
    await tester.tap(find.byKey(const Key('btn_grimoire')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('Kara Simya Kitabı'), findsOneWidget);
    expect(find.textContaining('Şişeler (19)'), findsOneWidget);
    expect(find.textContaining('Başarımlar (0/8)'), findsOneWidget);

    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    // Start run -> Branching DAG RunMap renders entry node & starter charges
    await tester.ensureVisible(find.byKey(const Key('btn_start_run')));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const Key('btn_start_run')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('18 Şarj'), findsOneWidget);
    expect(find.byKey(const Key('map_node_100')), findsOneWidget);
    expect(find.byKey(const Key('btn_enter_node')), findsOneWidget);
  });

  testWidgets('MainMenu shows Resume Saved Run card and allows abandoning cleanly', (tester) async {
    setMobileViewport(tester);

    final repo = await createRepo();
    final saved = RunState.newRun(
      DifficultyTier.alchemist,
      heroClass: HeroClassId.bloodSurgeon,
      seed: 55,
    );
    saved.completeNode(100);
    await repo.saveActiveRun(saved);

    final sound = SoundManager(enabled: false);
    await tester.pumpWidget(SimyaCantasiApp(repository: repo, soundManager: sound));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byKey(const Key('btn_resume_run')), findsOneWidget);
    expect(find.textContaining('SEFERİNE DEVAM ET'), findsOneWidget);

    await tester.tap(find.byKey(const Key('btn_abandon_saved_run')));
    await tester.pump();
    expect(find.byKey(const Key('btn_resume_run')), findsNothing);
  });

  testWidgets('CombatScreen shows 3-step Tutorial, Quick Combos modal, Water->Electric & Extinguish warning', (tester) async {
    setMobileViewport(tester);

    final repo = await createRepo();
    final sound = SoundManager(enabled: false);
    final run = RunState.newRun(DifficultyTier.alchemist);

    await tester.pumpWidget(
      MaterialApp(
        theme: GrimoireTheme.build(),
        home: CombatScreen(
          runState: run,
          enemySpec: EnemyCatalog.byId('rust_warden'),
          repository: repo,
          soundManager: sound,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    // 1. First-battle micro-tutorial is visible & Quick Combo modal works
    expect(find.byKey(const Key('btn_quick_combos')), findsOneWidget);
    await tester.tap(find.byKey(const Key('btn_quick_combos')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Hızlı Simya Kombo Kartı'), findsOneWidget);
    await tester.tap(find.text('Kapat'));
    await tester.pump(const Duration(milliseconds: 300));

    // 2. Tap Cistern Water at (1,1) -> cast -> 2/3 left & enemy soaked
    await tester.tap(find.byKey(const Key('slot_1_1')));
    await tester.pump();
    expect(find.byKey(const Key('btn_fire_chain')), findsOneWidget);
    await tester.tap(find.byKey(const Key('btn_fire_chain')));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('2/3'), findsWidgets);

    // 3. Tap Volt Coil at (2,1) -> Tutorial advances to 2/3 AND preview shows Elektro-Şok!
    await tester.tap(find.byKey(const Key('slot_2_1')));
    await tester.pump();
    expect(find.textContaining('REHBER 2/3'), findsOneWidget);
    expect(find.textContaining('Elektro-Şok'), findsWidgets);
    await tester.tap(find.byKey(const Key('btn_fire_chain')));
    await tester.pump(const Duration(milliseconds: 700));

    // 4. Cast Ember Flask (0,1) -> Burn, End Turn -> Turn 2
    await tester.tap(find.byKey(const Key('slot_0_1')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('btn_fire_chain')));
    await tester.pump(const Duration(milliseconds: 600));

    await tester.tap(find.byKey(const Key('btn_end_turn')));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.textContaining('Tur 2'), findsOneWidget);

    // 5. On Turn 2 (burning), Cistern Water warns SÖNME!
    await tester.tap(find.byKey(const Key('slot_1_1')));
    await tester.pump();
    expect(find.textContaining('SÖNME!'), findsOneWidget);
  });

  testWidgets('Multi-Enemy CombatScreen (2v1) supports Target Switching & Kan Cerrahı active skill', (tester) async {
    setMobileViewport(tester);

    final repo = await createRepo();
    await repo.setTutorialCompleted(true);
    final sound = SoundManager(enabled: false);
    final run = RunState.newRun(
      DifficultyTier.alchemist,
      heroClass: HeroClassId.bloodSurgeon,
    );
    final hpBefore = run.hp;

    await tester.pumpWidget(
      MaterialApp(
        theme: GrimoireTheme.build(),
        home: CombatScreen(
          runState: run,
          enemySpecs: [
            EnemyCatalog.byId('ash_acolyte'),
            EnemyCatalog.byId('rust_warden'),
          ],
          repository: repo,
          soundManager: sound,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byKey(const Key('enemy_hud_0')), findsOneWidget);
    expect(find.byKey(const Key('enemy_hud_1')), findsOneWidget);

    // Switch target to enemy 1 (Pas Bekçisi)
    await tester.tap(find.byKey(const Key('enemy_hud_1')));
    await tester.pump();

    // Activate Kan Cerrahı Blood Distill skill (-6 HP, +2 Curse)
    expect(find.byKey(const Key('btn_blood_distill')), findsOneWidget);
    await tester.tap(find.byKey(const Key('btn_blood_distill')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(run.hp, hpBefore - 6);
  });

  testWidgets('ShopScreen supports Offer Locking (survives Reroll) and Camp/Treasure/Altar render cleanly', (tester) async {
    setMobileViewport(tester);

    final repo = await createRepo();
    final sound = SoundManager(enabled: false);
    final run = RunState.newRun(DifficultyTier.eclipse, seed: 88);
    run.gold = 90;

    await tester.pumpWidget(
      MaterialApp(
        theme: GrimoireTheme.build(),
        home: ShopScreen(
          runState: run,
          soundManager: sound,
          act: 2,
          repository: repo,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Fener Tüccarı'), findsOneWidget);
    expect(find.textContaining('Sıradaki:'), findsOneWidget);
    expect(find.byKey(const Key('btn_lock_0')), findsOneWidget);

    // Lock slot 0 -> tap Reroll -> slot 0 stays locked and gold drops by 12g (Eclipse)
    await tester.tap(find.byKey(const Key('btn_lock_0')));
    await tester.pump();
    expect(find.textContaining('kilitlendi'), findsOneWidget);

    await tester.tap(find.byKey(const Key('btn_shop_reroll')));
    await tester.pump();
    expect(run.gold, 78);
    expect(find.textContaining('1 kilitli şişe korundu'), findsOneWidget);

    // Lantern Camp screen
    final campNode = run.actNodes.firstWhere((n) => n.kind == RunNodeKind.camp);
    run.hp = 30;
    await tester.pumpWidget(
      MaterialApp(
        theme: GrimoireTheme.build(),
        home: CampScreen(
          key: const ValueKey('camp_screen'),
          runState: run,
          node: campNode,
          soundManager: sound,
          repository: repo,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Fener Kampı'), findsOneWidget);
    await tester.tap(find.byKey(const Key('btn_camp_rest')));
    await tester.pump();
    expect(run.hp, greaterThan(30));

    // Alchemy Treasure Chest screen
    final treasureNode =
        run.actNodes.firstWhere((n) => n.kind == RunNodeKind.treasure);
    await tester.pumpWidget(
      MaterialApp(
        theme: GrimoireTheme.build(),
        home: CampScreen(
          key: const ValueKey('treasure_screen'),
          runState: run,
          node: treasureNode,
          soundManager: sound,
          repository: repo,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Simya Sandığı'), findsOneWidget);
    expect(find.byKey(const Key('btn_treasure_flask_0')), findsOneWidget);
    await tester.tap(find.byKey(const Key('btn_treasure_flask_0')));
    await tester.pump();
    expect(find.byKey(const Key('btn_camp_return')), findsOneWidget);

    // Altar Event Screen
    final altarNode = run.actNodes.firstWhere((n) => n.kind == RunNodeKind.altar);
    await tester.pumpWidget(
      MaterialApp(
        theme: GrimoireTheme.build(),
        home: AltarEventScreen(
          runState: run,
          eventSpec: AltarEventCatalog.all.first,
          soundManager: sound,
          mapNodeId: altarNode.id,
          repository: repo,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Kızıl İmbik Çeşmesi'), findsOneWidget);
    expect(find.text('Şişeleri Tazele'), findsOneWidget);
  });
}
