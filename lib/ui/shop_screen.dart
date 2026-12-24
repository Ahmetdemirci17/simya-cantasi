import 'package:material_ui/material_ui.dart';

import '../audio/sound_manager.dart';
import '../engine/shop_engine.dart';
import '../models/alchemy_models.dart';
import '../models/enemy_models.dart';
import '../models/run_models.dart';
import '../storage/progress_repository.dart';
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
    this.repository,
  });

  final RunState runState;
  final SoundManager soundManager;
  final int act;
  final ProgressRepository? repository;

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
      run: widget.runState,
      upcomingEnemy: _upcomingEnemy,
    );
  }

  void _autoSave() {
    widget.repository?.saveActiveRun(widget.runState).ignore();
  }

  void _buy(int idx) {
    final spec = _offers[idx].spec;
    final ok = ShopEngine.buyOffer(widget.runState, _offers, idx);
    if (ok) {
      widget.soundManager.play(DarkSfx.brewChain);
      widget.soundManager.hapticMedium();
      _autoSave();
      final ch = ShopEngine.newBottleCharges(widget.runState, spec);
      setState(
        () => _statusMsg =
            '${spec.shortName} ($ch/$ch) eklendi! Aynı türle üst üste koyup Damıtarak tam doldurabilirsin.',
      );
    } else {
      widget.soundManager.hapticLight();
      setState(
        () => _statusMsg = 'Yeterli altın yok veya boş/lanetsiz karo kalmadı.',
      );
    }
  }

  void _toggleLock(int idx) {
    if (ShopEngine.toggleLock(_offers, idx)) {
      widget.soundManager.play(DarkSfx.select);
      widget.soundManager.hapticSelect();
      final offer = _offers[idx];
      setState(() {
        _statusMsg = offer.locked
            ? '🔒 ${offer.spec.shortName} kilitlendi — Reroll yapsan bile tezgahta kalır!'
            : '🔓 ${offer.spec.shortName} kilidi açıldı.';
      });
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
    widget.runState.stats.goldSpent += cost;
    widget.runState.stats.rerollsUsed += 1;
    _rerollsInThisShop++;
    final lockedCount =
        _offers.where((o) => o.locked && !o.purchased).length;
    widget.soundManager.play(DarkSfx.select);
    widget.soundManager.hapticLight();
    setState(() {
      _offers = ShopEngine.rerollOffers(
        currentOffers: _offers,
        act: widget.act,
        run: widget.runState,
        upcomingEnemy: _upcomingEnemy,
      );
      final lockNote =
          lockedCount > 0 ? ' ($lockedCount kilitli şişe korundu!)' : '';
      _statusMsg = cost == 0
          ? 'Tüccar Mührü: Tezgâh ÜCRETSİZ yenilendi!$lockNote'
          : 'Tezgâh yenilendi! (-${cost}g)$lockNote';
    });
    _autoSave();
  }

  void _rest() {
    if (ShopEngine.restHeal(widget.runState)) {
      widget.soundManager.play(DarkSfx.frost);
      widget.soundManager.hapticLight();
      _autoSave();
      setState(() => _statusMsg = 'Fener ateşinde dinlendin (+%35 Can).');
    } else {
      setState(() => _statusMsg = 'Can zaten dolu veya altın yetersiz.');
    }
  }

  void _purify() {
    if (ShopEngine.purifyCursedTile(widget.runState)) {
      widget.soundManager.play(DarkSfx.magnum);
      widget.soundManager.hapticMedium();
      _autoSave();
      setState(() => _statusMsg = '1 Lanetli Karo arındırıldı!');
    } else {
      setState(() => _statusMsg = 'Lanetli karo yok veya altın yetersiz.');
    }
  }

  void _handleSlotTap(SatchelCoord coord) {
    if (_selectedCoord == null) {
      if (widget.runState.itemAt(coord) != null) {
        widget.soundManager.play(DarkSfx.select);
        widget.soundManager.hapticSelect();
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
        widget.soundManager.hapticHeavy();
        final upgraded = widget.runState.itemAt(to);
        _statusMsg =
            'DAMITILDI! ${upgraded?.spec.name ?? ''} → ${upgraded?.tierRoman ?? ''} (${upgraded?.charges}/${upgraded?.maxCharges} tam şarj!)';
      } else if (res == MoveMergeResult.moved || res == MoveMergeResult.swapped) {
        widget.soundManager.play(DarkSfx.select);
        widget.soundManager.hapticSelect();
        _statusMsg =
            'Dizilim güncellendi (aynı element/katalizör yan yana bonus verir).';
      }
    });
    if (res != MoveMergeResult.blocked) {
      _autoSave();
    }
  }

  void _sellSelected() {
    if (_selectedCoord == null) return;
    final val = ShopEngine.sellItem(widget.runState, _selectedCoord!);
    setState(() {
      _selectedCoord = null;
      if (val > 0) {
        widget.soundManager.play(DarkSfx.select);
        widget.soundManager.hapticLight();
        _statusMsg = '+$val Altına satıldı.';
      } else {
        _statusMsg = 'Çantada en az 1 şişe kalmalı.';
      }
    });
    if (val > 0) _autoSave();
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
                if (run.dailyMutator == DailyMutator.generousLantern)
                  Container(
                    margin: const EdgeInsets.only(bottom: 7),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF282012),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: GrimoireColors.brass),
                    ),
                    child: const Text(
                      '✦ Cömert Fener Mutasyonu: %20 Mağaza İndirimi & 5g Reroll!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 10.2,
                        fontWeight: FontWeight.w800,
                        color: GrimoireColors.brassHi,
                      ),
                    ),
                  ),

                // Upcoming Enemy Scout Banner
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
                        fontSize: 10.8,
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
                          icon: const Icon(
                            Icons.cleaning_services_rounded,
                            size: 14,
                          ),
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

                const SizedBox(height: 5),
                const Text(
                  'İpucu: Beğendiğin şişeyi 🔒 kilitle, diğerlerini Reroll ile değiştir!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 9.8,
                    fontWeight: FontWeight.w700,
                    color: GrimoireColors.parchmentMuted,
                  ),
                ),
                const SizedBox(height: 6),

                // Shop Offers 2x3 (6 Fresh Bottles + Lock Toggle + Rare Hybrid Badges!)
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 7,
                  mainAxisSpacing: 7,
                  childAspectRatio: 1.86,
                  children: [
                    for (var i = 0; i < _offers.length; i++)
                      _OfferTile(
                        index: i,
                        offer: _offers[i],
                        charges:
                            ShopEngine.newBottleCharges(run, _offers[i].spec),
                        isCounterForUpcoming: upcoming != null &&
                            upcoming.weaknesses
                                .contains(_offers[i].spec.element),
                        canAfford: run.gold >= _offers[i].price,
                        onBuy: () => _buy(i),
                        onToggleLock: () => _toggleLock(i),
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
                  onPressed: () {
                    _autoSave();
                    Navigator.of(context).pop(true);
                  },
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
    required this.index,
    required this.offer,
    required this.charges,
    required this.isCounterForUpcoming,
    required this.canAfford,
    required this.onBuy,
    required this.onToggleLock,
  });

  final int index;
  final ShopOffer offer;
  final int charges;
  final bool isCounterForUpcoming;
  final bool canAfford;
  final VoidCallback onBuy;
  final VoidCallback onToggleLock;

  @override
  Widget build(BuildContext context) {
    final spec = offer.spec;
    final enabled = !offer.purchased && canAfford;
    final isRare = spec.isRareHybrid;

    final borderColor = offer.locked && !offer.purchased
        ? GrimoireColors.brassHi
        : (isRare && !offer.purchased
            ? const Color(0xFFD98BFF)
            : (enabled
                ? (isCounterForUpcoming
                    ? const Color(0xFF9EE04E)
                    : spec.element.color)
                : GrimoireColors.slateLight));

    return Opacity(
      opacity: offer.purchased ? 0.35 : 1.0,
      child: Stack(
        children: [
          Positioned.fill(
            child: InkWell(
              key: Key('shop_offer_$index'),
              onTap: enabled ? onBuy : null,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.fromLTRB(6, 6, 6, 5),
                decoration: BoxDecoration(
                  color: offer.locked && !offer.purchased
                      ? const Color(0xFF282014)
                      : (isRare
                          ? const Color(0xFF21162B)
                          : GrimoireColors.slate),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: borderColor,
                    width: offer.locked || isRare ? 1.9 : (isCounterForUpcoming ? 1.7 : 1.3),
                  ),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 38,
                      height: 38,
                      child: SpriteSheetFrame(
                        flameImageName: spec.flameImageName,
                        fallbackColor: spec.element.color,
                        animate: !offer.purchased,
                      ),
                    ),
                    const SizedBox(width: 5.5),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(right: 22),
                            child: Text(
                              '${spec.element.iconGlyph} ${spec.shortName}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.8,
                                fontWeight: FontWeight.w900,
                                color: isRare
                                    ? const Color(0xFFF3CAFF)
                                    : GrimoireColors.parchment,
                              ),
                            ),
                          ),
                          if (isRare || (isCounterForUpcoming && !offer.purchased))
                            Padding(
                              padding: const EdgeInsets.only(top: 1, bottom: 1),
                              child: Wrap(
                                spacing: 3,
                                children: [
                                  if (isRare)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 3.5,
                                        vertical: 0.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF4B2163),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: const Text(
                                        'NADİR • ALAN',
                                        style: TextStyle(
                                          fontSize: 7.0,
                                          fontWeight: FontWeight.w900,
                                          color: Color(0xFFF0C6FF),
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
                                          fontSize: 7.0,
                                          fontWeight: FontWeight.w900,
                                          color: Color(0xFFC3F073),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          Text(
                            spec.summaryTr,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 8.5,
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
                              fontSize: 9.5,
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
          ),

          // Lock toggle button (top-right)
          if (!offer.purchased)
            Positioned(
              top: 3,
              right: 3,
              child: InkWell(
                key: Key('btn_lock_$index'),
                onTap: onToggleLock,
                borderRadius: BorderRadius.circular(7),
                child: Container(
                  padding: const EdgeInsets.all(3.5),
                  decoration: BoxDecoration(
                    color: offer.locked
                        ? GrimoireColors.brassHi
                        : GrimoireColors.ink.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(
                      color: offer.locked
                          ? GrimoireColors.brassHi
                          : GrimoireColors.brassDark,
                      width: 1,
                    ),
                  ),
                  child: Icon(
                    offer.locked
                        ? Icons.lock_rounded
                        : Icons.lock_open_rounded,
                    size: 13,
                    color: offer.locked
                        ? GrimoireColors.ink
                        : GrimoireColors.parchmentMuted,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
