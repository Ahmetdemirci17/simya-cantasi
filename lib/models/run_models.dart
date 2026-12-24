import 'dart:math';

import 'alchemy_models.dart';
import 'difficulty_config.dart';
import 'enemy_models.dart';

enum RunNodeKind {
  combat,
  altar,
  elite,
  boss,
}

extension RunNodeKindX on RunNodeKind {
  String get labelTr => switch (this) {
        RunNodeKind.combat => 'Çatışma',
        RunNodeKind.altar => 'Karanlık Sunak',
        RunNodeKind.elite => 'Elit Muhafız',
        RunNodeKind.boss => 'Bölüm Boss',
      };
}

class RunNode {
  const RunNode({
    required this.index,
    required this.act,
    required this.kind,
    required this.titleTr,
    this.enemyId,
    this.completed = false,
  });

  final int index;
  final int act;
  final RunNodeKind kind;
  final String titleTr;
  final String? enemyId;
  final bool completed;

  RunNode copyWith({bool? completed}) => RunNode(
        index: index,
        act: act,
        kind: kind,
        titleTr: titleTr,
        enemyId: enemyId,
        completed: completed ?? this.completed,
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
          descTr: 'Rastgele 1 şişe Seviye atlar (I→II / II→III) ve 3/3 dolar.',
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
          descTr: 'Rastgele 2 taze (3/3) şişe kazan.',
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
          descTr: 'Rastgele 2 taze (3/3) şişe kazan.',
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
    required this.hp,
    required this.maxHp,
    required this.gold,
    required this.satchelItems,
    required this.cursedTiles,
    required this.relicIds,
    required this.nodes,
    required this.currentNodeIndex,
    required this.score,
    this.nextUid = 20,
    this.discoveredReactions = const {},
  });

  factory RunState.newRun(DifficultyTier tier, {Random? random}) {
    final rng = random ?? Random();
    final cfg = DifficultyCatalog.byTier(tier);

    // Starter 6 core-element flasks (3/3 charges each = 18 total charges)
    // Gives immediate access to Water->Volt, Water->Frost, Oil->Fire, Oil->Venom,
    // and also lets careless Fire->Water Extinguish happen if tapped blindly!
    final starterItems = <SatchelItem>[
      const SatchelItem(uid: 'i1', specId: 'ember_flask', col: 0, row: 1, charges: 3, maxCharges: 3),
      const SatchelItem(uid: 'i2', specId: 'cistern_water', col: 1, row: 1, charges: 3, maxCharges: 3),
      const SatchelItem(uid: 'i3', specId: 'volt_coil', col: 2, row: 1, charges: 3, maxCharges: 3),
      const SatchelItem(uid: 'i4', specId: 'frost_vial', col: 0, row: 2, charges: 3, maxCharges: 3),
      const SatchelItem(uid: 'i5', specId: 'venom_extract', col: 1, row: 2, charges: 3, maxCharges: 3),
      const SatchelItem(uid: 'i6', specId: 'pitch_oil', col: 2, row: 2, charges: 3, maxCharges: 3),
    ];

    final cursed = <SatchelCoord>{};
    if (cfg.startsWithCursedTile) {
      cursed.add(const SatchelCoord(3, 3));
    }

    final nodes = <RunNode>[];
    var idx = 0;
    for (var act = 1; act <= 3; act++) {
      final regulars = EnemyCatalog.regularsForAct(act);
      final picked = regulars[rng.nextInt(regulars.length)];
      final elite = EnemyCatalog.eliteForAct(act);
      final boss = EnemyCatalog.bossForAct(act);
      final actName = switch (act) {
        1 => 'Kül Mahzeni',
        2 => 'Zehirli Sarnıç',
        _ => 'Tutulma Kulesi',
      };

      nodes.add(RunNode(
        index: idx++,
        act: act,
        kind: RunNodeKind.combat,
        titleTr: picked.nameTr,
        enemyId: picked.id,
      ));
      nodes.add(RunNode(
        index: idx++,
        act: act,
        kind: RunNodeKind.altar,
        titleTr: '$actName Sunağı',
      ));
      nodes.add(RunNode(
        index: idx++,
        act: act,
        kind: RunNodeKind.elite,
        titleTr: elite.nameTr,
        enemyId: elite.id,
      ));
      nodes.add(RunNode(
        index: idx++,
        act: act,
        kind: RunNodeKind.boss,
        titleTr: boss.nameTr,
        enemyId: boss.id,
      ));
    }

    return RunState(
      difficulty: tier,
      hp: cfg.startingHp,
      maxHp: cfg.startingHp,
      gold: cfg.startingGold,
      satchelItems: starterItems,
      cursedTiles: cursed,
      relicIds: [],
      nodes: nodes,
      currentNodeIndex: 0,
      score: 0,
      nextUid: 20,
      discoveredReactions: {},
    );
  }

  final DifficultyTier difficulty;
  int hp;
  int maxHp;
  int gold;
  final List<SatchelItem> satchelItems;
  final Set<SatchelCoord> cursedTiles;
  final List<String> relicIds;
  final List<RunNode> nodes;
  int currentNodeIndex;
  int score;
  int nextUid;
  Set<ReactionType> discoveredReactions;

  DifficultyConfig get diffConfig => DifficultyCatalog.byTier(difficulty);

  bool get isRunComplete => currentNodeIndex >= nodes.length;
  RunNode? get currentNode =>
      isRunComplete ? null : nodes[currentNodeIndex];

  /// Looks ahead on the map for the next upcoming combat/elite/boss enemy
  /// so the Shop screen can scout its weaknesses & immunities!
  EnemySpec? get upcomingEnemySpec {
    for (var i = currentNodeIndex; i < nodes.length; i++) {
      final enemyId = nodes[i].enemyId;
      if (enemyId != null) return EnemyCatalog.byId(enemyId);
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

  void completeCurrentNode() {
    if (currentNodeIndex < nodes.length) {
      nodes[currentNodeIndex] =
          nodes[currentNodeIndex].copyWith(completed: true);
      currentNodeIndex++;
    }
  }
}
