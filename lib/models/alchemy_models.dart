import 'dart:math';
import 'dart:ui';

enum ElementType {
  ember,
  water,
  volt,
  frost,
  venom,
  oil,
  bloodVoid,
}

extension ElementTypeX on ElementType {
  String get labelTr => switch (this) {
        ElementType.ember => 'Ateş',
        ElementType.water => 'Su',
        ElementType.volt => 'Elektrik',
        ElementType.frost => 'Buz',
        ElementType.venom => 'Zehir',
        ElementType.oil => 'Zift Yağı',
        ElementType.bloodVoid => 'Kan-Gölge',
      };

  String get shortLabelTr => switch (this) {
        ElementType.ember => 'Ateş',
        ElementType.water => 'Su',
        ElementType.volt => 'Elk.',
        ElementType.frost => 'Buz',
        ElementType.venom => 'Zehir',
        ElementType.oil => 'Yağ',
        ElementType.bloodVoid => 'Gölge',
      };

  String get iconGlyph => switch (this) {
        ElementType.ember => '🔥',
        ElementType.water => '💧',
        ElementType.volt => '⚡',
        ElementType.frost => '❄',
        ElementType.venom => '☠',
        ElementType.oil => '🛢',
        ElementType.bloodVoid => '✦',
      };

  Color get color => switch (this) {
        ElementType.ember => const Color(0xFFE06528),
        ElementType.water => const Color(0xFF3A8FD6),
        ElementType.volt => const Color(0xFFE5B53A),
        ElementType.frost => const Color(0xFF7DC2D6),
        ElementType.venom => const Color(0xFF74B33D),
        ElementType.oil => const Color(0xFF8E5B32),
        ElementType.bloodVoid => const Color(0xFFB52B3B),
      };

  Color get glowColor => switch (this) {
        ElementType.ember => const Color(0xFFFFAF4D),
        ElementType.water => const Color(0xFFAEE0FF),
        ElementType.volt => const Color(0xFFFFF1A8),
        ElementType.frost => const Color(0xFFD8F6FF),
        ElementType.venom => const Color(0xFFC3F073),
        ElementType.oil => const Color(0xFFDBA76C),
        ElementType.bloodVoid => const Color(0xFFFF7A88),
      };

  String get castSfxId => switch (this) {
        ElementType.ember => 'steam',
        ElementType.water => 'splash',
        ElementType.volt => 'lightning',
        ElementType.frost => 'frost',
        ElementType.venom => 'acid',
        ElementType.oil => 'brew_chain',
        ElementType.bloodVoid => 'void',
      };
}

class ConduitMask {
  const ConduitMask({
    this.up = false,
    this.right = false,
    this.down = false,
    this.left = false,
  });

  static const ConduitMask all =
      ConduitMask(up: true, right: true, down: true, left: true);
  static const ConduitMask horizontal =
      ConduitMask(right: true, left: true);
  static const ConduitMask vertical =
      ConduitMask(up: true, down: true);

  final bool up;
  final bool right;
  final bool down;
  final bool left;

  bool allowsDirection(int dc, int dr) {
    if (dc == 0 && dr == -1) return up;
    if (dc == 1 && dr == 0) return right;
    if (dc == 0 && dr == 1) return down;
    if (dc == -1 && dr == 0) return left;
    return false;
  }

  String get shortLabel {
    if (up && right && down && left) return '4-Yön';
    if (left && right && !up && !down) return 'Yatay';
    if (up && down && !left && !right) return 'Dikey';
    return 'Özel';
  }
}

class SatchelCoord {
  const SatchelCoord(this.col, this.row);

  final int col;
  final int row;

  bool get isValid => col >= 0 && col < 4 && row >= 0 && row < 4;

