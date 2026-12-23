import 'package:material_ui/material_ui.dart';

import '../audio/sound_manager.dart';
import '../engine/shop_engine.dart';
import '../models/alchemy_models.dart';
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
  SatchelCoord? _selectedCoord;
  String? _statusMsg;

  @override
  void initState() {
    super.initState();
    _offers = ShopEngine.generateOffers(act: widget.act);
  }

  void _buy(int idx) {
    final ok = ShopEngine.buyOffer(widget.runState, _offers, idx);
    if (ok) {
      widget.soundManager.play(DarkSfx.brewChain);
      setState(() => _statusMsg = 'Çantaya eklendi! Aynı türle üst üste koyarak Damıt.');
    } else {
      setState(() => _statusMsg = 'Yeterli altın yok veya boş/lanetsiz karo kalmadı.');
    }
  }

  void _reroll() {
    final cost = ShopEngine.rerollCost(widget.runState);
    if (widget.runState.gold < cost) {
      setState(() => _statusMsg = 'Yenilemek için $cost altın gerekli.');
      return;
    }
    widget.runState.gold -= cost;
    widget.runState.rerollCount++;
    widget.soundManager.play(DarkSfx.select);
    setState(() {
      _offers = ShopEngine.generateOffers(act: widget.act);
      _statusMsg = 'Tezgâh yenilendi!';
    });
  }

  void _rest() {
    if (ShopEngine.restHeal(widget.runState)) {
      widget.soundManager.play(DarkSfx.frost);
      setState(() => _statusMsg = 'Fener ateşinde dinlendin (+%30 Can).');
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
            'DAMITILDI! ${upgraded?.spec.name ?? ''} → Seviye ${upgraded?.tierRoman ?? ''}';
      } else if (res == MoveMergeResult.moved || res == MoveMergeResult.swapped) {
        widget.soundManager.play(DarkSfx.select);
        _statusMsg = 'Dizilim güncellendi.';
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
    final rCost = ShopEngine.rerollCost(run);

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
                  '❤ ${run.hp}/${run.maxHp}  •  ● ${run.gold}g',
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
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_statusMsg != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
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
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: GrimoireColors.brassHi,
                      ),
                    ),
                  ),

                // Shop Offers 2x2
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 1.9,
                  children: [
                    for (var i = 0; i < _offers.length; i++)
                      _OfferTile(
                        offer: _offers[i],
                        canAfford: run.gold >= _offers[i].price,
                        onBuy: () => _buy(i),
                      ),
                  ],
                ),

                const SizedBox(height: 8),

                // Utility Strip: Reroll / Rest / Purify Curse
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _reroll,
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: Text('Yenile (${rCost}g)'),
                      style: _utilBtnStyle(),
                    ),
                    OutlinedButton.icon(
                      onPressed: _rest,
                      icon: const Icon(Icons.favorite_rounded, size: 16),
                      label: const Text('Dinlen (20g)'),
                      style: _utilBtnStyle(),
                    ),
                    if (run.cursedTiles.isNotEmpty)
                      OutlinedButton.icon(
                        onPressed: _purify,
                        icon: const Icon(Icons.cleaning_services_rounded, size: 16),
                        label: const Text('Arındır (45g)'),
                        style: _utilBtnStyle(color: GrimoireColors.danger),
                      ),
                  ],
                ),

                const SizedBox(height: 10),

                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'ÇANTA (SÜRÜKLE / BİRLEŞTİR I→II→III)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                          color: GrimoireColors.parchmentMuted,
                          letterSpacing: 0.4,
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
                  constraints: const BoxConstraints(maxHeight: 330),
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        visualDensity: VisualDensity.compact,
        textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
      );
}

class _OfferTile extends StatelessWidget {
  const _OfferTile({
    required this.offer,
    required this.canAfford,
    required this.onBuy,
  });

  final ShopOffer offer;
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
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: GrimoireColors.slate,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: enabled
                  ? spec.element.color
                  : GrimoireColors.slateLight,
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 44,
                height: 44,
                child: SpriteSheetFrame(
                  flameImageName: spec.flameImageName,
                  fallbackColor: spec.element.color,
                  animate: !offer.purchased,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      spec.shortName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: GrimoireColors.parchment,
                      ),
                    ),
                    Text(
                      spec.summaryTr,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 9.5,
                        color: GrimoireColors.parchmentMuted,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      offer.purchased ? 'ALINDI' : '${offer.price} Altın',
                      style: TextStyle(
                        fontSize: 10.5,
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
