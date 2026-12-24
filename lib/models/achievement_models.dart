import 'dart:ui';

import 'difficulty_config.dart';

enum AchievementId {
  firstSpark,
  masterChemist,
  grandSynthesis,
  glassCollector,
  swarmHunter,
  deathsDoor,
  eclipseConqueror,
  endlessDescent,
}

class AchievementSpec {
  const AchievementSpec({
    required this.id,
    required this.key,
    required this.nameTr,
    required this.descTr,
    required this.accentColor,
  });

  final AchievementId id;
  final String key;
  final String nameTr;
  final String descTr;
  final Color accentColor;
}

class AchievementCatalog {
  AchievementCatalog._();

  static const List<AchievementSpec> all = [
    AchievementSpec(
      id: AchievementId.firstSpark,
      key: 'first_spark',
      nameTr: 'İlk Kıvılcım',
      descTr: 'Bir savaşta ilk kez Elektro-Şok (Su → Elektrik) tepkimesini patlat.',
      accentColor: Color(0xFFE5B53A),
    ),
    AchievementSpec(
      id: AchievementId.masterChemist,
      key: 'master_chemist',
      nameTr: 'Usta Kimyager',
      descTr: 'Tek bir turda toplam 60 veya daha fazla hasar ver.',
      accentColor: Color(0xFFE06528),
    ),
    AchievementSpec(
      id: AchievementId.grandSynthesis,
      key: 'grand_synthesis',
      nameTr: 'Büyük Sentez',
      descTr: 'Tek bir seferde 3 kez Usta Sentez tetikle.',
      accentColor: Color(0xFFF0D594),
    ),
    AchievementSpec(
      id: AchievementId.glassCollector,
      key: 'glass_collector',
      nameTr: 'Kırık Cam Koleksiyoncusu',
      descTr: 'Tek seferde 8 şişeyi son damlasına kadar kullanıp kır.',
      accentColor: Color(0xFF3A8FD6),
    ),
    AchievementSpec(
      id: AchievementId.swarmHunter,
      key: 'swarm_hunter',
      nameTr: 'Sürü Avcısı',
      descTr: 'Tek bir Zincir Yıldırım veya Alan (AoE) tepkimesiyle 2+ düşmanı aynı anda vur.',
      accentColor: Color(0xFF74B33D),
    ),
    AchievementSpec(
      id: AchievementId.deathsDoor,
      key: 'deaths_door',
      nameTr: 'Ölümden Dönüş',
      descTr: '12 veya daha az Canla bir Bölüm Boss\'unu alt et.',
      accentColor: Color(0xFFB52B3B),
    ),
    AchievementSpec(
      id: AchievementId.eclipseConqueror,
      key: 'eclipse_conqueror',
      nameTr: 'Tutulma Fatihi',
      descTr: 'Karanlık Tutulma (IV) zorluk seviyesinde zafer kazan.',
      accentColor: Color(0xFFC9343E),
    ),
    AchievementSpec(
      id: AchievementId.endlessDescent,
      key: 'endless_descent',
      nameTr: 'Sonsuzluğa İniş',
      descTr: 'Sonsuz Mahzen modunda Bölüm IV\'e adım at ve bir savaş kazan.',
      accentColor: Color(0xFF8AE0C8),
    ),
  ];

  static AchievementSpec byId(AchievementId id) =>
      all.firstWhere((a) => a.id == id);
}

class RunStats {
  RunStats({
    this.maxSingleTurnDamage = 0,
    this.reactionsTriggered = 0,
    this.antiSynergiesTriggered = 0,
    this.masterSyntheses = 0,
    this.bottlesShattered = 0,
    this.enemiesDefeated = 0,
    this.goldSpent = 0,
    this.rerollsUsed = 0,
    this.multiTargetHits = 0,
    this.electroShocksTriggered = 0,
    this.lowHpBossKills = 0,
    this.bestComboNameTr = '-',
  });

  int maxSingleTurnDamage;
  int reactionsTriggered;
  int antiSynergiesTriggered;
  int masterSyntheses;
  int bottlesShattered;
  int enemiesDefeated;
  int goldSpent;
  int rerollsUsed;
  int multiTargetHits;
  int electroShocksTriggered;
  int lowHpBossKills;
  String bestComboNameTr;

  Set<AchievementId> evaluateUnlocked({
    required DifficultyTier difficulty,
    required bool runWon,
    required int currentAct,
    required bool isEndless,
  }) {
    final unlocked = <AchievementId>{};
    if (electroShocksTriggered >= 1) unlocked.add(AchievementId.firstSpark);
    if (maxSingleTurnDamage >= 60) unlocked.add(AchievementId.masterChemist);
    if (masterSyntheses >= 3) unlocked.add(AchievementId.grandSynthesis);
    if (bottlesShattered >= 8) unlocked.add(AchievementId.glassCollector);
    if (multiTargetHits >= 1) unlocked.add(AchievementId.swarmHunter);
    if (lowHpBossKills >= 1) unlocked.add(AchievementId.deathsDoor);
    if (runWon && difficulty == DifficultyTier.eclipse) {
      unlocked.add(AchievementId.eclipseConqueror);
    }
    if (isEndless && currentAct >= 4 && enemiesDefeated >= 1) {
      unlocked.add(AchievementId.endlessDescent);
    }
    return unlocked;
  }

  Map<String, dynamic> toJson() => {
        'maxSingleTurnDamage': maxSingleTurnDamage,
        'reactionsTriggered': reactionsTriggered,
        'antiSynergiesTriggered': antiSynergiesTriggered,
        'masterSyntheses': masterSyntheses,
        'bottlesShattered': bottlesShattered,
        'enemiesDefeated': enemiesDefeated,
        'goldSpent': goldSpent,
        'rerollsUsed': rerollsUsed,
        'multiTargetHits': multiTargetHits,
        'electroShocksTriggered': electroShocksTriggered,
        'lowHpBossKills': lowHpBossKills,
        'bestComboNameTr': bestComboNameTr,
      };

  factory RunStats.fromJson(Map<String, dynamic> json) => RunStats(
        maxSingleTurnDamage: (json['maxSingleTurnDamage'] as int?) ?? 0,
        reactionsTriggered: (json['reactionsTriggered'] as int?) ?? 0,
        antiSynergiesTriggered: (json['antiSynergiesTriggered'] as int?) ?? 0,
        masterSyntheses: (json['masterSyntheses'] as int?) ?? 0,
        bottlesShattered: (json['bottlesShattered'] as int?) ?? 0,
        enemiesDefeated: (json['enemiesDefeated'] as int?) ?? 0,
        goldSpent: (json['goldSpent'] as int?) ?? 0,
        rerollsUsed: (json['rerollsUsed'] as int?) ?? 0,
        multiTargetHits: (json['multiTargetHits'] as int?) ?? 0,
        electroShocksTriggered: (json['electroShocksTriggered'] as int?) ?? 0,
        lowHpBossKills: (json['lowHpBossKills'] as int?) ?? 0,
        bestComboNameTr: (json['bestComboNameTr'] as String?) ?? '-',
      );
}