  List<SatchelCoord> orthogonalNeighbors() => [
        if (row > 0) SatchelCoord(col, row - 1),
        if (col < 3) SatchelCoord(col + 1, row),
        if (row < 3) SatchelCoord(col, row + 1),
        if (col > 0) SatchelCoord(col - 1, row),
      ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SatchelCoord && other.col == col && other.row == row;

  @override
  int get hashCode => Object.hash(col, row);

  @override
  String toString() => '($col,$row)';
}

class AlchemyItemSpec {
  const AlchemyItemSpec({
    required this.id,
    required this.name,
    required this.shortName,
    required this.element,
    required this.conduits,
    required this.basePrice,
    required this.summaryTr,
    this.damage = 0,
    this.piercingDamage = 0,
    this.shield = 0,
    this.heal = 0,
    this.burn = 0,
    this.poison = 0,
    this.chill = 0,
    this.curse = 0,
    this.soakedTurns = 0,
    this.oiledTurns = 0,
    this.pressureGain = 12,
    this.bonusIfSoakedOrShielded = 0,
    this.bonusPoisonPerNeighbor = 0,
    this.leechIfPoisonedHeal = 0,
    this.leechIfPoisonedShield = 0,
    this.isCatalyst = false,
    this.isRareHybrid = false,
    this.isAoE = false,
    this.defaultMaxCharges = 3,
    this.appliesBlight = false,
    this.appliesShock = false,
  });

  final String id;
  final String name;
  final String shortName;
  final ElementType element;
  final ConduitMask conduits;
  final int basePrice;
  final String summaryTr;

  final int damage;
  final int piercingDamage;
  final int shield;
  final int heal;
  final int burn;
  final int poison;
  final int chill;
  final int curse;
  final int soakedTurns;
  final int oiledTurns;
  final int pressureGain;

  final int bonusIfSoakedOrShielded;
  final int bonusPoisonPerNeighbor;
  final int leechIfPoisonedHeal;
  final int leechIfPoisonedShield;
  final bool isCatalyst;
  final bool isRareHybrid;
  final bool isAoE;
  final int defaultMaxCharges;
  final bool appliesBlight;
  final bool appliesShock;

  String get assetPath => 'assets/images/item_$id.png';
  String get flameImageName => 'item_$id.png';
}

class ItemCatalog {
  ItemCatalog._();

