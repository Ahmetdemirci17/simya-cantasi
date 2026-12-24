import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../engine/reaction_resolver.dart';
import '../models/alchemy_models.dart';
import '../theme/grimoire_theme.dart';
import 'sprite_frame_widget.dart';

enum SatchelMode { combat, arrange }

/// Interactive 4x4 stitched dark-leather Alchemy Satchel displaying each bottle's
/// remaining finite charges (3/3 -> 2/3 -> 1/3), passive neighbor conduits,
/// element glyph, tier badge (I/II/III), Ash Seals, Cursed Tiles, and full
/// drag-and-drop arrange & merge support.
class SatchelGridWidget extends StatefulWidget {
  const SatchelGridWidget({
    super.key,
    required this.items,
    required this.cursedTiles,
    required this.mode,
    this.selectedCoord,
    this.swapSourceCoord,
    this.previewPlan,
    this.highlightedStepCoord,
    this.onSlotTap,
    this.onMoveOrMerge,
  });

  final List<SatchelItem> items;
  final Set<SatchelCoord> cursedTiles;
  final SatchelMode mode;
  final SatchelCoord? selectedCoord;
  final SatchelCoord? swapSourceCoord;
  final CastPlan? previewPlan;
  final SatchelCoord? highlightedStepCoord;
  final ValueChanged<SatchelCoord>? onSlotTap;
  final void Function(SatchelCoord from, SatchelCoord to)? onMoveOrMerge;

  @override
  State<SatchelGridWidget> createState() => _SatchelGridWidgetState();
}

