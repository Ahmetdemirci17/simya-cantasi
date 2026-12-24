import 'dart:math';

import 'achievement_models.dart';
import 'alchemy_models.dart';
import 'difficulty_config.dart';
import 'enemy_models.dart';
import 'hero_class.dart';

enum RunNodeKind {
  combat,
  duoCombat,
  altar,
  camp,
  treasure,
  elite,
  boss,
}

extension RunNodeKindX on RunNodeKind {
  String get labelTr => switch (this) {
        RunNodeKind.combat => 'Çatışma',
        RunNodeKind.duoCombat => 'Sürü Çatışması',
        RunNodeKind.altar => 'Karanlık Sunak',
        RunNodeKind.camp => 'Fener Kampı',
        RunNodeKind.treasure => 'Simya Sandığı',
        RunNodeKind.elite => 'Elit Muhafız',
        RunNodeKind.boss => 'Bölüm Boss',
      };

  bool get isCombat =>
      this == RunNodeKind.combat ||
      this == RunNodeKind.duoCombat ||
      this == RunNodeKind.elite ||
      this == RunNodeKind.boss;
}

enum DailyMutator {
  none,
  thinGlass, // 2/2 charges, +30% dmg, +50% gold
  stormNight, // enemies start soaked 3t, +20% HP
  generousLantern, // Reroll 5g, -20% shop prices, +15% enemy dmg
  cursedBounty, // +25 starting pressure per battle, 1 cursed tile
}

extension DailyMutatorX on DailyMutator {
  String get nameTr => switch (this) {
        DailyMutator.none => 'Standart',
        DailyMutator.thinGlass => 'İnce Cam',
        DailyMutator.stormNight => 'Fırtına Gecesi',
        DailyMutator.generousLantern => 'Cömert Fener',
        DailyMutator.cursedBounty => 'Lanetli Bereket',
      };

  String get descTr => switch (this) {
        DailyMutator.none => '',
        DailyMutator.thinGlass => 'Şişeler 2/2 şarjlı ama +%30 hasar & +%50 altın!',
        DailyMutator.stormNight => 'Tüm düşmanlar Islak (3t) başlar ama Canları +%20!',
        DailyMutator.generousLantern => 'Reroll 5g, mağaza %20 indirimli, düşman saldırısı +%15!',
        DailyMutator.cursedBounty => 'Her savaş +25 İmbik Basıncı ile başlar • 1 Lanetli Karo!',
      };
}

class DailyChallengeInfo {
  const DailyChallengeInfo({
    required this.dateKey,
    required this.seed,
    required this.mutator,
    required this.heroClass,
  });

  final String dateKey;
  final int seed;
  final DailyMutator mutator;
  final HeroClassId heroClass;

  static DailyChallengeInfo forDate(DateTime dt) {
    final y = dt.year;
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final dateKey = '$y-$m-$d';
    final seed = y * 10000 + dt.month * 100 + dt.day;
    const mutators = [
      DailyMutator.thinGlass,
      DailyMutator.stormNight,
      DailyMutator.generousLantern,
      DailyMutator.cursedBounty,
    ];
    final mutator = mutators[seed % mutators.length];
    final cls = HeroClassId.values[seed % HeroClassId.values.length];
    return DailyChallengeInfo(
      dateKey: dateKey,
      seed: seed,
      mutator: mutator,
      heroClass: cls,
    );
  }
}

class RunNode {
  const RunNode({
    required this.id,
    required this.act,
    required this.row,
    required this.col,
    required this.kind,
    required this.titleTr,
    this.enemyIds = const [],
    this.nextNodeIds = const [],
    this.completed = false,
  });

  final int id;
  final int act;
  final int row; // 0..4 (Row 0 entry -> Row 1-3 branching -> Row 4 Boss)
  final int col; // 0..2 horizontal slot
  final RunNodeKind kind;
  final String titleTr;
  final List<String> enemyIds;
  final List<int> nextNodeIds;
  final bool completed;

  String? get primaryEnemyId => enemyIds.isNotEmpty ? enemyIds.first : null;

