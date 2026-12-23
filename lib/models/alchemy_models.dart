import 'dart:ui';

enum ElementType {
  ember,
  frost,
  venom,
  volt,
  bloodHoney,
  voidAsh,
}

extension ElementTypeX on ElementType {
  String get labelTr => switch (this) {
        ElementType.ember => 'Köz',
        ElementType.frost => 'Kırağı',
        ElementType.venom => 'Zehir',
        ElementType.volt => 'Kıvılcım',
        ElementType.bloodHoney => 'Kan-Bal',
        ElementType.voidAsh => 'Gölge',
      };

  Color get color => switch (this) {
        ElementType.ember => const Color(0xFFE06528),
        ElementType.frost => const Color(0xFF7DC2D6),
        ElementType.venom => const Color(0xFF74B33D),
        ElementType.volt => const Color(0xFFE5B53A),
        ElementType.bloodHoney => const Color(0xFFB52B3B),
        ElementType.voidAsh => const Color(0xFF3E8273),
      };

  Color get glowColor => switch (this) {
        ElementType.ember => const Color(0xFFFFAF4D),
        ElementType.frost => const Color(0xFFD8F6FF),
        ElementType.venom => const Color(0xFFC3F073),
        ElementType.volt => const Color(0xFFFFF1A8),
        ElementType.bloodHoney => const Color(0xFFFF6B78),
        ElementType.voidAsh => const Color(0xFF8AE0C8),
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
    this.pressureGain = 10,
    this.chainDoubleBurn = false,
    this.bonusPoisonPerNeighbor = 0,
    this.bonusVoltOnChain = 0,
    this.bonusVoltPerChainStep = 0,
    this.leechIfPoisonedHeal = 0,
    this.leechIfPoisonedShield = 0,
    this.isCatalyst = false,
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
  final int pressureGain;

  final bool chainDoubleBurn;
  final int bonusPoisonPerNeighbor;
  final int bonusVoltOnChain;
  final int bonusVoltPerChainStep;
  final int leechIfPoisonedHeal;
  final int leechIfPoisonedShield;
  final bool isCatalyst;

  String get assetPath => 'assets/images/item_$id.png';
  String get flameImageName => 'item_$id.png';
}

class ItemCatalog {
  ItemCatalog._();

  static const List<AlchemyItemSpec> all = [
    // Ember
    AlchemyItemSpec(
      id: 'ember_flask',
      name: 'Köz İksiri',
      shortName: 'Köz',
      element: ElementType.ember,
      conduits: ConduitMask.all,
      basePrice: 30,
      summaryTr: '8 Hasar + 2 Yanık',
      damage: 8,
      burn: 2,
      pressureGain: 12,
    ),
    AlchemyItemSpec(
      id: 'sulfur_jar',
      name: 'Sülfür Kavanozu',
      shortName: 'Sülfür',
      element: ElementType.ember,
      conduits: ConduitMask.horizontal,
      basePrice: 36,
      summaryTr: '5 Hasar + 4 Yanık (zincirde 2×)',
      damage: 5,
      burn: 4,
      chainDoubleBurn: true,
      pressureGain: 13,
    ),
    // Frost
    AlchemyItemSpec(
      id: 'frost_vial',
      name: 'Ayaz Şişesi',
      shortName: 'Ayaz',
      element: ElementType.frost,
      conduits: ConduitMask.all,
      basePrice: 30,
      summaryTr: '7 Kalkan + 4 Hasar',
      shield: 7,
      damage: 4,
      pressureGain: 12,
    ),
    AlchemyItemSpec(
      id: 'glacier_chalice',
      name: 'Buzul Kadehi',
      shortName: 'Buzul',
      element: ElementType.frost,
      conduits: ConduitMask.vertical,
      basePrice: 38,
      summaryTr: '10 Kalkan + 1 Donukluk',
      shield: 10,
      chill: 1,
      pressureGain: 12,
    ),
    // Venom
    AlchemyItemSpec(
      id: 'venom_extract',
      name: 'Engerek Özü',
      shortName: 'Engerek',
      element: ElementType.venom,
      conduits: ConduitMask.all,
      basePrice: 32,
      summaryTr: '4 Hasar + 4 Zehir',
      damage: 4,
      poison: 4,
      pressureGain: 12,
    ),
    AlchemyItemSpec(
      id: 'dark_mushroom',
      name: 'Karanlık Mantar',
      shortName: 'Mantar',
      element: ElementType.venom,
      conduits: ConduitMask.all,
      basePrice: 40,
      summaryTr: '3 Zehir (+2 komşu Zehir/Kan)',
      poison: 3,
      bonusPoisonPerNeighbor: 2,
      pressureGain: 14,
    ),
    // Volt
    AlchemyItemSpec(
      id: 'volt_coil',
      name: 'Bakır Bobin',
      shortName: 'Bobin',
      element: ElementType.volt,
      conduits: ConduitMask.all,
      basePrice: 34,
      summaryTr: '7 Hasar (2+ zincirde +5 Şok)',
      damage: 7,
      bonusVoltOnChain: 5,
      pressureGain: 13,
    ),
    AlchemyItemSpec(
      id: 'storm_jar',
      name: 'Fırtına Kavanozu',
      shortName: 'Fırtına',
      element: ElementType.volt,
      conduits: ConduitMask.all,
      basePrice: 44,
      summaryTr: '5 Hasar (+3/zincir adımı Şok)',
      damage: 5,
      bonusVoltPerChainStep: 3,
      pressureGain: 14,
    ),
    // Blood-Honey
    AlchemyItemSpec(
      id: 'blood_nectar',
      name: 'Kızıl Nektar',
      shortName: 'Nektar',
      element: ElementType.bloodHoney,
      conduits: ConduitMask.all,
      basePrice: 36,
      summaryTr: '5 Hasar + 5 Can Yenile',
      damage: 5,
      heal: 5,
      pressureGain: 12,
    ),
    AlchemyItemSpec(
      id: 'leech_jar',
      name: 'Sülük Kavanozu',
      shortName: 'Sülük',
      element: ElementType.bloodHoney,
      conduits: ConduitMask.vertical,
      basePrice: 42,
      summaryTr: '7 Hasar (zehirliyse +6 Can, +4 Kalkan)',
      damage: 7,
      leechIfPoisonedHeal: 6,
      leechIfPoisonedShield: 4,
      pressureGain: 13,
    ),
    // Void Ash
    AlchemyItemSpec(
      id: 'void_ash',
      name: 'Gölge Külü',
      shortName: 'Gölge',
      element: ElementType.voidAsh,
      conduits: ConduitMask.all,
      basePrice: 38,
      summaryTr: '6 Zırh Delici + 2 Lanet',
      piercingDamage: 6,
      curse: 2,
      pressureGain: 14,
    ),
    AlchemyItemSpec(
      id: 'rune_catalyst',
      name: 'Rünlü Katalizör',
      shortName: 'Rün',
      element: ElementType.voidAsh,
      conduits: ConduitMask.all,
      basePrice: 48,
      summaryTr: '+25 Basınç, komşu tepkime +%40',
      pressureGain: 25,
      isCatalyst: true,
    ),
  ];

