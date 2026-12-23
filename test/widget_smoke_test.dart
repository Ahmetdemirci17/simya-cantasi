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

  testWidgets('MainMenu, Grimoire, RunMap render cleanly on portrait 390x844', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = await createRepo();
    final sound = SoundManager(enabled: false);

    await tester.pumpWidget(SimyaCantasiApp(repository: repo, soundManager: sound));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('SİMYA ÇANTASI'), findsOneWidget);
    // Cycle difficulty selection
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
    expect(find.text('Haşlayan Buhar'), findsOneWidget);

    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Start run -> RunMap
    await tester.ensureVisible(find.byKey(const Key('btn_start_run')));
    await tester.tap(find.byKey(const Key('btn_start_run')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('KÜL MAHZENİ'), findsOneWidget);
    expect(find.byKey(const Key('btn_enter_node')), findsOneWidget);
  });

  testWidgets('CombatScreen previews chain, fires chain, and ends turn on 390x844', (tester) async {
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
          enemySpec: EnemyCatalog.byId('ash_acolyte'),
          repository: repo,
          soundManager: sound,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    // Tap Ember Flask at (1,1) -> preview opens
    await tester.tap(find.byKey(const Key('slot_1_1')));
    await tester.pump();
    expect(find.byKey(const Key('btn_fire_chain')), findsOneWidget);

    // Fire chain
    await tester.tap(find.byKey(const Key('btn_fire_chain')));
    await tester.pump(const Duration(milliseconds: 900));

    // End turn
    await tester.tap(find.byKey(const Key('btn_end_turn')));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('Tur 2'), findsOneWidget);
  });

  testWidgets('ShopScreen and AltarEventScreen render cleanly on 390x844', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final sound = SoundManager(enabled: false);
    final run = RunState.newRun(DifficultyTier.eclipse);

    await tester.pumpWidget(
      MaterialApp(
        theme: GrimoireTheme.build(),
        home: ShopScreen(runState: run, soundManager: sound, act: 1),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Fener Tüccarı'), findsOneWidget);
    expect(find.text('Arındır (45g)'), findsOneWidget);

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
  });
}
