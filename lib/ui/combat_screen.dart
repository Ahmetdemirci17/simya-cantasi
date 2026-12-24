import 'package:flame/game.dart' hide Matrix4;
import 'package:material_ui/material_ui.dart';

import '../audio/sound_manager.dart';
import '../engine/combat_engine.dart';
import '../engine/reaction_resolver.dart';
import '../engine/shop_engine.dart';
import '../game/arena_game.dart';
import '../models/alchemy_models.dart';
import '../models/enemy_models.dart';
import '../models/run_models.dart';
import '../storage/progress_repository.dart';
import '../theme/grimoire_theme.dart';
import 'grimoire_screen.dart';
import 'main_menu_screen.dart';
import 'satchel_grid_widget.dart';
import 'sprite_frame_widget.dart';

enum CombatExitReason { victoryNextShop, runVictory, defeat, aborted }

class CombatScreen extends StatefulWidget {
  const CombatScreen({
    super.key,
    required this.runState,
    required this.enemySpec,
    required this.repository,
    required this.soundManager,
  });

  final RunState runState;
  final EnemySpec enemySpec;
  final ProgressRepository repository;
  final SoundManager soundManager;

  @override
  State<CombatScreen> createState() => _CombatScreenState();
}

class _CombatScreenState extends State<CombatScreen> {
  late final CombatEngine _engine;
  late final ArenaGame _arena;

  bool _resolving = false;
  bool _swapMode = false;
  SatchelCoord? _swapSource;
  SatchelCoord? _highlightedStepCoord;
  String? _statusBanner;

  // Reward selection state after victory
  bool _showingRewards = false;
  List<AlchemyItemSpec> _rewardItems = const [];
  List<RelicSpec> _rewardRelics = const [];
  bool _pickedItem = false;
  bool _pickedRelic = false;