  static AlchemyItemSpec byId(String id) =>
      all.firstWhere((e) => e.id == id);
}

class SatchelItem {
  const SatchelItem({
    required this.uid,
    required this.specId,
    required this.col,
    required this.row,
    this.tier = 1,
    this.usedThisTurn = false,
    this.ashSealed = false,
  });

  final String uid;
  final String specId;
  final int col;
  final int row;
  final int tier; // 1, 2, or 3
  final bool usedThisTurn;
  final bool ashSealed;

  SatchelCoord get coord => SatchelCoord(col, row);
  AlchemyItemSpec get spec => ItemCatalog.byId(specId);

  double get tierMultiplier => switch (tier) {
        2 => 1.5,
        3 => 2.1,
        _ => 1.0,
      };

  String get tierRoman => switch (tier) {
        2 => 'II',
        3 => 'III',
        _ => 'I',
      };

  int get sellValue => (spec.basePrice * tierMultiplier * 0.55).round();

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
    bool? usedThisTurn,
    bool? ashSealed,
  }) {
    return SatchelItem(
      uid: uid ?? this.uid,
      specId: specId ?? this.specId,
      col: col ?? this.col,
      row: row ?? this.row,
      tier: tier ?? this.tier,
      usedThisTurn: usedThisTurn ?? this.usedThisTurn,
      ashSealed: ashSealed ?? this.ashSealed,
    );
  }
}

enum ReactionType {
  scaldingSteam,
  corrosiveBile,
  crimsonArc,
  abyssalRime,
  plagueMiasma,
  hellfire,
  cryoShock,
  resonance,
}

class ReactionRecipe {
  const ReactionRecipe({
    required this.type,
    required this.id,
    required this.nameTr,
    required this.first,
    required this.second,
    required this.effectTr,
    required this.color,
    required this.sfxId,
  });

  final ReactionType type;
  final String id;
  final String nameTr;
  final ElementType first;
  final ElementType second;
  final String effectTr;
  final Color color;
  final String sfxId;
}

class ReactionCatalog {
  ReactionCatalog._();

