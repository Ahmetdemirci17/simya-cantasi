import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/alchemy_models.dart';
import '../models/difficulty_config.dart';

class PlayerProgress {
  const PlayerProgress({
    required this.clearedDifficultyIds,
    required this.bestScoreByDifficulty,
    required this.discoveredReactionIds,
    required this.muted,
  });

  final Set<String> clearedDifficultyIds;
  final Map<String, int> bestScoreByDifficulty;
  final Set<String> discoveredReactionIds;
  final bool muted;

  bool isDifficultyCleared(DifficultyTier tier) =>
      clearedDifficultyIds.contains(DifficultyCatalog.byTier(tier).id);

  int bestScoreFor(DifficultyTier tier) =>
      bestScoreByDifficulty[DifficultyCatalog.byTier(tier).id] ?? 0;

  bool isReactionDiscovered(ReactionType type) =>
      discoveredReactionIds.contains(ReactionCatalog.byType(type).id);

  int get totalCrowns => clearedDifficultyIds.length;
}

class ProgressRepository {
  ProgressRepository(this._prefs);

  static const _kCleared = 'sc_cleared_diffs';
  static const _kDiscovered = 'sc_discovered_reactions';
  static const _kMuted = 'sc_muted';
  static String _kBestScore(String diffId) => 'sc_best_$diffId';

  final SharedPreferences _prefs;

  static Future<ProgressRepository> create() async {
    final prefs = await SharedPreferences.getInstance();
    return ProgressRepository(prefs);
  }

  PlayerProgress load() {
    final cleared = (_prefs.getStringList(_kCleared) ?? const []).toSet();
    final discovered = (_prefs.getStringList(_kDiscovered) ?? const []).toSet();
    final scores = <String, int>{};
    for (final cfg in DifficultyCatalog.all) {
      scores[cfg.id] = _prefs.getInt(_kBestScore(cfg.id)) ?? 0;
    }
    return PlayerProgress(
      clearedDifficultyIds: cleared,
      bestScoreByDifficulty: scores,
      discoveredReactionIds: discovered,
      muted: _prefs.getBool(_kMuted) ?? false,
    );
  }

  Future<PlayerProgress> recordRunVictory({
    required DifficultyTier tier,
    required int score,
  }) async {
    final cfg = DifficultyCatalog.byTier(tier);
    final cleared = (_prefs.getStringList(_kCleared) ?? const []).toSet()
      ..add(cfg.id);
    await _prefs.setStringList(_kCleared, cleared.toList());

    final prev = _prefs.getInt(_kBestScore(cfg.id)) ?? 0;
    await _prefs.setInt(_kBestScore(cfg.id), max(prev, score));
    return load();
  }

  Future<PlayerProgress> recordScore({
    required DifficultyTier tier,
    required int score,
  }) async {
    final cfg = DifficultyCatalog.byTier(tier);
    final prev = _prefs.getInt(_kBestScore(cfg.id)) ?? 0;
    if (score > prev) {
      await _prefs.setInt(_kBestScore(cfg.id), score);
    }
    return load();
  }

  Future<PlayerProgress> recordDiscoveredReactions(
    Iterable<ReactionType> reactions,
  ) async {
    final existing =
        (_prefs.getStringList(_kDiscovered) ?? const []).toSet();
    for (final r in reactions) {
      if (r != ReactionType.resonance) {
        existing.add(ReactionCatalog.byType(r).id);
      }
    }
    await _prefs.setStringList(_kDiscovered, existing.toList());
    return load();
  }

  Future<PlayerProgress> setMuted(bool muted) async {
    await _prefs.setBool(_kMuted, muted);
    return load();
  }
}
