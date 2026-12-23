import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/game.dart';
import 'package:flutter/painting.dart';

import '../models/alchemy_models.dart';
import '../models/enemy_models.dart';

/// Upper-screen dark gothic Flame arena displaying the 4-frame animated
/// Plague-Doctor Alchemist, Enemy/Boss, dungeon candlelight, and rich
/// transmutation VFX for every single reaction.
class ArenaGame extends FlameGame {
  ArenaGame({
    required this.enemySpec,
  });

  final EnemySpec enemySpec;

  Sprite? _bgSprite;
  final List<Sprite> _heroFrames = [];
  final List<Sprite> _enemyFrames = [];

  _AnimatedFighter? _hero;
  _AnimatedFighter? _enemy;

  bool _enemyShieldActive = false;
  bool _playerShieldActive = false;
  bool _enemyPoisoned = false;
  bool _enemyBurning = false;
  bool _enemyChilled = false;
  bool _bossPhaseTwo = false;

  double _shakeTimer = 0.0;
  double _shakeIntensity = 0.0;
  final Random _rng = Random();

  @override
  Color backgroundColor() => const Color(0xFF0D0C0F);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    Flame.images.prefix = 'assets/images/';
    images = Flame.images;

    await _loadAssetsSafely();

    add(_DungeonBackdropComponent(bgSprite: _bgSprite));
    add(_AmbientEmbersComponent());