  RunNode copyWith({bool? completed}) => RunNode(
        id: id,
        act: act,
        row: row,
        col: col,
        kind: kind,
        titleTr: titleTr,
        enemyIds: enemyIds,
        nextNodeIds: nextNodeIds,
        completed: completed ?? this.completed,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'act': act,
        'row': row,
        'col': col,
        'kind': kind.name,
        'titleTr': titleTr,
        'enemyIds': enemyIds,
        'nextNodeIds': nextNodeIds,
        'completed': completed,
      };

  factory RunNode.fromJson(Map<String, dynamic> json) => RunNode(
        id: json['id'] as int,
        act: json['act'] as int,
        row: json['row'] as int,
        col: json['col'] as int,
        kind: RunNodeKind.values.firstWhere(
          (e) => e.name == json['kind'],
          orElse: () => RunNodeKind.combat,
        ),
        titleTr: json['titleTr'] as String,
        enemyIds: (json['enemyIds'] as List<dynamic>).cast<String>(),
        nextNodeIds: (json['nextNodeIds'] as List<dynamic>).cast<int>(),
        completed: (json['completed'] as bool?) ?? false,
      );
}

class AltarChoice {
  const AltarChoice({
    required this.labelTr,
    required this.descTr,
    this.hpDelta = 0,
    this.maxHpDelta = 0,
    this.goldDelta = 0,
    this.grantRandomRelic = false,
    this.upgradeRandomItem = false,
    this.grantRandomItem = false,
    this.grantDoubleFlask = false,
    this.refillAllChargesByOne = false,
    this.purifyOneCurse = false,
  });

  final String labelTr;
  final String descTr;
  final int hpDelta;
  final int maxHpDelta;
  final int goldDelta;
  final bool grantRandomRelic;
  final bool upgradeRandomItem;
  final bool grantRandomItem;
  final bool grantDoubleFlask;
  final bool refillAllChargesByOne;
  final bool purifyOneCurse;
}

class AltarEventSpec {
  const AltarEventSpec({
    required this.id,
    required this.titleTr,
    required this.storyTr,
    required this.choices,
  });

  final String id;
  final String titleTr;
  final String storyTr;
  final List<AltarChoice> choices;
}

class AltarEventCatalog {
  AltarEventCatalog._();

