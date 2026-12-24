import 'package:material_ui/material_ui.dart';

import '../models/achievement_models.dart';
import '../models/alchemy_models.dart';
import '../models/enemy_models.dart';
import '../storage/progress_repository.dart';
import '../theme/grimoire_theme.dart';
import 'main_menu_screen.dart';
import 'sprite_frame_widget.dart';

class GrimoireScreen extends StatelessWidget {
  const GrimoireScreen({
    super.key,
    required this.repository,
  });

  final ProgressRepository repository;

  @override
  Widget build(BuildContext context) {
    final progress = repository.load();
    final unlockedCount = AchievementCatalog.all
        .where((a) => progress.isAchievementUnlocked(a.id))
        .length;

    return PortraitMobileShell(
      child: DefaultTabController(
        length: 5,
        child: Scaffold(
          backgroundColor: GrimoireColors.ink,
          appBar: AppBar(
            title: const Text(
              'Kara Simya Kitabı',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
            ),
            bottom: TabBar(
              isScrollable: true,
              indicatorColor: GrimoireColors.brassHi,
              labelColor: GrimoireColors.brassHi,
              unselectedLabelColor: GrimoireColors.parchmentMuted,
              labelStyle: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
              tabs: [
                Tab(text: 'Tepkimeler (${ReactionCatalog.all.length})'),
                Tab(text: 'Şişeler (${ItemCatalog.all.length})'),
                Tab(text: 'Yadigârlar (${RelicCatalog.all.length})'),
                Tab(text: 'Düşmanlar (${EnemyCatalog.all.length})'),
                Tab(
                  text: 'Başarımlar ($unlockedCount/${AchievementCatalog.all.length})',
                ),
              ],
            ),
          ),
          body: TabBarView(
            children: [
              // 1. 10 Positive + 4 Negative Reactions
              ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  const _SectionHeading(
                    title: 'POZİTİF SIRALI KOMBOLAR (10)',
                    color: GrimoireColors.brassHi,
                  ),
                  const SizedBox(height: 8),
                  for (final r in ReactionCatalog.positiveReactions) ...[
                    _ReactionCard(
                      recipe: r,
                      discovered: progress.isReactionDiscovered(r.type),
                    ),
                    const SizedBox(height: 9),
                  ],
                  const SizedBox(height: 8),
                  const _SectionHeading(
                    title: 'KARŞI-TEPKİMELER / ANTİ-SİNERJİ CEZALARI (4)',
                    color: Color(0xFFFF7A88),
                  ),
                  const SizedBox(height: 8),
                  for (final r in ReactionCatalog.negativeReactions) ...[
                    _ReactionCard(
                      recipe: r,
                      discovered: progress.isReactionDiscovered(r.type),
                    ),
                    const SizedBox(height: 9),
                  ],
                ],
              ),
              // 2. 19 Alchemy Flasks (16 Standard + 3 Rare Hybrid AoE)
              ListView.separated(
                padding: const EdgeInsets.all(14),
                itemCount: ItemCatalog.all.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) => _ItemCard(spec: ItemCatalog.all[i]),
              ),
              // 3. 10 Relics
              ListView.separated(
                padding: const EdgeInsets.all(14),
                itemCount: RelicCatalog.all.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) => _RelicCard(relic: RelicCatalog.all[i]),
              ),
              // 4. 15 Diverse Enemies with Weaknesses, Immunities & Traits
              ListView.separated(
                padding: const EdgeInsets.all(14),
                itemCount: EnemyCatalog.all.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) => _EnemyCard(spec: EnemyCatalog.all[i]),
              ),
              // 5. 8 Unlockable Achievements
              ListView.separated(
                padding: const EdgeInsets.all(14),
                itemCount: AchievementCatalog.all.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  final spec = AchievementCatalog.all[i];
                  return _AchievementCard(
                    spec: spec,
                    unlocked: progress.isAchievementUnlocked(spec.id),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.color});
  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w900,
        color: color,
        letterSpacing: 0.7,
      ),
    );
  }
}

