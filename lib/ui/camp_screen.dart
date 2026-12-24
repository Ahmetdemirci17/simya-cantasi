import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../audio/sound_manager.dart';
import '../engine/shop_engine.dart';
import '../models/alchemy_models.dart';
import '../models/run_models.dart';
import '../storage/progress_repository.dart';
import '../theme/grimoire_theme.dart';
import 'main_menu_screen.dart';
import 'sprite_frame_widget.dart';

/// Handles both Lantern Camp (Fener Kampı) and Alchemy Treasure Chest (Simya Sandığı)
/// nodes on the v3.0 branching act map.
class CampScreen extends StatefulWidget {
  const CampScreen({
    super.key,
    required this.runState,
    required this.node,
    required this.soundManager,
    this.repository,
  });

  final RunState runState;
  final RunNode node;
  final SoundManager soundManager;
  final ProgressRepository? repository;

  @override
  State<CampScreen> createState() => _CampScreenState();
}

class _CampScreenState extends State<CampScreen> {
  String? _outcomeText;
  late final List<AlchemyItemSpec> _treasureFlasks;
  RelicSpec? _treasureRelic;

  bool get _isTreasure => widget.node.kind == RunNodeKind.treasure;

  @override
  void initState() {
    super.initState();
    final rng = Random(widget.runState.seed + widget.node.id * 17);
    final hybrids = List<AlchemyItemSpec>.of(ItemCatalog.rareHybrids)
      ..shuffle(rng);
    _treasureFlasks = hybrids.take(2).toList();

    final unownedRelics = RelicCatalog.all
        .where((r) => !widget.runState.hasRelic(r.id))
        .toList()
      ..shuffle(rng);
    if (unownedRelics.isNotEmpty) {
      _treasureRelic = unownedRelics.first;
    }
  }

  void _completeWithMessage(String msg, DarkSfx sfx) {
    widget.runState.completeNode(widget.node.id);
    widget.repository?.saveActiveRun(widget.runState).ignore();
    widget.soundManager.play(sfx);
    widget.soundManager.hapticMedium();
    setState(() => _outcomeText = msg);
  }

  void _campRest() {
    final healed = ShopEngine.campRestHeal(widget.runState);
    _completeWithMessage(
      healed > 0
          ? 'Fener ateşinde ısındın! +$healed Can iyileşildi.'
          : 'Canın zaten doluydu! Dinlenip yoluna devam ediyorsun.',
      DarkSfx.frost,
    );
  }

  void _campRefill() {
    final count = ShopEngine.refillAllChargesByOne(widget.runState);
    if (count > 0) {
      _completeWithMessage(
        'Simya bakımı tamamlandı! $count şişeye +1 Şarj eklendi.',
        DarkSfx.brewChain,
      );
    } else {
      widget.runState.gold += 25;
      _completeWithMessage(
        'Tüm şişelerin zaten doluydu! Çantadan +25 Altın topladın.',
        DarkSfx.select,
      );
    }
  }

  void _campUpgrade() {
    final ok = ShopEngine.upgradeRandomItem(
      widget.runState,
      random: Random(widget.runState.seed + widget.node.id),
    );
    if (ok) {
      _completeWithMessage(
        'Ücretsiz Damıtma! Rastgele 1 şişe seviye atladı (I→II / II→III) ve tam şarj doldu!',
        DarkSfx.merge,
      );
    } else {
      widget.runState.gold += 40;
      _completeWithMessage(
        'Tüm şişelerin zaten III. seviyedeydi! +40 Altın kazandın.',
        DarkSfx.merge,
      );
    }
  }

  void _pickTreasureFlask(AlchemyItemSpec spec) {
    final added = ShopEngine.addRewardItem(widget.runState, spec.id);
    final ch = ShopEngine.newBottleCharges(widget.runState, spec);
    if (added) {
      _completeWithMessage(
        'NADİR ALAN ŞİŞESİ! ${spec.name} ($ch/$ch Şarj) çantana eklendi!',
        DarkSfx.magnum,
      );
    } else {
      widget.runState.gold += 45;
      _completeWithMessage(
        'Çantada yer kalmadı — nadir şişe yerine +45 Altın aldın!',
        DarkSfx.select,
      );
    }
  }

