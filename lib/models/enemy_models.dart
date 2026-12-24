import 'dart:ui';

import 'alchemy_models.dart';

enum EnemyIntentType {
  attack,
  heavyAttack,
  multiHit,
  shield,
  attackAndPoison,
  attackAndShield,
  curseAndSeal,
}

enum EnemyTrait {
  emberMantle, // Ash Acolyte: +4 atk if burning
  ironPlating, // Rust Warden: -35% non-piercing dmg while shielded
  liquidBody, // Mercury Leech: Water heals +10 HP
  thornyShell, // Iron Maiden: reflects 3 dmg on non-piercing hit while shielded
  flameHalo, // Boss Malakor: Fire gives +10 shield; every 2 turns gains Flame Halo (+5 atk, Water removes)
  bloodRegen, // Leech Harvester: heals +10 HP end of turn (blocked by Blight, halved by Burn)
  heavyCrust, // Slag Golem: +4 shield at end of turn if shielded
  venomTotem, // Mire Shaman: every 2 turns applies +3 poison & +10 shield
  evasiveSwarm, // Shadow Ravens: first non-reaction cast each turn deals -50% dmg
  adaptiveBrew, // Boss Vespera: end of turn adapts Resistance to player's last used element for 1 turn
  frostWard, // Frost Inquisitor: gains +6 shield when hit by non-weakness
  overchargeCoil, // Volt Automaton: Volt overcharges (+7 atk next turn!)
  mirrorWard, // Mirror Fiend: reflects 25% of direct non-weakness damage
  bottleBurner, // Dark Alchemist: every 2 turns burns 1 charge from a random flask unless Frozen
  eclipseCycle, // Boss Eclipse: swaps weaknesses/immunities in Phase II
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
    required this.weaknesses,
    required this.resistances,
    required this.immunities,
    required this.trait,
    required this.traitNameTr,
    required this.traitDescTr,
    this.phaseTwoIntents = const [],
    this.phaseTwoWeaknesses = const {},
    this.phaseTwoResistances = const {},
    this.phaseTwoImmunities = const {},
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
  final Set<ElementType> weaknesses;
  final Set<ElementType> resistances;
  final Set<ElementType> immunities;
  final EnemyTrait trait;
  final String traitNameTr;
  final String traitDescTr;
  final List<EnemyIntent> phaseTwoIntents;
  final Set<ElementType> phaseTwoWeaknesses;
  final Set<ElementType> phaseTwoResistances;
  final Set<ElementType> phaseTwoImmunities;
  final bool isElite;
  final bool isBoss;
  final int startingShield;

  Set<ElementType> activeWeaknesses({bool phaseTwo = false}) =>
      (phaseTwo && phaseTwoWeaknesses.isNotEmpty)
          ? phaseTwoWeaknesses
          : weaknesses;

  Set<ElementType> activeResistances({bool phaseTwo = false}) =>
      (phaseTwo && phaseTwoResistances.isNotEmpty)
          ? phaseTwoResistances
          : resistances;

  Set<ElementType> activeImmunities({bool phaseTwo = false}) =>
      (phaseTwo && phaseTwoImmunities.isNotEmpty)
          ? phaseTwoImmunities
          : immunities;

  String get assetPath => 'assets/images/char_$id.png';
  String get flameImageName => 'char_$id.png';
}

class EnemyCatalog {
  EnemyCatalog._();