class _ReactionCard extends StatelessWidget {
  const _ReactionCard({required this.recipe, required this.discovered});

  final ReactionRecipe recipe;
  final bool discovered;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: recipe.isNegative
            ? const Color(0xFF231317)
            : GrimoireColors.slate,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: recipe.isNegative
              ? GrimoireColors.danger.withValues(alpha: 0.8)
              : (discovered
                  ? recipe.color.withValues(alpha: 0.78)
                  : GrimoireColors.slateLight),
          width: 1.6,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 4,
            children: [
              _PillTag(label: recipe.primerLabelTr, color: recipe.primerColor),
              const Text(
                '→',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  color: GrimoireColors.brassHi,
                ),
              ),
              if (recipe.triggerElement != null)
                _ElemTag(element: recipe.triggerElement!)
              else
                const _PillTag(
                  label: 'Pozitif Tepkime',
                  color: GrimoireColors.brass,
                ),
              if (discovered)
                const Icon(
                  Icons.auto_awesome_rounded,
                  size: 15,
                  color: GrimoireColors.brassHi,
                ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            recipe.nameTr,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w900,
              color: recipe.color,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            recipe.effectTr,
            style: const TextStyle(
              fontSize: 12,
              color: GrimoireColors.parchment,
            ),
          ),
        ],
      ),
    );
  }
}

class _PillTag extends StatelessWidget {
  const _PillTag({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color, width: 1),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: GrimoireColors.parchment,
        ),
      ),
    );
  }
}