  void _pickTreasureRelic() {
    widget.runState.gold += 35;
    if (_treasureRelic != null) {
      widget.runState.relicIds.add(_treasureRelic!.id);
      _completeWithMessage(
        'YADİGÂR BULUNDU! ${_treasureRelic!.nameTr} + 35 Altın!',
        DarkSfx.magnum,
      );
    } else {
      widget.runState.gold += 40;
      _completeWithMessage(
        'Tüm yadigârlar zaten sende! Sandıktan +75 Altın topladın!',
        DarkSfx.magnum,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final run = widget.runState;
    final accent =
        _isTreasure ? const Color(0xFFD98BFF) : GrimoireColors.heal;

    return PortraitMobileShell(
      child: Scaffold(
        backgroundColor: GrimoireColors.ink,
        appBar: AppBar(
          title: Text(
            _isTreasure ? 'Simya Sandığı' : 'Fener Kampı',
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: Text(
                  '❤ ${run.hp}/${run.maxHp} • ● ${run.gold}g',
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
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: GrimoireColors.leather,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: accent, width: 2),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        _isTreasure
                            ? Icons.inventory_2_rounded
                            : Icons.fireplace_rounded,
                        size: 46,
                        color: accent,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _isTreasure
                            ? 'Mühürlü Kara Simya Sandığı'
                            : 'Karanlıkta Sıcak Bir Fener Ateşi',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          color: GrimoireColors.brassHi,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _isTreasure
                            ? 'Kapağı kırdığında içinden nadir çoklu-hedef alan şişeleri ve kadim bir yadigâr parıldıyor. Birini seç!'
                            : 'Canavarların sesleri uzakta yankılanıyor. Sonraki çarpışma öncesi bir hazırlık seç (Ücretsiz):',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12.8,
                          color: GrimoireColors.parchment,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                if (_outcomeText == null) ...[
                  if (!_isTreasure) ...[
                    _CampOptionCard(
                      key: const Key('btn_camp_rest'),
                      icon: Icons.favorite_rounded,
                      color: GrimoireColors.heal,
                      title: 'Fener Başında Dinlen',
                      subtitle:
                          '+${(run.maxHp * 0.40).round()} Can (%40 Maks. Can) ücretsiz iyileş.',
                      onTap: _campRest,
                    ),
                    const SizedBox(height: 10),
                    _CampOptionCard(
                      key: const Key('btn_camp_refill'),
                      icon: Icons.science_rounded,
                      color: GrimoireColors.water,
                      title: 'Şişeleri Bakımdan Geçir',
                      subtitle:
                          'Çantandaki tüm şişelere +1 Şarj eklenir (Şu an: ${run.totalRemainingCharges} Şarj).',
                      onTap: _campRefill,
                    ),
                    const SizedBox(height: 10),
                    _CampOptionCard(
                      key: const Key('btn_camp_upgrade'),
                      icon: Icons.auto_awesome_rounded,
                      color: GrimoireColors.brassHi,
                      title: 'Ücretsiz Damıtma (I→II / II→III)',
                      subtitle:
                          'Rastgele 1 şişe seviye atlar, daha yüksek hasar vurur ve tam şarj dolar.',
                      onTap: _campUpgrade,
                    ),
                  ] else ...[
                    for (var i = 0; i < _treasureFlasks.length; i++) ...[
                      _TreasureFlaskCard(
                        key: Key('btn_treasure_flask_$i'),
                        spec: _treasureFlasks[i],
                        charges: ShopEngine.newBottleCharges(
                          run,
                          _treasureFlasks[i],
                        ),
                        onTap: () => _pickTreasureFlask(_treasureFlasks[i]),
                      ),
                      const SizedBox(height: 10),
                    ],
                    _CampOptionCard(
                      key: const Key('btn_treasure_relic'),
                      icon: Icons.auto_fix_high_rounded,
                      color: _treasureRelic?.color ?? GrimoireColors.brassHi,
                      title: _treasureRelic != null
                          ? 'Yadigâr: ${_treasureRelic!.nameTr} + 35g'
                          : 'Altın Hazine (+75g)',
                      subtitle: _treasureRelic != null
                          ? _treasureRelic!.effectTr
                          : 'Tüm yadigârlar zaten sende — keseyi altınla doldur!',
                      onTap: _pickTreasureRelic,
                    ),
                  ],
                ] else ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: GrimoireColors.slate,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: accent, width: 2),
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
                    key: const Key('btn_camp_return'),
                    onPressed: () => Navigator.of(context).pop(true),
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: const Text('Haritaya Dön'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF7D2D16),
                      foregroundColor: GrimoireColors.brassHi,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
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

class _CampOptionCard extends StatelessWidget {
  const _CampOptionCard({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: GrimoireColors.slate,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.78), width: 1.6),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: color, width: 1.4),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w900,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 2.5),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: GrimoireColors.parchmentMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TreasureFlaskCard extends StatelessWidget {
  const _TreasureFlaskCard({
    super.key,
    required this.spec,
    required this.charges,
    required this.onTap,
  });

  final AlchemyItemSpec spec;
  final int charges;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF21162B),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFD98BFF), width: 1.8),
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: GrimoireColors.ink,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFD98BFF), width: 1.2),
              ),
              child: SpriteSheetFrame(
                flameImageName: spec.flameImageName,
                fallbackColor: spec.element.color,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${spec.element.iconGlyph} ${spec.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFFF3CAFF),
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF4B2163),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: const Text(
                          'NADİR • ALAN',
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFFF0C6FF),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    spec.summaryTr,
                    style: const TextStyle(
                      fontSize: 11.8,
                      color: GrimoireColors.parchment,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$charges/$charges Şarj • Tüm düşmanları etkiler!',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: GrimoireColors.brassHi,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