  static const List<EnemySpec> all = [
    // =========================================================================
    // ACT 1 — Kül Mahzeni (3 Regulars + 1 Elite + 1 Boss)
    // =========================================================================
    EnemySpec(
      id: 'ash_acolyte',
      act: 1,
      nameTr: 'Kül Çırağı',
      titleTr: 'Kül Mahzeni',
      loreTr: 'Sönmüş buhurdanı hâlâ kor taşıyan cübbeli mahzen müridi.',
      baseHp: 62,
      goldReward: 48,
      scoreValue: 85,
      accentColor: Color(0xFFE06528),
      weaknesses: {ElementType.water, ElementType.frost},
      resistances: {ElementType.ember},
      immunities: {},
      trait: EnemyTrait.emberMantle,
      traitNameTr: 'Kor Cübbesi',
      traitDescTr: 'Üzerinde Yanık varsa saldırısı +4 artar. Su/Buz ile söndür!',
      intents: [
        EnemyIntent(type: EnemyIntentType.attack, labelTr: 'Köz Tokadı', damage: 10),
        EnemyIntent(type: EnemyIntentType.shield, labelTr: 'Kül Perdesi', shield: 10),
        EnemyIntent(type: EnemyIntentType.heavyAttack, labelTr: 'Kor Savuruşu', damage: 14),
      ],
    ),
    EnemySpec(
      id: 'rust_warden',
      act: 1,
      nameTr: 'Paslı Gardiyan',
      titleTr: 'Kül Mahzeni',
      loreTr: 'Ağır demir kalkanı pasla kaynaşmış eski kapı nöbetçisi.',
      baseHp: 74,
      goldReward: 52,
      scoreValue: 100,
      accentColor: Color(0xFF8C5332),
      startingShield: 14,
      weaknesses: {ElementType.volt, ElementType.venom},
      resistances: {ElementType.frost},
      immunities: {},
      trait: EnemyTrait.ironPlating,
      traitNameTr: 'Demir Zırh',
      traitDescTr: 'Kalkanı varken düz hasarı -%35 azaltır. Asit (Yağ+Zehir) veya Elektro-Şok kırar!',
      intents: [
        EnemyIntent(type: EnemyIntentType.attackAndShield, labelTr: 'Kalkan Vuruşu', damage: 8, shield: 8),
        EnemyIntent(type: EnemyIntentType.heavyAttack, labelTr: 'Topuz Darbesi', damage: 15),
        EnemyIntent(type: EnemyIntentType.shield, labelTr: 'Pas Zırhı', shield: 14),
      ],
    ),
    EnemySpec(
      id: 'mercury_leech',
      act: 1,
      nameTr: 'Cıva Sülüğü',
      titleTr: 'Kül Mahzeni',
      loreTr: 'Mahzen giderinden yükselen akışkan gümüş sülük; suyu emerek büyür.',
      baseHp: 68,
      goldReward: 50,
      scoreValue: 95,
      accentColor: Color(0xFF3A8FD6),
      weaknesses: {ElementType.ember, ElementType.volt},
      resistances: {},
      immunities: {ElementType.water},
      trait: EnemyTrait.liquidBody,
      traitNameTr: 'Sıvı Gövde',
      traitDescTr: 'Su atılırsa +10 Can yeniler! Yağ+Ateş veya Elektrik kullan.',
      intents: [
        EnemyIntent(type: EnemyIntentType.attack, labelTr: 'Cıva Sıçraması', damage: 11),
        EnemyIntent(type: EnemyIntentType.multiHit, labelTr: 'Çifte Kamçı', damage: 6, hits: 2),
        EnemyIntent(type: EnemyIntentType.attackAndPoison, labelTr: 'Ağır Metal', damage: 9, poison: 2),
      ],
    ),
    EnemySpec(
      id: 'iron_maiden',
      act: 1,
      nameTr: 'Demir Bakire Şövalyesi',
      titleTr: 'Elit • Kül Mahzeni',
      loreTr: 'İçinden kor ışığı sızan dikenli zırh; kalkanlıyken darbeleri yansıtır.',
      baseHp: 115,
      goldReward: 78,
      scoreValue: 190,
      accentColor: Color(0xFFB52B3B),
      isElite: true,
      startingShield: 18,
      weaknesses: {ElementType.volt, ElementType.oil},
      resistances: {},
      immunities: {ElementType.venom},
      trait: EnemyTrait.thornyShell,
      traitNameTr: 'Dikenli Yansıma',
      traitDescTr: 'Kalkanlıyken zırh delmeyen saldırılara 3 diken hasarı yansıtır!',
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
      loreTr: 'Kül Mahzeninin başrahibi. Alevlerden beslenir; Su ile söndürülmeli.',
      baseHp: 180,
      goldReward: 115,
      scoreValue: 360,
      accentColor: Color(0xFFE06528),
      isBoss: true,
      startingShield: 16,
      weaknesses: {ElementType.water, ElementType.frost},
      resistances: {},
      immunities: {ElementType.ember},
      trait: EnemyTrait.flameHalo,
      traitNameTr: 'Alev Ayini',
      traitDescTr: 'Ateş atılırsa +10 Kalkan kazanır! 2 turda bir Alev Halesi (+5 saldırı) açar — Su ile söndür!',
      intents: [
        EnemyIntent(type: EnemyIntentType.attackAndShield, labelTr: 'Mangal Kalkanı', damage: 11, shield: 12),
        EnemyIntent(type: EnemyIntentType.multiHit, labelTr: 'Kor Yağmuru', damage: 7, hits: 2),
        EnemyIntent(type: EnemyIntentType.heavyAttack, labelTr: 'Kül Ayini', damage: 21),
      ],
    ),

    // =========================================================================
    // ACT 2 — Zehirli Sarnıç (3 Regulars + 1 Elite + 1 Boss)
    // =========================================================================
    EnemySpec(
      id: 'leech_harvester',
      act: 2,
      nameTr: 'Sülük Toplayıcı',
      titleTr: 'Zehirli Sarnıç',
      loreTr: 'Sırtındaki cam tanktan can yenileyen zehirli sülük özünü saçıyor.',
      baseHp: 102,
      goldReward: 62,
      scoreValue: 135,
      accentColor: Color(0xFF74B33D),
      weaknesses: {ElementType.ember, ElementType.frost},
      resistances: {},
      immunities: {ElementType.venom},
      trait: EnemyTrait.bloodRegen,
      traitNameTr: 'Kan Emici',
      traitDescTr: 'Her tur sonu +10 Can yeniler! Veba (Su+Zehir) veya Yanık iyileşmesini keser.',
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
      baseHp: 128,
      goldReward: 66,
      scoreValue: 150,
      accentColor: Color(0xFF6B8A3D),
      startingShield: 22,
      weaknesses: {ElementType.water, ElementType.volt},
      resistances: {ElementType.ember},
      immunities: {ElementType.venom},
      trait: EnemyTrait.heavyCrust,
      traitNameTr: 'Ağır Kabuk',
      traitDescTr: 'Tur sonunda kalkanı hâlâ duruyorsa +4 ek kalkan yeniler. Su→Elektrik veya Su→Buz→Ateş ile kır!',
      intents: [
        EnemyIntent(type: EnemyIntentType.heavyAttack, labelTr: 'Cüruf Ezmesi', damage: 19),
        EnemyIntent(type: EnemyIntentType.shield, labelTr: 'Taşlaşma', shield: 20),
        EnemyIntent(type: EnemyIntentType.attackAndShield, labelTr: 'Ağır Yürüyüş', damage: 12, shield: 12),
      ],
    ),
    EnemySpec(
      id: 'mire_shaman',
      act: 2,
      nameTr: 'Bataklık Şamanı',
      titleTr: 'Zehirli Sarnıç',
      loreTr: 'Dumanı tüten bataklık totemiyle çürüme ve zehir yayar.',
      baseHp: 108,
      goldReward: 64,
      scoreValue: 145,
      accentColor: Color(0xFF8E5B32),
      startingShield: 10,
      weaknesses: {ElementType.ember, ElementType.bloodVoid},
      resistances: {ElementType.water, ElementType.venom},
      immunities: {},
      trait: EnemyTrait.venomTotem,
      traitNameTr: 'Zehirli Totem',
      traitDescTr: 'Her 2 turda +3 Zehir ve +10 Kalkan basar. Yağ→Ateş ile hızla erit!',
      intents: [
        EnemyIntent(type: EnemyIntentType.attackAndPoison, labelTr: 'Totem Dumanı', damage: 11, poison: 3),
        EnemyIntent(type: EnemyIntentType.attackAndShield, labelTr: 'Katran Duası', damage: 10, shield: 14),
        EnemyIntent(type: EnemyIntentType.heavyAttack, labelTr: 'Bataklık Laneti', damage: 18),
      ],
    ),
    EnemySpec(
      id: 'shadow_ravens',
      act: 2,
      nameTr: 'Gölge Kargası Sürüsü',
      titleTr: 'Elit • Zehirli Sarnıç',
      loreTr: 'Üçlü kara kanat sürüsü tekil vuruşlardan çevikçe sıyrılır.',
      baseHp: 145,
      goldReward: 95,
      scoreValue: 240,
      accentColor: Color(0xFF3E8273),
      isElite: true,
      weaknesses: {ElementType.volt, ElementType.ember},
      resistances: {ElementType.oil},
      immunities: {},
      trait: EnemyTrait.evasiveSwarm,
      traitNameTr: 'Çevik Sürü',
      traitDescTr: 'Her tur ilk tekil vuruştan -%50 kaçar; Tepkime hasarlarından kaçamaz!',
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
      loreTr: 'Kullandığın son elementi analiz edip ona direnç geliştiren kraliçe.',
      baseHp: 230,
      goldReward: 135,
      scoreValue: 460,
      accentColor: Color(0xFF74B33D),
      isBoss: true,
      startingShield: 20,
      weaknesses: {ElementType.ember, ElementType.frost},
      resistances: {ElementType.water},
      immunities: {ElementType.venom},
      trait: EnemyTrait.adaptiveBrew,
      traitNameTr: 'Simya Karşıtlığı',
      traitDescTr: 'Tur sonunda son attığın elemente 1 tur Direnç kazanır — sürekli element değiştir!',
      intents: [
        EnemyIntent(type: EnemyIntentType.attackAndPoison, labelTr: 'İmbik Sisi', damage: 12, poison: 4),
        EnemyIntent(type: EnemyIntentType.multiHit, labelTr: 'Zehirli İğneler', damage: 8, hits: 2),
        EnemyIntent(type: EnemyIntentType.attackAndShield, labelTr: 'Cam Kalkan', damage: 14, shield: 18),
        EnemyIntent(type: EnemyIntentType.heavyAttack, labelTr: 'Büyük Çürüme', damage: 24),
      ],
    ),

    // =========================================================================
    // ACT 3 — Yasak Tutulma Kulesi (3 Regulars + 1 Elite + 1 Boss)
    // =========================================================================
    EnemySpec(
      id: 'frost_inquisitor',
      act: 3,
      nameTr: 'Buzul Engizisyoncu',
      titleTr: 'Yasak Tutulma Kulesi',
      loreTr: 'Mızrağından dondurucu kıymıklar saçan buz zırhlı cellat.',
      baseHp: 142,
      goldReward: 76,
      scoreValue: 185,
      accentColor: Color(0xFF7DC2D6),
      startingShield: 20,
      weaknesses: {ElementType.ember, ElementType.volt},
      resistances: {ElementType.water},
      immunities: {ElementType.frost},
      trait: EnemyTrait.frostWard,
      traitNameTr: 'Buz Kabuğu',
      traitDescTr: 'Zaafı olmayan saldırılarda +6 Kalkan kazanır. Yağ→Ateş veya Elektrikle erit!',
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
      loreTr: 'Elektrikle beslenen bakır gövdeli mekanik nöbetçi.',
      baseHp: 150,
      goldReward: 78,
      scoreValue: 200,
      accentColor: Color(0xFFE5B53A),
      startingShield: 14,
      weaknesses: {ElementType.water, ElementType.oil},
      resistances: {},
      immunities: {ElementType.volt},
      trait: EnemyTrait.overchargeCoil,
      traitNameTr: 'Bakır Bobin',
      traitDescTr: 'Elektrik atılırsa aşırı yüklenir (+7 saldırı)! Su→Buz veya Yağ→Ateş kullan.',
      intents: [
        EnemyIntent(type: EnemyIntentType.multiHit, labelTr: 'Çifte Ark', damage: 9, hits: 2),
        EnemyIntent(type: EnemyIntentType.heavyAttack, labelTr: 'Yüksek Voltaj', damage: 25),
        EnemyIntent(type: EnemyIntentType.attackAndShield, labelTr: 'Statik Kalkan', damage: 13, shield: 16),
      ],
    ),
    EnemySpec(
      id: 'mirror_fiend',
      act: 3,
      nameTr: 'Ayna İblisi',
      titleTr: 'Yasak Tutulma Kulesi',
      loreTr: 'Çatlak gümüş çerçeveli karanlık ayna; zayıf olmadığı büyüleri yansıtır.',
      baseHp: 138,
      goldReward: 80,
      scoreValue: 205,
      accentColor: Color(0xFF8AE0C8),
      startingShield: 16,
      weaknesses: {ElementType.bloodVoid, ElementType.venom},
      resistances: {ElementType.ember, ElementType.frost},
      immunities: {},
      trait: EnemyTrait.mirrorWard,
      traitNameTr: 'Yansıma Kabuğu',
      traitDescTr: 'Zaafı olmayan doğrudan hasarın %25\'ini sana yansıtır. Gölge ve Zehir kullan!',
      intents: [
        EnemyIntent(type: EnemyIntentType.attackAndShield, labelTr: 'Gümüş Kıymık', damage: 14, shield: 16),
        EnemyIntent(type: EnemyIntentType.multiHit, labelTr: 'Kırık Yansıma', damage: 8, hits: 3),
        EnemyIntent(type: EnemyIntentType.heavyAttack, labelTr: 'Ayna Kapanı', damage: 24),
      ],
    ),
    EnemySpec(
      id: 'dark_alchemist',
      act: 3,
      nameTr: 'Karanlık Simyacı',
      titleTr: 'Elit • Tutulma Kulesi',
      loreTr: 'Aynadaki karanlık ikizin; şişelerinin şarjını yakmaya çalışır.',
      baseHp: 185,
      goldReward: 115,
      scoreValue: 320,
      accentColor: Color(0xFF3E8273),
      isElite: true,
      startingShield: 20,
      weaknesses: {ElementType.volt, ElementType.frost},
      resistances: {ElementType.bloodVoid, ElementType.venom},
      immunities: {},
      trait: EnemyTrait.bottleBurner,
      traitNameTr: 'Şişe Hırsızı',
      traitDescTr: '2 turda bir rastgele 1 şişenin 1 şarjını yakar — Katı Donma (Su+Buz) ile engelle!',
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
      loreTr: 'Kara güneşi imbikte hapseden baş simyacı; Faz II\'de elementleri tersine çevirir.',
      baseHp: 285,
      goldReward: 180,
      scoreValue: 720,
      accentColor: Color(0xFFB52B3B),
      isBoss: true,
      startingShield: 26,
      weaknesses: {ElementType.water, ElementType.volt},
      resistances: {},
      immunities: {ElementType.ember, ElementType.bloodVoid},
      phaseTwoWeaknesses: {ElementType.ember, ElementType.frost},
      phaseTwoResistances: {},
      phaseTwoImmunities: {ElementType.water, ElementType.venom},
      trait: EnemyTrait.eclipseCycle,
      traitNameTr: 'Tutulma Döngüsü',
      traitDescTr: '%50 Can altında Faz II\'ye geçer ve zaafları (Ateş/Buz) ile bağışıklıkları (Su/Zehir) tamamen değişir!',
      intents: [
        EnemyIntent(type: EnemyIntentType.attackAndShield, labelTr: 'Tutulma Halesi', damage: 16, shield: 20),
        EnemyIntent(type: EnemyIntentType.multiHit, labelTr: 'Güneş Parçaları', damage: 9, hits: 3),
        EnemyIntent(type: EnemyIntentType.heavyAttack, labelTr: 'Kara Dönüşüm', damage: 28),
      ],
      phaseTwoIntents: [
        EnemyIntent(type: EnemyIntentType.multiHit, labelTr: 'Tutulma Öfkesi', damage: 11, hits: 3),
        EnemyIntent(type: EnemyIntentType.attackAndPoison, labelTr: 'Kan Tutulması', damage: 18, poison: 5),
        EnemyIntent(type: EnemyIntentType.heavyAttack, labelTr: 'Kıyamet İmbiki', damage: 33),
      ],
    ),
  ];

