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
    required this.startingGold,
    required this.baseAether,
    required this.baseRerollCost,
    required this.enemyHpMultiplier,
    required this.enemyDmgMultiplier,
    required this.goldMultiplier,
    required this.scoreMultiplier,
    required this.showAntiSynergyWarnings,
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
  final int startingGold;
  final int baseAether;
  final int baseRerollCost;
  final double enemyHpMultiplier;
  final double enemyDmgMultiplier;
  final double goldMultiplier;
  final double scoreMultiplier;
  final bool showAntiSynergyWarnings;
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
      ruleSummaryTr: '85 Can • 3 Hak • 60g • Reroll 5g • Tüm uyarılar açık',
      startingHp: 85,
      startingGold: 60,
      baseAether: 3,
      baseRerollCost: 5,
      enemyHpMultiplier: 0.85,
      enemyDmgMultiplier: 0.80,
      goldMultiplier: 1.25,
      scoreMultiplier: 1.0,
      showAntiSynergyWarnings: true,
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
      ruleSummaryTr: '70 Can • 3 Hak • 45g • Reroll 10g • Dengeli zaaf & kombo',
      startingHp: 70,
      startingGold: 45,
      baseAether: 3,
      baseRerollCost: 10,
      enemyHpMultiplier: 1.0,
      enemyDmgMultiplier: 1.0,
      goldMultiplier: 1.0,
      scoreMultiplier: 1.25,
      showAntiSynergyWarnings: true,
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
          '60 Can • Düşman ×1.20 • Uyarılar GİZLİ • 3 turda bir Kül Mührü',
      startingHp: 60,
      startingGold: 40,
      baseAether: 3,
      baseRerollCost: 10,
      enemyHpMultiplier: 1.20,
      enemyDmgMultiplier: 1.18,
      goldMultiplier: 0.95,
      scoreMultiplier: 1.6,
      showAntiSynergyWarnings: false,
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
          '55 Can • Düşman ×1.38 • Lanetli Karo • 2 Fazlı Zaaf Değiştiren Boss',
      startingHp: 55,
      startingGold: 35,
      baseAether: 3,
      baseRerollCost: 12,
      enemyHpMultiplier: 1.38,
      enemyDmgMultiplier: 1.32,
      goldMultiplier: 1.05,
      scoreMultiplier: 2.0,
      showAntiSynergyWarnings: false,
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
