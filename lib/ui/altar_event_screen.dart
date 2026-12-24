import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../audio/sound_manager.dart';
import '../engine/shop_engine.dart';
import '../models/alchemy_models.dart';
import '../models/run_models.dart';
import '../storage/progress_repository.dart';
import '../theme/grimoire_theme.dart';
import 'main_menu_screen.dart';

class AltarEventScreen extends StatefulWidget {
  const AltarEventScreen({
    super.key,
    required this.runState,
    required this.eventSpec,
    required this.soundManager,
    this.mapNodeId,
    this.repository,
  });

  final RunState runState;
  final AltarEventSpec eventSpec;
  final SoundManager soundManager;
  final int? mapNodeId;
  final ProgressRepository? repository;

  @override
  State<AltarEventScreen> createState() => _AltarEventScreenState();
}

class _AltarEventScreenState extends State<AltarEventScreen> {
  String? _outcomeText;

  void _pickChoice(AltarChoice c) {
    final run = widget.runState;
    final rng = Random();
    final notes = <String>[];

    if (c.goldDelta < 0 && run.gold < c.goldDelta.abs()) {
      run.gold += 25;
      notes.add('Yeterli altın yoktu, +25 Altın buldun.');
    } else {
      if (c.maxHpDelta != 0) {
        run.maxHp = max(20, run.maxHp + c.maxHpDelta);
        run.hp = min(run.hp, run.maxHp);
        notes.add('${c.maxHpDelta > 0 ? '+' : ''}${c.maxHpDelta} Maks. Can');
      }
      if (c.hpDelta != 0) {
        run.hp = (run.hp + c.hpDelta).clamp(1, run.maxHp);
        notes.add('${c.hpDelta > 0 ? '+' : ''}${c.hpDelta} Can');
      }
      if (c.goldDelta != 0) {
        run.gold = max(0, run.gold + c.goldDelta);
        notes.add('${c.goldDelta > 0 ? '+' : ''}${c.goldDelta} Altın');
      }
      if (c.grantRandomRelic) {
        final pool = RelicCatalog.all
            .where((r) => !run.hasRelic(r.id))
            .toList()
          ..shuffle(rng);
        if (pool.isNotEmpty) {
          run.relicIds.add(pool.first.id);
          notes.add('Yadigâr: ${pool.first.nameTr}');
        } else {
          run.gold += 40;
          notes.add('+40 Altın (tüm yadigârlar sende)');
        }
      }
      if (c.upgradeRandomItem) {
        final ok = ShopEngine.upgradeRandomItem(run, random: rng);
        notes.add(ok ? 'Bir şişen damıtılıp tam doldu!' : '+30 Altın');
        if (!ok) run.gold += 30;
      }
      if (c.refillAllChargesByOne) {
        final count = ShopEngine.refillAllChargesByOne(run);
        notes.add(
          count > 0
              ? '$count şişe +1 Şarj tazelendi!'
              : 'Tüm şişeler zaten doluydu (+20 Altın).',
        );
        if (count == 0) run.gold += 20;
      }
      if (c.grantDoubleFlask) {
        final pool = List<AlchemyItemSpec>.of(ItemCatalog.standard)
          ..shuffle(rng);
        final names = <String>[];
        for (final spec in pool.take(2)) {
          if (ShopEngine.addRewardItem(run, spec.id)) {
            names.add(spec.shortName);
          } else {
            run.gold += 22;
          }
        }
        notes.add(
          names.isNotEmpty
              ? 'Alındı: ${names.join(' + ')}'
              : 'Çanta dolu, +44 Altın',
        );
      }
      if (c.grantRandomItem) {
        final pool = List<AlchemyItemSpec>.of(ItemCatalog.standard)
          ..shuffle(rng);
        final ok = ShopEngine.addRewardItem(run, pool.first.id);
        notes.add(ok ? 'Alındı: ${pool.first.name}' : 'Çanta dolu, +30 Altın');
        if (!ok) run.gold += 30;
      }
      if (c.purifyOneCurse) {
        if (run.cursedTiles.isNotEmpty) {
          run.cursedTiles.remove(run.cursedTiles.first);
          notes.add('1 Lanetli Karo arındırıldı!');
        } else {
          notes.add('Lanetli karo yoktu.');
        }
      }
    }

    if (widget.mapNodeId != null) {
      run.completeNode(widget.mapNodeId!);
    }
    widget.repository?.saveActiveRun(run).ignore();
    widget.soundManager.play(DarkSfx.merge);
    widget.soundManager.hapticMedium();
    setState(() => _outcomeText = notes.join(' • '));
  }

  @override
  Widget build(BuildContext context) {
    final run = widget.runState;
    return PortraitMobileShell(
      child: Scaffold(
        backgroundColor: GrimoireColors.ink,
        appBar: AppBar(
          title: const Text(
            'Karanlık Sunak',
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: Text(
                  '❤ ${run.hp}/${run.maxHp}  •  ● ${run.gold}g',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: GrimoireColors.brassHi,
                  ),
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: GrimoireColors.leather,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: GrimoireColors.brass, width: 2),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.local_fire_department_rounded,
                        size: 46,
                        color: GrimoireColors.ember,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        widget.eventSpec.titleTr,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: GrimoireColors.brassHi,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        widget.eventSpec.storyTr,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: GrimoireColors.parchment,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                if (_outcomeText == null)
                  for (final choice in widget.eventSpec.choices) ...[
                    InkWell(
                      onTap: () => _pickChoice(choice),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: GrimoireColors.slate,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: GrimoireColors.brassDark,
                            width: 1.6,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              choice.labelTr,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: GrimoireColors.brassHi,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              choice.descTr,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: GrimoireColors.parchmentMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ]
                else ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: GrimoireColors.slate,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: GrimoireColors.heal, width: 2),
                    ),
                    child: Text(
                      _outcomeText!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: GrimoireColors.parchment,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton.icon(
                    onPressed: () => Navigator.of(context).pop(true),
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: const Text('Haritaya Dön'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