  static EnemySpec byId(String id) =>
      all.firstWhere((e) => e.id == id);

  static List<EnemySpec> regularsForAct(int act) =>
      all.where((e) => e.act == act && !e.isElite && !e.isBoss).toList();

  static EnemySpec eliteForAct(int act) =>
      all.firstWhere((e) => e.act == ((act - 1) % 3) + 1 && e.isElite);

  static EnemySpec bossForAct(int act) =>
      all.firstWhere((e) => e.act == ((act - 1) % 3) + 1 && e.isBoss);
}

class EncounterSpec {
  const EncounterSpec({
    required this.titleTr,
    required this.enemyIds,
  });

  final String titleTr;
  final List<String> enemyIds;
}

class EncounterCatalog {
  EncounterCatalog._();

  static List<EncounterSpec> duoPacksForAct(int act) {
    final normalized = ((act - 1) % 3) + 1;
    return switch (normalized) {
      1 => const [
          EncounterSpec(
            titleTr: 'Mahzen İkilisi',
            enemyIds: ['ash_acolyte', 'rust_warden'],
          ),
          EncounterSpec(
            titleTr: 'Cıva İkizleri',
            enemyIds: ['mercury_leech', 'ash_acolyte'],
          ),
          EncounterSpec(
            titleTr: 'Kül Devriyesi (3\'lü)',
            enemyIds: ['ash_acolyte', 'mercury_leech', 'rust_warden'],
          ),
        ],
      2 => const [
          EncounterSpec(
            titleTr: 'Sarnıç Pusu Ekibi',
            enemyIds: ['mire_shaman', 'leech_harvester'],
          ),
          EncounterSpec(
            titleTr: 'Cüruf & Şaman',
            enemyIds: ['slag_golem', 'mire_shaman'],
          ),
          EncounterSpec(
            titleTr: 'Zehirli Üçlü (3\'lü)',
            enemyIds: ['leech_harvester', 'mire_shaman', 'mercury_leech'],
          ),
        ],
      _ => const [
          EncounterSpec(
            titleTr: 'Kule Muhafızları',
            enemyIds: ['frost_inquisitor', 'volt_automaton'],
          ),
          EncounterSpec(
            titleTr: 'Ayna & Buz İkilisi',
            enemyIds: ['mirror_fiend', 'frost_inquisitor'],
          ),
          EncounterSpec(
            titleTr: 'Tutulma Üçlüsü (3\'lü)',
            enemyIds: ['volt_automaton', 'mirror_fiend', 'mire_shaman'],
          ),
        ],
    };
  }