  static const List<AlchemyItemSpec> all = [
    // 1. Ember (Ateş)
    AlchemyItemSpec(
      id: 'ember_flask',
      name: 'Köz İksiri',
      shortName: 'Köz',
      element: ElementType.ember,
      conduits: ConduitMask.all,
      basePrice: 18,
      summaryTr: '8 Hasar + 3 Yanık',
      damage: 8,
      burn: 3,
      pressureGain: 12,
    ),
    AlchemyItemSpec(
      id: 'sulfur_jar',
      name: 'Sülfür Kavanozu',
      shortName: 'Sülfür',
      element: ElementType.ember,
      conduits: ConduitMask.horizontal,
      basePrice: 22,
      summaryTr: '5 Hasar + 5 Yanık',
      damage: 5,
      burn: 5,
      pressureGain: 14,
    ),
    // 2. Water (Su)
    AlchemyItemSpec(
      id: 'cistern_water',
      name: 'Sarnıç Suyu',
      shortName: 'Sarnıç',
      element: ElementType.water,
      conduits: ConduitMask.all,
      basePrice: 18,
      summaryTr: '4 Hasar + 7 Kalkan + Islak (2t)',
      damage: 4,
      shield: 7,
      soakedTurns: 2,
      pressureGain: 12,
    ),
    AlchemyItemSpec(
      id: 'tide_flask',
      name: 'Gelgit Şişesi',
      shortName: 'Gelgit',
      element: ElementType.water,
      conduits: ConduitMask.vertical,
      basePrice: 23,
      summaryTr: '7 Zırh Delici + Islak (2t)',
      piercingDamage: 7,
      soakedTurns: 2,
      pressureGain: 13,
    ),
    // 3. Volt (Elektrik)
    AlchemyItemSpec(
      id: 'volt_coil',
      name: 'Bakır Bobin',
      shortName: 'Bobin',
      element: ElementType.volt,
      conduits: ConduitMask.all,
      basePrice: 20,
      summaryTr: '9 Hasar (Islak/Kalkan hedefe kombo!)',
      damage: 9,
      pressureGain: 13,
    ),
    AlchemyItemSpec(
      id: 'storm_jar',
      name: 'Fırtına Kavanozu',
      shortName: 'Fırtına',
      element: ElementType.volt,
      conduits: ConduitMask.all,
      basePrice: 26,
      summaryTr: '7 Hasar (+6 Islak/Kalkanlı hedefe)',
      damage: 7,
      bonusIfSoakedOrShielded: 6,
      pressureGain: 15,
    ),
    // 4. Frost (Buz)
    AlchemyItemSpec(
      id: 'frost_vial',
      name: 'Ayaz Şişesi',
      shortName: 'Ayaz',
      element: ElementType.frost,
      conduits: ConduitMask.all,
      basePrice: 19,
      summaryTr: '5 Hasar + 8 Kalkan + 1 Donukluk',
      damage: 5,
      shield: 8,
      chill: 1,
      pressureGain: 12,
    ),
    AlchemyItemSpec(
      id: 'glacier_chalice',
      name: 'Buzul Kadehi',
      shortName: 'Buzul',
      element: ElementType.frost,
      conduits: ConduitMask.vertical,
      basePrice: 24,
      summaryTr: '12 Kalkan + 2 Donukluk (Islaksa Dondur!)',
      shield: 12,
      chill: 2,
      pressureGain: 13,
    ),
    // 5. Venom (Zehir)
    AlchemyItemSpec(
      id: 'venom_extract',
      name: 'Engerek Özü',
      shortName: 'Engerek',
      element: ElementType.venom,
      conduits: ConduitMask.all,
      basePrice: 19,
      summaryTr: '4 Hasar + 5 Zehir',
      damage: 4,
      poison: 5,
      pressureGain: 12,
    ),
    AlchemyItemSpec(
      id: 'dark_mushroom',
      name: 'Karanlık Mantar',
      shortName: 'Mantar',
      element: ElementType.venom,
      conduits: ConduitMask.all,
      basePrice: 25,
      summaryTr: '3 Hasar + 7 Zehir (+2 komşu Zehir/Yağ)',
      damage: 3,
      poison: 7,
      bonusPoisonPerNeighbor: 2,
      pressureGain: 14,
    ),
    // 6. Oil (Zift Yağı)
    AlchemyItemSpec(
      id: 'pitch_oil',
      name: 'Kara Zift',
      shortName: 'Zift',
      element: ElementType.oil,
      conduits: ConduitMask.all,
      basePrice: 18,
      summaryTr: '3 Hasar + 5 Kalkan + Yağlı (2t)',
      damage: 3,
      shield: 5,
      oiledTurns: 2,
      pressureGain: 12,
    ),
    AlchemyItemSpec(
      id: 'tar_venom',
      name: 'Zehirli Katran',
      shortName: 'Katran',
      element: ElementType.oil,
      conduits: ConduitMask.horizontal,
      basePrice: 24,
      summaryTr: '4 Hasar + 3 Zehir + Yağlı (2t)',
      damage: 4,
      poison: 3,
      oiledTurns: 2,
      pressureGain: 14,
    ),
    // 7. Blood-Void (Kan-Gölge)
    AlchemyItemSpec(
      id: 'blood_nectar',
      name: 'Kızıl Nektar',
      shortName: 'Nektar',
      element: ElementType.bloodVoid,
      conduits: ConduitMask.all,
      basePrice: 22,
      summaryTr: '5 Hasar + 8 Can Yenile',
      damage: 5,
      heal: 8,
      pressureGain: 12,
    ),
    AlchemyItemSpec(
      id: 'leech_jar',
      name: 'Sülük Kavanozu',
      shortName: 'Sülük',
      element: ElementType.bloodVoid,
      conduits: ConduitMask.vertical,
      basePrice: 25,
      summaryTr: '7 Hasar (zehirliyse +9 Can, +6 Kalkan)',
      damage: 7,
      leechIfPoisonedHeal: 9,
      leechIfPoisonedShield: 6,
      pressureGain: 13,
    ),
    AlchemyItemSpec(
      id: 'void_ash',
      name: 'Gölge Külü',
      shortName: 'Gölge',
      element: ElementType.bloodVoid,
      conduits: ConduitMask.all,
      basePrice: 23,
      summaryTr: '7 Zırh Delici + 2 Lanet (+%25 Hsr)',
      piercingDamage: 7,
      curse: 2,
      pressureGain: 14,
    ),
    AlchemyItemSpec(
      id: 'rune_catalyst',
      name: 'Rünlü Katalizör',
      shortName: 'Rün',
      element: ElementType.bloodVoid,
      conduits: ConduitMask.all,
      basePrice: 28,
      summaryTr: '4 Delici + 2 Lanet +25 Basınç (komşu +%35)',
      piercingDamage: 4,
      curse: 2,
      pressureGain: 25,
      isCatalyst: true,
    ),
    // 8. Rare Hybrid AoE Flasks (2/2 Charges — High-value Lock targets in Shop!)
    AlchemyItemSpec(
      id: 'napalm_keg',
      name: 'Napalm Fıçısı',
      shortName: 'Napalm',
      element: ElementType.ember,
      conduits: ConduitMask.all,
      basePrice: 34,
      summaryTr: 'ALAN: Tüm düşmana 9 Hsr + 4 Yanık + Yağlı (2/2)',
      damage: 9,
      burn: 4,
      oiledTurns: 2,
      pressureGain: 20,
      isRareHybrid: true,
      isAoE: true,
      defaultMaxCharges: 2,
    ),
    AlchemyItemSpec(
      id: 'plague_bomb',
      name: 'Veba Bombası',
      shortName: 'Veba B.',
      element: ElementType.venom,
      conduits: ConduitMask.all,
      basePrice: 34,
      summaryTr: 'ALAN: Tüm düşmana 5 Hsr + 5 Zehir + Islak + Veba (2/2)',
      damage: 5,
      poison: 5,
      soakedTurns: 2,
      appliesBlight: true,
      pressureGain: 20,
      isRareHybrid: true,
      isAoE: true,
      defaultMaxCharges: 2,
    ),
    AlchemyItemSpec(
      id: 'storm_cell',
      name: 'Kıyamet Aküsü',
      shortName: 'Akü',
      element: ElementType.volt,
      conduits: ConduitMask.all,
      basePrice: 36,
      summaryTr: 'ALAN: Tüm düşmana 11 Delici + Donuk + Şok (2/2)',
      piercingDamage: 11,
      chill: 1,
      appliesShock: true,
      pressureGain: 22,
      isRareHybrid: true,
      isAoE: true,
      defaultMaxCharges: 2,
    ),
  ];