  @override
  void initState() {
    super.initState();
    _engine = CombatEngine(
      runState: widget.runState,
      enemySpec: widget.enemySpec,
    );
    _arena = ArenaGame(enemySpec: widget.enemySpec);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncArena());
  }

  void _syncArena() {
    if (!mounted) return;
    _arena.syncStatuses(
      playerHasShield: _engine.playerShield > 0,
      enemyHasShield: _engine.enemyShield > 0,
      enemyPoisoned: _engine.enemyPoison > 0,
      enemyBurning: _engine.enemyBurn > 0,
      enemyChilled: _engine.enemyChill > 0,
      enemySoaked: _engine.enemySoaked > 0,
      enemyOiled: _engine.enemyOiled > 0,
      enemyFrozen: _engine.enemyFrozen,
      enemyShocked: _engine.enemyShocked > 0,
      bossPhaseTwo: _engine.bossInPhaseTwo,
    );
  }

  void _handleSlotTap(SatchelCoord coord) {
    if (_resolving || _engine.status != CombatStatus.ongoing) return;

    if (_swapMode) {
      if (_swapSource == null) {
        if (_engine.battleItems.any((i) => i.coord == coord && !i.ashSealed)) {
          widget.soundManager.play(DarkSfx.select);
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
      setState(() {
        _swapSource = null;
        _swapMode = false;
        _statusBanner = ok ? 'Şişeler yer değiştirdi!' : 'Yer değiştirilemedi.';
      });
      return;
    }

    // Two-step safe cast: tap already-selected flask to THROW immediately!
    if (_engine.selectedCoord == coord && _engine.canCommitSelected()) {
      _fireSelectedCast();
      return;
    }

    widget.soundManager.play(DarkSfx.select);
    setState(() {
      _engine.selectSlot(coord);
      _statusBanner = null;
    });
  }

  Future<void> _fireSelectedCast() async {
    if (_resolving || !_engine.canCommitSelected()) return;
    final plan = _engine.commitSelectedCast();
    if (plan == null) return;
    await _playCastSequence(plan);
  }

  Future<void> _fireEmergencySpark() async {
    if (_resolving) return;
    final plan = _engine.commitEmergencySpark();
    if (plan == null) return;
    await _playCastSequence(plan);
  }

  Future<void> _fireMagnumOpus() async {
    if (_resolving || !_engine.isMagnumOpusReady) return;
    final plan = _engine.commitMagnumOpus();
    if (plan == null) return;
    widget.soundManager.play(DarkSfx.magnum);
    _arena.playMagnumOpusFx();
    await _playCastSequence(plan);
  }

  Future<void> _playCastSequence(CastPlan plan) async {
    setState(() {
      _resolving = true;
      _swapMode = false;
      _swapSource = null;
      _highlightedStepCoord = plan.itemCoord;
      _statusBanner = plan.headlineTr;
    });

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
      _arena.playItemCastFx(
        plan.element,
        damage: plan.totalDamage + plan.totalPiercingDamage,
        shield: plan.totalShield,
        heal: plan.totalHeal,
        affinityTag: affTag,
        affinityColor: affColor,
        shattered: plan.willShatterBottle,
      );
      await Future<void>.delayed(const Duration(milliseconds: 220));
    }

    if (!mounted) return;

    for (final rx in plan.triggeredReactions) {
      final recipe = ReactionCatalog.byType(rx);
      widget.soundManager.playById(recipe.sfxId);
      _arena.playReactionFx(
        rx,
        recipe.nameTr,
        isMasterSynthesis: plan.triggersMasterSynthesis,
      );
      await Future<void>.delayed(const Duration(milliseconds: 240));
      if (!mounted) return;
    }

    if (plan.willShatterBottle) {
      widget.soundManager.play(DarkSfx.shatter);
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
        _statusBanner = '${plan.labelTr} tükendi (0/3) ve kırıldı!';
      } else if (_engine.bossInPhaseTwo && _engine.enemySpec.isBoss) {
        _statusBanner = 'FAZ II! Düşman zaafları & bağışıklıkları değişti!';
      }
    });

    if (_engine.status == CombatStatus.victory) {
      await _onVictory();
    } else if (_engine.status == CombatStatus.defeat) {
      widget.soundManager.play(DarkSfx.lose);
      await widget.repository.recordScore(
        tier: widget.runState.difficulty,
        score: widget.runState.score,
      );
      if (mounted) setState(() {});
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
    _syncArena();

    if (report.enemyDefeatedByDots) {
      await _onVictory();
      return;
    }

    if (report.wasFrozenSkipped) {
      widget.soundManager.play(DarkSfx.frost);
    } else if (report.totalHpLost > 0 || report.shieldBlocked > 0) {
      widget.soundManager.play(DarkSfx.enemyHit);
    }
    _arena.playEnemyAttackFx(
      hpLost: report.totalHpLost,
      shieldBlocked: report.shieldBlocked,
      enemyShieldGained: report.enemyShieldGained,
      enemyHealed: report.enemyHealedAmount,
      frozenSkipped: report.wasFrozenSkipped,
    );

    if (report.ashSealedCoord != null) {
      setState(() => _statusBanner = 'KÜL MÜHRÜ! Pozitif bir tepkimeyle kır!');
    } else if (report.traitEventTr != null) {
      setState(() => _statusBanner = report.traitEventTr);
    }

    await Future<void>.delayed(const Duration(milliseconds: 420));
    if (!mounted) return;

    if (_engine.status == CombatStatus.defeat) {
      widget.soundManager.play(DarkSfx.lose);
      await widget.repository.recordScore(
        tier: widget.runState.difficulty,
        score: widget.runState.score,
      );
    }

    setState(() => _resolving = false);
  }

  Future<void> _onVictory() async {
    widget.soundManager.play(DarkSfx.win);
    widget.runState.completeCurrentNode();

    if (widget.runState.isRunComplete) {
      await widget.repository.recordRunVictory(
        tier: widget.runState.difficulty,
        score: widget.runState.score,
      );
      if (mounted) {
        setState(() {
          _resolving = false;
          _showingRewards = false;
        });
      }
      return;
    }

    await widget.repository.recordScore(
      tier: widget.runState.difficulty,
      score: widget.runState.score,
    );
    if (!mounted) return;
    setState(() {
      _resolving = false;
      _showingRewards = true;
      _rewardItems = ShopEngine.generateRewardChoices();
      _rewardRelics = (widget.enemySpec.isElite || widget.enemySpec.isBoss)
          ? ShopEngine.generateRelicChoices(widget.runState)
          : const [];
      _pickedItem = false;
      _pickedRelic = _rewardRelics.isEmpty;
    });
  }

  void _showEnemyTraitDialog() {
    final spec = widget.enemySpec;
    final weak = _engine.activeWeaknesses.map((e) => '${e.iconGlyph}${e.labelTr}').join(', ');
    final res = _engine.activeResistances.map((e) => '${e.iconGlyph}${e.labelTr}').join(', ');
    final imm = _engine.activeImmunities.map((e) => '${e.iconGlyph}${e.labelTr}').join(', ');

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
    final intent = _engine.currentIntent;
    final showWarn = widget.runState.diffConfig.showAntiSynergyWarnings;

    return PortraitMobileShell(
      child: Scaffold(
        backgroundColor: GrimoireColors.ink,
        body: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  // 1. Compact Header Bar
                  _TopBar(
                    enemySpec: widget.enemySpec,
                    turnNumber: _engine.turnNumber,
                    muted: widget.soundManager.isMuted,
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

                  // 2. Upper Dark Gothic Flame Battle Arena
                  SizedBox(
                    height: 196,
                    child: Stack(
                      children: [
                        GameWidget<ArenaGame>(game: _arena),

                        // Hero & Enemy HUD overlays
                        Positioned(
                          top: 6,
                          left: 8,
                          right: 8,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _FighterHud(
                                name: 'Simyacı',
                                hp: widget.runState.hp,
                                maxHp: widget.runState.maxHp,
                                shield: _engine.playerShield,
                                color: GrimoireColors.heal,
                                statuses: [
                                  if (_engine.playerPoison > 0)
                                    '☠${_engine.playerPoison}',
                                ],
                              ),
                              _IntentPill(
                                intent: intent,
                                isFrozen: _engine.enemyFrozen,
                                isShocked: _engine.enemyShocked > 0,
                              ),
                              _FighterHud(
                                name: _engine.bossInPhaseTwo
                                    ? '${widget.enemySpec.nameTr} II'
                                    : widget.enemySpec.nameTr,
                                hp: _engine.enemyHp,
                                maxHp: _engine.enemyMaxHp,
                                shield: _engine.enemyShield,
                                color: GrimoireColors.danger,
                                alignEnd: true,
                                statuses: [
                                  if (_engine.enemySoaked > 0)
                                    '💧${_engine.enemySoaked}',
                                  if (_engine.enemyOiled > 0)
                                    '🛢${_engine.enemyOiled}',
                                  if (_engine.enemyBurn > 0)
                                    '🔥${_engine.enemyBurn}',
                                  if (_engine.enemyPoison > 0)
                                    '☠${_engine.enemyPoison}',
                                  if (_engine.enemyFrozen) '🧊DON',
                                  if (_engine.enemyChill > 0)
                                    '❄${_engine.enemyChill}',
                                  if (_engine.enemyShocked > 0) '⚡ŞOK',
                                  if (_engine.enemyBlighted > 0) '☣VEBA',
                                  if (_engine.enemyCurse > 0)
                                    '✦${_engine.enemyCurse}',
                                  if (_engine.enemyFlameHaloActive) '🔥HALE',
                                ],
                              ),
                            ],
                          ),
                        ),

                        if (_statusBanner != null)
                          Positioned(
                            bottom: 6,
                            left: 18,
                            right: 18,
                            child: IgnorePointer(
                              child: Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 3.5,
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
                                      fontSize: 11,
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

                  // 2.5 Enemy Weakness / Immunity / Trait Tactical Intel Strip
                  InkWell(
                    key: const Key('btn_enemy_intel'),
                    onTap: _showEnemyTraitDialog,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4.5,
                      ),
                      color: const Color(0xFF141218),
                      child: Row(
                        children: [
                          if (_engine.activeWeaknesses.isNotEmpty)
                            _IntelBadge(
                              label:
                                  'ZAAF ${_engine.activeWeaknesses.map((e) => e.iconGlyph).join()}',
                              bg: const Color(0xFF1E331A),
                              border: const Color(0xFF74B33D),
                              fg: const Color(0xFFC3F073),
                            ),
                          if (_engine.activeImmunities.isNotEmpty) ...[
                            const SizedBox(width: 5),
                            _IntelBadge(
                              label:
                                  'BAĞIŞIK ${_engine.activeImmunities.map((e) => e.iconGlyph).join()}',
                              bg: const Color(0xFF361419),
                              border: GrimoireColors.danger,
                              fg: const Color(0xFFFF8A94),
                            ),
                          ],
                          if (_engine.activeResistances.isNotEmpty) ...[
                            const SizedBox(width: 5),
                            _IntelBadge(
                              label:
                                  'DİR ${_engine.activeResistances.map((e) => e.iconGlyph).join()}',
                              bg: const Color(0xFF2B2219),
                              border: GrimoireColors.brassDark,
                              fg: GrimoireColors.brassHi,
                            ),
                          ],
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'ⓘ ${widget.enemySpec.traitNameTr}',
                              textAlign: TextAlign.right,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.2,
                                fontWeight: FontWeight.w800,
                                color: GrimoireColors.parchmentMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 3. Tactical Command Bar (3/3 Actions + Magnum Opus + Swap + End Turn)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
                        // 3-Action Flask Budget Orbs
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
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
                                  margin: const EdgeInsets.only(right: 3),
                                  width: 11,
                                  height: 11,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: i < _engine.aether
                                        ? GrimoireColors.volt
                                        : const Color(0xFF2B2830),
                                    border: Border.all(
                                      color: i < _engine.aether
                                          ? GrimoireColors.brassHi
                                          : GrimoireColors.slateLight,
                                      width: 1.2,
                                    ),
                                  ),
                                ),
                              Text(
                                '${_engine.aether}/${_engine.maxAether}',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w900,
                                  color: GrimoireColors.brassHi,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        // Alembic Pressure / Magnum Opus Button
                        Expanded(
                          child: InkWell(
                            key: const Key('btn_magnum_opus'),
                            onTap: _engine.isMagnumOpusReady && !_resolving
                                ? _fireMagnumOpus
                                : null,
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              height: 29,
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
                                        fontSize: 10.5,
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
                        const SizedBox(width: 6),
                        // Free Swap button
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
                              horizontal: 7,
                              vertical: 5.5,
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
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                color: _swapMode
                                    ? GrimoireColors.ink
                                    : GrimoireColors.parchment,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        // End Turn
                        InkWell(
                          key: const Key('btn_end_turn'),
                          onTap: _resolving ? null : _endTurn,
                          borderRadius: BorderRadius.circular(9),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5.5,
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
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                                color: GrimoireColors.brassHi,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 4. Smart Cast Preview Strip / Fire CTA / Emergency 0-Flask Fallback
                  Container(
                    height: 48,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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
                                  'Çanta boş! Tüm şişeler tükendi — zayıf acil kıvılcım kullan:',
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
                                        fontSize: 10.6,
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
                                      : 'Sıralı kombo kur (3 Hak): Şişeye dokun → önizle → tekrar dokun veya FIRLAT.',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: GrimoireColors.parchmentMuted,
                                  ),
                                ),
                              ),
                  ),

                  // 5. Bottom 4x4 Interactive Leather Satchel (with 3/3 Charge Pips)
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

              if (_engine.status == CombatStatus.victory &&
                  widget.runState.isRunComplete)
                _buildOutcomeModal(victory: true),
              if (_engine.status == CombatStatus.defeat)
                _buildOutcomeModal(victory: false),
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

    // On hard difficulties (showWarn == false), mask negative reaction penalties in preview!
    if (!showWarn && plan.hasNegativeReaction) {
      final spec = ItemCatalog.byId(plan.itemSpecId!);
      final shatter = plan.willShatterBottle
          ? ' • SON ŞARJ!'
          : ' (${plan.chargesBefore}→${plan.chargesAfter})';
      return '${plan.labelTr}: ${spec.summaryTr}$shatter';
    }

    final parts = <String>[];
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
    if (plan.appliesBlight) parts.add('☣VEBA');
    if (plan.aetherRefund > 0) parts.add('+1 HAK');
    if (plan.reflectedDamageToPlayer > 0) {
      parts.add('(-${plan.reflectedDamageToPlayer} Yansıma)');
    }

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
              const SizedBox(height: 10),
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
                            width: 40,
                            height: 40,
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

  Widget _buildOutcomeModal({required bool victory}) {
    return Container(
      color: const Color(0xD8070608),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(22),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: GrimoireColors.slate,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: victory ? GrimoireColors.brassHi : GrimoireColors.danger,
            width: 2.4,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              victory ? Icons.workspace_premium_rounded : Icons.dangerous_rounded,
              size: 52,
              color: victory ? GrimoireColors.brassHi : GrimoireColors.danger,
            ),
            const SizedBox(height: 10),
            Text(
              victory ? 'BÜYÜK ZAFER!' : 'İMBİK SÖNDÜ',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: victory ? GrimoireColors.brassHi : GrimoireColors.danger,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              victory
                  ? '${widget.runState.diffConfig.nameTr} mührünü kazandın! Skor: ${widget.runState.score}'
                  : 'Karanlık mahzende yenik düştün. Skor: ${widget.runState.score}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13.5,
                color: GrimoireColors.parchment,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(
                victory ? CombatExitReason.runVictory : CombatExitReason.defeat,
              ),
              child: const Text('Ana Menüye Dön'),
            ),
          ],
        ),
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
      padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border, width: 0.9),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9.2,
          fontWeight: FontWeight.w900,
          color: fg,
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.enemySpec,
    required this.turnNumber,
    required this.muted,
    required this.onOpenGrimoire,
    required this.onToggleMute,
    required this.onExit,
  });

  final EnemySpec enemySpec;
  final int turnNumber;
  final bool muted;
  final VoidCallback onOpenGrimoire;
  final VoidCallback onToggleMute;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      color: GrimoireColors.ink,
      child: Row(
        children: [
          IconButton(
            onPressed: onExit,
            icon: const Icon(Icons.arrow_back_rounded, size: 19),
            color: GrimoireColors.parchmentMuted,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
          Expanded(
            child: Text(
              '${enemySpec.titleTr} • Tur $turnNumber',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: GrimoireColors.brassHi,
              ),
            ),
          ),
          IconButton(
            onPressed: onOpenGrimoire,
            tooltip: 'Kara Simya Kitabı',
            icon: const Icon(Icons.menu_book_rounded, size: 19),
            color: GrimoireColors.brass,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
          IconButton(
            onPressed: onToggleMute,
            icon: Icon(
              muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
              size: 19,
            ),
            color: GrimoireColors.parchmentMuted,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
        ],
      ),
    );
  }
}

class _FighterHud extends StatelessWidget {
  const _FighterHud({
    required this.name,
    required this.hp,
    required this.maxHp,
    required this.shield,
    required this.color,
    this.statuses = const [],
    this.alignEnd = false,
  });

  final String name;
  final int hp;
  final int maxHp;
  final int shield;
  final Color color;
  final List<String> statuses;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final pct = maxHp > 0 ? (hp / maxHp).clamp(0.0, 1.0) : 0.0;
    return SizedBox(
      width: 120,
      child: Column(
        crossAxisAlignment:
            alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.8,
              fontWeight: FontWeight.w900,
              color: GrimoireColors.parchment,
              shadows: [Shadow(color: Colors.black, blurRadius: 4)],
            ),
          ),
          const SizedBox(height: 2),
          Container(
            height: 13,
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
                      fontSize: 8.8,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (statuses.isNotEmpty) ...[
            const SizedBox(height: 3),
            Wrap(
              spacing: 3,
              runSpacing: 2,
              alignment: alignEnd ? WrapAlignment.end : WrapAlignment.start,
              children: [
                for (final s in statuses)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xDD0D0C0F),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color: GrimoireColors.brassDark,
                        width: 0.7,
                      ),
                    ),
                    child: Text(
                      s,
                      style: const TextStyle(
                        fontSize: 8.6,
                        fontWeight: FontWeight.w900,
                        color: GrimoireColors.parchment,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _IntentPill extends StatelessWidget {
  const _IntentPill({
    required this.intent,
    required this.isFrozen,
    required this.isShocked,
  });

  final EnemyIntent intent;
  final bool isFrozen;
  final bool isShocked;

  @override
  Widget build(BuildContext context) {
    final parts = <String>[];
    if (isFrozen) {
      parts.add('🧊DON');
    } else {
      if (intent.damage > 0) {
        parts.add(
          intent.hits > 1
              ? '⚔${intent.damage}×${intent.hits}'
              : '⚔${intent.damage}',
        );
      }
      if (intent.shield > 0 && !isShocked) parts.add('🛡${intent.shield}');
      if (intent.poison > 0) parts.add('☠${intent.poison}');
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: isFrozen ? const Color(0xE0132C3B) : const Color(0xDD1C1317),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isFrozen ? const Color(0xFF9BE7FF) : GrimoireColors.danger,
          width: 1.2,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            parts.join(' '),
            style: TextStyle(
              fontSize: 10.8,
              fontWeight: FontWeight.w900,
              color: isFrozen
                  ? const Color(0xFF9BE7FF)
                  : const Color(0xFFFF8A94),
            ),
          ),
          Text(
            isFrozen ? 'DONMUŞ' : intent.labelTr,
            style: const TextStyle(
              fontSize: 8.3,
              fontWeight: FontWeight.w700,
              color: GrimoireColors.parchmentMuted,
            ),
          ),
        ],
      ),
    );
  }
}