  static const List<ReactionRecipe> namedReactions = [
    ReactionRecipe(
      type: ReactionType.scaldingSteam,
      id: 'scalding_steam',
      nameTr: 'Haşlayan Buhar',
      first: ElementType.ember,
      second: ElementType.frost,
      effectTr: '+10 Zırh Delici + 2 tur Sis (-%25 düşman saldırısı)',
      color: Color(0xFFD8C9B8),
      sfxId: 'steam',
    ),
    ReactionRecipe(
      type: ReactionType.corrosiveBile,
      id: 'corrosive_bile',
      nameTr: 'Yapışkan Asit',
      first: ElementType.venom,
      second: ElementType.bloodHoney,
      effectTr: 'Düşman kalkanını eritir + Zehir +%50 (min +3)',
      color: Color(0xFF9EE04E),
      sfxId: 'acid',
    ),
    ReactionRecipe(
      type: ReactionType.crimsonArc,
      id: 'crimson_arc',
      nameTr: 'Kızıl Yıldırım',
      first: ElementType.volt,
      second: ElementType.ember,
      effectTr: '+12 Hasar + turda ilk kez +1 Eter İadesi',
      color: Color(0xFFFFB84D),
      sfxId: 'lightning',
    ),
    ReactionRecipe(
      type: ReactionType.abyssalRime,
      id: 'abyssal_rime',
      nameTr: 'Kara Ayaz',
      first: ElementType.frost,
      second: ElementType.voidAsh,
      effectTr: '+12 Kalkan + düşmana 2 tur Donukluk',
      color: Color(0xFF66C9BA),
      sfxId: 'frost',
    ),
    ReactionRecipe(
      type: ReactionType.plagueMiasma,
      id: 'plague_miasma',
      nameTr: 'Veba Sisi',
      first: ElementType.venom,
      second: ElementType.voidAsh,
      effectTr: '+8 Hasar + +6 Can Çalma + 2 tur Lanet (+%25 hasar)',
      color: Color(0xFF72C97D),
      sfxId: 'void',
    ),
    ReactionRecipe(
      type: ReactionType.hellfire,
      id: 'hellfire',
      nameTr: 'Cehennem Alevi',
      first: ElementType.ember,
      second: ElementType.voidAsh,
      effectTr: '+14 Hasar + 4 Yanık',
      color: Color(0xFFFF6E2E),
      sfxId: 'steam',
    ),
    ReactionRecipe(
      type: ReactionType.cryoShock,
      id: 'cryo_shock',
      nameTr: 'Süperiletken Şok',
      first: ElementType.volt,
      second: ElementType.frost,
      effectTr: '+11 Hasar (Kalkanlı/Donuk düşmana 2× = 22)',
      color: Color(0xFFBCEBFF),
      sfxId: 'lightning',
    ),
  ];

  static const ReactionRecipe resonanceRecipe = ReactionRecipe(
    type: ReactionType.resonance,
    id: 'resonance',
    nameTr: 'Simya Rezonansı',
    first: ElementType.ember,
    second: ElementType.ember,
    effectTr: 'Aynı elementler: +%30 etki + zincir devamı',
    color: Color(0xFFF0D594),
    sfxId: 'brew_chain',
  );

  static ReactionRecipe byType(ReactionType type) {
    if (type == ReactionType.resonance) return resonanceRecipe;
    return namedReactions.firstWhere((r) => r.type == type);
  }

  static ReactionRecipe? forPair(ElementType a, ElementType b) {
    if (a == b) return resonanceRecipe;
    for (final recipe in namedReactions) {
      final matchDirect = recipe.first == a && recipe.second == b;
      final matchSwap = recipe.first == b && recipe.second == a;
      if (matchDirect || matchSwap) return recipe;
    }
    return null;
  }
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
      id: 'cracked_hourglass',
      nameTr: 'Çatlak Kum Saati',
      effectTr: 'Her savaşın ilk turunda +1 Eter.',
      color: Color(0xFFE5B53A),
    ),
    RelicSpec(
      id: 'alchemist_gloves',
      nameTr: 'Simyacı Eldiveni',
      effectTr: '3+ eşyalı her zincirde +6 Kalkan.',
      color: Color(0xFFC49B54),
    ),
    RelicSpec(
      id: 'crimson_cinder',
      nameTr: 'Kızıl Kor Taşı',
      effectTr: 'Uygulanan tüm Yanık yükleri +%50.',
      color: Color(0xFFE06528),
    ),
    RelicSpec(
      id: 'silver_alembic',
      nameTr: 'Gümüş İmbik',
      effectTr: 'Alembik Basıncı kazanımı +%25.',
      color: Color(0xFFBAC9D4),
    ),
    RelicSpec(
      id: 'plague_censer',
      nameTr: 'Veba Buhurdanı',
      effectTr: 'Her savaş başında düşmana 3 Zehir.',
      color: Color(0xFF74B33D),
    ),
    RelicSpec(
      id: 'obsidian_mortar',
      nameTr: 'Obsidyen Havan',
      effectTr: 'Tepkimelerin verdiği düz hasar +3.',
      color: Color(0xFF5D606B),
    ),
    RelicSpec(
      id: 'frost_lens',
      nameTr: 'Kırağı Merceği',
      effectTr: 'Tüm Kalkan kazanımları +%20.',
      color: Color(0xFF7DC2D6),
    ),
    RelicSpec(
      id: 'blood_chalice',
      nameTr: 'Kan Kadehi',
      effectTr: 'Her savaş zaferinde +7 Can iyileşir.',
      color: Color(0xFFB52B3B),
    ),
  ];

  static RelicSpec byId(String id) =>
      all.firstWhere((r) => r.id == id);
}