  static List<AlchemyItemSpec> get standard =>
      all.where((e) => !e.isRareHybrid).toList();

  static List<AlchemyItemSpec> get rareHybrids =>
      all.where((e) => e.isRareHybrid).toList();

  static AlchemyItemSpec byId(String id) =>
      all.firstWhere((e) => e.id == id);

  static List<AlchemyItemSpec> byElement(ElementType elem) =>
      all.where((e) => e.element == elem).toList();
}

class SatchelItem {
  const SatchelItem({
    required this.uid,
    required this.specId,
    required this.col,
    required this.row,
    this.tier = 1,
    this.charges = 3,
    this.maxCharges = 3,
    this.ashSealed = false,
  });

  final String uid;
  final String specId;
  final int col;
  final int row;
  final int tier; // 1, 2, or 3
  final int charges; // 3 -> 2 -> 1 -> 0 (shatters!)
  final int maxCharges; // default 3 (or 2 for rare hybrids / Thin Glass; +1 with Crystal Stopper)
  final bool ashSealed;

  SatchelCoord get coord => SatchelCoord(col, row);
  AlchemyItemSpec get spec => ItemCatalog.byId(specId);
  bool get isEmpty => charges <= 0;

  double get tierMultiplier => switch (tier) {
        2 => 1.45,
        3 => 2.0,
        _ => 1.0,
      };

  String get tierRoman => switch (tier) {
        2 => 'II',
        3 => 'III',
        _ => 'I',
      };

  int get sellValue {
    final chargeRatio = maxCharges > 0 ? (charges / maxCharges) : 1.0;
    return max(4, (spec.basePrice * tierMultiplier * 0.55 * chargeRatio).round());
  }

  bool canMergeWith(SatchelItem other) =>
      uid != other.uid &&
      specId == other.specId &&
      tier == other.tier &&
      tier < 3 &&
      !ashSealed &&
      !other.ashSealed;

