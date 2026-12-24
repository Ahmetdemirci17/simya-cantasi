import 'package:flame/game.dart' hide Matrix4;
import 'package:material_ui/material_ui.dart';

import '../audio/sound_manager.dart';
import '../engine/combat_engine.dart';
import '../engine/reaction_resolver.dart';
import '../engine/shop_engine.dart';
import '../game/arena_game.dart';
import '../models/achievement_models.dart';
import '../models/alchemy_models.dart';
import '../models/enemy_models.dart';
import '../models/run_models.dart';
import '../storage/progress_repository.dart';
import '../theme/grimoire_theme.dart';
import 'grimoire_screen.dart';
import 'main_menu_screen.dart';
import 'satchel_grid_widget.dart';
import 'sprite_frame_widget.dart';

enum CombatExitReason {
  victoryNextShop,
  enterEndless,
  runVictory,
  defeat,
  aborted,
}

class CombatScreen extends StatefulWidget {
  const CombatScreen({
    super.key,
    required this.runState,
    this.enemySpecs,
    this.enemySpec,
    this.mapNodeId,
    this.encounterTitleTr,
    required this.repository,
    required this.soundManager,
  });

  final RunState runState;
  final List<EnemySpec>? enemySpecs;
  final EnemySpec? enemySpec;
  final int? mapNodeId;
  final String? encounterTitleTr;
  final ProgressRepository repository;
  final SoundManager soundManager;

  @override
  State<CombatScreen> createState() => _CombatScreenState();
}

class _CombatScreenState extends State<CombatScreen> {
  late final List<EnemySpec> _specs;
  late final CombatEngine _engine;
  late final ArenaGame _arena;

  bool _resolving = false;
  bool _swapMode = false;
  SatchelCoord? _swapSource;
  SatchelCoord? _highlightedStepCoord;
  String? _statusBanner;

  // 3-step first-battle micro-tutorial (0, 1, 2; null = dismissed/completed)
  int? _tutorialStep;

  // Reward & Outcome state
  bool _showingRewards = false;
  bool _showingRunSummary = false;
  bool _summaryIsVictory = false;
  List<AlchemyItemSpec> _rewardItems = const [];
  List<RelicSpec> _rewardRelics = const [];
  List<AchievementSpec> _newlyUnlockedAchievements = const [];
  bool _pickedItem = false;
  bool _pickedRelic = false;

  @override
  void initState() {
    super.initState();
    _specs = widget.enemySpecs ??
        (widget.enemySpec != null
            ? [widget.enemySpec!]
            : [EnemyCatalog.all.first]);

    _engine = CombatEngine(
      runState: widget.runState,
      enemySpecs: _specs,
    );
    _arena = ArenaGame(
      enemySpecs: _specs,
      heroImageName: widget.runState.heroSpec.flameImageName,
      onEnemyTapped: _selectEnemyTarget,
    );

    final prog = widget.repository.load();
    if (!prog.tutorialCompleted && widget.runState.currentAct == 1) {
      _tutorialStep = 0;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => _syncArena());
  }

  void _selectEnemyTarget(int index) {
    if (_resolving || _engine.status != CombatStatus.ongoing) return;
    if (index < 0 || index >= _engine.enemies.length) return;
    if (!_engine.enemies[index].isAlive) return;
    widget.soundManager.play(DarkSfx.select);
    widget.soundManager.hapticSelect();
    setState(() {
      _engine.selectTarget(index);
      _syncArena();
    });
  }

  void _syncArena() {
    if (!mounted) return;
    _arena.syncMultiStatuses(
      playerHasShield: _engine.playerShield > 0,
      playerPoisoned: _engine.playerPoison > 0,
      enemyStates: [
        for (final e in _engine.enemies)
          EnemyVisualState(
            isAlive: e.isAlive,
            isSelected: e.index == _engine.selectedTargetIndex,
            hasShield: e.shield > 0,
            isPoisoned: e.poison > 0,
            isBurning: e.burn > 0,
            isChilled: e.chill > 0,
            isSoaked: e.soaked > 0,
            isOiled: e.oiled > 0,
            isFrozen: e.frozen,
            isShocked: e.shocked > 0,
            isCursed: e.curse > 0,
            isBlighted: e.blighted > 0,
            bossPhaseTwo: e.bossInPhaseTwo,
          ),
      ],
    );
  }

  Future<void> _dismissTutorial() async {
    await widget.repository.setTutorialCompleted(true);
    if (mounted) setState(() => _tutorialStep = null);
  }

  void _handleSlotTap(SatchelCoord coord) {
    if (_resolving || _engine.status != CombatStatus.ongoing) return;

    if (_swapMode) {
      if (_swapSource == null) {
        if (_engine.battleItems.any((i) => i.coord == coord && !i.ashSealed)) {
          widget.soundManager.play(DarkSfx.select);
          widget.soundManager.hapticSelect();
          setState(() => _swapSource = coord);
        }
        return;
      }
      if (_swapSource == coord) {
        setState(() {
          _swapSource = null;
          _swapMode = false;
        });
        return;
      }
      final ok = _engine.swapSlots(_swapSource!, coord);
      widget.soundManager.play(ok ? DarkSfx.brewChain : DarkSfx.select);
      widget.soundManager.hapticLight();
      setState(() {
        _swapSource = null;
        _swapMode = false;
        _statusBanner = ok ? 'Şişeler yer değiştirdi!' : 'Yer değiştirilemedi.';
      });
      return;
    }

    if (_engine.selectedCoord == coord && _engine.canCommitSelected()) {
      _fireSelectedCast();
      return;
    }

    widget.soundManager.play(DarkSfx.select);
    widget.soundManager.hapticSelect();
    setState(() {
      _engine.selectSlot(coord);
      _statusBanner = null;
    });
  }

  Future<void> _fireSelectedCast() async {
    if (_resolving || !_engine.canCommitSelected()) return;
    final res = _engine.commitSelectedCast();
    if (res == null) return;
    await _playCastSequence(res);
  }

