import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

enum DarkSfx {
  select('assets/audio/sfx_select.wav', 0.55),
  brewChain('assets/audio/sfx_brew_chain.wav', 0.65),
  steam('assets/audio/sfx_steam.wav', 0.72),
  acid('assets/audio/sfx_acid.wav', 0.75),
  lightning('assets/audio/sfx_lightning.wav', 0.78),
  frost('assets/audio/sfx_frost.wav', 0.65),
  voidFx('assets/audio/sfx_void.wav', 0.75),
  merge('assets/audio/sfx_merge.wav', 0.78),
  magnum('assets/audio/sfx_magnum.wav', 0.85),
  enemyHit('assets/audio/sfx_enemy_hit.wav', 0.72),
  win('assets/audio/sfx_win.wav', 0.82),
  lose('assets/audio/sfx_lose.wav', 0.82),
  splash('assets/audio/sfx_splash.wav', 0.72),
  extinguish('assets/audio/sfx_extinguish.wav', 0.76),
  shatter('assets/audio/sfx_shatter.wav', 0.78);

  const DarkSfx(this.bundlePath, this.volume);
  final String bundlePath;
  final double volume;

  String get assetSourcePath => bundlePath.replaceFirst('assets/', '');
}

/// Pooled sound player that preloads all 15 WAV effects into RAM as BytesSource
/// so Android, iOS, and Web play instantaneously with zero network failures.
class SoundManager {
  SoundManager({
    bool muted = false,
    this.enabled = true,
  }) {
    _muted = muted;
  }

  late bool _muted;
  final bool enabled;
  final Map<DarkSfx, Uint8List> _cache = {};
  final List<AudioPlayer> _pool = [];
  int _poolIdx = 0;

  bool get isMuted => _muted;

  void setMuted(bool muted) => _muted = muted;

  Future<void> preloadAll() async {
    if (!enabled) return;
    for (final sfx in DarkSfx.values) {
      try {
        final data = await rootBundle.load(sfx.bundlePath);
        _cache[sfx] = data.buffer.asUint8List();
      } catch (_) {}
    }
  }

  AudioPlayer _next() {
    if (_pool.length < 6) {
      final p = AudioPlayer();
      p.setReleaseMode(ReleaseMode.stop);
      _pool.add(p);
      return p;
    }
    _poolIdx = (_poolIdx + 1) % _pool.length;
    return _pool[_poolIdx];
  }

  Future<void> play(DarkSfx sfx) async {
    if (!enabled || _muted) return;
    try {
      final player = _next();
      await player.setVolume(sfx.volume);
      final bytes = _cache[sfx];
      if (bytes != null) {
        await player.play(BytesSource(bytes, mimeType: 'audio/wav'));
      } else {
        await player.play(AssetSource(sfx.assetSourcePath));
      }
    } catch (_) {}
  }

  Future<void> playById(String sfxId) async {
    final sfx = switch (sfxId) {
      'steam' => DarkSfx.steam,
      'acid' => DarkSfx.acid,
      'lightning' => DarkSfx.lightning,
      'frost' => DarkSfx.frost,
      'void' => DarkSfx.voidFx,
      'splash' => DarkSfx.splash,
      'extinguish' => DarkSfx.extinguish,
      'shatter' => DarkSfx.shatter,
      _ => DarkSfx.brewChain,
    };
    await play(sfx);
  }

  Future<void> dispose() async {
    for (final p in _pool) {
      try {
        await p.dispose();
      } catch (_) {}
    }
    _pool.clear();
  }
}