  SatchelItem copyWith({
    String? uid,
    String? specId,
    int? col,
    int? row,
    int? tier,
    int? charges,
    int? maxCharges,
    bool? ashSealed,
  }) {
    return SatchelItem(
      uid: uid ?? this.uid,
      specId: specId ?? this.specId,
      col: col ?? this.col,
      row: row ?? this.row,
      tier: tier ?? this.tier,
      charges: charges ?? this.charges,
      maxCharges: maxCharges ?? this.maxCharges,
      ashSealed: ashSealed ?? this.ashSealed,
    );
  }

  Map<String, dynamic> toJson() => {
        'uid': uid,
        'specId': specId,
        'col': col,
        'row': row,
        'tier': tier,
        'charges': charges,
        'maxCharges': maxCharges,
      };

  factory SatchelItem.fromJson(Map<String, dynamic> json) => SatchelItem(
        uid: json['uid'] as String,
        specId: json['specId'] as String,
        col: json['col'] as int,
        row: json['row'] as int,
        tier: (json['tier'] as int?) ?? 1,
        charges: (json['charges'] as int?) ?? 3,
        maxCharges: (json['maxCharges'] as int?) ?? 3,
      );
}

enum ReactionType {
  // 10 Positive Order-Dependent Reactions
  electroShock,
  solidFreeze,
  thermalShatter,
  hellfireBlast,
  gasDetonation,
  corrosiveBile,
  toxicMire,
  superconductArc,
  forbiddenResonance,
  plasmaSpark,

  // 4 Negative Anti-Synergies (punish careless ordering!)
  extinguish,
  washOff,
  insulation,
  frozenVenom,
}

class ReactionRecipe {
  const ReactionRecipe({
    required this.type,
    required this.id,
    required this.nameTr,
    required this.primerLabelTr,
    required this.primerColor,
    required this.triggerElement,
    required this.effectTr,
    required this.color,
    required this.sfxId,
    this.isNegative = false,
  });

  final ReactionType type;
  final String id;
  final String nameTr;
  final String primerLabelTr;
  final Color primerColor;
  final ElementType? triggerElement; // null = any positive reaction (Forbidden Resonance)
  final String effectTr;
  final Color color;
  final String sfxId;
  final bool isNegative;
}

class ReactionCatalog {
  ReactionCatalog._();

