import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/flame.dart';
import 'package:flame/game.dart';
import 'package:flutter/painting.dart';

import '../models/alchemy_models.dart';
import '../models/enemy_models.dart';

class EnemyVisualState {
  const EnemyVisualState({
    required this.isAlive,
    required this.isSelected,
    required this.hasShield,
    required this.isPoisoned,
    required this.isBurning,
    required this.isChilled,
    required this.isSoaked,
    required this.isOiled,
    required this.isFrozen,
    required this.isShocked,
    required this.isCursed,
    required this.isBlighted,
    required this.bossPhaseTwo,
  });

  final bool isAlive;
  final bool isSelected;
  final bool hasShield;
  final bool isPoisoned;
  final bool isBurning;
  final bool isChilled;
  final bool isSoaked;
  final bool isOiled;
  final bool isFrozen;
  final bool isShocked;
  final bool isCursed;
  final bool isBlighted;
  final bool bossPhaseTwo;
}

/// Upper-screen dark gothic Flame arena supporting 1-3 enemies with tap-to-target
/// selection, hero class sprites, parabolic thrown flask projectiles, live
/// continuous status particle emitters (Fire, Poison, Water, Oil, Frost/Freeze,
/// Shock, Curse, Blight), Chain Lightning, AoE blasts, DoT ticks, and death ash.
class ArenaGame extends FlameGame {
  ArenaGame({
    required this.enemySpecs,
    this.heroImageName = 'char_alchemist.png',
    this.onEnemyTapped,
  });

  final List<EnemySpec> enemySpecs;
  final String heroImageName;
  final void Function(int enemyIndex)? onEnemyTapped;

  Sprite? _bgSprite;
  final List<Sprite> _heroFrames = [];
  final List<List<Sprite>> _enemyFrameSets = [];