  static const List<AltarEventSpec> all = [
    AltarEventSpec(
      id: 'crimson_fountain',
      titleTr: 'Kızıl İmbik Çeşmesi',
      storyTr:
          'Çatlak mermer çeşmeden sıcak, bakır kokulu bir sıvı damlıyor. Dibi antik yadigârlarla dolu.',
      choices: [
        AltarChoice(
          labelTr: 'Şişeleri Tazele',
          descTr: 'Çantandaki tüm şişeler +1 Şarj kazanır (maks. sınırına kadar).',
          refillAllChargesByOne: true,
        ),
        AltarChoice(
          labelTr: 'Kana Karşılık Yadigâr',
          descTr: '-10 Can • Rastgele 1 Yadigâr kazan.',
          hpDelta: -10,
          grantRandomRelic: true,
        ),
        AltarChoice(
          labelTr: 'Bir Yudum İç',
          descTr: '+22 Can iyileşir.',
          hpDelta: 22,
        ),
      ],
    ),
    AltarEventSpec(
      id: 'whispering_furnace',
      titleTr: 'Fısıldayan Kül Ocağı',
      storyTr:
          'Terk edilmiş bir simya ocağı hâlâ köz halinde yanıyor. Üstünde paslı bir damıtma borusu sallanıyor.',
      choices: [
        AltarChoice(
          labelTr: 'Şişeyi Damıt & Doldur',
          descTr: 'Rastgele 1 şişe Seviye atlar (I→II / II→III) ve tam dolar.',
          upgradeRandomItem: true,
        ),
        AltarChoice(
          labelTr: 'Közde Dinlen',
          descTr: '+16 Can ve +6 Maks. Can.',
          hpDelta: 16,
          maxHpDelta: 6,
        ),
        AltarChoice(
          labelTr: 'Raftan Çift Şişe Al',
          descTr: 'Rastgele 2 taze şişe kazan.',
          grantDoubleFlask: true,
        ),
      ],
    ),
    AltarEventSpec(
      id: 'bone_scale',
      titleTr: 'Kemik Terazi Sunağı',
      storyTr:
          'Karanlık mahzenin köşesindeki pirinç terazi tek bir damla cesaret bekliyor.',
      choices: [
        AltarChoice(
          labelTr: 'Kan Yemini',
          descTr: '-8 Maks. Can • 1 Yadigâr + 45 Altın.',
          maxHpDelta: -8,
          grantRandomRelic: true,
          goldDelta: 45,
        ),
        AltarChoice(
          labelTr: 'Lanet Arındırma',
          descTr: 'Varsa 1 Lanetli Karoyu temizle & tüm şişelere +1 Şarj.',
          purifyOneCurse: true,
          refillAllChargesByOne: true,
        ),
        AltarChoice(
          labelTr: 'Güvenli Dua',
          descTr: '+20 Can iyileşir.',
          hpDelta: 20,
        ),
      ],
    ),
    AltarEventSpec(
      id: 'sunken_archive',
      titleTr: 'Batık Simya Arşivi',
      storyTr:
          'Kırık cam raflar arasında henüz bozulmamış şişeler ve mühürlü bir kese parlıyor.',
      choices: [
        AltarChoice(
          labelTr: 'Gizli Rafı Yağmala',
          descTr: 'Rastgele 2 taze şişe + 20 Altın.',
          grantDoubleFlask: true,
          goldDelta: 20,
        ),
        AltarChoice(
          labelTr: 'Kendi Şişeni Damıt',
          descTr: 'Rastgele 1 şişe Seviye atlar & tam dolar.',
          upgradeRandomItem: true,
        ),
        AltarChoice(
          labelTr: 'Keseyi Al ve Kaç',
          descTr: '+65 Altın.',
          goldDelta: 65,
        ),
      ],
    ),
    AltarEventSpec(
      id: 'eclipse_mirror',
      titleTr: 'Tutulma Aynası',
      storyTr:
          'Siyah cıvalı ayna senin maskeni değil, daha güçlü ama yaralı bir yansımayı gösteriyor.',
      choices: [
        AltarChoice(
          labelTr: 'Yansımaya Dokun',
          descTr: '-12 Can • 1 şişe seviye atlar & +40 Altın.',
          hpDelta: -12,
          upgradeRandomItem: true,
          goldDelta: 40,
        ),
        AltarChoice(
          labelTr: 'Aynayı Kır',
          descTr: 'Lanetli karo varsa temizle, +10 Maks. Can.',
          purifyOneCurse: true,
          maxHpDelta: 10,
          hpDelta: 10,
        ),
        AltarChoice(
          labelTr: 'Şişeleri Doldur',
          descTr: 'Tüm şişeler +1 Şarj & +12 Can.',
          refillAllChargesByOne: true,
          hpDelta: 12,
        ),
      ],
    ),
    AltarEventSpec(
      id: 'plague_lantern',
      titleTr: 'Veba Feneri Tüccarı',
      storyTr:
          'Sislerin arasından yüzü görünmeyen yaşlı bir gölge elindeki parlak şişeleri uzatıyor.',
      choices: [
        AltarChoice(
          labelTr: 'Yadigâr Takası',
          descTr: '-30 Altın • Rastgele 1 Yadigâr (yeterli altın yoksa +30 Altın).',
          goldDelta: -30,
          grantRandomRelic: true,
        ),
        AltarChoice(
          labelTr: 'Şifa Dumanı',
          descTr: '+26 Can iyileşir.',
          hpDelta: 26,
        ),
        AltarChoice(
          labelTr: 'Taze Stok İste',
          descTr: 'Rastgele 2 taze şişe kazan.',
          grantDoubleFlask: true,
        ),
      ],
    ),
  ];

  static AltarEventSpec pickForAct(int act, Random rng) {
    final pool = List<AltarEventSpec>.of(all)..shuffle(rng);
    return pool[(act - 1) % pool.length];
  }
}