class _SatchelGridWidgetState extends State<SatchelGridWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  SatchelItem? _itemAt(SatchelCoord c) {
    for (final i in widget.items) {
      if (i.col == c.col && i.row == c.row) return i;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final passiveLinks = ReactionResolver.findPassiveConduitLinks(
      items: widget.items,
      cursedTiles: widget.cursedTiles,
    );

    final selectedItem =
        widget.selectedCoord != null ? _itemAt(widget.selectedCoord!) : null;

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: GrimoireColors.leatherDark,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: GrimoireColors.brass, width: 2.4),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.7),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _SatchelStitchPainter(),
              ),
            ),
          ),
          AspectRatio(
            aspectRatio: 1.0,
            child: LayoutBuilder(
              builder: (context, constraints) {
                const gap = 6.0;
                final cellSize = (constraints.maxWidth - gap * 3) / 4.0;
                return Stack(
                  children: [
                    Positioned.fill(
                      child: IgnorePointer(
                        child: AnimatedBuilder(
                          animation: _pulseCtrl,
                          builder: (_, _) => CustomPaint(
                            painter: _PassiveLinksPainter(
                              cellSize: cellSize,
                              gap: gap,
                              links: passiveLinks,
                              selectedCoord: widget.selectedCoord,
                              pulse: _pulseCtrl.value,
                            ),
                          ),
                        ),
                      ),
                    ),
                    for (var r = 0; r < 4; r++)
                      for (var c = 0; c < 4; c++)
                        Positioned(
                          left: c * (cellSize + gap),
                          top: r * (cellSize + gap),
                          width: cellSize,
                          height: cellSize,
                          child: _buildCell(
                            coord: SatchelCoord(c, r),
                            item: _itemAt(SatchelCoord(c, r)),
                            selectedItem: selectedItem,
                          ),
                        ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCell({
    required SatchelCoord coord,
    required SatchelItem? item,
    required SatchelItem? selectedItem,
  }) {
    final isCursed = widget.cursedTiles.contains(coord);
    final isSelected = widget.selectedCoord == coord;
    final isSwapSrc = widget.swapSourceCoord == coord;
    final isStepHighlight = widget.highlightedStepCoord == coord;
    final isNegativePreview = isSelected &&
        (widget.previewPlan?.hasNegativeReaction ?? false);
    final canMergeHint = widget.mode == SatchelMode.arrange &&
        selectedItem != null &&
        item != null &&
        selectedItem.canMergeWith(item);

    final slotWidget = _SatchelSlotTile(
      key: Key('slot_${coord.col}_${coord.row}'),
      coord: coord,
      item: item,
      isCursed: isCursed,
      isSelected: isSelected || isSwapSrc,
      isNegativePreview: isNegativePreview,
      isStepHighlight: isStepHighlight,
      canMergeHint: canMergeHint,
      onTap: () => widget.onSlotTap?.call(coord),
    );

    if (widget.mode != SatchelMode.arrange || isCursed) {
      return slotWidget;
    }

    return DragTarget<SatchelCoord>(
      onWillAcceptWithDetails: (details) => details.data != coord,
      onAcceptWithDetails: (details) {
        widget.onMoveOrMerge?.call(details.data, coord);
      },
      builder: (context, candidates, rejected) {
        final hovered = candidates.isNotEmpty;
        final wrapped = Container(
          decoration: hovered
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: GrimoireColors.brassHi, width: 2.5),
                )
              : null,
          child: slotWidget,
        );
        if (item == null || item.ashSealed) {
          return wrapped;
        }
        return Draggable<SatchelCoord>(
          data: coord,
          dragAnchorStrategy: pointerDragAnchorStrategy,
          feedback: Material(
            color: Colors.transparent,
            child: Transform.translate(
              offset: const Offset(-28, -28),
              child: SizedBox(
                width: 56,
                height: 56,
                child: SpriteSheetFrame(
                  flameImageName: item.spec.flameImageName,
                  fallbackColor: item.spec.element.color,
                  animate: false,
                ),
              ),
            ),
          ),
          childWhenDragging: Opacity(opacity: 0.35, child: wrapped),
          child: wrapped,
        );
      },
    );
  }
}

class _SatchelSlotTile extends StatelessWidget {
  const _SatchelSlotTile({
    super.key,
    required this.coord,
    required this.item,
    required this.isCursed,
    required this.isSelected,
    required this.isNegativePreview,
    required this.isStepHighlight,
    required this.canMergeHint,
    required this.onTap,
  });

  final SatchelCoord coord;
  final SatchelItem? item;
  final bool isCursed;
  final bool isSelected;
  final bool isNegativePreview;
  final bool isStepHighlight;
  final bool canMergeHint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final elemColor = item?.spec.element.color ?? GrimoireColors.brassDark;
    final lastCharge = item != null && item!.charges == 1;
    final borderColor = canMergeHint
        ? GrimoireColors.volt
        : isNegativePreview
            ? GrimoireColors.danger
            : isStepHighlight
                ? GrimoireColors.brassHi
                : isSelected
                    ? GrimoireColors.brassHi
                    : isCursed
                        ? GrimoireColors.danger
                        : lastCharge
                            ? GrimoireColors.danger.withValues(alpha: 0.85)
                            : (item != null
                                ? elemColor.withValues(alpha: 0.78)
                                : const Color(0xFF3E2D26));

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          color: isCursed
              ? const Color(0xFF281116)
              : (item != null
                  ? const Color(0xFF1A1617)
                  : const Color(0xFF211714)),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: borderColor,
            width: (isSelected || isStepHighlight || canMergeHint) ? 2.6 : 1.5,
          ),
          boxShadow: (isSelected || isStepHighlight || canMergeHint)
              ? [
                  BoxShadow(
                    color: borderColor.withValues(alpha: 0.55),
                    blurRadius: 8,
                  ),
                ]
              : null,
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            if (isCursed)
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.crisis_alert_rounded,
                      color: GrimoireColors.danger.withValues(alpha: 0.9),
                      size: 22,
                    ),
                    const Text(
                      'LANET',
                      style: TextStyle(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w900,
                        color: GrimoireColors.danger,
                      ),
                    ),
                  ],
                ),
              ),

            if (!isCursed && item == null)
              Center(
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF33231D),
                    border: Border.all(
                      color: const Color(0xFF4A342B),
                      width: 1,
                    ),
                  ),
                ),
              ),

            if (item != null) ...[
              // Bottle 4-frame sprite
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(6, 5, 6, 13),
                  child: SpriteSheetFrame(
                    flameImageName: item!.spec.flameImageName,
                    fallbackColor: item!.spec.element.color,
                    dimmed: item!.ashSealed,
                    animate: !item!.ashSealed,
                  ),
                ),
              ),

              // Element glyph top-left
              Positioned(
                top: 2,
                left: 3,
                child: Text(
                  item!.spec.element.iconGlyph,
                  style: const TextStyle(fontSize: 10.5, height: 1.0),
                ),
              ),

              // Tier Roman badge (I/II/III) top-right
              Positioned(
                top: 2,
                right: 3,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 3.5, vertical: 0.5),
                  decoration: BoxDecoration(
                    color: item!.tier >= 3
                        ? const Color(0xFF8C2029)
                        : (item!.tier == 2
                            ? const Color(0xFF7D5A1B)
                            : const Color(0xCC0D0C0F)),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: item!.tier >= 2
                          ? GrimoireColors.brassHi
                          : GrimoireColors.brassDark,
                      width: 0.8,
                    ),
                  ),
                  child: Text(
                    item!.tierRoman,
                    style: const TextStyle(
                      fontSize: 8,
                      fontWeight: FontWeight.w900,
                      color: GrimoireColors.parchment,
                    ),
                  ),
                ),
              ),

              // Merge hint pill (Shop / Arrange mode)
              if (canMergeHint)
                Positioned(
                  bottom: 2,
                  left: 2,
                  right: 2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 1),
                    decoration: BoxDecoration(
                      color: GrimoireColors.volt,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      'DAMIT',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 7.5,
                        fontWeight: FontWeight.w900,
                        color: GrimoireColors.ink,
                      ),
                    ),
                  ),
                ),

              // Finite Charge Pips (3/3 -> 2/3 -> 1/3!) bottom strip
              if (!canMergeHint)
                Positioned(
                  bottom: 2.5,
                  left: 3,
                  right: 3,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: const Color(0xD80D0C0F),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color: lastCharge
                            ? GrimoireColors.danger
                            : GrimoireColors.brassDark.withValues(alpha: 0.7),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < item!.maxCharges; i++)
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 1.2),
                            width: item!.maxCharges > 3 ? 5.2 : 6.2,
                            height: item!.maxCharges > 3 ? 5.2 : 6.2,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: i < item!.charges
                                  ? (lastCharge
                                      ? GrimoireColors.danger
                                      : elemColor)
                                  : const Color(0xFF2C272D),
                              border: Border.all(
                                color: i < item!.charges
                                    ? GrimoireColors.parchment.withValues(alpha: 0.7)
                                    : const Color(0xFF47414B),
                                width: 0.6,
                              ),
                            ),
                          ),
                        const SizedBox(width: 2.5),
                        Text(
                          '${item!.charges}/${item!.maxCharges}',
                          style: TextStyle(
                            fontSize: 7.5,
                            fontWeight: FontWeight.w900,
                            color: lastCharge
                                ? const Color(0xFFFF7A88)
                                : GrimoireColors.parchment,
                            height: 1.0,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Ash Seal iron lock overlay (Difficulty III & IV)
              if (item!.ashSealed)
                Container(
                  color: const Color(0xAA0D0C0F),
                  alignment: Alignment.center,
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.lock_rounded,
                        color: GrimoireColors.ember,
                        size: 20,
                      ),
                      Text(
                        'MÜHÜR',
                        style: TextStyle(
                          fontSize: 8,
                          fontWeight: FontWeight.w900,
                          color: GrimoireColors.ember,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SatchelStitchPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = GrimoireColors.brassDark.withValues(alpha: 0.5)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    for (final off in [
      const Offset(4, 4),
      Offset(size.width - 4, 4),
      Offset(4, size.height - 4),
      Offset(size.width - 4, size.height - 4),
    ]) {
      canvas.drawCircle(off, 2.2, Paint()..color = GrimoireColors.brass);
      canvas.drawCircle(off, 2.8, p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PassiveLinksPainter extends CustomPainter {
  _PassiveLinksPainter({
    required this.cellSize,
    required this.gap,
    required this.links,
    required this.selectedCoord,
    required this.pulse,
  });

  final double cellSize;
  final double gap;
  final List<(SatchelCoord, SatchelCoord, Color)> links;
  final SatchelCoord? selectedCoord;
  final double pulse;

  Offset _center(SatchelCoord c) => Offset(
        c.col * (cellSize + gap) + cellSize * 0.5,
        c.row * (cellSize + gap) + cellSize * 0.5,
      );

  @override
  void paint(Canvas canvas, Size size) {
    final glowPulse = 0.45 + 0.35 * sin(pulse * pi * 2);

    for (final (a, b, color) in links) {
      final touchesSel = selectedCoord == a || selectedCoord == b;
      canvas.drawLine(
        _center(a),
        _center(b),
        Paint()
          ..color = color.withValues(
            alpha: touchesSel ? 0.85 : (0.22 + glowPulse * 0.16),
          )
          ..strokeWidth = touchesSel ? 4.5 : 2.5
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PassiveLinksPainter oldDelegate) =>
      oldDelegate.pulse != pulse ||
      oldDelegate.selectedCoord != selectedCoord ||
      oldDelegate.links.length != links.length;
}