class _ElemTag extends StatelessWidget {
  const _ElemTag({required this.element});
  final ElementType element;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: element.color.withValues(alpha: 0.24),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: element.color, width: 1),
      ),
      child: Text(
        '${element.iconGlyph} ${element.labelTr}',
        style: TextStyle(
          fontSize: 10.8,
          fontWeight: FontWeight.w800,
          color: element.glowColor,
        ),
      ),
    );
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({required this.spec});
  final AlchemyItemSpec spec;

  @override
  Widget build(BuildContext context) {
    final isRare = spec.isRareHybrid;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isRare ? const Color(0xFF21162B) : GrimoireColors.slate,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isRare
              ? const Color(0xFFD98BFF)
              : spec.element.color.withValues(alpha: 0.6),
          width: isRare ? 1.8 : 1.4,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: GrimoireColors.ink,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isRare
                    ? const Color(0xFFD98BFF)
                    : GrimoireColors.brassDark,
                width: 1.2,
              ),
            ),
            child: SpriteSheetFrame(
              flameImageName: spec.flameImageName,
              fallbackColor: spec.element.color,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        spec.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.8,
                          fontWeight: FontWeight.w900,
                          color: isRare
                              ? const Color(0xFFF3CAFF)
                              : GrimoireColors.parchment,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (isRare)
                      Container(
                        margin: const EdgeInsets.only(right: 5),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF4B2163),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: const Text(
                          'NADİR • ALAN',
                          style: TextStyle(
                            fontSize: 8.2,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFFF0C6FF),
                          ),
                        ),
                      ),
                    _ElemTag(element: spec.element),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  spec.summaryTr,
                  style: const TextStyle(
                    fontSize: 11.8,
                    color: GrimoireColors.parchmentMuted,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${spec.defaultMaxCharges}/${spec.defaultMaxCharges} Kullanım • İletken: ${spec.conduits.shortLabel} • ~${spec.basePrice}g',
                  style: const TextStyle(
                    fontSize: 10.8,
                    fontWeight: FontWeight.w700,
                    color: GrimoireColors.brass,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RelicCard extends StatelessWidget {
  const _RelicCard({required this.relic});
  final RelicSpec relic;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: GrimoireColors.slate,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: relic.color.withValues(alpha: 0.7),
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: relic.color.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: relic.color, width: 1.5),
            ),
            child: Icon(Icons.auto_fix_high_rounded, color: relic.color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  relic.nameTr,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                    color: GrimoireColors.brassHi,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  relic.effectTr,
                  style: const TextStyle(
                    fontSize: 12,
                    color: GrimoireColors.parchment,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EnemyCard extends StatelessWidget {
  const _EnemyCard({required this.spec});
  final EnemySpec spec;

  @override
  Widget build(BuildContext context) {
    final weakText =
        spec.weaknesses.map((e) => '${e.iconGlyph}${e.shortLabelTr}').join(' ');
    final immText =
        spec.immunities.map((e) => '${e.iconGlyph}${e.shortLabelTr}').join(' ');
    final resText =
        spec.resistances.map((e) => '${e.iconGlyph}${e.shortLabelTr}').join(' ');

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: GrimoireColors.slate,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: spec.isBoss
              ? GrimoireColors.danger
              : (spec.isElite
                  ? GrimoireColors.brass
                  : GrimoireColors.slateLight),
          width: spec.isBoss ? 2 : 1.4,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 60,
            height: 60,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: GrimoireColors.ink,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: spec.accentColor.withValues(alpha: 0.7)),
            ),
            child: SpriteSheetFrame(
              flameImageName: spec.flameImageName,
              fallbackColor: spec.accentColor,
              fallbackIcon: Icons.shield_moon_rounded,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  spec.nameTr,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: GrimoireColors.parchment,
                  ),
                ),
                Text(
                  '${spec.titleTr} • Can ${spec.baseHp}${spec.startingShield > 0 ? ' • Zırh ${spec.startingShield}' : ''}',
                  style: TextStyle(
                    fontSize: 10.8,
                    fontWeight: FontWeight.w700,
                    color: spec.isBoss
                        ? GrimoireColors.danger
                        : GrimoireColors.brass,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Zaaf: $weakText'
                  '${immText.isNotEmpty ? ' • Bağışık: $immText' : ''}'
                  '${resText.isNotEmpty ? ' • Dir: $resText' : ''}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFC3F073),
                  ),
                ),
                const SizedBox(height: 2.5),
                Text(
                  '${spec.traitNameTr}: ${spec.traitDescTr}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: GrimoireColors.parchmentMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AchievementCard extends StatelessWidget {
  const _AchievementCard({
    required this.spec,
    required this.unlocked,
  });

  final AchievementSpec spec;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: unlocked ? 1.0 : 0.62,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: unlocked ? GrimoireColors.leather : GrimoireColors.slate,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: unlocked ? spec.accentColor : GrimoireColors.slateLight,
            width: unlocked ? 1.8 : 1.3,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: unlocked
                    ? spec.accentColor.withValues(alpha: 0.22)
                    : GrimoireColors.ink,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color:
                      unlocked ? spec.accentColor : GrimoireColors.slateLight,
                  width: 1.4,
                ),
              ),
              child: Icon(
                unlocked
                    ? Icons.emoji_events_rounded
                    : Icons.lock_outline_rounded,
                color: unlocked
                    ? spec.accentColor
                    : GrimoireColors.parchmentMuted,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          spec.nameTr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: unlocked
                                ? spec.accentColor
                                : GrimoireColors.parchment,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: unlocked
                              ? GrimoireColors.heal.withValues(alpha: 0.22)
                              : GrimoireColors.ink,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: unlocked
                                ? GrimoireColors.heal
                                : GrimoireColors.slateLight,
                          ),
                        ),
                        child: Text(
                          unlocked ? 'AÇILDI' : 'KİLİTLİ',
                          style: TextStyle(
                            fontSize: 8.8,
                            fontWeight: FontWeight.w900,
                            color: unlocked
                                ? GrimoireColors.heal
                                : GrimoireColors.parchmentMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    spec.descTr,
                    style: const TextStyle(
                      fontSize: 11.8,
                      color: GrimoireColors.parchmentMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