    _hero = _AnimatedFighter(
      frames: _heroFrames,
      isHero: true,
      fallbackColor: const Color(0xFFC49B54),
    );
    _enemy = _AnimatedFighter(
      frames: _enemyFrames,
      isHero: false,
      fallbackColor: enemySpec.accentColor,
      isBoss: enemySpec.isBoss,
    );
    add(_hero!);
    add(_enemy!);
    _syncFighterLayout();
  }

  Future<void> _loadAssetsSafely() async {
    try {
      final bg = await images.load('dungeon_bg.png');
      _bgSprite = Sprite(bg);
    } catch (_) {}

    try {
      final heroSheet = await images.load('char_alchemist.png');
      _heroFrames.clear();
      for (var i = 0; i < 4; i++) {
        _heroFrames.add(
          Sprite(
            heroSheet,
            srcPosition: Vector2(i * 256.0, 0),
            srcSize: Vector2(256, 256),
          ),
        );
      }
    } catch (_) {}

    try {
      final enemySheet = await images.load(enemySpec.flameImageName);
      _enemyFrames.clear();
      for (var i = 0; i < 4; i++) {
        _enemyFrames.add(
          Sprite(
            enemySheet,
            srcPosition: Vector2(i * 256.0, 0),
            srcSize: Vector2(256, 256),
          ),
        );
      }
    } catch (_) {}
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _syncFighterLayout();
  }

  void _syncFighterLayout() {
    if (size.x <= 0 || size.y <= 0) return;
    final fighterH = min(size.y * 0.72, size.x * 0.40);
    _hero?.setAnchorAndSize(
      Vector2(size.x * 0.25, size.y * 0.90),
      Vector2.all(fighterH),
    );
    final bossScale = enemySpec.isBoss ? 1.12 : (enemySpec.isElite ? 1.05 : 1.0);
    _enemy?.setAnchorAndSize(
      Vector2(size.x * 0.74, size.y * 0.90),
      Vector2.all(fighterH * bossScale),
    );
  }

  void syncStatuses({
    required bool playerHasShield,
    required bool enemyHasShield,
    required bool enemyPoisoned,
    required bool enemyBurning,
    required bool enemyChilled,
    required bool bossPhaseTwo,
  }) {
    _playerShieldActive = playerHasShield;
    _enemyShieldActive = enemyHasShield;
    _enemyPoisoned = enemyPoisoned;
    _enemyBurning = enemyBurning;
    _enemyChilled = enemyChilled;
    _bossPhaseTwo = bossPhaseTwo;

    _hero?.hasShield = _playerShieldActive;
    _enemy?.hasShield = _enemyShieldActive;
    _enemy?.isPoisoned = _enemyPoisoned;
    _enemy?.isBurning = _enemyBurning;
    _enemy?.isChilled = _enemyChilled;
    _enemy?.isPhaseTwo = _bossPhaseTwo;
  }

  void triggerShake(double intensity, double duration) {
    _shakeIntensity = max(_shakeIntensity, intensity);
    _shakeTimer = max(_shakeTimer, duration);
  }

  Vector2 get _heroCenter =>
      _hero != null ? Vector2(_hero!.basePos.x, _hero!.basePos.y - _hero!.size.y * 0.48) : Vector2(size.x * 0.25, size.y * 0.55);

  Vector2 get _enemyCenter =>
      _enemy != null ? Vector2(_enemy!.basePos.x, _enemy!.basePos.y - _enemy!.size.y * 0.48) : Vector2(size.x * 0.74, size.y * 0.55);

  void playItemCastFx(ElementType element, {int damage = 0, int shield = 0, int heal = 0}) {
    _hero?.triggerLunge(1.0);
    final hc = _heroCenter;
    final ec = _enemyCenter;

    if (damage > 0) {
      _enemy?.triggerHitFlash();
      add(
        _ArcBoltComponent(
          start: hc,
          end: ec,
          color: element.glowColor,
          coreColor: element.color,
          jagged: element == ElementType.volt,
        ),
      );
      add(_ParticleBurst(origin: ec, primary: element.color, secondary: element.glowColor, count: 10));
      add(_FloatingLabel(text: '-$damage', start: Vector2(ec.x, ec.y - 26), color: element.glowColor, fontSize: 16));
    }
    if (shield > 0) {
      add(_ParticleBurst(origin: hc, primary: const Color(0xFF7DC2D6), secondary: const Color(0xFFD8F6FF), count: 8, gravity: -30));
      add(_FloatingLabel(text: '+$shield Kalkan', start: Vector2(hc.x, hc.y - 28), color: const Color(0xFFD8F6FF), fontSize: 13));
    }
    if (heal > 0) {
      add(_ParticleBurst(origin: hc, primary: const Color(0xFF4F9E68), secondary: const Color(0xFFB5F0C5), count: 8, gravity: -45));
      add(_FloatingLabel(text: '+$heal Can', start: Vector2(hc.x, hc.y - 44), color: const Color(0xFFB5F0C5), fontSize: 13));
    }
  }

  void playReactionFx(
    ReactionType type,
    String titleTr, {
    int damage = 0,
    int shield = 0,
    int heal = 0,
  }) {
    final hc = _heroCenter;
    final ec = _enemyCenter;
    final recipe = ReactionCatalog.byType(type);

    add(
      _FloatingLabel(
        text: titleTr.toUpperCase(),
        start: Vector2(size.x * 0.5, size.y * 0.24),
        color: recipe.color,
        fontSize: 14.5,
        duration: 1.05,
      ),
    );

    if (type == ReactionType.resonance) {
      add(_ShockRing(center: hc, maxRadius: 68, color: const Color(0xFFF0D594)));
      return;
    }

    triggerShake(type == ReactionType.hellfire || type == ReactionType.crimsonArc ? 7.5 : 5.0, 0.28);

    switch (type) {
      case ReactionType.scaldingSteam:
        add(_ParticleBurst(origin: ec, primary: const Color(0xFFD8C9B8), secondary: const Color(0xFFE06528), count: 22, minSpeed: 40, maxSpeed: 130, gravity: -60));
        add(_ShockRing(center: ec, maxRadius: 90, color: const Color(0xFFD8C9B8)));
        _enemy?.triggerHitFlash();
      case ReactionType.corrosiveBile:
        add(_ParticleBurst(origin: ec, primary: const Color(0xFF9EE04E), secondary: const Color(0xFFB52B3B), count: 20, gravity: 180));
        add(_ShockRing(center: ec, maxRadius: 80, color: const Color(0xFF74B33D)));
        _enemy?.triggerHitFlash();
      case ReactionType.crimsonArc:
        add(_ArcBoltComponent(start: hc, end: ec, color: const Color(0xFFFFB84D), coreColor: const Color(0xFFE06528), jagged: true, thickness: 5.5));
        add(_ParticleBurst(origin: ec, primary: const Color(0xFFFFE57F), secondary: const Color(0xFFE06528), count: 18));
        _enemy?.triggerHitFlash();
      case ReactionType.abyssalRime:
        add(_ShockRing(center: hc, maxRadius: 88, color: const Color(0xFF7DC2D6)));
        add(_ParticleBurst(origin: ec, primary: const Color(0xFF7DC2D6), secondary: const Color(0xFF3E8273), count: 16, gravity: -20));
      case ReactionType.plagueMiasma:
        add(_ArcBoltComponent(start: ec, end: hc, color: const Color(0xFF8AE0C8), coreColor: const Color(0xFF74B33D), jagged: false, thickness: 4.5));
        add(_ParticleBurst(origin: ec, primary: const Color(0xFF72C97D), secondary: const Color(0xFF3E8273), count: 18, gravity: -35));
        _enemy?.triggerHitFlash();
      case ReactionType.hellfire:
        add(_ParticleBurst(origin: ec, primary: const Color(0xFFFF6E2E), secondary: const Color(0xFF2B130B), count: 28, minSpeed: 50, maxSpeed: 165, gravity: -90));
        add(_ShockRing(center: ec, maxRadius: 105, color: const Color(0xFFFF6E2E)));
        _enemy?.triggerHitFlash();
      case ReactionType.cryoShock:
        add(_ArcBoltComponent(start: hc, end: ec, color: const Color(0xFFE6FAFF), coreColor: const Color(0xFFE5B53A), jagged: true, thickness: 5.5));
        add(_ShockRing(center: ec, maxRadius: 96, color: const Color(0xFFBCEBFF)));
        _enemy?.triggerHitFlash();
      case ReactionType.resonance:
        break;
    }

    if (damage > 0) {
      add(_FloatingLabel(text: '-$damage', start: Vector2(ec.x, ec.y - 34), color: recipe.color, fontSize: 18.5));
    }
    if (shield > 0) {
      add(_FloatingLabel(text: '+$shield Kalkan', start: Vector2(hc.x, hc.y - 32), color: const Color(0xFFD8F6FF), fontSize: 14));
    }
    if (heal > 0) {
      add(_FloatingLabel(text: '+$heal Can', start: Vector2(hc.x, hc.y - 50), color: const Color(0xFFB5F0C5), fontSize: 14));
    }
  }

  void playMagnumOpusFx() {
    triggerShake(9.5, 0.55);
    add(_TransmutationCircleFx(center: Vector2(size.x * 0.5, size.y * 0.52)));
    add(_ShockRing(center: _enemyCenter, maxRadius: 140, color: const Color(0xFFF0D594)));
    add(_FloatingLabel(
      text: 'BÜYÜK DÖNÜŞÜM!',
      start: Vector2(size.x * 0.5, size.y * 0.20),
      color: const Color(0xFFF0D594),
      fontSize: 18,
      duration: 1.35,
    ));
    _hero?.triggerLunge(1.3);
    _enemy?.triggerHitFlash();
  }

  void playEnemyAttackFx({
    required int hpLost,
    required int shieldBlocked,
    required int enemyShieldGained,
  }) {
    if (hpLost > 0 || shieldBlocked > 0) {
      _enemy?.triggerLunge(-1.0);
      _hero?.triggerHitFlash();
      triggerShake(hpLost > 12 ? 8.0 : 4.5, 0.26);
      final hc = _heroCenter;
      if (hpLost > 0) {
        add(_ParticleBurst(origin: hc, primary: const Color(0xFFC9343E), secondary: const Color(0xFF4A0E17), count: 14));
        add(_FloatingLabel(text: '-$hpLost', start: Vector2(hc.x, hc.y - 30), color: const Color(0xFFFF6B78), fontSize: 18));
      }
      if (shieldBlocked > 0) {
        add(_FloatingLabel(text: 'Engel $shieldBlocked', start: Vector2(hc.x, hc.y - 52), color: const Color(0xFF7DC2D6), fontSize: 13));
      }
    }
    if (enemyShieldGained > 0) {
      add(_ShockRing(center: _enemyCenter, maxRadius: 72, color: const Color(0xFFC49B54)));
      add(_FloatingLabel(
        text: '+$enemyShieldGained Zırh',
        start: Vector2(_enemyCenter.x, _enemyCenter.y - 34),
        color: const Color(0xFFF0D594),
        fontSize: 13,
      ));
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_shakeTimer > 0) {
      _shakeTimer = max(0.0, _shakeTimer - dt);
    }
  }

  @override
  void renderTree(Canvas canvas) {
    if (_shakeTimer > 0 && _shakeIntensity > 0) {
      final ox = (_rng.nextDouble() * 2 - 1) * _shakeIntensity;
      final oy = (_rng.nextDouble() * 2 - 1) * _shakeIntensity;
      canvas.save();
      canvas.translate(ox, oy);
      super.renderTree(canvas);
      canvas.restore();
      return;
    }
    super.renderTree(canvas);
  }
}