class RunState {
  RunState({
    required this.difficulty,
    required this.heroClass,
    required this.hp,
    required this.maxHp,
    required this.gold,
    required this.satchelItems,
    required this.cursedTiles,
    required this.relicIds,
    required this.currentAct,
    required this.actNodes,
    required this.lastCompletedNodeId,
    required this.score,
    required this.seed,
    required this.stats,
    this.isDaily = false,
    this.dailyDateKey,
    this.dailyMutator = DailyMutator.none,
    this.isEndless = false,
    this.nextUid = 20,
    this.discoveredReactions = const {},
  });

  factory RunState.newRun(
    DifficultyTier tier, {
    HeroClassId heroClass = HeroClassId.plagueAlchemist,
    DailyChallengeInfo? dailyInfo,
    int? seed,
    Random? random,
  }) {
    final effectiveClass = dailyInfo?.heroClass ?? heroClass;
    final effectiveSeed = dailyInfo?.seed ?? seed ?? (random?.nextInt(999999) ?? Random().nextInt(999999));
    final rng = random ?? Random(effectiveSeed);
    final cfg = DifficultyCatalog.byTier(tier);
    final cls = HeroClassCatalog.byId(effectiveClass);
    final mutator = dailyInfo?.mutator ?? DailyMutator.none;

    final startCharges = mutator == DailyMutator.thinGlass ? 2 : 3;
    final starterCoords = const [
      SatchelCoord(0, 1),
      SatchelCoord(1, 1),
      SatchelCoord(2, 1),
      SatchelCoord(0, 2),
      SatchelCoord(1, 2),
      SatchelCoord(2, 2),
    ];

    final starterItems = <SatchelItem>[];
    for (var i = 0; i < cls.starterItemSpecIds.length && i < starterCoords.length; i++) {
      final specId = cls.starterItemSpecIds[i];
      final spec = ItemCatalog.byId(specId);
      final ch = min(spec.defaultMaxCharges, startCharges);
      starterItems.add(
        SatchelItem(
          uid: 'i${i + 1}',
          specId: specId,
          col: starterCoords[i].col,
          row: starterCoords[i].row,
          charges: ch,
          maxCharges: ch,
        ),
      );
    }

    final cursed = <SatchelCoord>{};
    if (cfg.startsWithCursedTile || mutator == DailyMutator.cursedBounty) {
      cursed.add(const SatchelCoord(3, 3));
    }

    final startHp = max(30, cfg.startingHp + cls.hpOffset);
    final startGold = max(20, cfg.startingGold + cls.goldOffset);

    final act1Nodes = generateActBranchingMap(
      act: 1,
      tier: tier,
      rng: rng,
    );

    return RunState(
      difficulty: tier,
      heroClass: effectiveClass,
      hp: startHp,
      maxHp: startHp,
      gold: startGold,
      satchelItems: starterItems,
      cursedTiles: cursed,
      relicIds: [],
      currentAct: 1,
      actNodes: act1Nodes,
      lastCompletedNodeId: null,
      score: 0,
      seed: effectiveSeed,
      stats: RunStats(),
      isDaily: dailyInfo != null,
      dailyDateKey: dailyInfo?.dateKey,
      dailyMutator: mutator,
      isEndless: false,
      nextUid: 20,
      discoveredReactions: {},
    );
  }