  static const List<ReactionRecipe> positiveReactions = [
    ReactionRecipe(
      type: ReactionType.electroShock,
      id: 'electro_shock',
      nameTr: 'Elektro-Şok',
      primerLabelTr: 'Islak (Su)',
      primerColor: Color(0xFF3A8FD6),
      triggerElement: ElementType.volt,
      effectTr: '+15 Bonus Hasar + Şok (-%30 saldırı & kalkan engeli)',
      color: Color(0xFFFFE57F),
      sfxId: 'lightning',
    ),
    ReactionRecipe(
      type: ReactionType.solidFreeze,
      id: 'solid_freeze',
      nameTr: 'Katı Donma',
      primerLabelTr: 'Islak (Su)',
      primerColor: Color(0xFF3A8FD6),
      triggerElement: ElementType.frost,
      effectTr: 'Düşman DONAR (normal tur iptal / Boss -%50 hasar) + +8 Kalkan',
      color: Color(0xFF9BE7FF),
      sfxId: 'frost',
    ),
    ReactionRecipe(
      type: ReactionType.thermalShatter,
      id: 'thermal_shatter',
      nameTr: 'Termal Kırılma',
      primerLabelTr: 'Donuk / Donmuş',
      primerColor: Color(0xFF7DC2D6),
      triggerElement: ElementType.ember,
      effectTr: '+16 Zırh Delici Hasar + düşman kalkanının %50\'si kırılır',
      color: Color(0xFFFFB266),
      sfxId: 'steam',
    ),
    ReactionRecipe(
      type: ReactionType.hellfireBlast,
      id: 'hellfire_blast',
      nameTr: 'Cehennem Patlaması',
      primerLabelTr: 'Yağlı (Zift)',
      primerColor: Color(0xFF8E5B32),
      triggerElement: ElementType.ember,
      effectTr: '+16 Bonus Hasar + +6 Yanık (Yağ tutuşur)',
      color: Color(0xFFFF6E2E),
      sfxId: 'steam',
    ),
    ReactionRecipe(
      type: ReactionType.gasDetonation,
      id: 'gas_detonation',
      nameTr: 'Gaz Patlaması',
      primerLabelTr: 'Zehirli (≥3)',
      primerColor: Color(0xFF74B33D),
      triggerElement: ElementType.ember,
      effectTr: 'Mevcut Zehir ×2.5 anlık patlama hasarı + 3 Yanık',
      color: Color(0xFFD6E04E),
      sfxId: 'acid',
    ),
    ReactionRecipe(
      type: ReactionType.corrosiveBile,
      id: 'corrosive_bile',
      nameTr: 'Yapışkan Asit',
      primerLabelTr: 'Yağlı (Zift)',
      primerColor: Color(0xFF8E5B32),
      triggerElement: ElementType.venom,
      effectTr: 'Düşman kalkanını tamamen eritir + Zehir +%60 (min +4)',
      color: Color(0xFF9EE04E),
      sfxId: 'acid',
    ),
    ReactionRecipe(
      type: ReactionType.toxicMire,
      id: 'toxic_mire',
      nameTr: 'Zehirli Bataklık',
      primerLabelTr: 'Islak (Su)',
      primerColor: Color(0xFF3A8FD6),
      triggerElement: ElementType.venom,
      effectTr: '+4 Zehir + 2 tur Veba (iyileşme engeli & Zehir +%35)',
      color: Color(0xFF5DC47B),
      sfxId: 'splash',
    ),
    ReactionRecipe(
      type: ReactionType.superconductArc,
      id: 'superconduct_arc',
      nameTr: 'Süperiletken Ark',
      primerLabelTr: 'Donuk / Kalkanlı',
      primerColor: Color(0xFF7DC2D6),
      triggerElement: ElementType.volt,
      effectTr: '+13 Zırh Delici Hasar + +15 İmbik Basıncı',
      color: Color(0xFFBCEBFF),
      sfxId: 'lightning',
    ),
    ReactionRecipe(
      type: ReactionType.forbiddenResonance,
      id: 'forbidden_resonance',
      nameTr: 'Yasak Rezonans',
      primerLabelTr: 'Lanetli (Gölge)',
      primerColor: Color(0xFFB52B3B),
      triggerElement: null,
      effectTr: 'Lanetli hedefteki her pozitif tepkime +%35 güçlenir + +5 Can Çalma',
      color: Color(0xFFFF6B78),
      sfxId: 'void',
    ),
    ReactionRecipe(
      type: ReactionType.plasmaSpark,
      id: 'plasma_spark',
      nameTr: 'Plazma Kıvılcımı',
      primerLabelTr: 'Yanık (Ateş)',
      primerColor: Color(0xFFE06528),
      triggerElement: ElementType.volt,
      effectTr: '+10 Hasar + turda ilk kez +1 Bonus Eter (4. Şişe Hakkı!)',
      color: Color(0xFFFFB84D),
      sfxId: 'lightning',
    ),
  ];

  static const List<ReactionRecipe> negativeReactions = [
    ReactionRecipe(
      type: ReactionType.extinguish,
      id: 'extinguish',
      nameTr: 'Sönme (Karşı-Tepkime)',
      primerLabelTr: 'Yanık (Ateş)',
      primerColor: Color(0xFFE06528),
      triggerElement: ElementType.water,
      effectTr: 'CEZA: Tüm Yanık silinir! Su hasarı -%40, İmbik -15',
      color: Color(0xFFC9343E),
      sfxId: 'extinguish',
      isNegative: true,
    ),
    ReactionRecipe(
      type: ReactionType.washOff,
      id: 'wash_off',
      nameTr: 'Yıkanma (Karşı-Tepkime)',
      primerLabelTr: 'Yağlı (Zift)',
      primerColor: Color(0xFF8E5B32),
      triggerElement: ElementType.water,
      effectTr: 'CEZA: Yağlı kaplama akar gider, bonus oluşmaz, İmbik -15',
      color: Color(0xFFC9343E),
      sfxId: 'extinguish',
      isNegative: true,
    ),
    ReactionRecipe(
      type: ReactionType.insulation,
      id: 'insulation',
      nameTr: 'Yalıtım (Karşı-Tepkime)',
      primerLabelTr: 'Yağlı (Zift)',
      primerColor: Color(0xFF8E5B32),
      triggerElement: ElementType.volt,
      effectTr: 'CEZA: Yağ elektriği yalıtır — hasar -%50, Şok olmaz, İmbik -15',
      color: Color(0xFFC9343E),
      sfxId: 'extinguish',
      isNegative: true,
    ),
    ReactionRecipe(
      type: ReactionType.frozenVenom,
      id: 'frozen_venom',
      nameTr: 'Donuk Damar (Karşı-Tepkime)',
      primerLabelTr: 'Donuk / Donmuş',
      primerColor: Color(0xFF7DC2D6),
      triggerElement: ElementType.venom,
      effectTr: 'CEZA: Soğuk zehri dondurur — Zehir yükü -%50, İmbik -15',
      color: Color(0xFFC9343E),
      sfxId: 'extinguish',
      isNegative: true,
    ),
  ];

