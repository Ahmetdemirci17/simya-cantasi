import 'dart:ui';

enum EnemyIntentType {
  attack,
  heavyAttack,
  multiHit,
  shield,
  attackAndPoison,
  attackAndShield,
  curseAndSeal,
}

class EnemyIntent {
  const EnemyIntent({
    required this.type,
    required this.labelTr,
    this.damage = 0,
    this.hits = 1,
    this.shield = 0,
    this.poison = 0,
    this.appliesAshSeal = false,
  });

  final EnemyIntentType type;
  final String labelTr;
  final int damage;
  final int hits;
  final int shield;
  final int poison;
  final bool appliesAshSeal;

  EnemyIntent scaledBy(double dmgMult) {
    final scaledDmg = (damage * dmgMult).round();
    final scaledShield = (shield * (0.9 + dmgMult * 0.1)).round();
    return EnemyIntent(
      type: type,
      labelTr: labelTr,
      damage: scaledDmg,
      hits: hits,
      shield: scaledShield,
      poison: poison,
      appliesAshSeal: appliesAshSeal,
    );
  }
}

class EnemySpec {
  const EnemySpec({
    required this.id,
    required this.act,
    required this.nameTr,
    required this.titleTr,
    required this.loreTr,
    required this.baseHp,
    required this.goldReward,
    required this.scoreValue,
    required this.accentColor,
    required this.intents,
    this.phaseTwoIntents = const [],
    this.isElite = false,
    this.isBoss = false,
    this.startingShield = 0,
  });

  final String id;
  final int act;
  final String nameTr;
  final String titleTr;
  final String loreTr;
  final int baseHp;
  final int goldReward;
  final int scoreValue;
  final Color accentColor;
  final List<EnemyIntent> intents;
  final List<EnemyIntent> phaseTwoIntents;
  final bool isElite;
  final bool isBoss;
  final int startingShield;

  String get assetPath => 'assets/images/char_$id.png';
  String get flameImageName => 'char_$id.png';
}

class EnemyCatalog {
  EnemyCatalog._();