  Future<void> _fireEmergencySpark() async {
    if (_resolving) return;
    final res = _engine.commitEmergencySpark();
    if (res == null) return;
    await _playCastSequence(res);
  }

  Future<void> _fireMagnumOpus() async {
    if (_resolving || !_engine.isMagnumOpusReady) return;
    final res = _engine.commitMagnumOpus();
    if (res == null) return;
    widget.soundManager.play(DarkSfx.magnum);
    widget.soundManager.hapticHeavy();
    _arena.playMagnumOpusFx();
    await _playCastSequence(res);
  }

  void _triggerBloodDistill() {
    if (_resolving || !_engine.canUseBloodDistill) return;
    final targetIdx = _engine.selectedTargetIndex;
    final msg = _engine.useBloodDistill();
    if (msg == null) return;
    widget.soundManager.play(DarkSfx.voidFx);
    widget.soundManager.hapticMedium();
    _arena.playBloodDistillFx(targetIdx);
    _syncArena();
    setState(() => _statusBanner = msg);
  }

  Future<void> _playCastSequence(CastExecutionResult res) async {
    final plan = res.plan;
    setState(() {
      _resolving = true;
      _swapMode = false;
      _swapSource = null;
      _highlightedStepCoord = plan.itemCoord;
      _statusBanner = plan.headlineTr;
    });

    // Advance micro-tutorial organically
    if (_tutorialStep == 0 && plan.element == ElementType.water) {
      _tutorialStep = 1;
    } else if (_tutorialStep == 1 && plan.hasPositiveReaction) {
      _tutorialStep = 2;
    }

    String? affTag;
    Color? affColor;
    switch (plan.affinity) {
      case ElementalAffinity.weakness:
        affTag = 'ZAAF ×1.6!';
        affColor = const Color(0xFFFFE57F);
      case ElementalAffinity.resistance:
        affTag = 'DİRENÇ ×0.5';
        affColor = const Color(0xFFA8967B);
      case ElementalAffinity.immunity:
        affTag = 'BAĞIŞIK!';
        affColor = GrimoireColors.danger;
      case ElementalAffinity.neutral:
        if (plan.evadedBySwarm) {
          affTag = 'KAÇINDI -%50';
          affColor = const Color(0xFFA8967B);
        }
    }

    if (!plan.isMagnumOpus) {
      final castSfx = plan.element?.castSfxId ?? 'brew_chain';
      widget.soundManager.playById(castSfx);
      widget.soundManager.hapticLight();
      _arena.playItemCastFx(
        plan.element,
        targetIndex: res.primaryEnemyIndex,
        damage: plan.totalDamage + plan.totalPiercingDamage,
        shield: plan.totalShield,
        heal: plan.totalHeal,
        affinityTag: affTag,
        affinityColor: affColor,
        shattered: plan.willShatterBottle,
        isAoE: plan.isAoECast,
      );
      await Future<void>.delayed(const Duration(milliseconds: 240));
    }

    if (!mounted) return;

    final secIndices = res.secondaryHits.map((s) => s.enemyIndex).toList();
    final secDamages = res.secondaryHits.map((s) => s.damage).toList();

    for (final rx in plan.triggeredReactions) {
      final recipe = ReactionCatalog.byType(rx);
      widget.soundManager.playById(recipe.sfxId);
      if (recipe.isNegative) {
        widget.soundManager.hapticHeavy();
      } else {
        widget.soundManager.hapticMedium();
      }
      _arena.playReactionFx(
        rx,
        recipe.nameTr,
        targetIndex: res.primaryEnemyIndex,
        secondaryEnemyIndices: secIndices,
        secondaryDamages: secDamages,
        isMasterSynthesis: plan.triggersMasterSynthesis,
      );
      await Future<void>.delayed(const Duration(milliseconds: 240));
      if (!mounted) return;
    }

    // Play death ash dissolve for any slain enemies
    if (res.primaryKilled) {
      _arena.playEnemyDeathFx(res.primaryEnemyIndex);
    }
    for (final s in res.secondaryHits) {
      if (s.killed) _arena.playEnemyDeathFx(s.enemyIndex);
    }

    if (plan.willShatterBottle) {
      widget.soundManager.play(DarkSfx.shatter);
      widget.soundManager.hapticHeavy();
    }
    if (plan.triggersMasterSynthesis) {
      widget.soundManager.hapticHeavy();
    }

    _syncArena();

    if (_engine.newlyDiscoveredReactions.isNotEmpty) {
      await widget.repository
          .recordDiscoveredReactions(_engine.newlyDiscoveredReactions);
    }

    setState(() {
      _highlightedStepCoord = null;
      _resolving = false;
      if (plan.hasNegativeReaction) {
        _statusBanner = plan.warningTr ?? plan.headlineTr;
      } else if (plan.triggersMasterSynthesis) {
        _statusBanner = 'USTA SENTEZ! +25 İmbik • +10 Kalkan • +10 Altın';
      } else if (plan.willShatterBottle) {
        _statusBanner = '${plan.labelTr} tükendi ve kırıldı!';
      } else if (res.secondaryHits.isNotEmpty) {
        _statusBanner = '${plan.headlineTr} → ${res.secondaryHits.length + 1} Hedefe Yayıldı!';
      }
    });

    if (_engine.status == CombatStatus.victory) {
      await _onVictory();
    } else if (_engine.status == CombatStatus.defeat) {
      await _onDefeat();
    }
  }

