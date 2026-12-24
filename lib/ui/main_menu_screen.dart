import 'package:flame/flame.dart';
import 'package:material_ui/material_ui.dart';

import '../audio/sound_manager.dart';
import '../models/achievement_models.dart';
import '../models/alchemy_models.dart';
import '../models/difficulty_config.dart';
import '../models/hero_class.dart';
import '../models/run_models.dart';
import '../storage/progress_repository.dart';
import '../theme/grimoire_theme.dart';
import 'grimoire_screen.dart';
import 'run_map_screen.dart';
import 'sprite_frame_widget.dart';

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
  RunState? _savedRun;
  HeroClassId _selectedHeroClass = HeroClassId.plagueAlchemist;
  DifficultyTier _selectedDifficulty = DifficultyTier.alchemist;
  bool _precached = false;

  @override
  void initState() {
    super.initState();
    _reloadProgress();
  }

  void _reloadProgress() {
    _progress = widget.repository.load();
    _savedRun = widget.repository.loadActiveRun();
    widget.soundManager.setMuted(_progress.muted);
    widget.soundManager.setHapticsEnabled(_progress.hapticsEnabled);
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
      'item_napalm_keg.png',
      'item_plague_bomb.png',
      'item_storm_cell.png',
      'char_alchemist.png',
      'char_storm_clockmaker.png',
      'char_blood_surgeon.png',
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
    widget.soundManager.preloadAll().then((_) {
      if (!_progress.musicMuted) {
        widget.soundManager.startBgm().ignore();
      }
    }).ignore();
  }

  Future<void> _toggleMute() async {
    final next = !_progress.muted;
    widget.soundManager.setMuted(next);
    widget.soundManager.hapticSelect();
    final updated = await widget.repository.setMuted(next);
    if (!mounted) return;
    setState(() => _progress = updated);
    if (!next) widget.soundManager.play(DarkSfx.select);
  }

  Future<void> _toggleMusic() async {
    final next = !_progress.musicMuted;
    widget.soundManager.hapticSelect();
    await widget.soundManager.setMusicMuted(next);
    final updated = await widget.repository.setMusicMuted(next);
    if (!mounted) return;
    setState(() => _progress = updated);
  }

  Future<void> _toggleHaptics() async {
    final next = !_progress.hapticsEnabled;
    widget.soundManager.setHapticsEnabled(next);
    if (next) widget.soundManager.hapticMedium();
    final updated = await widget.repository.setHapticsEnabled(next);
    if (!mounted) return;
    setState(() => _progress = updated);
  }

  Future<void> _resumeSavedRun() async {
    final run = _savedRun;
    if (run == null) return;
    widget.soundManager.startBgm().ignore();
    widget.soundManager.play(DarkSfx.brewChain);
    widget.soundManager.hapticMedium();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RunMapScreen(
          runState: run,
          repository: widget.repository,
          soundManager: widget.soundManager,
        ),
      ),
    );
    if (!mounted) return;
    setState(_reloadProgress);
  }

  Future<void> _abandonSavedRun() async {
    widget.soundManager.play(DarkSfx.select);
    widget.soundManager.hapticLight();
    await widget.repository.clearActiveRun();
    if (!mounted) return;
    setState(_reloadProgress);
  }

  Future<void> _startRun() async {
    widget.soundManager.startBgm().ignore();
    widget.soundManager.play(DarkSfx.brewChain);
    widget.soundManager.hapticMedium();
    final runState = RunState.newRun(
      _selectedDifficulty,
      heroClass: _selectedHeroClass,
    );
    await widget.repository.saveActiveRun(runState);
    if (!mounted) return;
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
    setState(_reloadProgress);
  }

  Future<void> _startDailyRun() async {
    widget.soundManager.startBgm().ignore();
    widget.soundManager.play(DarkSfx.magnum);
    widget.soundManager.hapticMedium();
    final daily = DailyChallengeInfo.forDate(DateTime.now());
    final runState = RunState.newRun(
      DifficultyTier.alchemist,
      dailyInfo: daily,
    );
    await widget.repository.saveActiveRun(runState);
    if (!mounted) return;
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
    setState(_reloadProgress);
  }

  Future<void> _openGrimoire() async {
    widget.soundManager.startBgm().ignore();
    widget.soundManager.play(DarkSfx.select);
    widget.soundManager.hapticSelect();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GrimoireScreen(repository: widget.repository),
      ),
    );
    if (!mounted) return;
    setState(_reloadProgress);
  }

  @override
  Widget build(BuildContext context) {
    final selectedCfg = DifficultyCatalog.byTier(_selectedDifficulty);
    final selectedHero = HeroClassCatalog.byId(_selectedHeroClass);
    final daily = DailyChallengeInfo.forDate(DateTime.now());
    final dailyBest = _progress.dailyBestFor(daily.dateKey);
    final dailyHero = HeroClassCatalog.byId(daily.heroClass);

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
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top Bar: Crowns + Endless badge + SFX / Music / Haptics toggles
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: GrimoireColors.leather,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: GrimoireColors.brass,
                            width: 1.3,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.workspace_premium_rounded,
                              color: GrimoireColors.brassHi,
                              size: 16,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${_progress.totalCrowns}/4 Mühür',
                              style: const TextStyle(
                                color: GrimoireColors.parchment,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_progress.bestEndlessAct >= 4) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF182A26),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: const Color(0xFF8AE0C8),
                              width: 1.2,
                            ),
                          ),
                          child: Text(
                            '∞ B${_progress.bestEndlessAct}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF8AE0C8),
                            ),
                          ),
                        ),
                      ],
                      const Spacer(),
                      _MenuIconToggle(
                        key: const Key('btn_mute_menu'),
                        icon: _progress.muted
                            ? Icons.volume_off_rounded
                            : Icons.volume_up_rounded,
                        active: !_progress.muted,
                        tooltip: 'Efekt Sesi',
                        onTap: _toggleMute,
                      ),
                      const SizedBox(width: 5),
                      _MenuIconToggle(
                        key: const Key('btn_music_menu'),
                        icon: _progress.musicMuted
                            ? Icons.music_off_rounded
                            : Icons.music_note_rounded,
                        active: !_progress.musicMuted,
                        tooltip: 'Ortam Müziği',
                        onTap: _toggleMusic,
                      ),
                      const SizedBox(width: 5),
                      _MenuIconToggle(
                        key: const Key('btn_haptics_menu'),
                        icon: _progress.hapticsEnabled
                            ? Icons.vibration_rounded
                            : Icons.smartphone_rounded,
                        active: _progress.hapticsEnabled,
                        tooltip: 'Titreşim',
                        onTap: _toggleHaptics,
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  const Text(
                    'SİMYA ÇANTASI',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: GrimoireColors.brassHi,
                      letterSpacing: 1.5,
                      height: 1.04,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'KARA İMBİK • v3.0',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w800,
                      color: GrimoireColors.ember,
                      letterSpacing: 3.0,
                    ),
                  ),

                  const SizedBox(height: 9),

                  // Resume Saved Run Card (if an active run is saved!)
                  if (_savedRun != null) ...[
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1D2920),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: GrimoireColors.heal,
                          width: 1.9,
                        ),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 42,
                            height: 42,
                            child: SpriteSheetFrame(
                              flameImageName: _savedRun!.heroSpec.flameImageName,
                              fallbackColor: _savedRun!.heroSpec.accentColor,
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: InkWell(
                              key: const Key('btn_resume_run'),
                              onTap: _resumeSavedRun,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    '▶ SEFERİNE DEVAM ET',
                                    style: TextStyle(
                                      fontSize: 12.8,
                                      fontWeight: FontWeight.w900,
                                      color: Color(0xFFA8F2C4),
                                    ),
                                  ),
                                  const SizedBox(height: 1.5),
                                  Text(
                                    '${_savedRun!.heroSpec.nameTr} • Bölüm ${_savedRun!.currentAct} • ❤ ${_savedRun!.hp}/${_savedRun!.maxHp} • ● ${_savedRun!.gold}g',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 10.2,
                                      fontWeight: FontWeight.w700,
                                      color: GrimoireColors.parchment,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          IconButton(
                            key: const Key('btn_abandon_saved_run'),
                            onPressed: _abandonSavedRun,
                            tooltip: 'Kayıtlı Seferi Sil',
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: Color(0xFFFF9EA6),
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 9),
                  ],

                  // Dark Gothic Cover Frame
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: GrimoireColors.brass,
                        width: 2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.7),
                          blurRadius: 12,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: AspectRatio(
                      aspectRatio: 16 / 8.2,
                      child: Image.asset(
                        'assets/images/menu_cover.png',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),

                  const SizedBox(height: 11),

                  // 3 Playable Hero Class Selector
                  const Text(
                    'SİMYACI SINIFI SEÇ (3 SINIF)',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      color: GrimoireColors.parchmentMuted,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      for (var i = 0; i < HeroClassCatalog.all.length; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(
                          child: _HeroClassTile(
                            key: Key('class_${HeroClassCatalog.all[i].key}'),
                            spec: HeroClassCatalog.all[i],
                            selected:
                                HeroClassCatalog.all[i].id == _selectedHeroClass,
                            onTap: () {
                              widget.soundManager.play(DarkSfx.select);
                              widget.soundManager.hapticSelect();
                              setState(
                                () => _selectedHeroClass =
                                    HeroClassCatalog.all[i].id,
                              );
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: GrimoireColors.slate,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: selectedHero.accentColor.withValues(alpha: 0.7),
                        width: 1.2,
                      ),
                    ),
                    child: Text(
                      '${selectedHero.passiveNameTr}: ${selectedHero.passiveDescTr}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 10.6,
                        fontWeight: FontWeight.w700,
                        color: GrimoireColors.parchment,
                      ),
                    ),
                  ),

                  const SizedBox(height: 11),

                  const Text(
                    'ZORLUK SEVİYESİ SEÇ',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      color: GrimoireColors.parchmentMuted,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 6),

                  // 4 Difficulty Cards (2x2 Grid)
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 7,
                    mainAxisSpacing: 7,
                    childAspectRatio: 2.3,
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
                            widget.soundManager.hapticSelect();
                            setState(() => _selectedDifficulty = cfg.tier);
                          },
                        ),
                    ],
                  ),

                  const SizedBox(height: 6),

                  // Selected Difficulty Rule Strip
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: GrimoireColors.slate,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: selectedCfg.accentColor.withValues(alpha: 0.7),
                        width: 1.3,
                      ),
                    ),
                    child: Text(
                      '${selectedCfg.roman}. ${selectedCfg.nameTr}: ${selectedCfg.ruleSummaryTr}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 10.8,
                        fontWeight: FontWeight.w700,
                        color: GrimoireColors.parchment,
                      ),
                    ),
                  ),

                  const SizedBox(height: 11),

                  // Primary Start CTA
                  ElevatedButton.icon(
                    key: const Key('btn_start_run'),
                    onPressed: _startRun,
                    icon: const Icon(
                      Icons.local_fire_department_rounded,
                      size: 21,
                    ),
                    label: Text(
                      'SEFERE BAŞLA — ${selectedHero.nameTr.toUpperCase()}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF7D2D16),
                      foregroundColor: GrimoireColors.brassHi,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(
                          color: GrimoireColors.brassHi,
                          width: 2,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Daily Run Card (Günlük İniş)
                  InkWell(
                    key: const Key('btn_daily_run'),
                    onTap: _startDailyRun,
                    borderRadius: BorderRadius.circular(13),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF21172F),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: const Color(0xFFB57BFF),
                          width: 1.6,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_rounded,
                            color: Color(0xFFE7C8FF),
                            size: 21,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'GÜNLÜK İNİŞ • ${daily.dateKey} (${daily.mutator.nameTr})',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11.4,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFFF0D4FF),
                                  ),
                                ),
                                const SizedBox(height: 1.5),
                                Text(
                                  '${dailyHero.nameTr} • ${dailyBest > 0 ? 'Bugünkü Rekor: $dailyBest' : daily.mutator.descTr}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 9.8,
                                    fontWeight: FontWeight.w700,
                                    color: GrimoireColors.parchmentMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: Color(0xFFE7C8FF),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 8),

                  OutlinedButton.icon(
                    key: const Key('btn_grimoire'),
                    onPressed: _openGrimoire,
                    icon: const Icon(Icons.menu_book_rounded, size: 18),
                    label: Text(
                      'Kara Simya Kitabı (${_progress.discoveredReactionIds.length}/${ReactionCatalog.all.length} Tepkime • ${_progress.unlockedAchievementKeys.length}/${AchievementCatalog.all.length} 🏆)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: GrimoireColors.parchment,
                      side: const BorderSide(
                        color: GrimoireColors.brassDark,
                        width: 1.5,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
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

class _MenuIconToggle extends StatelessWidget {
  const _MenuIconToggle({
    super.key,
    required this.icon,
    required this.active,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final bool active;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.all(6.5),
          decoration: BoxDecoration(
            color: active ? GrimoireColors.slateLight : GrimoireColors.slate,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: active ? GrimoireColors.brass : GrimoireColors.slateLight,
              width: 1.3,
            ),
          ),
          child: Icon(
            icon,
            color: active
                ? GrimoireColors.brassHi
                : GrimoireColors.parchmentMuted,
            size: 17,
          ),
        ),
      ),
    );
  }
}