  /// Builds a 5-row Slay-the-Spire style Directed Acyclic Graph for an Act:
  /// Row 0: Entry Combat (1 node)
  /// Row 1: 3 branches (Duo Swarm / Dark Altar / Lantern Camp)
  /// Row 2: 3 branches (Elite Pack / Alchemy Treasure / Regular Combat)
  /// Row 3: 2 branches (Lantern Camp / Elite or Altar)
  /// Row 4: Act Boss (converges all branches!)
  static List<RunNode> generateActBranchingMap({
    required int act,
    required DifficultyTier tier,
    required Random rng,
  }) {
    final normalizedAct = ((act - 1) % 3) + 1;
    final regulars = EnemyCatalog.regularsForAct(normalizedAct);
    final regA = regulars[rng.nextInt(regulars.length)];
    final regB = regulars[(regulars.indexOf(regA) + 1) % regulars.length];
    final duos = EncounterCatalog.duoPacksForAct(act);
    final duo = duos[rng.nextInt(duos.length)];
    final elitePack = EncounterCatalog.elitePackForAct(act);
    final addBossMinion =
        act >= 4 || tier == DifficultyTier.forbiddenMaster || tier == DifficultyTier.eclipse;
    final bossPack = EncounterCatalog.bossPackForAct(act, addMinion: addBossMinion);

    final actName = switch (normalizedAct) {
      1 => 'Kül Mahzeni',
      2 => 'Zehirli Sarnıç',
      _ => 'Tutulma Kulesi',
    };

    final baseId = act * 100;
    // IDs:
    // 0: Row 0 col 1 (Entry) -> connects to 1, 2, 3
    // 1: Row 1 col 0 (Duo Swarm) -> connects to 4, 5
    // 2: Row 1 col 1 (Dark Altar) -> connects to 4, 5, 6
    // 3: Row 1 col 2 (Lantern Camp) -> connects to 5, 6
    // 4: Row 2 col 0 (Elite Pack) -> connects to 7
    // 5: Row 2 col 1 (Alchemy Treasure) -> connects to 7, 8
    // 6: Row 2 col 2 (Regular Combat) -> connects to 8
    // 7: Row 3 col 0 (Lantern Camp) -> connects to 9
    // 8: Row 3 col 2 (Dark Altar) -> connects to 9
    // 9: Row 4 col 1 (Act Boss)
    return [
      RunNode(
        id: baseId + 0,
        act: act,
        row: 0,
        col: 1,
        kind: RunNodeKind.combat,
        titleTr: regA.nameTr,
        enemyIds: [regA.id],
        nextNodeIds: [baseId + 1, baseId + 2, baseId + 3],
      ),
      RunNode(
        id: baseId + 1,
        act: act,
        row: 1,
        col: 0,
        kind: RunNodeKind.duoCombat,
        titleTr: duo.titleTr,
        enemyIds: duo.enemyIds,
        nextNodeIds: [baseId + 4, baseId + 5],
      ),
      RunNode(
        id: baseId + 2,
        act: act,
        row: 1,
        col: 1,
        kind: RunNodeKind.altar,
        titleTr: '$actName Sunağı',
        nextNodeIds: [baseId + 4, baseId + 5, baseId + 6],
      ),
      RunNode(
        id: baseId + 3,
        act: act,
        row: 1,
        col: 2,
        kind: RunNodeKind.camp,
        titleTr: 'Fener Kampı',
        nextNodeIds: [baseId + 5, baseId + 6],
      ),
      RunNode(
        id: baseId + 4,
        act: act,
        row: 2,
        col: 0,
        kind: RunNodeKind.elite,
        titleTr: elitePack.titleTr,
        enemyIds: elitePack.enemyIds,
        nextNodeIds: [baseId + 7],
      ),
      RunNode(
        id: baseId + 5,
        act: act,
        row: 2,
        col: 1,
        kind: RunNodeKind.treasure,
        titleTr: 'Simya Sandığı',
        nextNodeIds: [baseId + 7, baseId + 8],
      ),
      RunNode(
        id: baseId + 6,
        act: act,
        row: 2,
        col: 2,
        kind: RunNodeKind.combat,
        titleTr: regB.nameTr,
        enemyIds: [regB.id],
        nextNodeIds: [baseId + 8],
      ),
      RunNode(
        id: baseId + 7,
        act: act,
        row: 3,
        col: 0,
        kind: RunNodeKind.camp,
        titleTr: 'Boss Öncesi Kamp',
        nextNodeIds: [baseId + 9],
      ),
      RunNode(
        id: baseId + 8,
        act: act,
        row: 3,
        col: 2,
        kind: RunNodeKind.altar,
        titleTr: 'Son Sunak',
        nextNodeIds: [baseId + 9],
      ),
      RunNode(
        id: baseId + 9,
        act: act,
        row: 4,
        col: 1,
        kind: RunNodeKind.boss,
        titleTr: bossPack.titleTr,
        enemyIds: bossPack.enemyIds,
        nextNodeIds: const [],
      ),
    ];
  }

