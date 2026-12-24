import 'package:material_ui/material_ui.dart';

import '../audio/sound_manager.dart';
import '../engine/shop_engine.dart';
import '../models/alchemy_models.dart';
import '../models/enemy_models.dart';
import '../models/run_models.dart';
import '../theme/grimoire_theme.dart';
import 'main_menu_screen.dart';
import 'satchel_grid_widget.dart';
import 'sprite_frame_widget.dart';

class ShopScreen extends StatefulWidget {
  const ShopScreen({
    super.key,
    required this.runState,
    required this.soundManager,
    required this.act,
  });

  final RunState runState;
  final SoundManager soundManager;
  final int act;

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  late List<ShopOffer> _offers;
  int _rerollsInThisShop = 0;
  SatchelCoord? _selectedCoord;
  String? _statusMsg;

  EnemySpec? get _upcomingEnemy => widget.runState.upcomingEnemySpec;

  @override
  void initState() {
    super.initState();
    _offers = ShopEngine.generateOffers(
      act: widget.act,
      upcomingEnemy: _upcomingEnemy,
    );
  }

  void _buy(int idx) {
    final ok = ShopEngine.buyOffer(widget.runState, _offers, idx);
    if (ok) {
      widget.soundManager.play(DarkSfx.brewChain);
      final ch = ShopEngine.newBottleCharges(widget.runState);
      setState(
        () => _statusMsg =
            'Taze şişe ($ch/$ch) eklendi! Aynı türle üst üste koyup Damıtarak tam doldurabilirsin.',
      );
    } else {
      setState(
        () => _statusMsg = 'Yeterli altın yok veya boş/lanetsiz karo kalmadı.',
      );
    }
  }

  void _reroll() {
    final cost = ShopEngine.rerollCost(
      widget.runState,
      rerollsUsedInShop: _rerollsInThisShop,
    );
    if (widget.runState.gold < cost) {
      setState(() => _statusMsg = 'Tezgâhı yenilemek için $cost altın gerekli.');
      return;
    }
    widget.runState.gold -= cost;
    _rerollsInThisShop++;
    widget.soundManager.play(DarkSfx.select);
    setState(() {
      _offers = ShopEngine.generateOffers(
        act: widget.act,
        upcomingEnemy: _upcomingEnemy,
      );
      _statusMsg = cost == 0
          ? 'Tüccar Mührü: Tezgâh ÜCRETSİZ yenilendi!'
          : 'Tezgâh yenilendi! (-${cost}g)';
    });
  }

  void _rest() {
    if (ShopEngine.restHeal(widget.runState)) {
      widget.soundManager.play(DarkSfx.frost);
      setState(() => _statusMsg = 'Fener ateşinde dinlendin (+%35 Can).');
    } else {
      setState(() => _statusMsg = 'Can zaten dolu veya altın yetersiz.');
    }
  }

  void _purify() {
    if (ShopEngine.purifyCursedTile(widget.runState)) {
      widget.soundManager.play(DarkSfx.magnum);
      setState(() => _statusMsg = '1 Lanetli Karo arındırıldı!');
    } else {
      setState(() => _statusMsg = 'Lanetli karo yok veya altın yetersiz.');
    }
  }

  void _handleSlotTap(SatchelCoord coord) {
    if (_selectedCoord == null) {
      if (widget.runState.itemAt(coord) != null) {
        widget.soundManager.play(DarkSfx.select);
        setState(() => _selectedCoord = coord);
      }
      return;
    }
    if (_selectedCoord == coord) {
      setState(() => _selectedCoord = null);
      return;
    }
    _moveOrMerge(_selectedCoord!, coord);
  }

  void _moveOrMerge(SatchelCoord from, SatchelCoord to) {
    final res = ShopEngine.moveOrMerge(widget.runState, from, to);
    setState(() {
      _selectedCoord = null;
      if (res == MoveMergeResult.merged) {
        widget.soundManager.play(DarkSfx.merge);
        final upgraded = widget.runState.itemAt(to);
        _statusMsg =
            'DAMITILDI! ${upgraded?.spec.name ?? ''} → ${upgraded?.tierRoman ?? ''} (${upgraded?.charges}/${upgraded?.maxCharges} tam şarj!)';
      } else if (res == MoveMergeResult.moved || res == MoveMergeResult.swapped) {
        widget.soundManager.play(DarkSfx.select);
        _statusMsg = 'Dizilim güncellendi (aynı element/katalizör yan yana bonus verir).';
      }
    });
  }

