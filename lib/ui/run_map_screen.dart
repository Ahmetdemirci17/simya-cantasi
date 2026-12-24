import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../audio/sound_manager.dart';
import '../models/alchemy_models.dart';
import '../models/enemy_models.dart';
import '../models/run_models.dart';
import '../storage/progress_repository.dart';
import '../theme/grimoire_theme.dart';
import 'altar_event_screen.dart';
import 'camp_screen.dart';
import 'combat_screen.dart';
import 'main_menu_screen.dart';
import 'shop_screen.dart';

class RunMapScreen extends StatefulWidget {
  const RunMapScreen({
    super.key,
    required this.runState,
    required this.repository,
    required this.soundManager,
  });

  final RunState runState;
  final ProgressRepository repository;
  final SoundManager soundManager;

  @override
  State<RunMapScreen> createState() => _RunMapScreenState();
}

class _RunMapScreenState extends State<RunMapScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;
  String? _bannerNotice;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
    widget.repository.saveActiveRun(widget.runState).ignore();
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  Set<int> _computeReachableNodeIds(RunState run) {
    final reachable = <int>{};
    final queue = <int>[...run.selectableNodeIds];
    while (queue.isNotEmpty) {
      final id = queue.removeLast();
      if (!reachable.add(id)) continue;
      final node = run.nodeById(id);
      if (node != null) {
        queue.addAll(node.nextNodeIds);
      }
    }
    return reachable;
  }

  Future<void> _enterNode(RunNode node) async {
    final run = widget.runState;
    if (!run.selectableNodeIds.contains(node.id)) return;

    widget.soundManager.play(DarkSfx.select);
    widget.soundManager.hapticLight();
    setState(() => _bannerNotice = null);

    if (node.kind == RunNodeKind.altar) {
      final event = AltarEventCatalog.pickForAct(
        node.act,
        Random(run.seed + node.id * 13),
      );
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => AltarEventScreen(
            runState: run,
            eventSpec: event,
            soundManager: widget.soundManager,
            mapNodeId: node.id,
            repository: widget.repository,
          ),
        ),
      );
      if (mounted) setState(() {});
      return;
    }

    if (node.kind == RunNodeKind.camp || node.kind == RunNodeKind.treasure) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CampScreen(
            runState: run,
            node: node,
            soundManager: widget.soundManager,
            repository: widget.repository,
          ),
        ),
      );
      if (mounted) setState(() {});
      return;
    }

    // Combat / Duo Swarm / Elite Pack / Boss Pack
    final specs = node.enemyIds.map(EnemyCatalog.byId).toList();
    final actBeforeCombat = run.currentAct;
    final reason = await Navigator.of(context).push<CombatExitReason>(
      MaterialPageRoute<CombatExitReason>(
        builder: (_) => CombatScreen(
          runState: run,
          enemySpecs: specs,
          mapNodeId: node.id,
          encounterTitleTr: node.titleTr,
          repository: widget.repository,
          soundManager: widget.soundManager,
        ),
      ),
    );

    if (!mounted) return;
    if (reason == CombatExitReason.victoryNextShop) {
      await widget.repository.saveActiveRun(run);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ShopScreen(
            runState: run,
            soundManager: widget.soundManager,
            act: run.currentAct,
            repository: widget.repository,
          ),
        ),
      );
      if (mounted) {
        setState(() {
          if (run.currentAct > actBeforeCombat) {
            _bannerNotice =
                'BÖLÜM ${run.currentAct} AÇILDI! Yeni dallanan haritada rotanı seç.';
          }
        });
      }
    } else if (reason == CombatExitReason.enterEndless) {
      setState(() {
        _bannerNotice =
            '∞ SONSUZ MAHZEN AÇILDI! Bölüm ${run.currentAct}: Düşmanlar güçlendi (+%28 Can, +%18 Hasar)!';
      });
    } else if (reason == CombatExitReason.runVictory ||
        reason == CombatExitReason.defeat) {
      Navigator.of(context).pop();
    } else {
      setState(() {});
    }
  }

  Future<void> _openShopPreview() async {
    widget.soundManager.hapticSelect();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ShopScreen(
          runState: widget.runState,
          soundManager: widget.soundManager,
          act: widget.runState.currentAct,
          repository: widget.repository,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  static Offset _nodeCenter(RunNode n, double width, double rowHeight) {
    final x = n.row == 3
        ? (n.col == 0 ? width * 0.26 : width * 0.74)
        : switch (n.col) {
            0 => width * 0.17,
            1 => width * 0.50,
            _ => width * 0.83,
          };
    final y = rowHeight * (n.row + 0.5);
    return Offset(x, y);
  }

  static double _nodeWidth(RunNode n, double width) {
    if (n.row == 0) return min(230, width * 0.64);
    if (n.row == 4) return min(252, width * 0.72);
    if (n.row == 3) return min(160, (width - 28) / 2.15);
    return (width - 14) / 3;
  }

  @override
  Widget build(BuildContext context) {
    final run = widget.runState;
    final diff = run.diffConfig;
    final selectableIds = run.selectableNodeIds;
    final reachableIds = _computeReachableNodeIds(run);
    final selectableNodes = run.actNodes
        .where((n) => selectableIds.contains(n.id))
        .toList();

    return PortraitMobileShell(
      child: Scaffold(
        backgroundColor: GrimoireColors.ink,
        appBar: AppBar(
          title: Text(
            run.isDaily
                ? 'Günlük İniş • ${run.heroSpec.nameTr}'
                : '${run.heroSpec.nameTr} • ${diff.nameTr}',
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5),
          ),
          actions: [
            IconButton(
              key: const Key('btn_map_satchel'),
              onPressed: _openShopPreview,
              tooltip: 'Fener Tüccarı / Çanta',
              icon: const Icon(
                Icons.work_outline_rounded,
                color: GrimoireColors.brassHi,
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              // Run Stats Strip
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                color: GrimoireColors.leather,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '❤ ${run.hp}/${run.maxHp}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 12.2,
                        color: Color(0xFFFF9EA6),
                      ),
                    ),
                    Text(
                      '● ${run.gold}g',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 12.2,
                        color: GrimoireColors.brassHi,
                      ),
                    ),
                    Text(
                      '🧪 ${run.totalRemainingCharges} Şarj',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 12.2,
                        color: GrimoireColors.water,
                      ),
                    ),
                    Text(
                      'Skor ${run.score}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 11.8,
                        color: GrimoireColors.parchment,
                      ),
                    ),
                  ],
                ),
              ),

              if (run.isDaily && run.dailyMutator != DailyMutator.none)
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4.5),
                  color: const Color(0xFF281D38),
                  child: Text(
                    '📅 ${run.dailyDateKey} • ${run.dailyMutator.nameTr}: ${run.dailyMutator.descTr}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFE7C8FF),
                    ),
                  ),
                ),

              if (run.relicIds.isNotEmpty)
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4.5),
                  color: GrimoireColors.slate,
                  child: Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    children: [
                      for (final id in run.relicIds)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6.5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: GrimoireColors.ink,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: RelicCatalog.byId(id).color,
                              width: 1,
                            ),
                          ),
                          child: Text(
                            RelicCatalog.byId(id).nameTr,
                            style: const TextStyle(
                              fontSize: 9.8,
                              fontWeight: FontWeight.w800,
                              color: GrimoireColors.brassHi,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

              // Act Title & Branching Hint
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                decoration: const BoxDecoration(
                  color: GrimoireColors.ink,
                  border: Border(
                    bottom: BorderSide(
                      color: GrimoireColors.slateLight,
                      width: 1,
                    ),
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      run.currentActTitleTr,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w900,
                        color: run.isEndless
                            ? const Color(0xFF8AE0C8)
                            : GrimoireColors.brassHi,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      run.isEndless
                          ? 'Düşman Canı x${run.endlessHpScale.toStringAsFixed(2)} • Hasar x${run.endlessDmgScale.toStringAsFixed(2)} • Parlayan yola dokun'
                          : 'Dallanan Harita — Parlayan duraklardan rotanı seç!',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 10.2,
                        fontWeight: FontWeight.w700,
                        color: GrimoireColors.parchmentMuted,
                      ),
                    ),
                  ],
                ),
              ),

              if (_bannerNotice != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  color: const Color(0xFF1F3025),
                  child: Text(
                    _bannerNotice!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFA8F2C4),
                    ),
                  ),
                ),

              // 5-Row Branching DAG Canvas
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 14),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth;
                      const rowHeight = 108.0;
                      const totalHeight = rowHeight * 5;

                      return SizedBox(
                        width: width,
                        height: totalHeight,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            // Connecting brass paths behind node cards
                            Positioned.fill(
                              child: AnimatedBuilder(
                                animation: _pulseCtrl,
                                builder: (_, _) => CustomPaint(
                                  painter: _BranchRoutesPainter(
                                    nodes: run.actNodes,
                                    lastCompletedId: run.lastCompletedNodeId,
                                    selectableIds: selectableIds,
                                    reachableIds: reachableIds,
                                    rowHeight: rowHeight,
                                    pulse: _pulseCtrl.value,
                                  ),
                                ),
                              ),
                            ),

                            // Clickable Node Cards positioned over DAG coordinates
                            for (final node in run.actNodes)
                              Builder(
                                builder: (_) {
                                  final center = _nodeCenter(
                                    node,
                                    width,
                                    rowHeight,
                                  );
                                  final cardW = _nodeWidth(node, width);
                                  final cardH = node.row == 4 ? 88.0 : 82.0;
                                  final isSelectable =
                                      selectableIds.contains(node.id);
                                  final isReachable =
                                      reachableIds.contains(node.id);

                                  return Positioned(
                                    left: (center.dx - cardW / 2)
                                        .clamp(0.0, width - cardW),
                                    top: center.dy - cardH / 2,
                                    width: cardW,
                                    height: cardH,
                                    child: AnimatedBuilder(
                                      animation: _pulseCtrl,
                                      builder: (_, _) => _BranchNodeCard(
                                        key: Key('map_node_${node.id}'),
                                        node: node,
                                        isSelectable: isSelectable,
                                        isReachable: isReachable,
                                        pulse: _pulseCtrl.value,
                                        onTap: isSelectable
                                            ? () => _enterNode(node)
                                            : null,
                                      ),
                                    ),
                                  );
                                },
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),

              // Bottom quick-enter CTA when a single node is selectable (Entry / Boss)
              if (selectableNodes.isNotEmpty)
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                  decoration: const BoxDecoration(
                    color: GrimoireColors.leather,
                    border: Border(
                      top: BorderSide(
                        color: GrimoireColors.brassDark,
                        width: 1.4,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          selectableNodes.length == 1
                              ? 'Sıradaki: ${selectableNodes.first.titleTr}'
                              : '${selectableNodes.length} yol açık — yukarıdan bir durağa dokun!',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: GrimoireColors.parchment,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        key: const Key('btn_enter_node'),
                        onPressed: () => _enterNode(selectableNodes.first),
                        icon: const Icon(Icons.play_arrow_rounded, size: 17),
                        label: Text(
                          selectableNodes.length == 1
                              ? 'GİR'
                              : selectableNodes.first.kind.labelTr.split(' ').first,
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF7D2D16),
                          foregroundColor: GrimoireColors.brassHi,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          visualDensity: VisualDensity.compact,
                          textStyle: const TextStyle(
                            fontSize: 11.8,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BranchRoutesPainter extends CustomPainter {
  const _BranchRoutesPainter({
    required this.nodes,
    required this.lastCompletedId,
    required this.selectableIds,
    required this.reachableIds,
    required this.rowHeight,
    required this.pulse,
  });

  final List<RunNode> nodes;
  final int? lastCompletedId;
  final Set<int> selectableIds;
  final Set<int> reachableIds;
  final double rowHeight;
  final double pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final byId = {for (final n in nodes) n.id: n};

    for (final src in nodes) {
      final p1 = _RunMapScreenState._nodeCenter(src, size.width, rowHeight);
      for (final nextId in src.nextNodeIds) {
        final dst = byId[nextId];
        if (dst == null) continue;
        final p2 = _RunMapScreenState._nodeCenter(dst, size.width, rowHeight);

        final isActiveEdge =
            src.id == lastCompletedId && selectableIds.contains(dst.id);
        final isCompletedEdge = src.completed && dst.completed;
        final isFutureReachable =
            reachableIds.contains(src.id) && reachableIds.contains(dst.id);

        final midY = (p1.dy + p2.dy) * 0.5;
        final path = Path()
          ..moveTo(p1.dx, p1.dy)
          ..cubicTo(p1.dx, midY, p2.dx, midY, p2.dx, p2.dy);

        if (isActiveEdge) {
          final glowPaint = Paint()
            ..color = GrimoireColors.brassHi
                .withValues(alpha: 0.24 + 0.22 * pulse)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 7.0
            ..strokeCap = StrokeCap.round;
          canvas.drawPath(path, glowPaint);

          final linePaint = Paint()
            ..color = GrimoireColors.brassHi
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.0
            ..strokeCap = StrokeCap.round;
          canvas.drawPath(path, linePaint);
        } else if (isCompletedEdge) {
          final paint = Paint()
            ..color = GrimoireColors.heal.withValues(alpha: 0.85)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6
            ..strokeCap = StrokeCap.round;
          canvas.drawPath(path, paint);
        } else if (isFutureReachable) {
          final paint = Paint()
            ..color = GrimoireColors.brass.withValues(alpha: 0.58)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0
            ..strokeCap = StrokeCap.round;
          canvas.drawPath(path, paint);
        } else {
          final paint = Paint()
            ..color = GrimoireColors.slateLight.withValues(alpha: 0.35)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..strokeCap = StrokeCap.round;
          canvas.drawPath(path, paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BranchRoutesPainter old) =>
      old.lastCompletedId != lastCompletedId ||
      old.pulse != pulse ||
      old.selectableIds.length != selectableIds.length;
}

class _BranchNodeCard extends StatelessWidget {
  const _BranchNodeCard({
    super.key,
    required this.node,
    required this.isSelectable,
    required this.isReachable,
    required this.pulse,
    this.onTap,
  });

  final RunNode node;
  final bool isSelectable;
  final bool isReachable;
  final double pulse;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = switch (node.kind) {
      RunNodeKind.combat => GrimoireColors.ember,
      RunNodeKind.duoCombat => const Color(0xFFFF8C42),
      RunNodeKind.altar => GrimoireColors.voidAsh,
      RunNodeKind.camp => GrimoireColors.heal,
      RunNodeKind.treasure => const Color(0xFFD98BFF),
      RunNodeKind.elite => GrimoireColors.volt,
      RunNodeKind.boss => GrimoireColors.danger,
    };
    final icon = switch (node.kind) {
      RunNodeKind.combat => Icons.sports_martial_arts_rounded,
      RunNodeKind.duoCombat => Icons.groups_rounded,
      RunNodeKind.altar => Icons.local_fire_department_rounded,
      RunNodeKind.camp => Icons.fireplace_rounded,
      RunNodeKind.treasure => Icons.inventory_2_rounded,
      RunNodeKind.elite => Icons.shield_rounded,
      RunNodeKind.boss => Icons.whatshot_rounded,
    };

    final enemyCount = node.enemyIds.length;
    String? weakGlyphs;
    if (node.primaryEnemyId != null) {
      final spec = EnemyCatalog.byId(node.primaryEnemyId!);
      weakGlyphs = spec.weaknesses.map((e) => e.iconGlyph).join();
    }

    final opacity = node.completed
        ? 0.56
        : (isSelectable ? 1.0 : (isReachable ? 0.84 : 0.34));

    return Opacity(
      opacity: opacity,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
          decoration: BoxDecoration(
            color: isSelectable
                ? GrimoireColors.leather
                : (node.completed
                    ? const Color(0xFF151E18)
                    : GrimoireColors.slate),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: isSelectable
                  ? GrimoireColors.brassHi
                  : (node.completed
                      ? GrimoireColors.heal
                      : color.withValues(alpha: 0.6)),
              width: isSelectable ? (2.1 + pulse * 0.7) : 1.3,
            ),
            boxShadow: isSelectable
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: 0.25 + 0.22 * pulse),
                      blurRadius: 10,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    node.completed ? Icons.check_circle_rounded : icon,
                    color: node.completed ? GrimoireColors.heal : color,
                    size: 16,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      node.kind.labelTr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.2,
                        fontWeight: FontWeight.w900,
                        color: node.completed ? GrimoireColors.heal : color,
                      ),
                    ),
                  ),
                  if (enemyCount > 1) ...[
                    const SizedBox(width: 3),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 3.5,
                        vertical: 0.5,
                      ),
                      decoration: BoxDecoration(
                        color: GrimoireColors.danger.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: GrimoireColors.danger,
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        '${enemyCount}v1',
                        style: const TextStyle(
                          fontSize: 7.8,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFFFB2B8),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2.5),
              Text(
                node.titleTr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 10.6,
                  fontWeight: FontWeight.w900,
                  color: GrimoireColors.parchment,
                ),
              ),
              const SizedBox(height: 1.5),
              if (weakGlyphs != null && weakGlyphs.isNotEmpty)
                Text(
                  'Zaaf $weakGlyphs${isSelectable ? ' • GİR' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.0,
                    fontWeight: FontWeight.w800,
                    color: isSelectable
                        ? GrimoireColors.brassHi
                        : const Color(0xFFC3F073),
                  ),
                )
              else
                Text(
                  node.completed
                      ? 'Tamamlandı'
                      : (isSelectable ? 'DOKUN & GİR' : 'Seçilebilir Yol'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 8.8,
                    fontWeight: FontWeight.w800,
                    color: isSelectable
                        ? GrimoireColors.brassHi
                        : GrimoireColors.parchmentMuted,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