class _DungeonBackdropComponent extends Component
    with HasGameReference<ArenaGame> {
  _DungeonBackdropComponent({this.bgSprite}) : super(priority: 0);

  final Sprite? bgSprite;
  double _t = 0.0;

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
  }

  @override
  void render(Canvas canvas) {
    final s = game.size;
    final rect = Rect.fromLTWH(0, 0, s.x, s.y);

    if (bgSprite != null) {
      // Cover fit preserving aspect ratio
      final imgSize = bgSprite!.srcSize;
      final scale = max(s.x / imgSize.x, s.y / imgSize.y);
      final dw = imgSize.x * scale;
      final dh = imgSize.y * scale;
      bgSprite!.render(
        canvas,
        position: Vector2((s.x - dw) * 0.5, (s.y - dh) * 0.5),
        size: Vector2(dw, dh),
      );
    } else {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF141318), Color(0xFF211816)],
          ).createShader(rect),
      );
    }

    // Flickering warm brass candlelight breathing tint
    final flicker = 0.05 + 0.04 * sin(_t * 4.5);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0.0, 0.25),
          radius: 0.95,
          colors: [
            Color.fromRGBO(224, 125, 40, flicker),
            const Color(0x00000000),
            const Color(0x8808070A),
          ],
        ).createShader(rect),
    );
  }
}

