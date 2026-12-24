import 'package:flame/flame.dart';
import 'package:material_ui/material_ui.dart';

import '../audio/sound_manager.dart';
import '../models/alchemy_models.dart';
import '../models/difficulty_config.dart';
import '../models/run_models.dart';
import '../storage/progress_repository.dart';
import '../theme/grimoire_theme.dart';
import 'grimoire_screen.dart';
import 'run_map_screen.dart';

/// Constrains desktop/web browsers into a sleek mobile portrait stage while
/// expanding edge-to-edge on actual phones.
class PortraitMobileShell extends StatelessWidget {
  const PortraitMobileShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF070608),
      alignment: Alignment.center,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: child,
      ),
    );
  }
}

class MainMenuScreen extends StatefulWidget {
  const MainMenuScreen({
    super.key,
    required this.repository,
    required this.soundManager,
  });

  final ProgressRepository repository;
  final SoundManager soundManager;

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen> {
  late PlayerProgress _progress;
  DifficultyTier _selectedDifficulty = DifficultyTier.alchemist;
  bool _precached = false;

  @override
  void initState() {
    super.initState();
    _progress = widget.repository.load();
    widget.soundManager.setMuted(_progress.muted);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precached) {
      _precached = true;
      _preloadAllAssets();
    }
  }

  void _preloadAllAssets() {
    const images = [
      'item_ember_flask.png',
      'item_sulfur_jar.png',
      'item_cistern_water.png',
      'item_tide_flask.png',
      'item_frost_vial.png',
      'item_glacier_chalice.png',
      'item_venom_extract.png',
      'item_dark_mushroom.png',
      'item_volt_coil.png',
      'item_storm_jar.png',
      'item_pitch_oil.png',
      'item_tar_venom.png',
      'item_blood_nectar.png',
      'item_leech_jar.png',
      'item_void_ash.png',
      'item_rune_catalyst.png',
      'char_alchemist.png',
      'char_ash_acolyte.png',
      'char_rust_warden.png',
      'char_mercury_leech.png',
      'char_iron_maiden.png',
      'char_boss_malakor.png',
      'char_leech_harvester.png',
      'char_slag_golem.png',
      'char_mire_shaman.png',
      'char_shadow_ravens.png',
      'char_boss_vespera.png',
      'char_frost_inquisitor.png',
      'char_volt_automaton.png',
      'char_mirror_fiend.png',
      'char_dark_alchemist.png',
      'char_boss_eclipse.png',
      'dungeon_bg.png',
    ];
    Flame.images.prefix = 'assets/images/';
    for (final file in images) {
      if (!mounted) return;
      try {
        precacheImage(AssetImage('assets/images/$file'), context).ignore();
      } catch (_) {}
      try {
        Flame.images.load(file).then((_) {}, onError: (_) {});
      } catch (_) {}
    }
    widget.soundManager.preloadAll().ignore();
  }

  Future<void> _toggleMute() async {
    final next = !_progress.muted;
    widget.soundManager.setMuted(next);
    final updated = await widget.repository.setMuted(next);
    if (!mounted) return;
    setState(() => _progress = updated);
    if (!next) widget.soundManager.play(DarkSfx.select);
  }

  Future<void> _startRun() async {
    widget.soundManager.play(DarkSfx.brewChain);
    final runState = RunState.newRun(_selectedDifficulty);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RunMapScreen(
          runState: runState,
          repository: widget.repository,
          soundManager: widget.soundManager,
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _progress = widget.repository.load());
  }

