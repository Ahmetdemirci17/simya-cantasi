import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../engine/reaction_resolver.dart';
import '../models/alchemy_models.dart';
import '../theme/grimoire_theme.dart';
import 'sprite_frame_widget.dart';

enum SatchelMode { combat, arrange }

/// Interactive 4x4 stitched dark-leather Alchemy Satchel with antique brass
/// studs, live synergy conduits, reaction-chain preview arcs, Ash Seals,
/// Cursed Tiles, and full tap / drag-and-drop arrange & merge support.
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
    this.showRecipeHints = true,
    this.onSlotTap,
    this.onMoveOrMerge,
  });

  final List<SatchelItem> items;
  final Set<SatchelCoord> cursedTiles;
  final SatchelMode mode;
  final SatchelCoord? selectedCoord;
  final SatchelCoord? swapSourceCoord;
  final ChainPlan? previewPlan;
  final SatchelCoord? highlightedStepCoord;
  final bool showRecipeHints;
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
    final activeLinks = ReactionResolver.findAllActiveLinks(
      items: widget.items,
      cursedTiles: widget.cursedTiles,
      includeUsed: widget.mode == SatchelMode.arrange,
    );

    final selectedItem =
        widget.selectedCoord != null ? _itemAt(widget.selectedCoord!) : null;
    final activationOrder = widget.previewPlan?.activationOrder ?? const [];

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
          // Subtle inner stitching border
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _SatchelStitchPainter(),
              ),
            ),
          ),
          // 4x4 grid + synergy overlay painter
          AspectRatio(
            aspectRatio: 1.0,
            child: LayoutBuilder(
              builder: (context, constraints) {
                const gap = 6.0;
                final cellSize = (constraints.maxWidth - gap * 3) / 4.0;
                return Stack(
                  children: [
                    // Subtle ambient synergy lines underneath slots
                    Positioned.fill(
                      child: IgnorePointer(
                        child: AnimatedBuilder(
                          animation: _pulseCtrl,
                          builder: (_, _) => CustomPaint(
                            painter: _SynergyLinesPainter(
                              cellSize: cellSize,
                              gap: gap,
                              links: activeLinks,
                              previewPlan: widget.previewPlan,
                              pulse: _pulseCtrl.value,
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Interactive cells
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
                            stepNumber: activationOrder
                                    .indexOf(SatchelCoord(c, r)) +
                                1,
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
    required int stepNumber,
  }) {
    final isCursed = widget.cursedTiles.contains(coord);
    final isSelected = widget.selectedCoord == coord;
    final isSwapSrc = widget.swapSourceCoord == coord;
    final isStepHighlight = widget.highlightedStepCoord == coord;
    final inPreview = stepNumber > 0;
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
      isStepHighlight: isStepHighlight,
      inPreview: inPreview,
      stepNumber: stepNumber,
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
    required this.isStepHighlight,
    required this.inPreview,
    required this.stepNumber,
    required this.canMergeHint,
    required this.onTap,
  });

  final SatchelCoord coord;
  final SatchelItem? item;
  final bool isCursed;
  final bool isSelected;
  final bool isStepHighlight;
  final bool inPreview;
  final int stepNumber;
  final bool canMergeHint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final elemColor = item?.spec.element.color ?? GrimoireColors.brassDark;
    final borderColor = canMergeHint
        ? GrimoireColors.volt
        : isStepHighlight
            ? GrimoireColors.brassHi
            : isSelected
                ? GrimoireColors.brassHi
                : inPreview
                    ? elemColor
                    : isCursed
                        ? GrimoireColors.danger
                        : (item != null
                            ? elemColor.withValues(alpha: 0.72)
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
            width: (isSelected || isStepHighlight || canMergeHint) ? 2.5 : 1.5,
          ),
          boxShadow: (isSelected || isStepHighlight || canMergeHint)
              ? [
                  BoxShadow(
                    color: borderColor.withValues(alpha: 0.5),
                    blurRadius: 8,
                  ),
                ]
              : null,
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // Cursed Tile indicator
            if (isCursed)
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.crisis_alert_rounded,
                      color: GrimoireColors.danger.withValues(alpha: 0.9),
                      size: 24,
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

            // Empty stitched leather recess dot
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

            // Alchemy item sprite + directional conduits + tier badge
            if (item != null) ...[
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: SpriteSheetFrame(
                    flameImageName: item!.spec.flameImageName,
                    fallbackColor: item!.spec.element.color,
                    dimmed: item!.usedThisTurn || item!.ashSealed,
                    animate: !item!.usedThisTurn && !item!.ashSealed,
                  ),
                ),
              ),

              // Directional Conduit Pips (▲ ► ▼ ◄)
              if (item!.spec.conduits.up)
                _ConduitPip(alignment: Alignment.topCenter, color: elemColor),
              if (item!.spec.conduits.down)
                _ConduitPip(alignment: Alignment.bottomCenter, color: elemColor),
              if (item!.spec.conduits.left)
                _ConduitPip(alignment: Alignment.centerLeft, color: elemColor),
              if (item!.spec.conduits.right)
                _ConduitPip(alignment: Alignment.centerRight, color: elemColor),

              // Tier Roman badge (I/II/III) top-right
              Positioned(
                top: 3,
                right: 3,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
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
                      fontSize: 8.5,
                      fontWeight: FontWeight.w900,
                      color: GrimoireColors.parchment,
                    ),
                  ),
                ),
              ),

              // Merge hint pill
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
                      'BİRLEŞTİR',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 7.5,
                        fontWeight: FontWeight.w900,
                        color: GrimoireColors.ink,
                      ),
                    ),
                  ),
                ),

              // Chain Preview Step Badge (1, 2, 3...)
              if (inPreview && !canMergeHint)
                Positioned(
                  top: 3,
                  left: 3,
                  child: Container(
                    width: 17,
                    height: 17,
                    decoration: BoxDecoration(
                      color: elemColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: GrimoireColors.ink, width: 1.5),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '$stepNumber',
                      style: const TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                        color: GrimoireColors.ink,
                      ),
                    ),
                  ),
                ),

              // Used this turn veil
              if (item!.usedThisTurn)
                Positioned(
                  bottom: 3,
                  left: 4,
                  right: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 1),
                    decoration: BoxDecoration(
                      color: const Color(0xCC0D0C0F),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      'BOŞ',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 7.5,
                        fontWeight: FontWeight.w900,
                        color: GrimoireColors.parchmentMuted,
                      ),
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