  static EncounterSpec elitePackForAct(int act) {
    final normalized = ((act - 1) % 3) + 1;
    return switch (normalized) {
      1 => const EncounterSpec(
          titleTr: 'Demir Bakire & Müridi',
          enemyIds: ['iron_maiden', 'ash_acolyte'],
        ),
      2 => const EncounterSpec(
          titleTr: 'Gölge Kargası & Sülük',
          enemyIds: ['shadow_ravens', 'mercury_leech'],
        ),
      _ => const EncounterSpec(
          titleTr: 'Karanlık Simyacı & Ayna',
          enemyIds: ['dark_alchemist', 'mirror_fiend'],
        ),
    };
  }

  static EncounterSpec bossPackForAct(int act, {bool addMinion = false}) {
    final boss = EnemyCatalog.bossForAct(act);
    if (!addMinion) {
      return EncounterSpec(titleTr: boss.nameTr, enemyIds: [boss.id]);
    }
    final normalized = ((act - 1) % 3) + 1;
    final minion = switch (normalized) {
      1 => 'ash_acolyte',
      2 => 'mire_shaman',
      _ => 'mirror_fiend',
    };
    return EncounterSpec(
      titleTr: '${boss.nameTr} & Muhafızı',
      enemyIds: [boss.id, minion],
    );
  }
}