class _HeroClassTile extends StatelessWidget {
  const _HeroClassTile({
    super.key,
    required this.spec,
    required this.selected,
    required this.onTap,
  });

  final HeroClassSpec spec;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? GrimoireColors.leather : GrimoireColors.slate,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? spec.accentColor : GrimoireColors.slateLight,
            width: selected ? 2.1 : 1.3,
          ),
        ),
        child: Column(
          children: [
            SizedBox(
              width: 44,
              height: 44,
              child: SpriteSheetFrame(
                flameImageName: spec.flameImageName,
                fallbackColor: spec.accentColor,
                animate: selected,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              spec.nameTr,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10.6,
                fontWeight: FontWeight.w900,
                color: selected ? spec.accentColor : GrimoireColors.parchment,
              ),
            ),
            Text(
              spec.titleTr,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 8.8,
                fontWeight: FontWeight.w700,
                color: GrimoireColors.parchmentMuted,
              ),
            ),
          ],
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? GrimoireColors.leather : GrimoireColors.slate,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? cfg.accentColor : GrimoireColors.slateLight,
            width: selected ? 2.1 : 1.3,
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
                    fontSize: 12.5,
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
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: GrimoireColors.parchment,
                    ),
                  ),
                ),
                if (cleared)
                  const Icon(
                    Icons.workspace_premium_rounded,
                    size: 15,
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
                fontSize: 10.2,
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