  void _sellSelected() {
    if (_selectedCoord == null) return;
    final val = ShopEngine.sellItem(widget.runState, _selectedCoord!);
    setState(() {
      _selectedCoord = null;
      if (val > 0) {
        widget.soundManager.play(DarkSfx.select);
        _statusMsg = '+$val Altına satıldı.';
      } else {
        _statusMsg = 'Çantada en az 1 şişe kalmalı.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final run = widget.runState;
    final selItem =
        _selectedCoord != null ? run.itemAt(_selectedCoord!) : null;
    final rCost = ShopEngine.rerollCost(
      run,
      rerollsUsedInShop: _rerollsInThisShop,
    );
    final upcoming = _upcomingEnemy;
    final bottleCharges = ShopEngine.newBottleCharges(run);

    return PortraitMobileShell(
      child: Scaffold(
        backgroundColor: GrimoireColors.ink,
        appBar: AppBar(
          title: const Text(
            'Fener Tüccarı',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: Text(
                  '❤ ${run.hp}/${run.maxHp} • ● ${run.gold}g',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                    color: GrimoireColors.brassHi,
                  ),
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Upcoming Enemy Scout Banner so Reroll & Shopping are truly tactical!
                if (upcoming != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: GrimoireColors.slate,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: upcoming.isBoss
                            ? GrimoireColors.danger
                            : GrimoireColors.brassDark,
                        width: 1.4,
                      ),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 38,
                          height: 38,
                          child: SpriteSheetFrame(
                            flameImageName: upcoming.flameImageName,
                            fallbackColor: upcoming.accentColor,
                            animate: false,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Sıradaki: ${upcoming.nameTr} (${upcoming.traitNameTr})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.2,
                                  fontWeight: FontWeight.w900,
                                  color: GrimoireColors.brassHi,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Zaaf: ${upcoming.weaknesses.map((e) => '${e.iconGlyph}${e.shortLabelTr}').join(' ')}'
                                '${upcoming.immunities.isNotEmpty ? ' • Bağışık: ${upcoming.immunities.map((e) => '${e.iconGlyph}${e.shortLabelTr}').join(' ')}' : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 10.2,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFC3F073),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                if (_statusMsg != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5.5,
                    ),
                    decoration: BoxDecoration(
                      color: GrimoireColors.leather,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: GrimoireColors.brassDark),
                    ),
                    child: Text(
                      _statusMsg!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: GrimoireColors.brassHi,
                      ),
                    ),
                  ),

                // Prominent Utility & REROLL Strip
                Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: ElevatedButton.icon(
                        key: const Key('btn_shop_reroll'),
                        onPressed: run.gold >= rCost ? _reroll : null,
                        icon: const Icon(Icons.casino_rounded, size: 16),
                        label: Text(
                          rCost == 0 ? 'Reroll (ÜCRETSİZ)' : 'Reroll (${rCost}g)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF4F3719),
                          foregroundColor: GrimoireColors.brassHi,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 8,
                          ),
                          textStyle: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 4,
                      child: OutlinedButton.icon(
                        key: const Key('btn_shop_rest'),
                        onPressed: _rest,
                        icon: const Icon(Icons.favorite_rounded, size: 15),
                        label: const Text(
                          'Dinlen (18g)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: _utilBtnStyle(),
                      ),
                    ),
                    if (run.cursedTiles.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Expanded(
                        flex: 4,
                        child: OutlinedButton.icon(
                          key: const Key('btn_shop_purify'),
                          onPressed: _purify,
                          icon: const Icon(Icons.cleaning_services_rounded, size: 14),
                          label: const Text(
                            'Arındır (40g)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          style: _utilBtnStyle(color: GrimoireColors.danger),
                        ),
                      ),
                    ],
                  ],
                ),

                const SizedBox(height: 8),

                // Shop Offers 2x3 (6 Fresh Bottles!)
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 7,
                  mainAxisSpacing: 7,
                  childAspectRatio: 2.05,
                  children: [
                    for (var i = 0; i < _offers.length; i++)
                      _OfferTile(
                        offer: _offers[i],
                        charges: bottleCharges,
                        isCounterForUpcoming: upcoming != null &&
                            upcoming.weaknesses
                                .contains(_offers[i].spec.element),
                        canAfford: run.gold >= _offers[i].price,
                        onBuy: () => _buy(i),
                      ),
                  ],
                ),

                const SizedBox(height: 10),

                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'ÇANTA • ${run.totalRemainingCharges} ŞARJ (SÜRÜKLE / DAMIT I→III)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.2,
                          fontWeight: FontWeight.w900,
                          color: GrimoireColors.parchmentMuted,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                    if (selItem != null)
                      TextButton.icon(
                        onPressed: _sellSelected,
                        icon: const Icon(Icons.sell_rounded, size: 14),
                        label: Text('Sat (+${selItem.sellValue}g)'),
                        style: TextButton.styleFrom(
                          foregroundColor: GrimoireColors.volt,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),

                // Arrange / Merge 4x4 Satchel
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: Center(
                    child: SatchelGridWidget(
                      items: run.satchelItems,
                      cursedTiles: run.cursedTiles,
                      mode: SatchelMode.arrange,
                      selectedCoord: _selectedCoord,
                      onSlotTap: _handleSlotTap,
                      onMoveOrMerge: _moveOrMerge,
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                ElevatedButton.icon(
                  key: const Key('btn_shop_continue'),
                  onPressed: () => Navigator.of(context).pop(true),
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: const Text('Karanlık İnişe Devam Et'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF7D2D16),
                    foregroundColor: GrimoireColors.brassHi,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  ButtonStyle _utilBtnStyle({Color color = GrimoireColors.brass}) =>
      OutlinedButton.styleFrom(
        foregroundColor: GrimoireColors.parchment,
        side: BorderSide(color: color, width: 1.3),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        visualDensity: VisualDensity.compact,
        textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
      );
}

class _OfferTile extends StatelessWidget {
  const _OfferTile({
    required this.offer,
    required this.charges,
    required this.isCounterForUpcoming,
    required this.canAfford,
    required this.onBuy,
  });

  final ShopOffer offer;
  final int charges;
  final bool isCounterForUpcoming;
  final bool canAfford;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    final spec = offer.spec;
    final enabled = !offer.purchased && canAfford;

    return Opacity(
      opacity: offer.purchased ? 0.35 : 1.0,
      child: InkWell(
        onTap: enabled ? onBuy : null,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(6.5),
          decoration: BoxDecoration(
            color: GrimoireColors.slate,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: enabled
                  ? (isCounterForUpcoming
                      ? const Color(0xFF9EE04E)
                      : spec.element.color)
                  : GrimoireColors.slateLight,
              width: isCounterForUpcoming ? 1.8 : 1.3,
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 40,
                height: 40,
                child: SpriteSheetFrame(
                  flameImageName: spec.flameImageName,
                  fallbackColor: spec.element.color,
                  animate: !offer.purchased,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${spec.element.iconGlyph} ${spec.shortName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.2,
                              fontWeight: FontWeight.w900,
                              color: GrimoireColors.parchment,
                            ),
                          ),
                        ),
                        if (isCounterForUpcoming && !offer.purchased)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 3.5,
                              vertical: 0.5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF233B1B),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'ZAAF',
                              style: TextStyle(
                                fontSize: 7.5,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFFC3F073),
                              ),
                            ),
                          ),
                      ],
                    ),
                    Text(
                      spec.summaryTr,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 8.8,
                        color: GrimoireColors.parchmentMuted,
                        height: 1.12,
                      ),
                    ),
                    const SizedBox(height: 1.5),
                    Text(
                      offer.purchased
                          ? 'ALINDI'
                          : '${offer.price}g • $charges/$charges Şarj',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.8,
                        fontWeight: FontWeight.w900,
                        color: offer.purchased
                            ? GrimoireColors.parchmentMuted
                            : (canAfford
                                ? GrimoireColors.brassHi
                                : GrimoireColors.danger),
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
