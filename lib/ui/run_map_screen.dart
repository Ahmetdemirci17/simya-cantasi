import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../audio/sound_manager.dart';
import '../models/alchemy_models.dart';
import '../models/enemy_models.dart';
import '../models/run_models.dart';
import '../storage/progress_repository.dart';
import '../theme/grimoire_theme.dart';
import 'altar_event_screen.dart';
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

class _RunMapScreenState extends State<RunMapScreen> {
  Future<void> _enterCurrentNode() async {
    final run = widget.runState;
    final node = run.currentNode;
    if (node == null) return;

    if (node.kind == RunNodeKind.altar) {
      final event = AltarEventCatalog.pickForAct(node.act, Random());
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => AltarEventScreen(
            runState: run,
            eventSpec: event,
            soundManager: widget.soundManager,
          ),
        ),
      );
      if (mounted) setState(() {});
      return;
    }

    final spec = EnemyCatalog.byId(node.enemyId!);
    final reason = await Navigator.of(context).push<CombatExitReason>(
      MaterialPageRoute<CombatExitReason>(
        builder: (_) => CombatScreen(
          runState: run,
          enemySpec: spec,
          repository: widget.repository,
          soundManager: widget.soundManager,
        ),
      ),
    );

    if (!mounted) return;
    if (reason == CombatExitReason.victoryNextShop) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ShopScreen(
            runState: run,
            soundManager: widget.soundManager,
            act: node.act,
          ),
        ),
      );
      if (mounted) setState(() {});
    } else if (reason == CombatExitReason.runVictory ||
        reason == CombatExitReason.defeat) {
      Navigator.of(context).pop();
    } else {
      setState(() {});
    }
  }

  Future<void> _openShopPreview() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ShopScreen(
          runState: widget.runState,
          soundManager: widget.soundManager,
          act: widget.runState.currentNode?.act ?? 3,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final run = widget.runState;
    final diff = run.diffConfig;

    return PortraitMobileShell(
      child: Scaffold(
        backgroundColor: GrimoireColors.ink,
        appBar: AppBar(
          title: Text(
            '${diff.roman}. ${diff.nameTr} İnişi',
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
          ),
          actions: [
            IconButton(
              onPressed: _openShopPreview,
              tooltip: 'Çantayı Düzenle',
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
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                color: GrimoireColors.leather,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '❤ ${run.hp}/${run.maxHp}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 12.5,
                        color: Color(0xFFFF9EA6),
                      ),
                    ),
                    Text(
                      '● ${run.gold}g',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 12.5,
                        color: GrimoireColors.brassHi,
                      ),
                    ),
                    Text(
                      '🧪 ${run.totalRemainingCharges} Şarj',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 12.5,
                        color: GrimoireColors.water,
                      ),
                    ),
                    Text(
                      'Skor ${run.score}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        color: GrimoireColors.parchment,
                      ),
                    ),
                  ],
                ),
              ),

              if (run.relicIds.isNotEmpty)
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  color: GrimoireColors.slate,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final id in run.relicIds)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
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
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: GrimoireColors.brassHi,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

              // 3-Act / 12-Node Descent List
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
                  itemCount: run.nodes.length,
                  itemBuilder: (_, idx) {
                    final node = run.nodes[idx];
                    final isCurrent = idx == run.currentNodeIndex;
                    final showActHeader =
                        idx == 0 || run.nodes[idx - 1].act != node.act;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (showActHeader)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
                            child: Text(
                              switch (node.act) {
                                1 => 'BÖLÜM I — KÜL MAHZENİ',
                                2 => 'BÖLÜM II — ZEHİRLİ SARNIÇ',
                                _ => 'BÖLÜM III — YASAK TUTULMA KULESİ',
                              },
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w900,
                                color: GrimoireColors.brass,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ),
                        _NodeCard(
                          node: node,
                          isCurrent: isCurrent,
                          onEnter: isCurrent ? _enterCurrentNode : null,
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NodeCard extends StatelessWidget {
  const _NodeCard({
    required this.node,
    required this.isCurrent,
    this.onEnter,
  });

  final RunNode node;
  final bool isCurrent;
  final VoidCallback? onEnter;

  @override
  Widget build(BuildContext context) {
    final color = switch (node.kind) {
      RunNodeKind.combat => GrimoireColors.ember,
      RunNodeKind.altar => GrimoireColors.voidAsh,
      RunNodeKind.elite => GrimoireColors.volt,
      RunNodeKind.boss => GrimoireColors.danger,
    };
    final icon = switch (node.kind) {
      RunNodeKind.combat => Icons.sports_martial_arts_rounded,
      RunNodeKind.altar => Icons.local_fire_department_rounded,
      RunNodeKind.elite => Icons.shield_rounded,
      RunNodeKind.boss => Icons.whatshot_rounded,
    };

    return Opacity(
      opacity: node.completed ? 0.5 : (isCurrent ? 1.0 : 0.72),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isCurrent ? GrimoireColors.leather : GrimoireColors.slate,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isCurrent ? GrimoireColors.brassHi : color.withValues(alpha: 0.45),
            width: isCurrent ? 2.2 : 1.3,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: node.completed
                    ? GrimoireColors.heal.withValues(alpha: 0.25)
                    : color.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: node.completed ? GrimoireColors.heal : color,
                ),
              ),
              child: Icon(
                node.completed ? Icons.check_rounded : icon,
                color: node.completed ? GrimoireColors.heal : color,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    node.titleTr,
                    style: const TextStyle(
                      fontSize: 13.8,
                      fontWeight: FontWeight.w900,
                      color: GrimoireColors.parchment,
                    ),
                  ),
                  Text(
                    node.kind.labelTr,
                    style: TextStyle(
                      fontSize: 10.8,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                  if (node.enemyId != null) ...[
                    const SizedBox(height: 1.5),
                    Builder(
                      builder: (_) {
                        final spec = EnemyCatalog.byId(node.enemyId!);
                        final weak = spec.weaknesses
                            .map((e) => e.iconGlyph)
                            .join();
                        final imm = spec.immunities
                            .map((e) => e.iconGlyph)
                            .join();
                        return Text(
                          'Zaaf $weak${imm.isNotEmpty ? ' • Bağışık $imm' : ''} • ${spec.traitNameTr}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: GrimoireColors.parchmentMuted,
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
            if (isCurrent)
              ElevatedButton(
                key: const Key('btn_enter_node'),
                onPressed: onEnter,
                style: ElevatedButton.styleFrom(
                  backgroundColor: color,
                  foregroundColor: GrimoireColors.ink,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text(
                  'GİR',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