  static List<ReactionRecipe> get all => [
        ...positiveReactions,
        ...negativeReactions,
      ];

  static ReactionRecipe byType(ReactionType type) =>
      all.firstWhere((r) => r.type == type);
}

class RelicSpec {
  const RelicSpec({
    required this.id,
    required this.nameTr,
    required this.effectTr,
    required this.color,
  });

  final String id;
  final String nameTr;
  final String effectTr;
  final Color color;
}

class RelicCatalog {
  RelicCatalog._();

  static const List<RelicSpec> all = [
    RelicSpec(
      id: 'crystal_stopper',
      nameTr: 'Kristal Tıpa',
      effectTr: 'Mağazadan alınan her yeni şişe 4/4 Şarj ile başlar!',
      color: Color(0xFF3A8FD6),
    ),
    RelicSpec(
      id: 'merchant_seal',
      nameTr: 'Tüccar Mührü',
      effectTr: 'Her mağaza ziyaretinde ilk Yenileme (Reroll) ÜCRETSİZ!',
      color: Color(0xFFF0D594),
    ),
    RelicSpec(
      id: 'cracked_hourglass',
      nameTr: 'Çatlak Kum Saati',
      effectTr: 'Her savaşın ilk turunda +1 Eter (4 Şişe Hakkı).',
      color: Color(0xFFE5B53A),
    ),
    RelicSpec(
      id: 'alchemist_gloves',
      nameTr: 'Simyacı Eldiveni',
      effectTr: 'Aynı turda 2+ pozitif tepkime (Usta Sentez) +10 ekstra Kalkan.',
      color: Color(0xFFC49B54),
    ),
    RelicSpec(
      id: 'crimson_cinder',
      nameTr: 'Kızıl Kor Taşı',
      effectTr: 'Uygulanan tüm Yanık yükleri +%50 artar.',
      color: Color(0xFFE06528),
    ),
    RelicSpec(
      id: 'silver_alembic',
      nameTr: 'Gümüş İmbik',
      effectTr: 'İmbik Basıncı kazanımı +%30 artar.',
      color: Color(0xFFBAC9D4),
    ),
    RelicSpec(
      id: 'plague_censer',
      nameTr: 'Veba Buhurdanı',
      effectTr: 'Her savaş başında düşmana 3 Zehir (bağışık değilse).',
      color: Color(0xFF74B33D),
    ),
    RelicSpec(
      id: 'obsidian_mortar',
      nameTr: 'Obsidyen Havan',
      effectTr: 'Tüm pozitif tepkime hasarları +4 artar.',
      color: Color(0xFF7F8494),
    ),
    RelicSpec(
      id: 'frost_lens',
      nameTr: 'Kırağı Merceği',
      effectTr: 'Tüm Kalkan kazanımları +%25 artar.',
      color: Color(0xFF7DC2D6),
    ),
    RelicSpec(
      id: 'blood_chalice',
      nameTr: 'Kan Kadehi',
      effectTr: 'Her savaş zaferinde +8 Can ve +10 Altın kazanırsın.',
      color: Color(0xFFB52B3B),
    ),
  ];

  static RelicSpec byId(String id) =>
      all.firstWhere((r) => r.id == id);
}