  final DifficultyTier difficulty;
  final HeroClassId heroClass;
  int hp;
  int maxHp;
  int gold;
  final List<SatchelItem> satchelItems;
  final Set<SatchelCoord> cursedTiles;
  final List<String> relicIds;
  int currentAct;
  List<RunNode> actNodes;
  int? lastCompletedNodeId;
  int score;
  final int seed;
  final RunStats stats;
  final bool isDaily;
  final String? dailyDateKey;
  final DailyMutator dailyMutator;
  bool isEndless;
  int nextUid;
  Set<ReactionType> discoveredReactions;

  DifficultyConfig get diffConfig => DifficultyCatalog.byTier(difficulty);
  HeroClassSpec get heroSpec => HeroClassCatalog.byId(heroClass);

  /// Endless scaling multipliers for Act 4+ (Act 1-3 = 1.0)
  double get endlessHpScale =>
      currentAct <= 3 ? 1.0 : (1.0 + (currentAct - 3) * 0.28);
  double get endlessDmgScale =>
      currentAct <= 3 ? 1.0 : (1.0 + (currentAct - 3) * 0.18);
  double get endlessGoldScale =>
      currentAct <= 3 ? 1.0 : (1.0 + (currentAct - 3) * 0.25);

  String get currentActTitleTr {
    final base = switch (((currentAct - 1) % 3) + 1) {
      1 => 'KÜL MAHZENİ',
      2 => 'ZEHİRLİ SARNIÇ',
      _ => 'YASAK TUTULMA KULESİ',
    };
    return isEndless
        ? 'SONSUZ MAHZEN • BÖLÜM $currentAct ($base)'
        : 'BÖLÜM $currentAct — $base';
  }

  RunNode? nodeById(int id) {
    for (final n in actNodes) {
      if (n.id == id) return n;
    }
    return null;
  }

  /// Returns IDs of all nodes currently selectable by the player on the branching map.
  Set<int> get selectableNodeIds {
    if (actNodes.isEmpty) return const {};
    if (lastCompletedNodeId == null) {
      return {actNodes.first.id};
    }
    final last = nodeById(lastCompletedNodeId!);
    if (last == null) return const {};
    return last.nextNodeIds.toSet();
  }

  bool get isCurrentActBossDefeated {
    if (actNodes.isEmpty) return false;
    return actNodes.last.completed;
  }

  /// True when standard 3-act victory is reached (player can then choose Endless!).
  bool get isStandardRunVictory =>
      !isEndless && currentAct == 3 && isCurrentActBossDefeated;

  /// Looks ahead on the branching map to scout an upcoming combat enemy for the Shop!
  EnemySpec? get upcomingEnemySpec {
    final nextIds = selectableNodeIds;
    for (final id in nextIds) {
      final n = nodeById(id);
      if (n != null && n.primaryEnemyId != null) {
        return EnemyCatalog.byId(n.primaryEnemyId!);
      }
    }
    // Fall back to the Act Boss
    if (actNodes.isNotEmpty && actNodes.last.primaryEnemyId != null) {
      return EnemyCatalog.byId(actNodes.last.primaryEnemyId!);
    }
    return null;
  }

  int get totalRemainingCharges =>
      satchelItems.fold(0, (sum, i) => sum + i.charges);

  bool hasRelic(String id) => relicIds.contains(id);

  String allocateUid() => 'i${nextUid++}';

  SatchelItem? itemAt(SatchelCoord coord) {
    for (final item in satchelItems) {
      if (item.col == coord.col && item.row == coord.row) return item;
    }
    return null;
  }

  SatchelCoord? firstEmptySlot() {
    for (var r = 0; r < 4; r++) {
      for (var c = 0; c < 4; c++) {
        final coord = SatchelCoord(c, r);
        if (!cursedTiles.contains(coord) && itemAt(coord) == null) {
          return coord;
        }
      }
    }
    return null;
  }

