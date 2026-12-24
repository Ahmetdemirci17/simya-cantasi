import 'dart:ui';

enum HeroClassId {
  plagueAlchemist,
  stormClockmaker,
  bloodSurgeon,
}

class HeroClassSpec {
  const HeroClassSpec({
    required this.id,
    required this.key,
    required this.nameTr,
    required this.titleTr,
    required this.passiveNameTr,
    required this.passiveDescTr,
    required this.flameImageName,
    required this.accentColor,
    required this.hpOffset,
    required this.goldOffset,
    required this.starterItemSpecIds,
    this.hasBloodDistillSkill = false,
    this.extraFreeSwapsFirstTurn = 0,
    this.pressureBonusMult = 1.0,
    this.voltReactionBonusMult = 1.0,
  });

  final HeroClassId id;
  final String key;
  final String nameTr;
  final String titleTr;
  final String passiveNameTr;
  final String passiveDescTr;
  final String flameImageName;
  final Color accentColor;
  final int hpOffset;
  final int goldOffset;
  final List<String> starterItemSpecIds;
  final bool hasBloodDistillSkill;
  final int extraFreeSwapsFirstTurn;
  final double pressureBonusMult;
  final double voltReactionBonusMult;
}

class HeroClassCatalog {
  HeroClassCatalog._();

  static const List<HeroClassSpec> all = [
    HeroClassSpec(
      id: HeroClassId.plagueAlchemist,
      key: 'plague_alchemist',
      nameTr: 'Veba Simyacısı',
      titleTr: 'Dengeli Usta',
      passiveNameTr: 'Klasik İmbik',
      passiveDescTr: '6 temel elementle başlar • İmbik Basıncı +%10 • İlk tur 2 ücretsiz Karıştır',
      flameImageName: 'char_alchemist.png',
      accentColor: Color(0xFFC49B54),
      hpOffset: 0,
      goldOffset: 0,
      extraFreeSwapsFirstTurn: 1,
      pressureBonusMult: 1.10,
      starterItemSpecIds: [
        'ember_flask',
        'cistern_water',
        'volt_coil',
        'frost_vial',
        'venom_extract',
        'pitch_oil',
      ],
    ),
    HeroClassSpec(
      id: HeroClassId.stormClockmaker,
      key: 'storm_clockmaker',
      nameTr: 'Fırtına Saatçisi',
      titleTr: 'Yüksek Gerilim',
      passiveNameTr: 'Tesla Dinamosu',
      passiveDescTr: 'Elektro-Şok & Süperiletken +%25 hasar & +10 Basınç • +10 Başlangıç Altını',
      flameImageName: 'char_storm_clockmaker.png',
      accentColor: Color(0xFFE5B53A),
      hpOffset: -5,
      goldOffset: 10,
      voltReactionBonusMult: 1.25,
      starterItemSpecIds: [
        'cistern_water',
        'cistern_water',
        'volt_coil',
        'storm_jar',
        'frost_vial',
        'rune_catalyst',
      ],
    ),
    HeroClassSpec(
      id: HeroClassId.bloodSurgeon,
      key: 'blood_surgeon',
      nameTr: 'Kan Cerrahı',
      titleTr: 'Yasak Damıtma',
      passiveNameTr: 'Kan Damıtma (Aktif)',
      passiveDescTr: 'Turda 1 kez: -6 Can öde → en az şarjlı şişeye +1 Şarj & hedefe +2 Lanet • +8 Maks Can',
      flameImageName: 'char_blood_surgeon.png',
      accentColor: Color(0xFFB52B3B),
      hpOffset: 8,
      goldOffset: 0,
      hasBloodDistillSkill: true,
      starterItemSpecIds: [
        'blood_nectar',
        'leech_jar',
        'venom_extract',
        'pitch_oil',
        'void_ash',
        'ember_flask',
      ],
    ),
  ];

  static HeroClassSpec byId(HeroClassId id) =>
      all.firstWhere((c) => c.id == id);

  static HeroClassSpec byKey(String key) =>
      all.firstWhere((c) => c.key == key, orElse: () => all.first);
}