class _AmbientEmbersComponent extends Component
    with HasGameReference<ArenaGame> {
  _AmbientEmbersComponent() : super(priority: 5);

  final List<(double, double, double, double)> _motes = [];
  final Random _rng = Random(42);
  bool _seeded = false;

  @override
  void update(double dt) {
    super.update(dt);
    final s = game.size;
    if (s.x <= 0 || s.y <= 0) return;
    if (!_seeded) {
      _seeded = true;
      for (var i = 0; i < 18; i++) {
        _motes.add((
          _rng.nextDouble() * s.x,
          _rng.nextDouble() * s.y,
          10 + _rng.nextDouble() * 18,
          1.2 + _rng.nextDouble() * 2.0,
        ));
      }
    }
    for (var i = 0; i < _motes.length; i++) {
      var (x, y, spd, r) = _motes[i];
      y -= spd * dt;
      x += sin(y * 0.04 + i) * 8 * dt;
      if (y < -6) {
        y = s.y + 4;
        x = _rng.nextDouble() * s.x;
      }
      _motes[i] = (x, y, spd, r);
    }
  }

  @override
  void render(Canvas canvas) {
    for (final (x, y, _, r) in _motes) {
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()..color = const Color(0x99F0B85A),
      );
    }
  }
}

class _AnimatedFighter extends PositionComponent {
  _AnimatedFighter({
    required this.frames,
    required this.isHero,
    required this.fallbackColor,
    this.isBoss = false,
  }) : super(anchor: Anchor.bottomCenter, priority: 15);

  final List<Sprite> frames;
  final bool isHero;
  final Color fallbackColor;
  final bool isBoss;

  Vector2 basePos = Vector2.zero();
  bool hasShield = false;
  bool isPoisoned = false;
  bool isBurning = false;
  bool isChilled = false;
  bool isPhaseTwo = false;

  double _frameTimer = 0.0;
  int _frameIndex = 0;
  double _lungeTimer = 0.0;
  double _lungeDir = 0.0;
  double _hitFlash = 0.0;

  void setAnchorAndSize(Vector2 pos, Vector2 sz) {
    basePos = pos.clone();
    position.setFrom(pos);
    size.setFrom(sz);
  }

  void triggerLunge(double dir) {
    _lungeDir = dir;
    _lungeTimer = 0.28;
  }

  void triggerHitFlash() {
    _hitFlash = 0.16;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _frameTimer += dt;
    if (_frameTimer >= 0.22) {
      _frameTimer = 0.0;
      _frameIndex = (_frameIndex + 1) % 4;
    }
    if (_lungeTimer > 0) {
      _lungeTimer = max(0.0, _lungeTimer - dt);
      final t = sin((_lungeTimer / 0.28) * pi);
      position.setValues(basePos.x + _lungeDir * 32.0 * t, basePos.y - 6.0 * t);
    } else {
      position.setFrom(basePos);
    }
    if (_hitFlash > 0) {
      _hitFlash = max(0.0, _hitFlash - dt);
    }
  }