  Future<void> _openGrimoire() async {
    widget.soundManager.play(DarkSfx.select);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GrimoireScreen(repository: widget.repository),
      ),
    );
    if (!mounted) return;
    setState(() => _progress = widget.repository.load());
  }

  @override
  Widget build(BuildContext context) {
    final selectedCfg = DifficultyCatalog.byTier(_selectedDifficulty);

    return PortraitMobileShell(
      child: Scaffold(
        backgroundColor: GrimoireColors.ink,
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFF1A171C),
                Color(0xFF121014),
                Color(0xFF0A090C),
              ],
            ),
          ),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top Bar: Crown tally & Mute toggle
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: GrimoireColors.leather,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: GrimoireColors.brass,
                            width: 1.4,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.workspace_premium_rounded,
                              color: GrimoireColors.brassHi,
                              size: 17,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '${_progress.totalCrowns} / 4 Mühür',
                              style: const TextStyle(
                                color: GrimoireColors.parchment,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        key: const Key('btn_mute_menu'),
                        onTap: _toggleMute,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: GrimoireColors.slateLight,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: GrimoireColors.brassDark,
                              width: 1.5,
                            ),
                          ),
                          child: Icon(
                            _progress.muted
                                ? Icons.volume_off_rounded
                                : Icons.volume_up_rounded,
                            color: GrimoireColors.brassHi,
                            size: 19,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  const Text(
                    'SİMYA ÇANTASI',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: GrimoireColors.brassHi,
                      letterSpacing: 1.6,
                      height: 1.05,
                    ),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'KARA İMBİK',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: GrimoireColors.ember,
                      letterSpacing: 3.5,
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Dark Gothic Cover Frame
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: GrimoireColors.brass,
                        width: 2.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.7),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: AspectRatio(
                      aspectRatio: 16 / 10,
                      child: Image.asset(
                        'assets/images/menu_cover.png',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  const Text(
                    'ZORLUK SEVİYESİ SEÇ',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: GrimoireColors.parchmentMuted,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 7),

                  // 4 Difficulty Cards (2x2 Grid)
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                    childAspectRatio: 2.2,
                    children: [
                      for (final cfg in DifficultyCatalog.all)
                        _DifficultyTile(
                          key: Key('diff_${cfg.id}'),
                          cfg: cfg,
                          selected: cfg.tier == _selectedDifficulty,
                          cleared: _progress.isDifficultyCleared(cfg.tier),
                          bestScore: _progress.bestScoreFor(cfg.tier),
                          onTap: () {
                            widget.soundManager.play(DarkSfx.select);
                            setState(() => _selectedDifficulty = cfg.tier);
                          },
                        ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  // Selected Difficulty Rule Strip
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: GrimoireColors.slate,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: selectedCfg.accentColor.withValues(alpha: 0.7),
                        width: 1.4,
                      ),
                    ),
                    child: Text(
                      '${selectedCfg.roman}. ${selectedCfg.nameTr}: ${selectedCfg.ruleSummaryTr}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: GrimoireColors.parchment,
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Primary Start CTA
                  ElevatedButton.icon(
                    key: const Key('btn_start_run'),
                    onPressed: _startRun,
                    icon: const Icon(Icons.local_fire_department_rounded, size: 22),
                    label: Text(
                      'SEFERE BAŞLA — ${selectedCfg.nameTr.toUpperCase()}',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF7D2D16),
                      foregroundColor: GrimoireColors.brassHi,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                        side: const BorderSide(
                          color: GrimoireColors.brassHi,
                          width: 2,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),

                  OutlinedButton.icon(
                    key: const Key('btn_grimoire'),
                    onPressed: _openGrimoire,
                    icon: const Icon(Icons.menu_book_rounded, size: 19),
                    label: Text(
                      'Kara Simya Kitabı (${_progress.discoveredReactionIds.length}/${ReactionCatalog.all.length} Tepkime)',
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: GrimoireColors.parchment,
                      side: const BorderSide(
                        color: GrimoireColors.brassDark,
                        width: 1.6,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DifficultyTile extends StatelessWidget {
  const _DifficultyTile({
    super.key,
    required this.cfg,
    required this.selected,
    required this.cleared,
    required this.bestScore,
    required this.onTap,
  });

  final DifficultyConfig cfg;
  final bool selected;
  final bool cleared;
  final int bestScore;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? GrimoireColors.leather : GrimoireColors.slate,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? cfg.accentColor : GrimoireColors.slateLight,
            width: selected ? 2.2 : 1.4,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Text(
                  cfg.roman,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: cfg.accentColor,
                  ),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    cfg.nameTr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      color: GrimoireColors.parchment,
                    ),
                  ),
                ),
                if (cleared)
                  const Icon(
                    Icons.workspace_premium_rounded,
                    size: 16,
                    color: GrimoireColors.brassHi,
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              bestScore > 0 ? 'Rekor: $bestScore' : cfg.taglineTr,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: GrimoireColors.parchmentMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