  Future<void> _endTurn() async {
    if (_resolving || _engine.status != CombatStatus.ongoing) return;
    setState(() {
      _resolving = true;
      _swapMode = false;
      _swapSource = null;
    });

    final report = _engine.endPlayerTurn();

    // Animate DoT ticks & each enemy's action cleanly
    for (final o in report.outcomes) {
      if (!mounted) return;
      if (o.burnTickDamage > 0 || o.poisonTickDamage > 0) {
        _arena.playDotTickFx(
          o.enemyIndex,
          burnDmg: o.burnTickDamage,
          poisonDmg: o.poisonTickDamage,
        );
        if (o.diedByDots) {
          _arena.playEnemyDeathFx(o.enemyIndex);
        }
        await Future<void>.delayed(const Duration(milliseconds: 180));
      }
      if (!o.diedByDots) {
        if (o.wasFrozenSkipped) {
          widget.soundManager.play(DarkSfx.frost);
        } else if (o.hpLost > 0 || o.shieldBlocked > 0) {
          widget.soundManager.play(DarkSfx.enemyHit);
          if (o.hpLost > 10) {
            widget.soundManager.hapticHeavy();
          } else {
            widget.soundManager.hapticMedium();
          }
        }
        _arena.playEnemyAttackFx(
          enemyIndex: o.enemyIndex,
          hpLost: o.hpLost,
          shieldBlocked: o.shieldBlocked,
          enemyShieldGained: o.enemyShieldGained,
          enemyHealed: o.enemyHealedAmount,
          frozenSkipped: o.wasFrozenSkipped,
        );
        await Future<void>.delayed(const Duration(milliseconds: 240));
      }
    }

    if (!mounted) return;
    _syncArena();

    if (report.allEnemiesDefeatedByDots) {
      await _onVictory();
      return;
    }

    if (report.ashSealedCoord != null) {
      setState(() => _statusBanner = 'KÜL MÜHRÜ! Pozitif tepkimeyle kır!');
    } else if (report.summaryEventTr != null) {
      setState(() => _statusBanner = report.summaryEventTr);
    }

    if (_engine.status == CombatStatus.defeat) {
      await _onDefeat();
      return;
    }

    setState(() => _resolving = false);
  }

  Future<void> _onVictory() async {
    widget.soundManager.play(DarkSfx.win);
    widget.soundManager.hapticHeavy();

    final run = widget.runState;
    if (widget.mapNodeId != null) {
      run.completeNode(widget.mapNodeId!);
    }

    // Evaluate Achievements & Records
    final isStdVictory = run.isStandardRunVictory;
    final unlockedIds = run.stats.evaluateUnlocked(
      difficulty: run.difficulty,
      runWon: isStdVictory,
      currentAct: run.currentAct,
      isEndless: run.isEndless,
    );
    final newlyUnlocked =
        await widget.repository.unlockAchievements(unlockedIds);

    if (run.isEndless) {
      await widget.repository.recordEndlessAct(run.currentAct);
    }
    if (run.isDaily && run.dailyDateKey != null) {
      await widget.repository.recordDailyScore(run.dailyDateKey!, run.score);
    }

    if (isStdVictory) {
      await widget.repository.recordRunVictory(
        tier: run.difficulty,
        score: run.score,
      );
      await widget.repository.clearActiveRun();
      if (mounted) {
        setState(() {
          _resolving = false;
          _showingRewards = false;
          _showingRunSummary = true;
          _summaryIsVictory = true;
          _newlyUnlockedAchievements = newlyUnlocked;
        });
      }
      return;
    }

    await widget.repository.recordScore(
      tier: run.difficulty,
      score: run.score,
    );
    await widget.repository.saveActiveRun(run);

    if (!mounted) return;
    setState(() {
      _resolving = false;
      _showingRewards = true;
      _newlyUnlockedAchievements = newlyUnlocked;
      _rewardItems = ShopEngine.generateRewardChoices();
      _rewardRelics = (_engine.hasAnyElite || _engine.hasAnyBoss)
          ? ShopEngine.generateRelicChoices(run)
          : const [];
      _pickedItem = false;
      _pickedRelic = _rewardRelics.isEmpty;
    });
  }

  Future<void> _onDefeat() async {
    widget.soundManager.play(DarkSfx.lose);
    widget.soundManager.hapticHeavy();
    final run = widget.runState;
    final unlockedIds = run.stats.evaluateUnlocked(
      difficulty: run.difficulty,
      runWon: false,
      currentAct: run.currentAct,
      isEndless: run.isEndless,
    );
    final newlyUnlocked =
        await widget.repository.unlockAchievements(unlockedIds);
    await widget.repository.recordScore(
      tier: run.difficulty,
      score: run.score,
    );
    if (run.isDaily && run.dailyDateKey != null) {
      await widget.repository.recordDailyScore(run.dailyDateKey!, run.score);
    }
    await widget.repository.clearActiveRun();
    if (!mounted) return;
    setState(() {
      _resolving = false;
      _showingRunSummary = true;
      _summaryIsVictory = false;
      _newlyUnlockedAchievements = newlyUnlocked;
    });
  }