  static const List<EnemySpec> all = [
    // ACT 1 — Kül Mahzeni
    EnemySpec(
      id: 'ash_acolyte',
      act: 1,
      nameTr: 'Kül Çırağı',
      titleTr: 'Kül Mahzeni',
      loreTr: 'Sönmüş buhurdanı hâlâ kor taşıyan cübbeli mahzen müridi.',
      baseHp: 56,
      goldReward: 26,
      scoreValue: 80,
      accentColor: Color(0xFFE06528),
      intents: [
        EnemyIntent(type: EnemyIntentType.attack, labelTr: 'Köz Tokadı', damage: 9),
        EnemyIntent(type: EnemyIntentType.shield, labelTr: 'Kül Perdesi', shield: 10),
        EnemyIntent(type: EnemyIntentType.heavyAttack, labelTr: 'Kor Savuruşu', damage: 13),
      ],
    ),
    EnemySpec(
      id: 'rust_warden',
      act: 1,
      nameTr: 'Paslı Gardiyan',
      titleTr: 'Kül Mahzeni',
      loreTr: 'Ağır demir kalkanı pasla kaynaşmış eski kapı nöbetçisi.',
      baseHp: 68,
      goldReward: 30,
      scoreValue: 95,
      accentColor: Color(0xFF8C5332),
      startingShield: 8,
      intents: [
        EnemyIntent(type: EnemyIntentType.attackAndShield, labelTr: 'Kalkan Vuruşu', damage: 8, shield: 8),
        EnemyIntent(type: EnemyIntentType.heavyAttack, labelTr: 'Topuz Darbesi', damage: 15),
        EnemyIntent(type: EnemyIntentType.shield, labelTr: 'Pas Zırhı', shield: 14),
      ],
    ),
    EnemySpec(
      id: 'iron_maiden',
      act: 1,
      nameTr: 'Demir Bakire Şövalyesi',
      titleTr: 'Elit • Kül Mahzeni',
      loreTr: 'İçinden kor ışığı sızan dikenli zırh; ağır darbeler savurur.',
      baseHp: 105,
      goldReward: 52,
      scoreValue: 180,
      accentColor: Color(0xFFB52B3B),
      isElite: true,
      startingShield: 12,
      intents: [
        EnemyIntent(type: EnemyIntentType.multiHit, labelTr: 'Diken Çiftliği', damage: 6, hits: 2),
        EnemyIntent(type: EnemyIntentType.shield, labelTr: 'Mühürlü Zırh', shield: 18),
        EnemyIntent(type: EnemyIntentType.heavyAttack, labelTr: 'Kızıl Kapan', damage: 18),
      ],
    ),
    EnemySpec(
      id: 'boss_malakor',
      act: 1,
      nameTr: 'Kül Rahibi Malakor',
      titleTr: 'Bölüm I Boss',
      loreTr: 'Kül Mahzeninin başrahibi. Çift mangalıyla havayı kavurur.',
      baseHp: 165,
      goldReward: 85,
      scoreValue: 340,
      accentColor: Color(0xFFE06528),
      isBoss: true,
      startingShield: 14,
      intents: [
        EnemyIntent(type: EnemyIntentType.attackAndShield, labelTr: 'Mangal Kalkanı', damage: 11, shield: 12),
        EnemyIntent(type: EnemyIntentType.multiHit, labelTr: 'Kor Yağmuru', damage: 7, hits: 2),
        EnemyIntent(type: EnemyIntentType.heavyAttack, labelTr: 'Kül Ayini', damage: 21),
      ],
    ),

    // ACT 2 — Zehirli Sarnıç
    EnemySpec(
      id: 'leech_harvester',
      act: 2,
      nameTr: 'Sülük Toplayıcı',
      titleTr: 'Zehirli Sarnıç',
      loreTr: 'Sırtındaki cam tankta fokurdayan yeşil sülük özünü saçıyor.',
      baseHp: 94,
      goldReward: 38,
      scoreValue: 130,
      accentColor: Color(0xFF74B33D),
      intents: [
        EnemyIntent(type: EnemyIntentType.attackAndPoison, labelTr: 'Zehirli Çengel', damage: 10, poison: 3),
        EnemyIntent(type: EnemyIntentType.shield, labelTr: 'Sarnıç Kabuğu', shield: 14),
        EnemyIntent(type: EnemyIntentType.heavyAttack, labelTr: 'İğne Fışkırtma', damage: 16),
      ],
    ),
    EnemySpec(
      id: 'slag_golem',
      act: 2,
      nameTr: 'Cüruflu Golem',
      titleTr: 'Zehirli Sarnıç',
      loreTr: 'Taş ve asit cürufundan yoğrulmuş ağır sarnıç muhafızı.',
      baseHp: 122,
      goldReward: 42,
      scoreValue: 145,
      accentColor: Color(0xFF6B8A3D),
      startingShield: 14,
      intents: [
        EnemyIntent(type: EnemyIntentType.heavyAttack, labelTr: 'Cüruf Ezmesi', damage: 19),
        EnemyIntent(type: EnemyIntentType.shield, labelTr: 'Taşlaşma', shield: 20),
        EnemyIntent(type: EnemyIntentType.attackAndShield, labelTr: 'Ağır Yürüyüş', damage: 12, shield: 12),
      ],
    ),
    EnemySpec(
      id: 'shadow_ravens',
      act: 2,
      nameTr: 'Gölge Kargası Sürüsü',
      titleTr: 'Elit • Zehirli Sarnıç',
      loreTr: 'Üçlü kara kanat sürüsü peş peşe hızlı darbeler vurur.',
      baseHp: 138,
      goldReward: 62,
      scoreValue: 230,
      accentColor: Color(0xFF3E8273),
      isElite: true,
      intents: [
        EnemyIntent(type: EnemyIntentType.multiHit, labelTr: 'Üçlü Gaga', damage: 6, hits: 3),
        EnemyIntent(type: EnemyIntentType.attackAndPoison, labelTr: 'Veba Tüyü', damage: 12, poison: 3),
        EnemyIntent(type: EnemyIntentType.heavyAttack, labelTr: 'Gölge Dalışı', damage: 22),
      ],
    ),
    EnemySpec(
      id: 'boss_vespera',
      act: 2,
      nameTr: 'Veba İmbikçisi Vespera',
      titleTr: 'Bölüm II Boss',
      loreTr: 'Asit ve kan-bal karışımlarıyla mahzeni çürüten kraliçe.',
      baseHp: 215,
      goldReward: 100,
      scoreValue: 440,
      accentColor: Color(0xFF74B33D),
      isBoss: true,
      startingShield: 18,
      intents: [
        EnemyIntent(type: EnemyIntentType.attackAndPoison, labelTr: 'İmbik Sisi', damage: 12, poison: 4),
        EnemyIntent(type: EnemyIntentType.multiHit, labelTr: 'Zehirli İğneler', damage: 8, hits: 2),
        EnemyIntent(type: EnemyIntentType.attackAndShield, labelTr: 'Cam Kalkan', damage: 14, shield: 18),
        EnemyIntent(type: EnemyIntentType.heavyAttack, labelTr: 'Büyük Çürüme', damage: 24),
      ],
    ),

    // ACT 3 — Yasak Tutulma Kulesi
    EnemySpec(
      id: 'frost_inquisitor',
      act: 3,
      nameTr: 'Buzul Engizisyoncu',
      titleTr: 'Yasak Tutulma Kulesi',
      loreTr: 'Mızrağından dondurucu buz kıymıkları saçan kulenin celladı.',
      baseHp: 132,
      goldReward: 48,
      scoreValue: 180,
      accentColor: Color(0xFF7DC2D6),
      startingShield: 18,
      intents: [
        EnemyIntent(type: EnemyIntentType.attackAndShield, labelTr: 'Buz Mızrağı', damage: 15, shield: 14),
        EnemyIntent(type: EnemyIntentType.heavyAttack, labelTr: 'Kırağı Hükmü', damage: 23),
        EnemyIntent(type: EnemyIntentType.shield, labelTr: 'Buzul Zırhı', shield: 24),
      ],
    ),
    EnemySpec(
      id: 'volt_automaton',
      act: 3,
      nameTr: 'Kıvılcım Kuklası',
      titleTr: 'Yasak Tutulma Kulesi',
      loreTr: 'Çifte bobiniyle çıtırdayan bakır gövdeli mekanik nöbetçi.',
      baseHp: 142,
      goldReward: 50,
      scoreValue: 195,
      accentColor: Color(0xFFE5B53A),
      startingShield: 12,
      intents: [
        EnemyIntent(type: EnemyIntentType.multiHit, labelTr: 'Çifte Ark', damage: 9, hits: 2),
        EnemyIntent(type: EnemyIntentType.heavyAttack, labelTr: 'Yüksek Voltaj', damage: 25),
        EnemyIntent(type: EnemyIntentType.attackAndShield, labelTr: 'Statik Kalkan', damage: 13, shield: 16),
      ],
    ),
    EnemySpec(
      id: 'dark_alchemist',
      act: 3,
      nameTr: 'Karanlık Simyacı',
      titleTr: 'Elit • Tutulma Kulesi',
      loreTr: 'Aynadaki karanlık ikizin. Kan-bal ve gölge şişeleri fırlatır.',
      baseHp: 175,
      goldReward: 75,
      scoreValue: 300,
      accentColor: Color(0xFF3E8273),
      isElite: true,
      startingShield: 18,
      intents: [
        EnemyIntent(type: EnemyIntentType.multiHit, labelTr: 'Yasak Reçete', damage: 8, hits: 3),
        EnemyIntent(type: EnemyIntentType.attackAndShield, labelTr: 'Gölge Damıtma', damage: 14, shield: 20),
        EnemyIntent(type: EnemyIntentType.attackAndPoison, labelTr: 'Kızıl Zehir', damage: 16, poison: 4),
      ],
    ),
    EnemySpec(
      id: 'boss_eclipse',
      act: 3,
      nameTr: 'Tutulma İmbik Efendisi',
      titleTr: 'Final Boss',
      loreTr: 'Kara güneşi imbikte hapseden efsanevi baş simyacı.',
      baseHp: 265,
      goldReward: 150,
      scoreValue: 680,
      accentColor: Color(0xFFB52B3B),
      isBoss: true,
      startingShield: 24,
      intents: [
        EnemyIntent(type: EnemyIntentType.attackAndShield, labelTr: 'Tutulma Halesi', damage: 16, shield: 20),
        EnemyIntent(type: EnemyIntentType.multiHit, labelTr: 'Güneş Parçaları', damage: 9, hits: 3),
        EnemyIntent(type: EnemyIntentType.heavyAttack, labelTr: 'Kara Dönüşüm', damage: 29),
      ],
      phaseTwoIntents: [
        EnemyIntent(type: EnemyIntentType.multiHit, labelTr: 'Tutulma Öfkesi', damage: 11, hits: 3),
        EnemyIntent(type: EnemyIntentType.attackAndPoison, labelTr: 'Kan Tutulması', damage: 18, poison: 5),
        EnemyIntent(type: EnemyIntentType.heavyAttack, labelTr: 'Kıyamet İmbiki', damage: 34),
      ],
    ),
  ];

  static EnemySpec byId(String id) =>
      all.firstWhere((e) => e.id == id);

  static List<EnemySpec> regularsForAct(int act) =>
      all.where((e) => e.act == act && !e.isElite && !e.isBoss).toList();

  static EnemySpec eliteForAct(int act) =>
      all.firstWhere((e) => e.act == act && e.isElite);

  static EnemySpec bossForAct(int act) =>
      all.firstWhere((e) => e.act == act && e.isBoss);
}
