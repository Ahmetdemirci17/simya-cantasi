import 'dart:async';
import 'dart:ui' as ui;

import 'package:flame/flame.dart';
import 'package:material_ui/material_ui.dart';

/// Renders one animated frame (256x256) sliced from a 4-frame horizontal
/// sprite sheet (`1024x256`) cached in [Flame.images].
class SpriteSheetFrame extends StatefulWidget {
  const SpriteSheetFrame({
    super.key,
    required this.flameImageName,
    this.fallbackColor = const Color(0xFFC49B54),
    this.fallbackIcon = Icons.science_rounded,
    this.animate = true,
    this.frameDuration = const Duration(milliseconds: 220),
    this.dimmed = false,
  });

  final String flameImageName;
  final Color fallbackColor;
  final IconData fallbackIcon;
  final bool animate;
  final Duration frameDuration;
  final bool dimmed;

  @override
  State<SpriteSheetFrame> createState() => _SpriteSheetFrameState();
}

class _SpriteSheetFrameState extends State<SpriteSheetFrame> {
  ui.Image? _image;
  int _frame = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _loadFromCache();
    if (widget.animate) {
      _timer = Timer.periodic(widget.frameDuration, (_) {
        if (!mounted) return;
        setState(() => _frame = (_frame + 1) % 4);
      });
    }
  }

  @override
  void didUpdateWidget(covariant SpriteSheetFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.flameImageName != widget.flameImageName) {
      _loadFromCache();
    }
  }

  void _loadFromCache() {
    Flame.images.prefix = 'assets/images/';
    try {
      final cached = Flame.images.fromCache(widget.flameImageName);
      _image = cached;
      return;
    } catch (_) {}

    _image = null;
    try {
      Flame.images.load(widget.flameImageName).then((img) {
        if (mounted) {
          setState(() => _image = img);
        }
      }, onError: (_) {});
    } catch (_) {}
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final img = _image;
    if (img == null) {
      return Center(
        child: Icon(
          widget.fallbackIcon,
          color: widget.fallbackColor.withValues(alpha: widget.dimmed ? 0.35 : 0.85),
          size: 26,
        ),
      );
    }

    return CustomPaint(
      painter: _SlicePainter(
        image: img,
        frameIndex: _frame,
        dimmed: widget.dimmed,
      ),
      size: Size.infinite,
    );
  }
}

class _SlicePainter extends CustomPainter {
  _SlicePainter({
    required this.image,
    required this.frameIndex,
    required this.dimmed,
  });

  final ui.Image image;
  final int frameIndex;
  final bool dimmed;

  @override
  void paint(Canvas canvas, Size size) {
    final frameW = image.width / 4.0;
    final src = Rect.fromLTWH(
      frameIndex * frameW,
      0,
      frameW,
      image.height.toDouble(),
    );
    final side = size.shortestSide;
    final dst = Rect.fromCenter(
      center: Offset(size.width * 0.5, size.height * 0.5),
      width: side,
      height: side,
    );
    final paint = Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Color.fromRGBO(255, 255, 255, dimmed ? 0.38 : 1.0);
    canvas.drawImageRect(image, src, dst, paint);
  }

  @override
  bool shouldRepaint(covariant _SlicePainter oldDelegate) =>
      oldDelegate.image != image ||
      oldDelegate.frameIndex != frameIndex ||
      oldDelegate.dimmed != dimmed;
}
