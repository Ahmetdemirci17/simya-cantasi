import 'dart:ui';

enum DifficultyTier {
  apprentice,
  alchemist,
  forbiddenMaster,
  eclipse,
}

class DifficultyConfig {
  const DifficultyConfig({
    required this.tier,
    required this.id,
    required this.roman,
    required this.nameTr,
    required this.taglineTr,
    required this.ruleSummaryTr,
    required this.startingHp,
    required this.baseAether,
    required this.firstTurnBonusAether,
    required this.enemyHpMultiplier,
    required this.enemyDmgMultiplier,
    required this.goldMultiplier,
    required this.scoreMultiplier,
    required this.showRecipeHints,
    required this.enablesAshSeal,
    required this.startsWithCursedTile,
    required this.bossPhaseTwoEnabled,
    required this.sealLabelTr,
    required this.accentColor,
  });

  final DifficultyTier tier;
  final String id;
  final String roman;
  final String nameTr;
  final String taglineTr;
  final String ruleSummaryTr;
  final int startingHp;
  final int baseAether;
  final int firstTurnBonusAether;
  final double enemyHpMultiplier;
  final double enemyDmgMultiplier;
  final double goldMultiplier;
  final double scoreMultiplier;
  final bool showRecipeHints;
  final bool enablesAshSeal;
  final bool startsWithCursedTile;
  final bool bossPhaseTwoEnabled;
  final String sealLabelTr;
  final Color accentColor;
}

class DifficultyCatalog {
  DifficultyCatalog._();

  static const List<DifficultyConfig> all = [
    DifficultyConfig(
      tier: DifficultyTier.apprentice,
      id: 'apprentice',
      roman: 'I',
      nameTr: 'Çırak',
      taglineTr: 'İlk Damıtma',
      ruleSummaryTr: '80 Can • İlk tur 4 Eter • +%35 Altın • İpuçları açık',
      startingHp: 80,
      baseAether: 3,
      firstTurnBonusAether: 1,
      enemyHpMultiplier: 0.85,
      enemyDmgMultiplier: 0.85,
      goldMultiplier: 1.35,
      scoreMultiplier: 1.0,
      showRecipeHints: true,
      enablesAshSeal: false,
      startsWithCursedTile: false,
      bossPhaseTwoEnabled: false,
      sealLabelTr: 'Çırak Mührü',
      accentColor: Color(0xFF74B33D),
    ),
    DifficultyConfig(
      tier: DifficultyTier.alchemist,
      id: 'alchemist',
      roman: 'II',
      nameTr: 'Simyacı',
      taglineTr: 'Standart İniş',
      ruleSummaryTr: '65 Can • 3 Eter • Dengeli 3 Bölüm / 12 aşama',
      startingHp: 65,
      baseAether: 3,
      firstTurnBonusAether: 0,
      enemyHpMultiplier: 1.0,
      enemyDmgMultiplier: 1.0,
      goldMultiplier: 1.0,
      scoreMultiplier: 1.25,
      showRecipeHints: true,
      enablesAshSeal: false,
      startsWithCursedTile: false,
      bossPhaseTwoEnabled: false,
      sealLabelTr: 'Simyacı Mührü',
      accentColor: Color(0xFFC49B54),
    ),
    DifficultyConfig(
      tier: DifficultyTier.forbiddenMaster,
      id: 'forbidden_master',
      roman: 'III',
      nameTr: 'Yasak Üstat',
      taglineTr: 'Kül Mührü',
      ruleSummaryTr:
          '55 Can • Düşman ×1.25 • Elit/Boss 3 turda bir karo mühürler!',
      startingHp: 55,
      baseAether: 3,
      firstTurnBonusAether: 0,
      enemyHpMultiplier: 1.25,
      enemyDmgMultiplier: 1.15,
      goldMultiplier: 1.0,
      scoreMultiplier: 1.6,
      showRecipeHints: false,
      enablesAshSeal: true,
      startsWithCursedTile: false,
      bossPhaseTwoEnabled: false,
      sealLabelTr: 'Yasak Üstat Mührü',
      accentColor: Color(0xFFE06528),
    ),
    DifficultyConfig(
      tier: DifficultyTier.eclipse,
      id: 'eclipse',
      roman: 'IV',
      nameTr: 'Karanlık Tutulma',
      taglineTr: 'İki Fazlı Kıyamet',
      ruleSummaryTr:
          '50 Can • Düşman ×1.45 • 1 Lanetli Karo • 2 Fazlı Boss • 2× Skor',
      startingHp: 50,
      baseAether: 3,
      firstTurnBonusAether: 0,
      enemyHpMultiplier: 1.45,
      enemyDmgMultiplier: 1.35,
      goldMultiplier: 1.15,
      scoreMultiplier: 2.0,
      showRecipeHints: false,
      enablesAshSeal: true,
      startsWithCursedTile: true,
      bossPhaseTwoEnabled: true,
      sealLabelTr: 'Tutulma Tacı',
      accentColor: Color(0xFFB52B3B),
    ),
  ];

  static DifficultyConfig byTier(DifficultyTier tier) =>
      all.firstWhere((c) => c.tier == tier);

  static DifficultyConfig byId(String id) =>
      all.firstWhere((c) => c.id == id, orElse: () => all[1]);
}
