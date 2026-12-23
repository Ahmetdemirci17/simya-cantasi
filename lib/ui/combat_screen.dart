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

    // Two-step safe cast: tap already-selected flask to FIRE immediately!
    if (_engine.selectedCoord == coord && _engine.canCommitSelected()) {
      _fireSelectedChain();
      return;
    }

    widget.soundManager.play(DarkSfx.select);
    setState(() {
      _engine.selectSlot(coord);
      _statusBanner = null;
    });
  }

  Future<void> _fireSelectedChain() async {
    if (_resolving || !_engine.canCommitSelected()) return;
    final plan = _engine.commitSelectedChain();
    if (plan == null) return;
    await _playChainSequence(plan);
  }

  Future<void> _fireMagnumOpus() async {
    if (_resolving || !_engine.isMagnumOpusReady) return;
    final plan = _engine.commitMagnumOpus();
    if (plan == null) return;
    widget.soundManager.play(DarkSfx.magnum);
    _arena.playMagnumOpusFx();
    await _playChainSequence(plan);
  }

  Future<void> _playChainSequence(ChainPlan plan) async {
    setState(() {
      _resolving = true;
      _swapMode = false;
      _swapSource = null;
    });

    for (final step in plan.steps) {
      if (!mounted) return;
      if (step.isReaction && step.reactionType != null) {
        final recipe = ReactionCatalog.byType(step.reactionType!);
        widget.soundManager.playById(recipe.sfxId);
        _arena.playReactionFx(
          step.reactionType!,
          step.labelTr,
          damage: step.damage + step.piercingDamage,
          shield: step.shield,
          heal: step.heal,
        );
        setState(() {
          _statusBanner = step.labelTr;
        });
        await Future<void>.delayed(const Duration(milliseconds: 210));
      } else if (step.itemCoord != null && step.itemSpecId != null) {
        final spec = ItemCatalog.byId(step.itemSpecId!);
        widget.soundManager.play(DarkSfx.brewChain);
        setState(() => _highlightedStepCoord = step.itemCoord);
        _arena.playItemCastFx(
          spec.element,
          damage: step.damage + step.piercingDamage,
          shield: step.shield,
          heal: step.heal,
        );
        await Future<void>.delayed(const Duration(milliseconds: 145));
      }
    }

    if (!mounted) return;
    _syncArena();

    if (_engine.newlyDiscoveredReactions.isNotEmpty) {
      await widget.repository
          .recordDiscoveredReactions(_engine.newlyDiscoveredReactions);
    }

    setState(() {
      _highlightedStepCoord = null;
      _resolving = false;
      if (plan.brokenSealCoords.isNotEmpty) {
        _statusBanner = 'KÜL MÜHRÜ KIRILDI!';
      } else if (_engine.bossInPhaseTwo && _engine.enemySpec.isBoss) {
        _statusBanner = 'DİKKAT: TUTULMA FAZ II BAŞLADI!';
      }
    });

    if (_engine.status == CombatStatus.victory) {
      await _onVictory();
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

    if (report.totalHpLost > 0 || report.shieldBlocked > 0) {
      widget.soundManager.play(DarkSfx.enemyHit);
    }
    _arena.playEnemyAttackFx(
      hpLost: report.totalHpLost,
      shieldBlocked: report.shieldBlocked,
      enemyShieldGained: report.enemyShieldGained,
    );

    if (report.ashSealedCoord != null) {
      setState(() => _statusBanner = 'KÜL MÜHRÜ! Yanında tepkime patlatarak kır!');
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

  @override
  Widget build(BuildContext context) {
    final plan = _engine.previewPlan;
    final intent = _engine.currentIntent;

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
                    height: 214,
                    child: Stack(
                      children: [
                        GameWidget<ArenaGame>(game: _arena),

                        // Hero & Enemy compact health overlays inside arena
                        Positioned(
                          top: 8,
                          left: 10,
                          right: 10,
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
                              // Enemy Intent Telegraph Pill
                              _IntentPill(intent: intent),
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
                                  if (_engine.enemyBurn > 0)
                                    '🔥${_engine.enemyBurn}',
                                  if (_engine.enemyPoison > 0)
                                    '☠${_engine.enemyPoison}',
                                  if (_engine.enemyChill > 0)
                                    '❄${_engine.enemyChill}',
                                  if (_engine.enemyWeak > 0)
                                    '◌${_engine.enemyWeak}',
                                  if (_engine.enemyCurse > 0)
                                    '✦${_engine.enemyCurse}',
                                ],
                              ),
                            ],
                          ),
                        ),

                        if (_statusBanner != null)
                          Positioned(
                            bottom: 8,
                            left: 24,
                            right: 24,
                            child: IgnorePointer(
                              child: Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xDD0D0C0F),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: GrimoireColors.brass,
                                      width: 1.4,
                                    ),
                                  ),
                                  child: Text(
                                    _statusBanner!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w900,
                                      color: GrimoireColors.brassHi,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  // 3. Tactical Command Bar (Aether + Magnum Opus + Swap + End Turn)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: const BoxDecoration(
                      color: GrimoireColors.slate,
                      border: Border.symmetric(
                        horizontal: BorderSide(
                          color: GrimoireColors.brassDark,
                          width: 1.5,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        // Aether orbs
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < _engine.maxAether; i++)
                              Container(
                                margin: const EdgeInsets.only(right: 4),
                                width: 15,
                                height: 15,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: i < _engine.aether
                                      ? GrimoireColors.volt
                                      : const Color(0xFF2B2830),
                                  border: Border.all(
                                    color: i < _engine.aether
                                        ? GrimoireColors.brassHi
                                        : GrimoireColors.slateLight,
                                    width: 1.4,
                                  ),
                                ),
                              ),
                            if (_engine.aether > _engine.maxAether)
                              Text(
                                '+${_engine.aether - _engine.maxAether}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                  color: GrimoireColors.volt,
                                ),
                              ),
                          ],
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
                              height: 30,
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
                              vertical: 6,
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
                              vertical: 6,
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

                  // 4. Chain Preview Strip / Fire CTA
                  Container(
                    height: 44,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    color: GrimoireColors.ink,
                    child: plan != null
                        ? Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _summarizePlan(plan),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 10.8,
                                    fontWeight: FontWeight.w800,
                                    color: GrimoireColors.brassHi,
                                    height: 1.15,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton(
                                key: const Key('btn_fire_chain'),
                                onPressed: _engine.canCommitSelected() &&
                                        !_resolving
                                    ? _fireSelectedChain
                                    : null,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: GrimoireColors.ember,
                                  foregroundColor: GrimoireColors.ink,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 4,
                                  ),
                                  visualDensity: VisualDensity.compact,
                                ),
                                child: const Text(
                                  'ATEŞLE',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                          )
                        : Center(
                            child: Text(
                              _swapMode
                                  ? 'Yer değiştirmek için 2 şişeye dokun.'
                                  : 'Önizlemek için çantadaki bir şişeye dokun; tekrar dokun veya ATEŞLE.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 10.8,
                                fontWeight: FontWeight.w600,
                                color: GrimoireColors.parchmentMuted,
                              ),
                            ),
                          ),
                  ),

                  // 5. Bottom 4x4 Interactive Leather Satchel
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 2, 10, 10),
                      child: Center(
                        child: SatchelGridWidget(
                          items: _engine.battleItems,
                          cursedTiles: widget.runState.cursedTiles,
                          mode: SatchelMode.combat,
                          selectedCoord: _engine.selectedCoord,
                          swapSourceCoord: _swapSource,
                          previewPlan: plan,
                          highlightedStepCoord: _highlightedStepCoord,
                          showRecipeHints:
                              widget.runState.diffConfig.showRecipeHints,
                          onSlotTap: _handleSlotTap,
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              // Post-Combat Reward Overlay
              if (_showingRewards) _buildRewardModal(),

              // Full Run Victory / Defeat Overlay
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

  String _summarizePlan(ChainPlan plan) {
    final parts = <String>[];
    if (plan.totalDamage > 0) parts.add('${plan.totalDamage} Hsr');
    if (plan.totalPiercingDamage > 0) parts.add('${plan.totalPiercingDamage} Delici');
    if (plan.totalShield > 0) parts.add('+${plan.totalShield} Klk');
    if (plan.totalHeal > 0) parts.add('+${plan.totalHeal} Can');
    if (plan.totalBurn > 0) parts.add('+${plan.totalBurn} Yanık');
    if (plan.totalPoison > 0) parts.add('+${plan.totalPoison} Zehir');
    if (plan.aetherRefund > 0) parts.add('+${plan.aetherRefund} Eter');
    final rxNames = plan.triggeredReactions
        .where((r) => r != ReactionType.resonance)
        .map((r) => ReactionCatalog.byType(r).nameTr)
        .toList();
    final rxLabel = rxNames.isNotEmpty ? ' • ${rxNames.join(', ')}' : '';
    return '${parts.join(' ')}$rxLabel';
  }

  Widget _buildRewardModal() {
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
                const Text(
                  'Çantaya 1 Şişe Al:',
                  style: TextStyle(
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
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  spec.name,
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
                TextButton(
                  onPressed: () {
                    widget.runState.gold += 15;
                    setState(() => _pickedItem = true);
                  },
                  child: const Text('Atla (+15 Altın)'),
                ),
              ],
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context)
                        .pop(CombatExitReason.victoryNextShop);
                  },
                  icon: const Icon(Icons.storefront_rounded),
                  label: const Text('Fener Tüccarına Geç'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF7D2D16),
                    foregroundColor: GrimoireColors.brassHi,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOutcomeModal({required bool victory}) {
    final diff = widget.runState.diffConfig;
    return Container(
      color: const Color(0xDD070608),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(22),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: GrimoireColors.slate,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: victory ? GrimoireColors.brassHi : GrimoireColors.danger,
            width: 2.5,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              victory
                  ? Icons.workspace_premium_rounded
                  : Icons.heart_broken_rounded,
              size: 48,
              color: victory ? GrimoireColors.brassHi : GrimoireColors.danger,
            ),
            const SizedBox(height: 10),
            Text(
              victory ? 'SEFER TAMAMLANDI!' : 'İMBİK PARÇALANDI',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: GrimoireColors.brassHi,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              victory
                  ? '${diff.sealLabelTr} kazanıldı!\nToplam Skor: ${widget.runState.score}'
                  : 'Zorluk: ${diff.nameTr} • Skor: ${widget.runState.score}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13.5,
                color: GrimoireColors.parchment,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).pop(
                    victory
                        ? CombatExitReason.runVictory
                        : CombatExitReason.defeat,
                  );
                },
                icon: const Icon(Icons.home_rounded),
                label: const Text('Ana Menüye Dön'),
              ),
            ),
          ],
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      color: GrimoireColors.ink,
      child: Row(
        children: [
          InkWell(
            onTap: onExit,
            child: const Icon(
              Icons.arrow_back_rounded,
              color: GrimoireColors.brass,
              size: 20,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Bölüm ${enemySpec.act} • Tur $turnNumber • ${enemySpec.titleTr}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: GrimoireColors.parchment,
              ),
            ),
          ),
          IconButton(
            onPressed: onOpenGrimoire,
            icon: const Icon(
              Icons.menu_book_rounded,
              size: 18,
              color: GrimoireColors.brassHi,
            ),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
          ),
          IconButton(
            onPressed: onToggleMute,
            icon: Icon(
              muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
              size: 18,
              color: GrimoireColors.brassHi,
            ),
            visualDensity: VisualDensity.compact,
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
    required this.name,
    required this.hp,
    required this.maxHp,
    required this.shield,
    required this.color,
    required this.statuses,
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
    final ratio = (hp / maxHp).clamp(0.0, 1.0);
    return SizedBox(
      width: 112,
      child: Column(
        crossAxisAlignment:
            alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w900,
              color: GrimoireColors.parchment,
              shadows: [Shadow(color: Colors.black, blurRadius: 4)],
            ),
          ),
          const SizedBox(height: 2),
          Container(
            height: 11,
            decoration: BoxDecoration(
              color: const Color(0xCC0D0C0F),
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: GrimoireColors.brassDark, width: 1),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                FractionallySizedBox(
                  widthFactor: ratio,
                  child: Container(color: color),
                ),
                Center(
                  child: Text(
                    '$hp/$maxHp${shield > 0 ? ' (+$shield)' : ''}',
                    style: const TextStyle(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (statuses.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                statuses.join(' '),
                style: const TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: GrimoireColors.brassHi,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _IntentPill extends StatelessWidget {
  const _IntentPill({required this.intent});
  final EnemyIntent intent;

  @override
  Widget build(BuildContext context) {
    final parts = <String>[];
    if (intent.damage > 0) {
      parts.add(
        intent.hits > 1 ? '⚔${intent.damage}×${intent.hits}' : '⚔${intent.damage}',
      );
    }
    if (intent.shield > 0) parts.add('🛡${intent.shield}');
    if (intent.poison > 0) parts.add('☠${intent.poison}');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xDD1A1210),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: GrimoireColors.danger, width: 1.4),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            parts.join(' '),
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w900,
              color: GrimoireColors.parchment,
            ),
          ),
          Text(
            intent.labelTr,
            maxLines: 1,
            style: const TextStyle(
              fontSize: 8.5,
              fontWeight: FontWeight.w700,
              color: GrimoireColors.brassHi,
            ),
          ),
        ],
      ),
    );
  }
}
