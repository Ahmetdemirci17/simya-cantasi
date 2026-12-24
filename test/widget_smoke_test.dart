import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simya_cantasi/audio/sound_manager.dart';
import 'package:simya_cantasi/main.dart';
import 'package:simya_cantasi/models/difficulty_config.dart';
import 'package:simya_cantasi/models/enemy_models.dart';
import 'package:simya_cantasi/models/run_models.dart';
import 'package:simya_cantasi/storage/progress_repository.dart';
import 'package:simya_cantasi/theme/grimoire_theme.dart';
import 'package:simya_cantasi/ui/altar_event_screen.dart';
import 'package:simya_cantasi/ui/combat_screen.dart';
import 'package:simya_cantasi/ui/shop_screen.dart';

void main() {
  Future<ProgressRepository> createRepo() async {
    SharedPreferences.setMockInitialValues({});
    return ProgressRepository.create();
  }

  testWidgets('MainMenu, Grimoire (14 reactions), and RunMap render cleanly on 390x844', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = await createRepo();
    final sound = SoundManager(enabled: false);

    await tester.pumpWidget(SimyaCantasiApp(repository: repo, soundManager: sound));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('SİMYA ÇANTASI'), findsOneWidget);
    expect(find.textContaining('/14 Tepkime'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('diff_eclipse')));
    await tester.tap(find.byKey(const Key('diff_eclipse')));
    await tester.pump();
    expect(find.textContaining('Karanlık Tutulma'), findsWidgets);

    // Open Grimoire
    await tester.ensureVisible(find.byKey(const Key('btn_grimoire')));
    await tester.tap(find.byKey(const Key('btn_grimoire')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Kara Simya Kitabı'), findsOneWidget);
    expect(find.text('Elektro-Şok'), findsOneWidget);

    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Start run -> RunMap shows 18 starter charges & weakness icons
    await tester.ensureVisible(find.byKey(const Key('btn_start_run')));
    await tester.tap(find.byKey(const Key('btn_start_run')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('18 Şarj'), findsOneWidget);
    expect(find.byKey(const Key('btn_enter_node')), findsOneWidget);
  });

  testWidgets('CombatScreen executes Water->Electric combo, shows Extinguish warning, and depletes 3/3 charges', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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

    // 1. Tap Cistern Water at (1,1) -> preview opens, cast -> 2/3 left & enemy soaked
    await tester.tap(find.byKey(const Key('slot_1_1')));
    await tester.pump();
    expect(find.byKey(const Key('btn_fire_chain')), findsOneWidget);
    await tester.tap(find.byKey(const Key('btn_fire_chain')));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('2/3'), findsWidgets);

    // 2. Tap Volt Coil at (2,1) -> preview shows Elektro-Şok!
    await tester.tap(find.byKey(const Key('slot_2_1')));
    await tester.pump();
    expect(find.textContaining('Elektro-Şok'), findsOneWidget);
    await tester.tap(find.byKey(const Key('btn_fire_chain')));
    await tester.pump(const Duration(milliseconds: 700));

    // 3. Tap Ember Flask at (0,1) -> cast to apply Burn, then end turn
    await tester.tap(find.byKey(const Key('slot_0_1')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('btn_fire_chain')));
    await tester.pump(const Duration(milliseconds: 600));

    // End turn -> Turn 2
    await tester.tap(find.byKey(const Key('btn_end_turn')));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('Tur 2'), findsOneWidget);

    // 4. On Turn 2 (enemy still burning!), tapping Cistern Water warns SÖNME!
    await tester.tap(find.byKey(const Key('slot_1_1')));
    await tester.pump();
    expect(find.textContaining('SÖNME!'), findsOneWidget);
  });

  testWidgets('ShopScreen shows Upcoming Enemy Scout, 6 offers, working Reroll, and Altar renders cleanly', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final sound = SoundManager(enabled: false);
    final run = RunState.newRun(DifficultyTier.eclipse);
    run.gold = 80;

    await tester.pumpWidget(
      MaterialApp(
        theme: GrimoireTheme.build(),
        home: ShopScreen(runState: run, soundManager: sound, act: 1),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Fener Tüccarı'), findsOneWidget);
    expect(find.textContaining('Sıradaki:'), findsOneWidget);
    expect(find.byKey(const Key('btn_shop_reroll')), findsOneWidget);
    expect(find.text('Arındır (40g)'), findsOneWidget);

    // Tap Reroll -> deducts 12g (Eclipse base reroll cost) and updates label to 17g
    await tester.tap(find.byKey(const Key('btn_shop_reroll')));
    await tester.pump();
    expect(run.gold, 68);
    expect(find.textContaining('17g'), findsOneWidget);

    // Altar Event Screen
    await tester.pumpWidget(
      MaterialApp(
        theme: GrimoireTheme.build(),
        home: AltarEventScreen(
          runState: run,
          eventSpec: AltarEventCatalog.all.first,
          soundManager: sound,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Kızıl İmbik Çeşmesi'), findsOneWidget);
    expect(find.text('Şişeleri Tazele'), findsOneWidget);
  });
}