  @override
  void render(Canvas canvas) {
    final cx = size.x * 0.5;
    final cy = size.y * 0.5;

    // Boss Eclipse Phase II pulsing crimson aura
    if (isPhaseTwo) {
      canvas.drawCircle(
        Offset(cx, cy),
        size.x * 0.48,
        Paint()..color = const Color(0x44B52B3B),
      );
      canvas.drawCircle(
        Offset(cx, cy),
        size.x * 0.46,
        Paint()
          ..color = const Color(0xCCF06B45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }

    // Status tint overlay
    Paint? overridePaint;
    if (_hitFlash > 0) {
      overridePaint = Paint()
        ..colorFilter = const ColorFilter.mode(
          Color(0xBBFFFFFF),
          BlendMode.srcATop,
        );
    } else if (isChilled) {
      overridePaint = Paint()
        ..colorFilter = const ColorFilter.mode(
          Color(0x447DC2D6),
          BlendMode.srcATop,
        );
    } else if (isPoisoned) {
      overridePaint = Paint()
        ..colorFilter = const ColorFilter.mode(
          Color(0x3374B33D),
          BlendMode.srcATop,
        );
    } else if (isBurning) {
      overridePaint = Paint()
        ..colorFilter = const ColorFilter.mode(
          Color(0x33E06528),
          BlendMode.srcATop,
        );
    }

    if (frames.isNotEmpty) {
      final sprite = frames[_frameIndex % frames.length];
      sprite.render(
        canvas,
        position: Vector2.zero(),
        size: size,
        overridePaint: overridePaint,
      );
    } else {
      canvas.drawCircle(
        Offset(cx, cy),
        size.x * 0.34,
        Paint()..color = fallbackColor,
      );
    }

    // Alchemical frost-brass shield dome
    if (hasShield) {
      final domeColor = isHero
          ? const Color(0xFF7DC2D6)
          : const Color(0xFFC49B54);
      canvas.drawCircle(
        Offset(cx, cy),
        size.x * 0.45,
        Paint()..color = domeColor.withValues(alpha: 0.14),
      );
      canvas.drawCircle(
        Offset(cx, cy),
        size.x * 0.45,
        Paint()
          ..color = domeColor.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
    }
  }
}

class _ArcBoltComponent extends Component {
  _ArcBoltComponent({
    required this.start,
    required this.end,
    required this.color,
    required this.coreColor,
    required this.jagged,
    this.thickness = 4.0,
  }) : super(priority: 30);

  final Vector2 start;
  final Vector2 end;
  final Color color;
  final Color coreColor;
  final bool jagged;
  final double thickness;
  double _life = 0.28;
  final Random _rng = Random();

  @override
  void update(double dt) {
    super.update(dt);
    _life -= dt;
    if (_life <= 0) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final alpha = (_life / 0.28).clamp(0.0, 1.0);
    final path = Path()..moveTo(start.x, start.y);
    if (jagged) {
      const segs = 6;
      for (var i = 1; i < segs; i++) {
        final t = i / segs;
        final mx = start.x + (end.x - start.x) * t + (_rng.nextDouble() * 24 - 12);
        final my = start.y + (end.y - start.y) * t + (_rng.nextDouble() * 24 - 12);
        path.lineTo(mx, my);
      }
    } else {
      final midX = (start.x + end.x) * 0.5;
      final midY = (start.y + end.y) * 0.5 - 32;
      path.quadraticBezierTo(midX, midY, end.x, end.y);
    }
    path.lineTo(end.x, end.y);

    canvas.drawPath(
      path,
      Paint()
        ..color = coreColor.withValues(alpha: alpha * 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness * 2.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness
        ..strokeCap = StrokeCap.round,
    );
  }
}

class _ParticleBurst extends Component {
  _ParticleBurst({
    required Vector2 origin,
    required Color primary,
    required Color secondary,
    int count = 12,
    double minSpeed = 30,
    double maxSpeed = 125,
    this.gravity = 120.0,
  }) : super(priority: 32) {
    final rng = Random();
    for (var i = 0; i < count; i++) {
      final a = rng.nextDouble() * pi * 2;
      final s = minSpeed + rng.nextDouble() * (maxSpeed - minSpeed);
      _pts.add((
        origin.clone(),
        Vector2(cos(a) * s, sin(a) * s - 25),
        2.5 + rng.nextDouble() * 4.5,
        0.38 + rng.nextDouble() * 0.28,
        rng.nextBool() ? primary : secondary,
      ));
    }
  }

  final double gravity;
  final List<(Vector2, Vector2, double, double, Color)> _pts = [];

  @override
  void update(double dt) {
    super.update(dt);
    var alive = 0;
    for (var i = 0; i < _pts.length; i++) {
      var (pos, vel, r, life, col) = _pts[i];
      if (life <= 0) continue;
      life -= dt;
      vel.y += gravity * dt;
      pos.addScaled(vel, dt);
      _pts[i] = (pos, vel, r, life, col);
      if (life > 0) alive++;
    }
    if (alive == 0) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    for (final (pos, _, r, life, col) in _pts) {
      if (life <= 0) continue;
      final a = (life / 0.65).clamp(0.0, 1.0);
      canvas.drawCircle(Offset(pos.x, pos.y), r * a, Paint()..color = col.withValues(alpha: a));
    }
  }
}

class _ShockRing extends Component {
  _ShockRing({
    required this.center,
    required this.maxRadius,
    required this.color,
  }) : super(priority: 28);

  final Vector2 center;
  final double maxRadius;
  final Color color;
  double _t = 0.0;

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    if (_t >= 0.42) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final p = (_t / 0.42).clamp(0.0, 1.0);
    final r = maxRadius * (1.0 - pow(1.0 - p, 3).toDouble());
    final a = (1.0 - p).clamp(0.0, 1.0);
    canvas.drawCircle(
      Offset(center.x, center.y),
      r,
      Paint()
        ..color = color.withValues(alpha: a * 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5 * (1.0 - p * 0.6),
    );
  }
}

class _TransmutationCircleFx extends Component {
  _TransmutationCircleFx({required this.center}) : super(priority: 26);

  final Vector2 center;
  double _t = 0.0;

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    if (_t >= 0.95) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final p = (_t / 0.95).clamp(0.0, 1.0);
    final alpha = sin(p * pi).clamp(0.0, 1.0);
    final rad = 36 + p * 84;
    canvas.save();
    canvas.translate(center.x, center.y);
    canvas.rotate(p * pi * 2);

    final stroke = Paint()
      ..color = const Color(0xFFF0D594).withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;
    canvas.drawCircle(Offset.zero, rad, stroke);
    canvas.drawCircle(Offset.zero, rad * 0.72, stroke);

    final tri = Path();
    for (var i = 0; i < 3; i++) {
      final a = i * (2 * pi / 3) - pi / 2;
      final x = cos(a) * rad;
      final y = sin(a) * rad;
      if (i == 0) {
        tri.moveTo(x, y);
      } else {
        tri.lineTo(x, y);
      }
    }
    tri.close();
    canvas.drawPath(tri, stroke);

    canvas.save();
    canvas.rotate(pi);
    canvas.drawPath(tri, stroke..color = const Color(0xFFFF6E2E).withValues(alpha: alpha));
    canvas.restore();
    canvas.restore();
  }
}

class _FloatingLabel extends Component {
  _FloatingLabel({
    required this.text,
    required Vector2 start,
    required this.color,
    this.fontSize = 15,
    this.duration = 0.9,
  })  : _pos = start.clone(),
        super(priority: 40);

  final String text;
  final Color color;
  final double fontSize;
  final double duration;
  final Vector2 _pos;
  double _t = 0.0;

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    _pos.y -= 28 * dt;
    if (_t >= duration) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final p = (_t / duration).clamp(0.0, 1.0);
    final a = p < 0.65 ? 1.0 : ((1.0 - p) / 0.35).clamp(0.0, 1.0);
    final stroke = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.2
            ..color = const Color(0xFF0D0C0F).withValues(alpha: a),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final fill = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
          color: color.withValues(alpha: a),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final off = Offset(_pos.x - fill.width * 0.5, _pos.y - fill.height * 0.5);
    stroke.paint(canvas, off);
    fill.paint(canvas, off);
  }
}