  void _showQuickComboCard() {
    widget.soundManager.play(DarkSfx.select);
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: GrimoireColors.slate,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: GrimoireColors.brass, width: 1.8),
        ),
        title: const Text(
          'Hızlı Simya Kombo Kartı',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: GrimoireColors.brassHi,
          ),
        ),
        content: SizedBox(
          width: 340,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'POZİTİF SIRALI KOMBOLAR',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFFC3F073),
                  ),
                ),
                const SizedBox(height: 6),
                for (final r in ReactionCatalog.positiveReactions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Text(
                      '• ${r.primerLabelTr} → ${r.triggerElement?.shortLabelTr ?? 'Tepkime'} = ${r.nameTr}',
                      style: TextStyle(
                        fontSize: 11.2,
                        fontWeight: FontWeight.w700,
                        color: r.color,
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                const Text(
                  'KARŞI-TEPKİMELER (KAÇIN!)',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFFFF7A88),
                  ),
                ),
                const SizedBox(height: 6),
                for (final r in ReactionCatalog.negativeReactions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Text(
                      '⚠ ${r.primerLabelTr} → ${r.triggerElement?.shortLabelTr ?? ''} = ${r.nameTr}',
                      style: const TextStyle(
                        fontSize: 11.2,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFFF8A94),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Kapat'),
          ),
        ],
      ),
    );
  }

  void _showEnemyTraitDialog() {
    final target = _engine.selectedEnemy;
    final spec = target.spec;
    final weak = target.activeWeaknesses
        .map((e) => '${e.iconGlyph}${e.labelTr}')
        .join(', ');
    final res = target.activeResistances
        .map((e) => '${e.iconGlyph}${e.labelTr}')
        .join(', ');
    final imm = target.activeImmunities
        .map((e) => '${e.iconGlyph}${e.labelTr}')
        .join(', ');

    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: GrimoireColors.slate,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: GrimoireColors.brass, width: 1.8),
        ),
        title: Text(
          '${spec.nameTr} — ${spec.traitNameTr}',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: GrimoireColors.brassHi,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              spec.traitDescTr,
              style: const TextStyle(fontSize: 13, color: GrimoireColors.parchment),
            ),
            const SizedBox(height: 10),
            if (weak.isNotEmpty)
              Text(
                'Zaaf (×1.6): $weak',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF9EE04E),
                ),
              ),
            if (res.isNotEmpty)
              Text(
                'Direnç (×0.5): $res',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: GrimoireColors.brass,
                ),
              ),
            if (imm.isNotEmpty)
              Text(
                'Bağışıklık (×0): $imm',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFFF7A88),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Anladım'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final plan = _engine.previewPlan;
    final target = _engine.selectedEnemy;
    final showWarn = widget.runState.diffConfig.showAntiSynergyWarnings;
    final titleText = widget.encounterTitleTr ?? target.spec.titleTr;

    return PortraitMobileShell(
      child: Scaffold(
        backgroundColor: GrimoireColors.ink,
        body: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  // 1. Compact Top Bar (with Quick Combo Card button!)
                  _TopBar(
                    titleTr: '$titleText • Tur ${_engine.turnNumber}',
                    muted: widget.soundManager.isMuted,
                    onQuickCombos: _showQuickComboCard,
                    onOpenGrimoire: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              GrimoireScreen(repository: widget.repository),
                        ),
                      );
                    },
                    onToggleMute: () async {
                      final next = !widget.soundManager.isMuted;
                      widget.soundManager.setMuted(next);
                      await widget.repository.setMuted(next);
                      if (mounted) setState(() {});
                    },
                    onExit: () =>
                        Navigator.of(context).pop(CombatExitReason.aborted),
                  ),

                  // Optional 3-Step First-Battle Micro-Tutorial Strip
                  if (_tutorialStep != null)
                    _TutorialStrip(
                      step: _tutorialStep!,
                      onDismiss: _dismissTutorial,
                    ),

                  // 2. Upper Dark Gothic Flame Battle Arena (1-3 enemies!)
                  SizedBox(
                    height: _tutorialStep != null ? 176 : 196,
                    child: ClipRect(
                      child: Stack(
                        children: [
                          GameWidget<ArenaGame>(game: _arena),

                        // Hero & Multi-Enemy Tappable HUD Cards
                        Positioned(
                          top: 5,
                          left: 6,
                          right: 6,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _FighterHud(
                                width: 108,
                                name: widget.runState.heroSpec.nameTr,
                                hp: widget.runState.hp,
                                maxHp: widget.runState.maxHp,
                                shield: _engine.playerShield,
                                color: GrimoireColors.heal,
                                statuses: [
                                  if (_engine.playerPoison > 0)
                                    '☠${_engine.playerPoison}',
                                ],
                              ),
                              const Spacer(),
                              // 1-3 Enemy HUD Cards (tap any living enemy to target!)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (final e in _engine.enemies)
                                    if (e.isAlive) ...[
                                      const SizedBox(width: 4),
                                      GestureDetector(
                                        key: Key('enemy_hud_${e.index}'),
                                        onTap: () => _selectEnemyTarget(e.index),
                                        child: _EnemyMiniHud(
                                          enemy: e,
                                          intent: _engine.intentFor(e),
                                          selected: e.index ==
                                              _engine.selectedTargetIndex,
                                          compact: _engine.livingEnemies.length >= 2,
                                        ),
                                      ),
                                    ],
                                ],
                              ),
                            ],
                          ),
                        ),

                        if (_statusBanner != null)
                          Positioned(
                            bottom: 5,
                            left: 16,
                            right: 16,
                            child: IgnorePointer(
                              child: Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xE00D0C0F),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: _statusBanner!.startsWith('⚠')
                                          ? GrimoireColors.danger
                                          : GrimoireColors.brass,
                                      width: 1.4,
                                    ),
                                  ),
                                  child: Text(
                                    _statusBanner!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10.8,
                                      fontWeight: FontWeight.w900,
                                      color: _statusBanner!.startsWith('⚠')
                                          ? const Color(0xFFFF8A94)
                                          : GrimoireColors.brassHi,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 2.5 Selected Enemy Tactical Intel Strip
                  InkWell(
                    key: const Key('btn_enemy_intel'),
                    onTap: _showEnemyTraitDialog,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      color: const Color(0xFF141218),
                      child: Row(
                        children: [
                          if (_engine.isMultiEnemy) ...[
                            const Text(
                              '🎯 ',
                              style: TextStyle(fontSize: 10.5),
                            ),
                          ],
                          if (target.activeWeaknesses.isNotEmpty)
                            _IntelBadge(
                              label:
                                  'ZAAF ${target.activeWeaknesses.map((e) => e.iconGlyph).join()}',
                              bg: const Color(0xFF1E331A),
                              border: const Color(0xFF74B33D),
                              fg: const Color(0xFFC3F073),
                            ),
                          if (target.activeImmunities.isNotEmpty) ...[
                            const SizedBox(width: 4),
                            _IntelBadge(
                              label:
                                  'BAĞ ${target.activeImmunities.map((e) => e.iconGlyph).join()}',
                              bg: const Color(0xFF361419),
                              border: GrimoireColors.danger,
                              fg: const Color(0xFFFF8A94),
                            ),
                          ],
                          if (target.activeResistances.isNotEmpty) ...[
                            const SizedBox(width: 4),
                            _IntelBadge(
                              label:
                                  'DİR ${target.activeResistances.map((e) => e.iconGlyph).join()}',
                              bg: const Color(0xFF2B2219),
                              border: GrimoireColors.brassDark,
                              fg: GrimoireColors.brassHi,
                            ),
                          ],
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'ⓘ ${target.spec.nameTr}: ${target.spec.traitNameTr}',
                              textAlign: TextAlign.right,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: GrimoireColors.parchmentMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 3. Tactical Command Bar (3/3 Actions + Magnum Opus + Class Skill + Swap + End Turn)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 5.5),
                    decoration: const BoxDecoration(
                      color: GrimoireColors.slate,
                      border: Border.symmetric(
                        horizontal: BorderSide(
                          color: GrimoireColors.brassDark,
                          width: 1.4,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5.5,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: GrimoireColors.ink,
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(
                              color: GrimoireColors.brassDark,
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var i = 0; i < _engine.maxAether; i++)
                                Container(
                                  margin: const EdgeInsets.only(right: 2.5),
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: i < _engine.aether
                                        ? GrimoireColors.volt
                                        : const Color(0xFF2B2830),
                                    border: Border.all(
                                      color: i < _engine.aether
                                          ? GrimoireColors.brassHi
                                          : GrimoireColors.slateLight,
                                      width: 1.1,
                                    ),
                                  ),
                                ),
                              Text(
                                '${_engine.aether}/${_engine.maxAether}',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                  color: GrimoireColors.brassHi,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: InkWell(
                            key: const Key('btn_magnum_opus'),
                            onTap: _engine.isMagnumOpusReady && !_resolving
                                ? _fireMagnumOpus
                                : null,
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              height: 28,
                              decoration: BoxDecoration(
                                color: GrimoireColors.ink,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: _engine.isMagnumOpusReady
                                      ? GrimoireColors.brassHi
                                      : GrimoireColors.brassDark,
                                  width: _engine.isMagnumOpusReady ? 2 : 1.2,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Stack(
                                children: [
                                  FractionallySizedBox(
                                    widthFactor: (_engine.alembicPressure / 100)
                                        .clamp(0.0, 1.0),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: _engine.isMagnumOpusReady
                                              ? const [
                                                  Color(0xFFE06528),
                                                  Color(0xFFF0D594),
                                                ]
                                              : const [
                                                  Color(0xFF5A3924),
                                                  Color(0xFFC49B54),
                                                ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  Center(
                                    child: Text(
                                      _engine.isMagnumOpusReady
                                          ? 'BÜYÜK DÖNÜŞÜM!'
                                          : 'İmbik %${_engine.alembicPressure}',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w900,
                                        color: _engine.isMagnumOpusReady
                                            ? GrimoireColors.ink
                                            : GrimoireColors.parchment,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        // Kan Cerrahı Active Skill Button!
                        if (widget.runState.heroSpec.hasBloodDistillSkill) ...[
                          const SizedBox(width: 5),
                          InkWell(
                            key: const Key('btn_blood_distill'),
                            onTap: _engine.canUseBloodDistill && !_resolving
                                ? _triggerBloodDistill
                                : null,
                            borderRadius: BorderRadius.circular(9),
                            child: Opacity(
                              opacity: _engine.canUseBloodDistill ? 1.0 : 0.4,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF4D121D),
                                  borderRadius: BorderRadius.circular(9),
                                  border: Border.all(
                                    color: GrimoireColors.bloodVoid,
                                    width: 1.2,
                                  ),
                                ),
                                child: const Text(
                                  '🩸+1',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFFFF9EA6),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(width: 5),
                        InkWell(
                          key: const Key('btn_swap'),
                          onTap: _resolving
                              ? null
                              : () {
                                  setState(() {
                                    _swapMode = !_swapMode;
                                    _swapSource = null;
                                    _engine.clearSelection();
                                  });
                                },
                          borderRadius: BorderRadius.circular(9),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6.5,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: _swapMode
                                  ? GrimoireColors.brass
                                  : GrimoireColors.leather,
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                color: GrimoireColors.brassDark,
                                width: 1.2,
                              ),
                            ),
                            child: Text(
                              '⇄ ${_engine.freeSwapsRemaining}',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                                color: _swapMode
                                    ? GrimoireColors.ink
                                    : GrimoireColors.parchment,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        InkWell(
                          key: const Key('btn_end_turn'),
                          onTap: _resolving ? null : _endTurn,
                          borderRadius: BorderRadius.circular(9),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF7D2D16),
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                color: GrimoireColors.brass,
                                width: 1.3,
                              ),
                            ),
                            child: const Text(
                              'TUR BİTİR',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: GrimoireColors.brassHi,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 4. Smart Cast Preview Strip / Fire CTA / Emergency Fallback
                  Container(
                    height: 46,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                    color: (plan != null &&
                            showWarn &&
                            (plan.hasNegativeReaction ||
                                plan.affinity == ElementalAffinity.immunity))
                        ? const Color(0xFF2B1014)
                        : GrimoireColors.ink,
                    child: !_engine.hasUsableFlask
                        ? Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Çanta boş! Zayıf acil kıvılcım kullan:',
                                  maxLines: 2,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFFFF8A94),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton(
                                key: const Key('btn_emergency_spark'),
                                onPressed: _engine.aether >= 1 && !_resolving
                                    ? _fireEmergencySpark
                                    : null,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: GrimoireColors.danger,
                                  foregroundColor: GrimoireColors.parchment,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  visualDensity: VisualDensity.compact,
                                ),
                                child: const Text(
                                  'KIVILCIM (4)',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                          )
                        : plan != null
                            ? Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _summarizeCast(plan, showWarn: showWarn),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10.4,
                                        fontWeight: FontWeight.w800,
                                        color: (showWarn &&
                                                (plan.hasNegativeReaction ||
                                                    plan.affinity ==
                                                        ElementalAffinity
                                                            .immunity))
                                            ? const Color(0xFFFF8A94)
                                            : GrimoireColors.brassHi,
                                        height: 1.15,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  ElevatedButton(
                                    key: const Key('btn_fire_chain'),
                                    onPressed: _engine.canCommitSelected() &&
                                            !_resolving
                                        ? _fireSelectedCast
                                        : null,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: (showWarn &&
                                              plan.hasNegativeReaction)
                                          ? GrimoireColors.danger
                                          : GrimoireColors.ember,
                                      foregroundColor: GrimoireColors.ink,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 4,
                                      ),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    child: Text(
                                      plan.willShatterBottle
                                          ? 'SON AT'
                                          : 'FIRLAT',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : Center(
                                child: Text(
                                  _swapMode
                                      ? 'Komşuluk bonusu için yer değiştirecek 2 şişeye dokun.'
                                      : (_engine.isMultiEnemy
                                          ? 'Düşmana dokunarak hedef seç • Şişeye dokun → önizle → FIRLAT.'
                                          : 'Sıralı kombo kur (3 Hak): Şişeye dokun → önizle → FIRLAT.'),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 10.4,
                                    fontWeight: FontWeight.w600,
                                    color: GrimoireColors.parchmentMuted,
                                  ),
                                ),
                              ),
                  ),

                  // 5. Bottom 4x4 Interactive Leather Satchel
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 2, 10, 8),
                      child: Center(
                        child: SatchelGridWidget(
                          items: _engine.battleItems,
                          cursedTiles: widget.runState.cursedTiles,
                          mode: SatchelMode.combat,
                          selectedCoord: _engine.selectedCoord,
                          swapSourceCoord: _swapSource,
                          previewPlan: plan,
                          highlightedStepCoord: _highlightedStepCoord,
                          onSlotTap: _handleSlotTap,
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              if (_showingRewards) _buildRewardModal(),
              if (_showingRunSummary)
                _buildRunSummaryModal(victory: _summaryIsVictory),
            ],
          ),
        ),
      ),
    );
  }

  String _summarizeCast(CastPlan plan, {required bool showWarn}) {
    if (showWarn && plan.warningTr != null) {
      final shatter = plan.willShatterBottle ? ' • KIRILIR!' : '';
      return '${plan.warningTr}$shatter';
    }
    if (!showWarn && plan.hasNegativeReaction) {
      final spec = ItemCatalog.byId(plan.itemSpecId!);
      final shatter = plan.willShatterBottle
          ? ' • SON ŞARJ!'
          : ' (${plan.chargesBefore}→${plan.chargesAfter})';
      return '${plan.labelTr}: ${spec.summaryTr}$shatter';
    }

    final parts = <String>[];
    if (plan.isAoECast) parts.add('ALAN');
    if (plan.affinity == ElementalAffinity.weakness) parts.add('ZAAF×1.6');
    if (plan.affinity == ElementalAffinity.resistance) parts.add('DİR×0.5');
    if (plan.totalDamage > 0) parts.add('${plan.totalDamage} Hsr');
    if (plan.totalPiercingDamage > 0) {
      parts.add('${plan.totalPiercingDamage} Delici');
    }
    if (plan.totalShield > 0) parts.add('+${plan.totalShield} Klk');
    if (plan.totalHeal > 0) parts.add('+${plan.totalHeal} Can');
    if (plan.burnDelta > 0) parts.add('+${plan.burnDelta}🔥');
    if (plan.poisonDelta > 0) parts.add('+${plan.poisonDelta}☠');
    if (plan.soakedTurnsToSet > 0 && !plan.clearsSoaked) parts.add('💧Islak');
    if (plan.oiledTurnsToSet > 0 && !plan.clearsOil) parts.add('🛢Yağ');
    if (plan.appliesFreeze) parts.add('🧊DONMA');
    if (plan.appliesShock) parts.add('⚡ŞOK');
    if (plan.chainShockToOthers && _engine.livingEnemies.length > 1) {
      parts.add('ZİNCİR⚡');
    }
    if (plan.aetherRefund > 0) parts.add('+1 HAK');

    final rxNames = plan.triggeredReactions
        .map((r) => ReactionCatalog.byType(r).nameTr)
        .toList();
    final rxLabel = rxNames.isNotEmpty ? ' • ${rxNames.join(' + ')}' : '';
    final chargeLabel = plan.willShatterBottle
        ? ' • KIRILIR!'
        : ' (${plan.chargesBefore}→${plan.chargesAfter})';
    return '${parts.join(' ')}$rxLabel$chargeLabel';
  }

  Widget _buildRewardModal() {
    final synthBonus = _engine.masterSynthesisGoldEarned;
    final chargesLeft = widget.runState.totalRemainingCharges;

    return Container(
      color: const Color(0xCC070608),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(18),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: GrimoireColors.slate,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: GrimoireColors.brass, width: 2.2),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'ZAFER! GANİMET SEÇ',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: GrimoireColors.brassHi,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Altın: ${widget.runState.gold}g${synthBonus > 0 ? ' (Usta Sentez +${synthBonus}g!)' : ''} • Çanta Şarjı: $chargesLeft',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: GrimoireColors.parchmentMuted,
                ),
              ),
              if (_newlyUnlockedAchievements.isNotEmpty) ...[
                const SizedBox(height: 6),
                for (final a in _newlyUnlockedAchievements)
                  Container(
                    margin: const EdgeInsets.only(bottom: 4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2B2214),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: a.accentColor),
                    ),
                    child: Text(
                      '🏆 BAŞARIM AÇILDI: ${a.nameTr}',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        color: a.accentColor,
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 8),
              if (!_pickedRelic && _rewardRelics.isNotEmpty) ...[
                const Text(
                  'Yadigâr Seç:',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: GrimoireColors.parchmentMuted,
                  ),
                ),
                const SizedBox(height: 6),
                for (final r in _rewardRelics) ...[
                  InkWell(
                    onTap: () {
                      widget.runState.relicIds.add(r.id);
                      widget.soundManager.play(DarkSfx.merge);
                      widget.repository.saveActiveRun(widget.runState);
                      setState(() => _pickedRelic = true);
                    },
                    child: Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: GrimoireColors.leather,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: r.color, width: 1.5),
                      ),
                      child: Text(
                        '${r.nameTr} — ${r.effectTr}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: GrimoireColors.parchment,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
              ],
              if (!_pickedItem) ...[
                Text(
                  '1 Taze Şişe Al (${ShopEngine.newBottleCharges(widget.runState)}/${ShopEngine.newBottleCharges(widget.runState)} Şarj):',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: GrimoireColors.parchmentMuted,
                  ),
                ),
                const SizedBox(height: 6),
                for (final spec in _rewardItems) ...[
                  InkWell(
                    onTap: () {
                      ShopEngine.addRewardItem(widget.runState, spec.id);
                      widget.soundManager.play(DarkSfx.brewChain);
                      widget.repository.saveActiveRun(widget.runState);
                      setState(() => _pickedItem = true);
                    },
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: GrimoireColors.ink,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: spec.element.color),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 38,
                            height: 38,
                            child: SpriteSheetFrame(
                              flameImageName: spec.flameImageName,
                              fallbackColor: spec.element.color,
                              animate: false,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${spec.element.iconGlyph} ${spec.name}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                    color: GrimoireColors.parchment,
                                  ),
                                ),
                                Text(
                                  spec.summaryTr,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: GrimoireColors.parchmentMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
              const SizedBox(height: 8),
              ElevatedButton.icon(
                key: const Key('btn_go_shop'),
                onPressed: (_pickedItem && _pickedRelic)
                    ? () => Navigator.of(context)
                        .pop(CombatExitReason.victoryNextShop)
                    : null,
                icon: const Icon(Icons.storefront_rounded),
                label: const Text('Fener Tüccarına Git'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF7D2D16),
                  foregroundColor: GrimoireColors.brassHi,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Rich Run Summary Report with full stats, unlocked Achievements, and Endless Abyss entry!
  Widget _buildRunSummaryModal({required bool victory}) {
    final run = widget.runState;
    final st = run.stats;

    return Container(
      color: const Color(0xE0070608),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(18),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: GrimoireColors.slate,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: victory ? GrimoireColors.brassHi : GrimoireColors.danger,
            width: 2.4,
          ),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(
                victory ? Icons.workspace_premium_rounded : Icons.dangerous_rounded,
                size: 46,
                color: victory ? GrimoireColors.brassHi : GrimoireColors.danger,
              ),
              const SizedBox(height: 6),
              Text(
                victory ? 'BÜYÜK ZAFER — SEFER RAPORU' : 'İMBİK SÖNDÜ — SEFER RAPORU',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: victory ? GrimoireColors.brassHi : GrimoireColors.danger,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${run.heroSpec.nameTr} • ${run.diffConfig.nameTr} • Skor: ${run.score}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: GrimoireColors.parchmentMuted,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: GrimoireColors.ink,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: GrimoireColors.brassDark),
                ),
                child: Column(
                  children: [
                    _StatRow('En Yüksek Tek Tur Hasarı', '${st.maxSingleTurnDamage}'),
                    _StatRow('Tetiklenen Pozitif Tepkime', '${st.reactionsTriggered}'),
                    _StatRow('Usta Sentez Sayısı', '${st.masterSyntheses}'),
                    _StatRow('Kırılan Şişe (0/3)', '${st.bottlesShattered}'),
                    _StatRow('Yenilen Düşman', '${st.enemiesDefeated}'),
                    _StatRow('Mağaza Reroll / Harcama', '${st.rerollsUsed} / ${st.goldSpent}g'),
                    _StatRow('Öne Çıkan Kombo', st.bestComboNameTr),
                  ],
                ),
              ),
              if (_newlyUnlockedAchievements.isNotEmpty) ...[
                const SizedBox(height: 10),
                const Text(
                  'YENİ AÇILAN BAŞARIMLAR',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: GrimoireColors.brassHi,
                  ),
                ),
                const SizedBox(height: 5),
                for (final a in _newlyUnlockedAchievements)
                  Container(
                    margin: const EdgeInsets.only(bottom: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: GrimoireColors.leather,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: a.accentColor),
                    ),
                    child: Text(
                      '🏆 ${a.nameTr} — ${a.descTr}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: GrimoireColors.parchment,
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 14),
              if (victory && !run.isEndless) ...[
                ElevatedButton.icon(
                  key: const Key('btn_enter_endless'),
                  onPressed: () {
                    run.enterEndlessAbyss();
                    widget.repository.saveActiveRun(run);
                    Navigator.of(context).pop(CombatExitReason.enterEndless);
                  },
                  icon: const Icon(Icons.all_inclusive_rounded),
                  label: const Text('SONSUZ MAHZEN\'E İN (Bölüm IV+)'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4F1D3A),
                    foregroundColor: GrimoireColors.brassHi,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(
                  victory ? CombatExitReason.runVictory : CombatExitReason.defeat,
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: GrimoireColors.parchment,
                  side: const BorderSide(color: GrimoireColors.brass),
                ),
                child: const Text('Ana Menüye Dön'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              color: GrimoireColors.parchmentMuted,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 11.8,
              fontWeight: FontWeight.w900,
              color: GrimoireColors.brassHi,
            ),
          ),
        ],
      ),
    );
  }
}

class _TutorialStrip extends StatelessWidget {
  const _TutorialStrip({required this.step, required this.onDismiss});
  final int step;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final text = switch (step) {
      0 => 'REHBER 1/3: Önce 💧 Su şişesi seçip at → düşmanı Islat!',
      1 => 'REHBER 2/3: Şimdi ⚡ Elektrik at → Elektro-Şok patlat!',
      _ => 'REHBER 3/3: Dikkat — 🔥 Ateşten sonra 💧 Su dökme, Yanık söner! Her şişe 3 kullanımda kırılır.',
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      color: const Color(0xFF282012),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10.2,
                fontWeight: FontWeight.w800,
                color: GrimoireColors.brassHi,
              ),
            ),
          ),
          TextButton(
            key: const Key('btn_dismiss_tutorial'),
            onPressed: onDismiss,
            style: TextButton.styleFrom(
              foregroundColor: GrimoireColors.parchmentMuted,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              minimumSize: const Size(36, 24),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              step >= 2 ? 'Anladım' : 'Atla',
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }
}

class _EnemyMiniHud extends StatelessWidget {
  const _EnemyMiniHud({
    required this.enemy,
    required this.intent,
    required this.selected,
    required this.compact,
  });

  final CombatEnemy enemy;
  final EnemyIntent intent;
  final bool selected;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final pct = enemy.maxHp > 0 ? (enemy.hp / enemy.maxHp).clamp(0.0, 1.0) : 0.0;
    final w = compact ? 86.0 : 138.0;

    final intentStr = enemy.frozen
        ? '🧊DON'
        : (intent.damage > 0
            ? (intent.hits > 1
                ? '⚔${intent.damage}×${intent.hits}'
                : '⚔${intent.damage}')
            : (intent.shield > 0 ? '🛡${intent.shield}' : '✦'));

    final statuses = <String>[
      if (enemy.soaked > 0) '💧${enemy.soaked}',
      if (enemy.oiled > 0) '🛢${enemy.oiled}',
      if (enemy.burn > 0) '🔥${enemy.burn}',
      if (enemy.poison > 0) '☠${enemy.poison}',
      if (enemy.frozen) '🧊',
      if (enemy.chill > 0) '❄${enemy.chill}',
      if (enemy.shocked > 0) '⚡',
      if (enemy.blighted > 0) '☣',
      if (enemy.curse > 0) '✦${enemy.curse}',
      if (enemy.flameHaloActive) '🔥H',
    ];

    return Container(
      width: w,
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
      decoration: BoxDecoration(
        color: selected ? const Color(0xE0261915) : const Color(0xCC0D0C0F),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: selected ? GrimoireColors.brassHi : GrimoireColors.slateLight,
          width: selected ? 1.8 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  enemy.bossInPhaseTwo
                      ? '${enemy.spec.nameTr} II'
                      : enemy.spec.nameTr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 9.2,
                    fontWeight: FontWeight.w900,
                    color: GrimoireColors.parchment,
                  ),
                ),
              ),
              Text(
                intentStr,
                style: TextStyle(
                  fontSize: 9.2,
                  fontWeight: FontWeight.w900,
                  color: enemy.frozen
                      ? const Color(0xFF9BE7FF)
                      : const Color(0xFFFF8A94),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Container(
            height: 11,
            decoration: BoxDecoration(
              color: const Color(0xCC0D0C0F),
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: GrimoireColors.brassDark, width: 0.8),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                FractionallySizedBox(
                  widthFactor: pct,
                  child: Container(color: GrimoireColors.danger),
                ),
                Center(
                  child: Text(
                    '${enemy.hp}/${enemy.maxHp}${enemy.shield > 0 ? ' 🛡${enemy.shield}' : ''}',
                    style: const TextStyle(
                      fontSize: 8,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (statuses.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              statuses.join(' '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 8.5,
                fontWeight: FontWeight.w800,
                color: GrimoireColors.parchment,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _IntelBadge extends StatelessWidget {
  const _IntelBadge({
    required this.label,
    required this.bg,
    required this.border,
    required this.fg,
  });

  final String label;
  final Color bg;
  final Color border;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border, width: 0.9),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w900,
          color: fg,
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.titleTr,
    required this.muted,
    required this.onQuickCombos,
    required this.onOpenGrimoire,
    required this.onToggleMute,
    required this.onExit,
  });

  final String titleTr;
  final bool muted;
  final VoidCallback onQuickCombos;
  final VoidCallback onOpenGrimoire;
  final VoidCallback onToggleMute;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      color: GrimoireColors.ink,
      child: Row(
        children: [
          IconButton(
            onPressed: onExit,
            icon: const Icon(Icons.arrow_back_rounded, size: 19),
            color: GrimoireColors.parchmentMuted,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
          ),
          Expanded(
            child: Text(
              titleTr,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.8,
                fontWeight: FontWeight.w900,
                color: GrimoireColors.brassHi,
              ),
            ),
          ),
          IconButton(
            key: const Key('btn_quick_combos'),
            onPressed: onQuickCombos,
            tooltip: 'Hızlı Kombo Kartı',
            icon: const Icon(Icons.bolt_rounded, size: 19),
            color: GrimoireColors.volt,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
          ),
          IconButton(
            onPressed: onOpenGrimoire,
            tooltip: 'Kara Simya Kitabı',
            icon: const Icon(Icons.menu_book_rounded, size: 18),
            color: GrimoireColors.brass,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
          ),
          IconButton(
            onPressed: onToggleMute,
            icon: Icon(
              muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
              size: 18,
            ),
            color: GrimoireColors.parchmentMuted,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
          ),
        ],
      ),
    );
  }
}

class _FighterHud extends StatelessWidget {
  const _FighterHud({
    required this.width,
    required this.name,
    required this.hp,
    required this.maxHp,
    required this.shield,
    required this.color,
    this.statuses = const [],
  });

  final double width;
  final String name;
  final int hp;
  final int maxHp;
  final int shield;
  final Color color;
  final List<String> statuses;

  @override
  Widget build(BuildContext context) {
    final pct = maxHp > 0 ? (hp / maxHp).clamp(0.0, 1.0) : 0.0;
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.2,
              fontWeight: FontWeight.w900,
              color: GrimoireColors.parchment,
              shadows: [Shadow(color: Colors.black, blurRadius: 4)],
            ),
          ),
          const SizedBox(height: 2),
          Container(
            height: 12,
            decoration: BoxDecoration(
              color: const Color(0xCC0D0C0F),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: GrimoireColors.brassDark, width: 1),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                FractionallySizedBox(
                  widthFactor: pct,
                  child: Container(color: color),
                ),
                Center(
                  child: Text(
                    '$hp/$maxHp${shield > 0 ? ' 🛡$shield' : ''}',
                    style: const TextStyle(
                      fontSize: 8.4,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (statuses.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              statuses.join(' '),
              style: const TextStyle(
                fontSize: 8.8,
                fontWeight: FontWeight.w900,
                color: Color(0xFFC3F073),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