  _AnimatedFighter? _hero;
  final List<_AnimatedFighter> _enemies = [];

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
      enemyIndex: -1,
      fallbackColor: const Color(0xFFC49B54),
    );
    add(_hero!);

    _enemies.clear();
    for (var i = 0; i < enemySpecs.length; i++) {
      final spec = enemySpecs[i];
      final fighter = _AnimatedFighter(
        frames: i < _enemyFrameSets.length ? _enemyFrameSets[i] : const [],
        isHero: false,
        enemyIndex: i,
        fallbackColor: spec.accentColor,
        isBoss: spec.isBoss,
        onTapEnemy: onEnemyTapped,
      );
      _enemies.add(fighter);
      add(fighter);
    }

    _syncFighterLayout();
  }

  Future<void> _loadAssetsSafely() async {
    try {
      final bg = await images.load('dungeon_bg.png');
      _bgSprite = Sprite(bg);
    } catch (_) {}

    try {
      final heroSheet = await images.load(heroImageName);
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

    _enemyFrameSets.clear();
    for (final spec in enemySpecs) {
      final set = <Sprite>[];
      try {
        final sheet = await images.load(spec.flameImageName);
        for (var i = 0; i < 4; i++) {
          set.add(
            Sprite(
              sheet,
              srcPosition: Vector2(i * 256.0, 0),
              srcSize: Vector2(256, 256),
            ),
          );
        }
      } catch (_) {}
      _enemyFrameSets.add(set);
    }
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _syncFighterLayout();
  }

  void _syncFighterLayout() {
    if (size.x <= 0 || size.y <= 0) return;
    final fighterH = min(size.y * 0.72, size.x * 0.37);
    _hero?.setAnchorAndSize(
      Vector2(size.x * 0.20, size.y * 0.92),
      Vector2.all(fighterH),
    );

    final count = _enemies.length;
    if (count == 1) {
      final s = enemySpecs[0].isBoss ? 1.12 : (enemySpecs[0].isElite ? 1.05 : 1.0);
      _enemies[0].setAnchorAndSize(
        Vector2(size.x * 0.75, size.y * 0.92),
        Vector2.all(fighterH * s),
      );
    } else if (count == 2) {
      final s0 = enemySpecs[0].isBoss ? 0.98 : 0.88;
      _enemies[0].setAnchorAndSize(
        Vector2(size.x * 0.62, size.y * 0.94),
        Vector2.all(fighterH * s0),
      );
      _enemies[1].setAnchorAndSize(
        Vector2(size.x * 0.84, size.y * 0.86),
        Vector2.all(fighterH * 0.80),
      );
    } else if (count >= 3) {
      _enemies[0].setAnchorAndSize(
        Vector2(size.x * 0.54, size.y * 0.95),
        Vector2.all(fighterH * 0.76),
      );
      _enemies[1].setAnchorAndSize(
        Vector2(size.x * 0.72, size.y * 0.85),
        Vector2.all(fighterH * 0.72),
      );
      _enemies[2].setAnchorAndSize(
        Vector2(size.x * 0.88, size.y * 0.93),
        Vector2.all(fighterH * 0.74),
      );
    }
  }

  void syncMultiStatuses({
    required bool playerHasShield,
    required bool playerPoisoned,
    required List<EnemyVisualState> enemyStates,
  }) {
    _hero?.hasShield = playerHasShield;
    _hero?.isPoisoned = playerPoisoned;

    for (var i = 0; i < _enemies.length && i < enemyStates.length; i++) {
      final st = enemyStates[i];
      final f = _enemies[i];
      f.isAlive = st.isAlive;
      f.isSelectedTarget = st.isSelected && st.isAlive && _enemies.length > 1;
      f.hasShield = st.hasShield;
      f.isPoisoned = st.isPoisoned;
      f.isBurning = st.isBurning;
      f.isChilled = st.isChilled;
      f.isSoaked = st.isSoaked;
      f.isOiled = st.isOiled;
      f.isFrozen = st.isFrozen;
      f.isShocked = st.isShocked;
      f.isCursed = st.isCursed;
      f.isBlighted = st.isBlighted;
      f.isPhaseTwo = st.bossPhaseTwo;
    }
  }

  void triggerShake(double intensity, double duration) {
    _shakeIntensity = max(_shakeIntensity, intensity);
    _shakeTimer = max(_shakeTimer, duration);
  }

  Vector2 get _heroCenter => _hero != null
      ? Vector2(_hero!.basePos.x, _hero!.basePos.y - _hero!.size.y * 0.48)
      : Vector2(size.x * 0.20, size.y * 0.55);

  Vector2 _enemyCenterAt(int idx) {
    if (idx >= 0 && idx < _enemies.length) {
      final e = _enemies[idx];
      return Vector2(e.basePos.x, e.basePos.y - e.size.y * 0.46);
    }
    return Vector2(size.x * 0.74, size.y * 0.55);
  }

  void playItemCastFx(
    ElementType? element, {
    required int targetIndex,
    int damage = 0,
    int shield = 0,
    int heal = 0,
    String? affinityTag,
    Color? affinityColor,
    bool shattered = false,
    bool isAoE = false,
  }) {
    _hero?.triggerLunge(1.0);
    final hc = _heroCenter;
    final ec = _enemyCenterAt(targetIndex);
    final primary = element?.color ?? const Color(0xFFC49B54);
    final glow = element?.glowColor ?? const Color(0xFFF0D594);

    // Parabolic spinning dark-glass flask projectile!
    add(
      _ThrownFlaskComponent(
        start: hc,
        end: ec,
        liquidColor: primary,
        glowColor: glow,
      ),
    );

    if (element == ElementType.volt) {
      add(
        _ArcBoltComponent(
          start: hc,
          end: ec,
          color: glow,
          coreColor: primary,
          jagged: true,
        ),
      );
    }

    if (isAoE) {
      add(_ShockRing(center: ec, maxRadius: 120, color: glow));
      for (var i = 0; i < _enemies.length; i++) {
        if (!_enemies[i].isAlive) continue;
        _enemies[i].triggerHitFlash();
        add(_ParticleBurst(
          origin: _enemyCenterAt(i),
          primary: primary,
          secondary: glow,
          count: 14,
        ));
      }
    }

    if (damage > 0) {
      if (targetIndex >= 0 && targetIndex < _enemies.length) {
        _enemies[targetIndex].triggerHitFlash();
      }
      add(_ParticleBurst(
        origin: ec,
        primary: primary,
        secondary: glow,
        count: 14,
      ));
      add(_FloatingLabel(
        text: '-$damage',
        start: Vector2(ec.x, ec.y - 24),
        color: affinityColor ?? glow,
        fontSize: affinityTag != null ? 18 : 16,
      ));
    } else if (affinityTag != null) {
      add(_ParticleBurst(
        origin: ec,
        primary: const Color(0xFF8C8994),
        secondary: primary,
        count: 8,
      ));
    }

    if (affinityTag != null) {
      add(_FloatingLabel(
        text: affinityTag,
        start: Vector2(ec.x, ec.y - 44),
        color: affinityColor ?? const Color(0xFFF0D594),
        fontSize: 12,
      ));
    }

    if (shield > 0) {
      add(_ParticleBurst(
        origin: hc,
        primary: const Color(0xFF7DC2D6),
        secondary: const Color(0xFFD8F6FF),
        count: 9,
        gravity: -30,
      ));
      add(_FloatingLabel(
        text: '+$shield Kalkan',
        start: Vector2(hc.x, hc.y - 28),
        color: const Color(0xFFD8F6FF),
        fontSize: 12.5,
      ));
    }
    if (heal > 0) {
      add(_ParticleBurst(
        origin: hc,
        primary: const Color(0xFF4F9E68),
        secondary: const Color(0xFFB5F0C5),
        count: 9,
        gravity: -45,
      ));
      add(_FloatingLabel(
        text: '+$heal Can',
        start: Vector2(hc.x, hc.y - 44),
        color: const Color(0xFFB5F0C5),
        fontSize: 12.5,
      ));
    }
    if (shattered) {
      add(_ParticleBurst(
        origin: hc,
        primary: const Color(0xFFDCEBF2),
        secondary: const Color(0xFFFF8E7A),
        count: 10,
        gravity: 170,
      ));
      add(_FloatingLabel(
        text: 'ŞİŞE KIRILDI!',
        start: Vector2(hc.x, hc.y - 60),
        color: const Color(0xFFFF8E7A),
        fontSize: 11.2,
      ));
    }
  }

  void playReactionFx(
    ReactionType type,
    String titleTr, {
    required int targetIndex,
    List<int> secondaryEnemyIndices = const [],
    List<int> secondaryDamages = const [],
    bool isMasterSynthesis = false,
  }) {
    final hc = _heroCenter;
    final ec = _enemyCenterAt(targetIndex);
    final recipe = ReactionCatalog.byType(type);

    add(
      _FloatingLabel(
        text: titleTr.toUpperCase(),
        start: Vector2(size.x * 0.5, size.y * 0.22),
        color: recipe.color,
        fontSize: recipe.isNegative ? 13.5 : 15.0,
        duration: 1.15,
      ),
    );

    if (recipe.isNegative) {
      // Sönme / Anti-Synergy fizzling grey steam plume
      triggerShake(3.5, 0.22);
      add(_ParticleBurst(
        origin: ec,
        primary: const Color(0xFF8A8892),
        secondary: const Color(0xFFC9343E),
        count: 20,
        minSpeed: 18,
        maxSpeed: 80,
        gravity: -55,
      ));
      return;
    }

    triggerShake(6.5, 0.30);

    switch (type) {
      case ReactionType.electroShock:
      case ReactionType.superconductArc:
      case ReactionType.plasmaSpark:
        add(_ArcBoltComponent(
          start: hc,
          end: ec,
          color: const Color(0xFFFFF1A8),
          coreColor: const Color(0xFFE5B53A),
          jagged: true,
          thickness: 5.5,
        ));
        add(_ShockRing(center: ec, maxRadius: 92, color: recipe.color));
        add(_ParticleBurst(
          origin: ec,
          primary: const Color(0xFFFFF1A8),
          secondary: const Color(0xFF3A8FD6),
          count: 22,
        ));
        if (targetIndex < _enemies.length) _enemies[targetIndex].triggerHitFlash();
        // Chain Lightning jumping to secondary enemies!
        var prevPt = ec;
        for (var k = 0; k < secondaryEnemyIndices.length; k++) {
          final sIdx = secondaryEnemyIndices[k];
          final sc = _enemyCenterAt(sIdx);
          add(_ArcBoltComponent(
            start: prevPt,
            end: sc,
            color: const Color(0xFFFFF7C2),
            coreColor: const Color(0xFF3A8FD6),
            jagged: true,
            thickness: 4.8,
          ));
          add(_ShockRing(center: sc, maxRadius: 64, color: const Color(0xFFFFE57F)));
          if (sIdx < _enemies.length) _enemies[sIdx].triggerHitFlash();
          if (k < secondaryDamages.length && secondaryDamages[k] > 0) {
            add(_FloatingLabel(
              text: '-${secondaryDamages[k]} ⚡',
              start: Vector2(sc.x, sc.y - 26),
              color: const Color(0xFFFFE57F),
              fontSize: 15,
            ));
          }
          prevPt = sc;
        }
      case ReactionType.solidFreeze:
        add(_ShockRing(center: ec, maxRadius: 90, color: const Color(0xFF9BE7FF)));
        add(_ParticleBurst(
          origin: ec,
          primary: const Color(0xFF9BE7FF),
          secondary: const Color(0xFF3A8FD6),
          count: 24,
          gravity: 35,
        ));
        if (targetIndex < _enemies.length) _enemies[targetIndex].triggerHitFlash();
      case ReactionType.thermalShatter:
        // Shattering ice crystal shards burst!
        add(_ShockRing(center: ec, maxRadius: 108, color: const Color(0xFFFFB266)));
        add(_IceShatterBurst(origin: ec));
        add(_ParticleBurst(
          origin: ec,
          primary: const Color(0xFFFF6E2E),
          secondary: const Color(0xFFD8F6FF),
          count: 24,
          minSpeed: 65,
          maxSpeed: 175,
        ));
        if (targetIndex < _enemies.length) _enemies[targetIndex].triggerHitFlash();
      case ReactionType.hellfireBlast:
      case ReactionType.gasDetonation:
        add(_ParticleBurst(
          origin: ec,
          primary: recipe.color,
          secondary: const Color(0xFF8E5B32),
          count: 30,
          minSpeed: 55,
          maxSpeed: 170,
          gravity: -75,
        ));
        add(_ShockRing(center: ec, maxRadius: 120, color: recipe.color));
        if (targetIndex < _enemies.length) _enemies[targetIndex].triggerHitFlash();
        for (var k = 0; k < secondaryEnemyIndices.length; k++) {
          final sIdx = secondaryEnemyIndices[k];
          final sc = _enemyCenterAt(sIdx);
          add(_ParticleBurst(
            origin: sc,
            primary: recipe.color,
            secondary: const Color(0xFFFFAF4D),
            count: 16,
            gravity: -60,
          ));
          if (sIdx < _enemies.length) _enemies[sIdx].triggerHitFlash();
          if (k < secondaryDamages.length && secondaryDamages[k] > 0) {
            add(_FloatingLabel(
              text: '-${secondaryDamages[k]} 🔥',
              start: Vector2(sc.x, sc.y - 26),
              color: recipe.color,
              fontSize: 14.5,
            ));
          }
        }
      case ReactionType.corrosiveBile:
      case ReactionType.toxicMire:
        add(_ParticleBurst(
          origin: ec,
          primary: const Color(0xFF9EE04E),
          secondary: const Color(0xFF3A8FD6),
          count: 22,
          gravity: 145,
        ));
        add(_ShockRing(center: ec, maxRadius: 88, color: recipe.color));
        if (targetIndex < _enemies.length) _enemies[targetIndex].triggerHitFlash();
        for (final sIdx in secondaryEnemyIndices) {
          final sc = _enemyCenterAt(sIdx);
          add(_ParticleBurst(
            origin: sc,
            primary: const Color(0xFF74B33D),
            secondary: const Color(0xFF5DC47B),
            count: 12,
            gravity: -35,
          ));
          add(_FloatingLabel(
            text: '+☠ VEBA',
            start: Vector2(sc.x, sc.y - 24),
            color: const Color(0xFFC3F073),
            fontSize: 12,
          ));
        }
      case ReactionType.forbiddenResonance:
        add(_ArcBoltComponent(
          start: ec,
          end: hc,
          color: const Color(0xFFFF6B78),
          coreColor: const Color(0xFFB52B3B),
          jagged: false,
          thickness: 4.5,
        ));
        add(_ShockRing(center: ec, maxRadius: 90, color: const Color(0xFFFF6B78)));
      case ReactionType.extinguish:
      case ReactionType.washOff:
      case ReactionType.insulation:
      case ReactionType.frozenVenom:
        break;
    }

    if (isMasterSynthesis) {
      add(_TransmutationCircleFx(center: hc));
      add(
        _FloatingLabel(
          text: 'USTA SENTEZ! +10g',
          start: Vector2(size.x * 0.5, size.y * 0.14),
          color: const Color(0xFFF0D594),
          fontSize: 15,
          duration: 1.3,
        ),
      );
    }
  }

  void playBloodDistillFx(int targetIndex) {
    final hc = _heroCenter;
    final ec = _enemyCenterAt(targetIndex);
    add(_ParticleBurst(
      origin: hc,
      primary: const Color(0xFFB52B3B),
      secondary: const Color(0xFFFF6B78),
      count: 16,
      gravity: -40,
    ));
    add(_ArcBoltComponent(
      start: hc,
      end: ec,
      color: const Color(0xFFFF6B78),
      coreColor: const Color(0xFF4A0E17),
      jagged: false,
      thickness: 4.0,
    ));
    add(_FloatingLabel(
      text: 'KAN DAMITMA +1 ŞARJ',
      start: Vector2(size.x * 0.5, size.y * 0.24),
      color: const Color(0xFFFF6B78),
      fontSize: 13.5,
    ));
  }

  void playDotTickFx(int enemyIndex, {int burnDmg = 0, int poisonDmg = 0}) {
    final ec = _enemyCenterAt(enemyIndex);
    if (burnDmg > 0) {
      if (enemyIndex < _enemies.length) _enemies[enemyIndex].triggerHitFlash();
      add(_ParticleBurst(
        origin: ec,
        primary: const Color(0xFFE06528),
        secondary: const Color(0xFFFFAF4D),
        count: 12,
        gravity: -85,
      ));
      add(_FloatingLabel(
        text: '-$burnDmg 🔥',
        start: Vector2(ec.x - 14, ec.y - 24),
        color: const Color(0xFFFFAF4D),
        fontSize: 14,
      ));
    }
    if (poisonDmg > 0) {
      if (enemyIndex < _enemies.length) _enemies[enemyIndex].triggerHitFlash();
      add(_ParticleBurst(
        origin: ec,
        primary: const Color(0xFF74B33D),
        secondary: const Color(0xFFC3F073),
        count: 12,
        gravity: -40,
      ));
      add(_FloatingLabel(
        text: '-$poisonDmg ☠',
        start: Vector2(ec.x + 14, ec.y - 38),
        color: const Color(0xFFC3F073),
        fontSize: 14,
      ));
    }
  }

  void playEnemyDeathFx(int enemyIndex) {
    final ec = _enemyCenterAt(enemyIndex);
    add(_ParticleBurst(
      origin: ec,
      primary: const Color(0xFF47444F),
      secondary: const Color(0xFFE06528),
      count: 26,
      minSpeed: 30,
      maxSpeed: 120,
      gravity: -50,
    ));
    add(_ShockRing(center: ec, maxRadius: 72, color: const Color(0xFFC49B54)));
  }

  void playMagnumOpusFx() {
    triggerShake(9.5, 0.55);
    add(_TransmutationCircleFx(center: Vector2(size.x * 0.5, size.y * 0.52)));
    for (var i = 0; i < _enemies.length; i++) {
      if (!_enemies[i].isAlive) continue;
      _enemies[i].triggerHitFlash();
      add(_ShockRing(center: _enemyCenterAt(i), maxRadius: 115, color: const Color(0xFFF0D594)));
    }
    add(_FloatingLabel(
      text: 'BÜYÜK DÖNÜŞÜM!',
      start: Vector2(size.x * 0.5, size.y * 0.18),
      color: const Color(0xFFF0D594),
      fontSize: 18,
      duration: 1.35,
    ));
    _hero?.triggerLunge(1.3);
  }

  void playEnemyAttackFx({
    required int enemyIndex,
    required int hpLost,
    required int shieldBlocked,
    required int enemyShieldGained,
    int enemyHealed = 0,
    bool frozenSkipped = false,
  }) {
    final ec = _enemyCenterAt(enemyIndex);
    if (frozenSkipped) {
      add(_ShockRing(center: ec, maxRadius: 74, color: const Color(0xFF9BE7FF)));
      add(_FloatingLabel(
        text: 'DONDU!',
        start: Vector2(ec.x, ec.y - 32),
        color: const Color(0xFF9BE7FF),
        fontSize: 15,
      ));
      return;
    }

    if (hpLost > 0 || shieldBlocked > 0) {
      if (enemyIndex >= 0 && enemyIndex < _enemies.length) {
        _enemies[enemyIndex].triggerLunge(-1.0);
      }
      _hero?.triggerHitFlash();
      triggerShake(hpLost > 12 ? 8.0 : 4.5, 0.24);
      final hc = _heroCenter;
      if (hpLost > 0) {
        add(_ParticleBurst(
          origin: hc,
          primary: const Color(0xFFC9343E),
          secondary: const Color(0xFF4A0E17),
          count: 14,
        ));
        add(_FloatingLabel(
          text: '-$hpLost',
          start: Vector2(hc.x, hc.y - 30),
          color: const Color(0xFFFF6B78),
          fontSize: 18,
        ));
      }
      if (shieldBlocked > 0) {
        add(_FloatingLabel(
          text: 'Engel $shieldBlocked',
          start: Vector2(hc.x, hc.y - 50),
          color: const Color(0xFF7DC2D6),
          fontSize: 13,
        ));
      }
    }
    if (enemyShieldGained > 0) {
      add(_ShockRing(center: ec, maxRadius: 68, color: const Color(0xFFC49B54)));
      add(_FloatingLabel(
        text: '+$enemyShieldGained Zırh',
        start: Vector2(ec.x, ec.y - 32),
        color: const Color(0xFFF0D594),
        fontSize: 12.5,
      ));
    }
    if (enemyHealed > 0) {
      add(_FloatingLabel(
        text: '+$enemyHealed Can',
        start: Vector2(ec.x, ec.y - 48),
        color: const Color(0xFF9EE04E),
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
    canvas.save();
    canvas.clipRect(rect);

    if (bgSprite != null) {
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
    canvas.restore();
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

/// Animated 4-frame fighter with live continuous status particle systems
/// (Burning flames, Poison bubbles, Water droplets, Oil drips, Frozen prism,
/// Shocked lightning arcs, Cursed rune halo, Blighted spores) + TapCallbacks!
class _AnimatedFighter extends PositionComponent with TapCallbacks {
  _AnimatedFighter({
    required this.frames,
    required this.isHero,
    required this.enemyIndex,
    required this.fallbackColor,
    this.isBoss = false,
    this.onTapEnemy,
  }) : super(anchor: Anchor.bottomCenter, priority: 15);

  final List<Sprite> frames;
  final bool isHero;
  final int enemyIndex;
  final Color fallbackColor;
  final bool isBoss;
  final void Function(int)? onTapEnemy;

  Vector2 basePos = Vector2.zero();
  bool isAlive = true;
  bool isSelectedTarget = false;
  bool hasShield = false;
  bool isPoisoned = false;
  bool isBurning = false;
  bool isChilled = false;
  bool isSoaked = false;
  bool isOiled = false;
  bool isFrozen = false;
  bool isShocked = false;
  bool isCursed = false;
  bool isBlighted = false;
  bool isPhaseTwo = false;

  double _time = 0.0;
  double _frameTimer = 0.0;
  int _frameIndex = 0;
  double _lungeTimer = 0.0;
  double _lungeDir = 0.0;
  double _hitFlash = 0.0;
  double _deathFade = 1.0;

  // Live continuous local status motes: (xFrac, yFrac, vy, r, life, maxLife, kind)
  final List<(double, double, double, double, double, double, int)> _statusMotes = [];
  double _emitTimer = 0.0;
  final Random _rng = Random();

  @override
  void onTapDown(TapDownEvent event) {
    if (!isHero && isAlive && onTapEnemy != null) {
      onTapEnemy!(enemyIndex);
    }
  }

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
    _time += dt;

    if (!isAlive) {
      _deathFade = max(0.0, _deathFade - dt * 2.4);
      return;
    }
    _deathFade = 1.0;

    if (!isFrozen) {
      _frameTimer += dt;
      if (_frameTimer >= 0.22) {
        _frameTimer = 0.0;
        _frameIndex = (_frameIndex + 1) % 4;
      }
    }
    if (_lungeTimer > 0) {
      _lungeTimer = max(0.0, _lungeTimer - dt);
      final t = sin((_lungeTimer / 0.28) * pi);
      position.setValues(basePos.x + _lungeDir * 28.0 * t, basePos.y - 5.0 * t);
    } else {
      position.setFrom(basePos);
    }
    if (_hitFlash > 0) {
      _hitFlash = max(0.0, _hitFlash - dt);
    }

    // Emit live continuous status particles!
    // kind: 0=burn, 1=poison, 2=soaked, 3=oiled, 4=chill, 5=blight
    _emitTimer += dt;
    if (_emitTimer >= 0.12) {
      _emitTimer = 0.0;
      if (isBurning) {
        _statusMotes.add((0.24 + _rng.nextDouble() * 0.52, 0.78, -0.58, 4.0 + _rng.nextDouble() * 3.0, 0.65, 0.65, 0));
      }
      if (isPoisoned) {
        _statusMotes.add((0.22 + _rng.nextDouble() * 0.56, 0.72, -0.34, 3.2 + _rng.nextDouble() * 3.2, 0.85, 0.85, 1));
      }
      if (isSoaked) {
        _statusMotes.add((0.22 + _rng.nextDouble() * 0.56, 0.22, 0.72, 2.8 + _rng.nextDouble() * 1.6, 0.58, 0.58, 2));
      }
      if (isOiled) {
        _statusMotes.add((0.28 + _rng.nextDouble() * 0.44, 0.34, 0.38, 3.5 + _rng.nextDouble() * 2.0, 0.75, 0.75, 3));
      }
      if (isChilled && !isFrozen) {
        _statusMotes.add((0.20 + _rng.nextDouble() * 0.60, 0.26, 0.22, 2.8 + _rng.nextDouble() * 1.8, 0.80, 0.80, 4));
      }
      if (isBlighted) {
        _statusMotes.add((0.18 + _rng.nextDouble() * 0.64, 0.55, -0.20, 2.5 + _rng.nextDouble() * 1.6, 0.90, 0.90, 5));
      }
      if (_statusMotes.length > 36) {
        _statusMotes.removeRange(0, _statusMotes.length - 36);
      }
    }

    for (var i = _statusMotes.length - 1; i >= 0; i--) {
      var (xf, yf, vy, r, life, maxLife, kind) = _statusMotes[i];
      life -= dt;
      if (life <= 0) {
        _statusMotes.removeAt(i);
        continue;
      }
      yf += vy * dt;
      xf += sin(_time * 5 + i) * 0.04 * dt;
      _statusMotes[i] = (xf, yf, vy, r, life, maxLife, kind);
    }
  }

  @override
  void render(Canvas canvas) {
    if (_deathFade <= 0.01) return;
    final cx = size.x * 0.5;
    final cy = size.y * 0.5;

    // 1. Target Selection Reticle (for multi-enemy targeting!)
    if (isSelectedTarget) {
      final pulse = 0.7 + 0.3 * sin(_time * 6.0);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, size.y * 0.92),
          width: size.x * 0.82,
          height: size.y * 0.18,
        ),
        Paint()
          ..color = Color.fromRGBO(240, 213, 148, 0.32 * pulse),
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, size.y * 0.92),
          width: size.x * 0.86,
          height: size.y * 0.20,
        ),
        Paint()
          ..color = Color.fromRGBO(255, 175, 77, 0.92 * pulse)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
      // Floating crimson target chevron above head
      final bobY = sin(_time * 7.0) * 3.0;
      final tri = Path()
        ..moveTo(cx, -4 + bobY)
        ..lineTo(cx - 7, -14 + bobY)
        ..lineTo(cx + 7, -14 + bobY)
        ..close();
      canvas.drawPath(tri, Paint()..color = const Color(0xFFFFAF4D));
    }

    // 2. Rotating Occult Rune Halo behind Cursed enemies
    if (isCursed) {
      canvas.save();
      canvas.translate(cx, cy);
      canvas.rotate(_time * 1.1);
      final p = Paint()
        ..color = const Color(0x99FF6B78)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8;
      canvas.drawCircle(Offset.zero, size.x * 0.44, p);
      for (var k = 0; k < 6; k++) {
        final a = k * (pi / 3);
        canvas.drawCircle(
          Offset(cos(a) * size.x * 0.44, sin(a) * size.x * 0.44),
          2.6,
          Paint()..color = const Color(0xCC8AE0C8),
        );
      }
      canvas.restore();
    }

    // 3. Water puddle ripple beneath Soaked enemies
    if (isSoaked) {
      final rFrac = (_time * 0.9) % 1.0;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, size.y * 0.93),
          width: size.x * (0.45 + 0.35 * rFrac),
          height: size.y * (0.09 + 0.08 * rFrac),
        ),
        Paint()
          ..color = Color.fromRGBO(58, 143, 214, (1.0 - rFrac) * 0.7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    }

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

    // 4. Main 4-frame sprite
    Paint? overridePaint;
    if (_hitFlash > 0) {
      overridePaint = Paint()
        ..colorFilter = const ColorFilter.mode(
          Color(0xBBFFFFFF),
          BlendMode.srcATop,
        );
    } else if (_deathFade < 1.0) {
      overridePaint = Paint()..color = Color.fromRGBO(255, 255, 255, _deathFade);
    } else if (isFrozen) {
      overridePaint = Paint()
        ..colorFilter = const ColorFilter.mode(
          Color(0x559BE7FF),
          BlendMode.srcATop,
        );
    } else if (isOiled) {
      overridePaint = Paint()
        ..colorFilter = const ColorFilter.mode(
          Color(0x4D3D220D),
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
        Paint()..color = fallbackColor.withValues(alpha: _deathFade),
      );
    }

    // 5. Render live continuous status particle motes on top of fighter!
    for (final (xf, yf, _, r, life, maxLife, kind) in _statusMotes) {
      final a = (life / maxLife).clamp(0.0, 1.0);
      final pt = Offset(xf * size.x, yf * size.y);
      switch (kind) {
        case 0: // Burning flame tongue
          final flame = Path()
            ..moveTo(pt.dx, pt.dy - r * 1.8)
            ..quadraticBezierTo(pt.dx + r, pt.dy, pt.dx, pt.dy + r * 0.9)
            ..quadraticBezierTo(pt.dx - r, pt.dy, pt.dx, pt.dy - r * 1.8);
          canvas.drawPath(
            flame,
            Paint()..color = const Color(0xFFE06528).withValues(alpha: a * 0.9),
          );
          canvas.drawCircle(
            pt,
            r * 0.45,
            Paint()..color = const Color(0xFFFFE57F).withValues(alpha: a),
          );
        case 1: // Poison acid bubble
          canvas.drawCircle(
            pt,
            r,
            Paint()..color = const Color(0xFF74B33D).withValues(alpha: a * 0.55),
          );
          canvas.drawCircle(
            pt,
            r,
            Paint()
              ..color = const Color(0xFFC3F073).withValues(alpha: a * 0.95)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2,
          );
        case 2: // Water droplet
          canvas.drawOval(
            Rect.fromCenter(center: pt, width: r * 1.1, height: r * 1.9),
            Paint()..color = const Color(0xFFAEE0FF).withValues(alpha: a * 0.85),
          );
        case 3: // Oil viscous drip
          canvas.drawOval(
            Rect.fromCenter(center: pt, width: r * 1.2, height: r * 1.7),
            Paint()..color = const Color(0xFF5C3518).withValues(alpha: a * 0.9),
          );
        case 4: // Frost snow crystal diamond
          final dia = Path()
            ..moveTo(pt.dx, pt.dy - r)
            ..lineTo(pt.dx + r, pt.dy)
            ..lineTo(pt.dx, pt.dy + r)
            ..lineTo(pt.dx - r, pt.dy)
            ..close();
          canvas.drawPath(
            dia,
            Paint()..color = const Color(0xFFD8F6FF).withValues(alpha: a * 0.85),
          );
        case 5: // Blight spore mote
          canvas.drawCircle(
            pt,
            r,
            Paint()..color = const Color(0xFF3E8273).withValues(alpha: a * 0.85),
          );
      }
    }

    // 6. Live crackling electric arcs around Shocked enemies!
    if (isShocked) {
      final arcPath = Path();
      final phase = (_time * 16).floor();
      final r = size.x * 0.36;
      for (var seg = 0; seg <= 5; seg++) {
        final ang = (seg / 5.0) * pi * 1.4 + (phase % 7) * 0.9;
        final jitter = ((seg + phase) % 2 == 0 ? 5.0 : -5.0);
        final px = cx + cos(ang) * (r + jitter);
        final py = cy + sin(ang) * (r + jitter);
        if (seg == 0) {
          arcPath.moveTo(px, py);
        } else {
          arcPath.lineTo(px, py);
        }
      }
      canvas.drawPath(
        arcPath,
        Paint()
          ..color = const Color(0xEEFFF5A8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round,
      );
    }

    // 7. Frosted Ice Crystal Prism encasing Frozen enemies!
    if (isFrozen) {
      final icePath = Path()
        ..moveTo(cx, cy - size.y * 0.45)
        ..lineTo(cx + size.x * 0.34, cy - size.y * 0.14)
        ..lineTo(cx + size.x * 0.30, cy + size.y * 0.38)
        ..lineTo(cx, cy + size.y * 0.45)
        ..lineTo(cx - size.x * 0.30, cy + size.y * 0.38)
        ..lineTo(cx - size.x * 0.34, cy - size.y * 0.14)
        ..close();
      canvas.drawPath(icePath, Paint()..color = const Color(0x3D9BE7FF));
      canvas.drawPath(
        icePath,
        Paint()
          ..color = const Color(0xEECCF5FF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
      canvas.drawLine(
        Offset(cx - size.x * 0.16, cy - size.y * 0.25),
        Offset(cx + size.x * 0.12, cy + size.y * 0.18),
        Paint()
          ..color = const Color(0xAAFFFFFF)
          ..strokeWidth = 1.6,
      );
    }

    // 8. Shield dome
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

/// Parabolic spinning thrown glass alchemy flask flying from Hero to Enemy!
class _ThrownFlaskComponent extends Component {
  _ThrownFlaskComponent({
    required this.start,
    required this.end,
    required this.liquidColor,
    required this.glowColor,
  }) : super(priority: 35);

  final Vector2 start;
  final Vector2 end;
  final Color liquidColor;
  final Color glowColor;
  double _t = 0.0;
  static const double _dur = 0.24;

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    if (_t >= _dur) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final p = (_t / _dur).clamp(0.0, 1.0);
    final x = start.x + (end.x - start.x) * p;
    final arcY = sin(p * pi) * 52.0;
    final y = start.y + (end.y - start.y) * p - arcY;

    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(p * pi * 3.0);

    // Soft glowing trail halo
    canvas.drawCircle(
      Offset.zero,
      13,
      Paint()..color = glowColor.withValues(alpha: 0.38),
    );
    // Bulbous dark flask silhouette with glowing potion liquid
    canvas.drawCircle(
      const Offset(0, 2),
      8,
      Paint()..color = liquidColor,
    );
    canvas.drawCircle(
      const Offset(0, 2),
      8,
      Paint()
        ..color = const Color(0xFF0D0C0F)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
    canvas.drawRect(
      const Rect.fromLTWH(-3, -10, 6, 5),
      Paint()..color = const Color(0xFFC49B54),
    );
    canvas.restore();
  }
}

/// Shattering translucent ice shards for Thermal Shatter!
class _IceShatterBurst extends Component {
  _IceShatterBurst({required Vector2 origin}) : super(priority: 34) {
    final rng = Random();
    for (var i = 0; i < 12; i++) {
      final a = rng.nextDouble() * pi * 2;
      final spd = 70 + rng.nextDouble() * 120;
      _shards.add((
        origin.clone(),
        Vector2(cos(a) * spd, sin(a) * spd - 40),
        rng.nextDouble() * pi,
        4.5 + rng.nextDouble() * 4.5,
        0.55,
      ));
    }
  }

  final List<(Vector2, Vector2, double, double, double)> _shards = [];

  @override
  void update(double dt) {
    super.update(dt);
    var alive = 0;
    for (var i = 0; i < _shards.length; i++) {
      var (pos, vel, rot, sz, life) = _shards[i];
      if (life <= 0) continue;
      life -= dt;
      vel.y += 220 * dt;
      pos.addScaled(vel, dt);
      rot += 9 * dt;
      _shards[i] = (pos, vel, rot, sz, life);
      if (life > 0) alive++;
    }
    if (alive == 0) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    for (final (pos, _, rot, sz, life) in _shards) {
      if (life <= 0) continue;
      final a = (life / 0.55).clamp(0.0, 1.0);
      canvas.save();
      canvas.translate(pos.x, pos.y);
      canvas.rotate(rot);
      final tri = Path()
        ..moveTo(0, -sz)
        ..lineTo(sz * 0.7, sz * 0.8)
        ..lineTo(-sz * 0.7, sz * 0.4)
        ..close();
      canvas.drawPath(
        tri,
        Paint()..color = const Color(0xFFCCF5FF).withValues(alpha: a),
      );
      canvas.restore();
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
  double _life = 0.30;
  final Random _rng = Random();

  @override
  void update(double dt) {
    super.update(dt);
    _life -= dt;
    if (_life <= 0) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final alpha = (_life / 0.30).clamp(0.0, 1.0);
    final path = Path()..moveTo(start.x, start.y);
    if (jagged) {
      const segs = 6;
      for (var i = 1; i < segs; i++) {
        final t = i / segs;
        final mx = start.x + (end.x - start.x) * t + (_rng.nextDouble() * 22 - 11);
        final my = start.y + (end.y - start.y) * t + (_rng.nextDouble() * 22 - 11);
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
      canvas.drawCircle(
        Offset(pos.x, pos.y),
        r * a,
        Paint()..color = col.withValues(alpha: a),
      );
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
    canvas.drawPath(
      tri,
      stroke..color = const Color(0xFFFF6E2E).withValues(alpha: alpha),
    );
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
    this.duration = 0.95,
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
    final alpha = (1.0 - (_t / duration)).clamp(0.0, 1.0);
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
          color: color.withValues(alpha: alpha),
          shadows: [
            Shadow(
              color: const Color(0xFF0D0C0F).withValues(alpha: alpha),
              blurRadius: 4,
              offset: const Offset(1, 1),
            ),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(_pos.x - tp.width * 0.5, _pos.y - tp.height * 0.5));
  }
}
