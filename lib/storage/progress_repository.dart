import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/achievement_models.dart';
import '../models/alchemy_models.dart';
import '../models/difficulty_config.dart';
import '../models/run_models.dart';

class PlayerProgress {
  const PlayerProgress({
    required this.clearedDifficultyIds,
    required this.bestScoreByDifficulty,
    required this.discoveredReactionIds,
    required this.unlockedAchievementKeys,
    required this.bestEndlessAct,
    required this.dailyBestScores,
    required this.tutorialCompleted,
    required this.muted,
    required this.musicMuted,
    required this.hapticsEnabled,
    required this.hasSavedRun,
  });

  final Set<String> clearedDifficultyIds;
  final Map<String, int> bestScoreByDifficulty;
  final Set<String> discoveredReactionIds;
  final Set<String> unlockedAchievementKeys;
  final int bestEndlessAct;
  final Map<String, int> dailyBestScores;
  final bool tutorialCompleted;
  final bool muted;
  final bool musicMuted;
  final bool hapticsEnabled;
  final bool hasSavedRun;

  bool isDifficultyCleared(DifficultyTier tier) =>
      clearedDifficultyIds.contains(DifficultyCatalog.byTier(tier).id);

  int bestScoreFor(DifficultyTier tier) =>
      bestScoreByDifficulty[DifficultyCatalog.byTier(tier).id] ?? 0;

  bool isReactionDiscovered(ReactionType type) =>
      discoveredReactionIds.contains(ReactionCatalog.byType(type).id);

  bool isAchievementUnlocked(AchievementId id) =>
      unlockedAchievementKeys.contains(AchievementCatalog.byId(id).key);

  int dailyBestFor(String dateKey) => dailyBestScores[dateKey] ?? 0;

  int get totalCrowns => clearedDifficultyIds.length;
}

class ProgressRepository {
  ProgressRepository(this._prefs);

  static const _kCleared = 'sc_cleared_diffs';
  static const _kDiscovered = 'sc_discovered_reactions';
  static const _kAchievements = 'sc_achievements_v3';
  static const _kBestEndless = 'sc_best_endless_act';
  static const _kDailyScores = 'sc_daily_scores_json';
  static const _kTutorialDone = 'sc_tutorial_done';
  static const _kMuted = 'sc_muted';
  static const _kMusicMuted = 'sc_music_muted';
  static const _kHaptics = 'sc_haptics_enabled';
  static const _kActiveRun = 'sc_active_run_v3';
  static String _kBestScore(String diffId) => 'sc_best_$diffId';

  final SharedPreferences _prefs;

  static Future<ProgressRepository> create() async {
    final prefs = await SharedPreferences.getInstance();
    return ProgressRepository(prefs);
  }

  PlayerProgress load() {
    final cleared = (_prefs.getStringList(_kCleared) ?? const []).toSet();
    final discovered = (_prefs.getStringList(_kDiscovered) ?? const []).toSet();
    final achievements =
        (_prefs.getStringList(_kAchievements) ?? const []).toSet();
    final scores = <String, int>{};
    for (final cfg in DifficultyCatalog.all) {
      scores[cfg.id] = _prefs.getInt(_kBestScore(cfg.id)) ?? 0;
    }

    final dailyScores = <String, int>{};
    final rawDaily = _prefs.getString(_kDailyScores);
    if (rawDaily != null) {
      try {
        final decoded = jsonDecode(rawDaily) as Map<String, dynamic>;
        for (final entry in decoded.entries) {
          if (entry.value is int) {
            dailyScores[entry.key] = entry.value as int;
          }
        }
      } catch (_) {}
    }

    return PlayerProgress(
      clearedDifficultyIds: cleared,
      bestScoreByDifficulty: scores,
      discoveredReactionIds: discovered,
      unlockedAchievementKeys: achievements,
      bestEndlessAct: _prefs.getInt(_kBestEndless) ?? 0,
      dailyBestScores: dailyScores,
      tutorialCompleted: _prefs.getBool(_kTutorialDone) ?? false,
      muted: _prefs.getBool(_kMuted) ?? false,
      musicMuted: _prefs.getBool(_kMusicMuted) ?? false,
      hapticsEnabled: _prefs.getBool(_kHaptics) ?? true,
      hasSavedRun: (_prefs.getString(_kActiveRun) ?? '').isNotEmpty,
    );
  }

  Future<void> saveActiveRun(RunState run) async {
    final payload = jsonEncode(run.toJson());
    await _prefs.setString(_kActiveRun, payload);
  }

  RunState? loadActiveRun() {
    final raw = _prefs.getString(_kActiveRun);
    if (raw == null || raw.isEmpty) return null;
    try {
      return RunState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> clearActiveRun() async {
    await _prefs.remove(_kActiveRun);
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

  Future<PlayerProgress> recordEndlessAct(int act) async {
    final prev = _prefs.getInt(_kBestEndless) ?? 0;
    if (act > prev) {
      await _prefs.setInt(_kBestEndless, act);
    }
    return load();
  }

  Future<PlayerProgress> recordDailyScore(String dateKey, int score) async {
    final current = Map<String, int>.of(load().dailyBestScores);
    final prev = current[dateKey] ?? 0;
    if (score > prev) {
      current[dateKey] = score;
      await _prefs.setString(_kDailyScores, jsonEncode(current));
    }
    return load();
  }

  Future<List<AchievementSpec>> unlockAchievements(
    Iterable<AchievementId> ids,
  ) async {
    final existing =
        (_prefs.getStringList(_kAchievements) ?? const []).toSet();
    final newlyUnlocked = <AchievementSpec>[];
    for (final id in ids) {
      final spec = AchievementCatalog.byId(id);
      if (existing.add(spec.key)) {
        newlyUnlocked.add(spec);
      }
    }
    if (newlyUnlocked.isNotEmpty) {
      await _prefs.setStringList(_kAchievements, existing.toList());
    }
    return newlyUnlocked;
  }

  Future<PlayerProgress> recordDiscoveredReactions(
    Iterable<ReactionType> reactions,
  ) async {
    final existing =
        (_prefs.getStringList(_kDiscovered) ?? const []).toSet();
    for (final r in reactions) {
      existing.add(ReactionCatalog.byType(r).id);
    }
    await _prefs.setStringList(_kDiscovered, existing.toList());
    return load();
  }

  Future<PlayerProgress> setTutorialCompleted(bool completed) async {
    await _prefs.setBool(_kTutorialDone, completed);
    return load();
  }

  Future<PlayerProgress> setMuted(bool muted) async {
    await _prefs.setBool(_kMuted, muted);
    return load();
  }

  Future<PlayerProgress> setMusicMuted(bool muted) async {
    await _prefs.setBool(_kMusicMuted, muted);
    return load();
  }

  Future<PlayerProgress> setHapticsEnabled(bool enabled) async {
    await _prefs.setBool(_kHaptics, enabled);
    return load();
  }
}