  /// Marks the given map node as completed and advances act automatically
  /// after Act 1 or Act 2 Boss (or after Endless Act 4+ Boss).
  void completeNode(int nodeId) {
    final idx = actNodes.indexWhere((n) => n.id == nodeId);
    if (idx < 0) return;
    actNodes[idx] = actNodes[idx].copyWith(completed: true);
    lastCompletedNodeId = nodeId;

    final completedNode = actNodes[idx];
    if (completedNode.kind == RunNodeKind.boss) {
      if (currentAct < 3 || isEndless) {
        _advanceToAct(currentAct + 1);
      }
    }
  }

  /// Called when player defeats Act 3 Final Boss and clicks "Sonsuz Mahzen'e İn"!
  void enterEndlessAbyss() {
    isEndless = true;
    hp = min(maxHp, hp + (maxHp * 0.35).round());
    _advanceToAct(4);
  }

  void _advanceToAct(int nextAct) {
    currentAct = nextAct;
    lastCompletedNodeId = null;
    actNodes = generateActBranchingMap(
      act: nextAct,
      tier: difficulty,
      rng: Random(seed + nextAct * 97),
    );
  }

  Map<String, dynamic> toJson() => {
        'difficulty': difficulty.name,
        'heroClass': heroClass.name,
        'hp': hp,
        'maxHp': maxHp,
        'gold': gold,
        'satchelItems': satchelItems.map((e) => e.toJson()).toList(),
        'cursedTiles':
            cursedTiles.map((c) => {'col': c.col, 'row': c.row}).toList(),
        'relicIds': relicIds,
        'currentAct': currentAct,
        'actNodes': actNodes.map((n) => n.toJson()).toList(),
        'lastCompletedNodeId': lastCompletedNodeId,
        'score': score,
        'seed': seed,
        'stats': stats.toJson(),
        'isDaily': isDaily,
        'dailyDateKey': dailyDateKey,
        'dailyMutator': dailyMutator.name,
        'isEndless': isEndless,
        'nextUid': nextUid,
        'discoveredReactions': discoveredReactions.map((r) => r.name).toList(),
      };

  factory RunState.fromJson(Map<String, dynamic> json) {
    final diff = DifficultyTier.values.firstWhere(
      (d) => d.name == json['difficulty'],
      orElse: () => DifficultyTier.alchemist,
    );
    final cls = HeroClassId.values.firstWhere(
      (c) => c.name == json['heroClass'],
      orElse: () => HeroClassId.plagueAlchemist,
    );
    final mut = DailyMutator.values.firstWhere(
      (m) => m.name == json['dailyMutator'],
      orElse: () => DailyMutator.none,
    );
    return RunState(
      difficulty: diff,
      heroClass: cls,
      hp: json['hp'] as int,
      maxHp: json['maxHp'] as int,
      gold: json['gold'] as int,
      satchelItems: (json['satchelItems'] as List<dynamic>)
          .map((e) => SatchelItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      cursedTiles: (json['cursedTiles'] as List<dynamic>)
          .map((c) => SatchelCoord(
                (c as Map<String, dynamic>)['col'] as int,
                c['row'] as int,
              ))
          .toSet(),
      relicIds: (json['relicIds'] as List<dynamic>).cast<String>().toList(),
      currentAct: json['currentAct'] as int,
      actNodes: (json['actNodes'] as List<dynamic>)
          .map((n) => RunNode.fromJson(n as Map<String, dynamic>))
          .toList(),
      lastCompletedNodeId: json['lastCompletedNodeId'] as int?,
      score: (json['score'] as int?) ?? 0,
      seed: (json['seed'] as int?) ?? 1,
      stats: json['stats'] != null
          ? RunStats.fromJson(json['stats'] as Map<String, dynamic>)
          : RunStats(),
      isDaily: (json['isDaily'] as bool?) ?? false,
      dailyDateKey: json['dailyDateKey'] as String?,
      dailyMutator: mut,
      isEndless: (json['isEndless'] as bool?) ?? false,
      nextUid: (json['nextUid'] as int?) ?? 20,
      discoveredReactions: ((json['discoveredReactions'] as List<dynamic>?) ?? const [])
          .map((name) => ReactionType.values.firstWhere(
                (r) => r.name == name,
                orElse: () => ReactionType.electroShock,
              ))
          .toSet(),
    );
  }
}
