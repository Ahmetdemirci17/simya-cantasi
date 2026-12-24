import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'audio/sound_manager.dart';
import 'storage/progress_repository.dart';
import 'theme/grimoire_theme.dart';
import 'ui/main_menu_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final repository = await ProgressRepository.create();
  final progress = repository.load();
  final soundManager = SoundManager(
    muted: progress.muted,
    musicMuted: progress.musicMuted,
    hapticsEnabled: progress.hapticsEnabled,
  );

  runApp(
    SimyaCantasiApp(
      repository: repository,
      soundManager: soundManager,
    ),
  );
}

class SimyaCantasiApp extends StatelessWidget {
  const SimyaCantasiApp({
    super.key,
    required this.repository,
    required this.soundManager,
  });

  final ProgressRepository repository;
  final SoundManager soundManager;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Simya Çantası — Kara İmbik',
      debugShowCheckedModeBanner: false,
      theme: GrimoireTheme.build(),
      home: MainMenuScreen(
        repository: repository,
        soundManager: soundManager,
      ),
    );
  }
}