class _ConduitPip extends StatelessWidget {
  const _ConduitPip({required this.alignment, required this.color});

  final Alignment alignment;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: Container(
        margin: const EdgeInsets.all(1.5),
        width: 5,
        height: 5,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.9),
          shape: BoxShape.circle,
          border: Border.all(color: GrimoireColors.ink, width: 0.6),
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
    // Four brass corner rivets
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

class _SynergyLinesPainter extends CustomPainter {
  _SynergyLinesPainter({
    required this.cellSize,
    required this.gap,
    required this.links,
    required this.previewPlan,
    required this.pulse,
  });

  final double cellSize;
  final double gap;
  final List<(SatchelCoord, SatchelCoord, ReactionRecipe)> links;
  final ChainPlan? previewPlan;
  final double pulse;

  Offset _center(SatchelCoord c) => Offset(
        c.col * (cellSize + gap) + cellSize * 0.5,
        c.row * (cellSize + gap) + cellSize * 0.5,
      );

  @override
  void paint(Canvas canvas, Size size) {
    final glowPulse = 0.45 + 0.35 * sin(pulse * pi * 2);

    // Subtle lines between all currently compatible neighbors
    for (final (a, b, recipe) in links) {
      final p1 = _center(a);
      final p2 = _center(b);
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = recipe.color.withValues(alpha: 0.25 + glowPulse * 0.18)
          ..strokeWidth = 3.0
          ..strokeCap = StrokeCap.round,
      );
    }

    // Bright glowing reaction arcs for the active preview ChainPlan
    final plan = previewPlan;
    if (plan != null) {
      for (final step in plan.steps) {
        if (!step.isReaction || step.fromCoord == null || step.toCoord == null) {
          continue;
        }
        final recipe = ReactionCatalog.byType(step.reactionType!);
        final p1 = _center(step.fromCoord!);
        final p2 = _center(step.toCoord!);
        canvas.drawLine(
          p1,
          p2,
          Paint()
            ..color = recipe.color.withValues(alpha: 0.9)
            ..strokeWidth = 5.5
            ..strokeCap = StrokeCap.round,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SynergyLinesPainter oldDelegate) =>
      oldDelegate.pulse != pulse ||
      oldDelegate.previewPlan != previewPlan ||
      oldDelegate.links.length != links.length;
}
