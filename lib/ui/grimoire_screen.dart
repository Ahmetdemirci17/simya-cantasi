import 'package:material_ui/material_ui.dart';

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

    return PortraitMobileShell(
      child: DefaultTabController(
        length: 4,
        child: Scaffold(
          backgroundColor: GrimoireColors.ink,
          appBar: AppBar(
            title: const Text(
              'Kara Simya Kitabı',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
            ),
            bottom: const TabBar(
              isScrollable: true,
              indicatorColor: GrimoireColors.brassHi,
              labelColor: GrimoireColors.brassHi,
              unselectedLabelColor: GrimoireColors.parchmentMuted,
              labelStyle: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
              tabs: [
                Tab(text: 'Tepkimeler (7)'),
                Tab(text: 'Eşyalar (12)'),
                Tab(text: 'Yadigârlar (8)'),
                Tab(text: 'Düşmanlar (12)'),
              ],
            ),
          ),
          body: TabBarView(
            children: [
              // 1. 7 Named Reactions
              ListView.separated(
                padding: const EdgeInsets.all(14),
                itemCount: ReactionCatalog.namedReactions.length + 1,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  if (i == ReactionCatalog.namedReactions.length) {
                    return _ReactionCard(
                      recipe: ReactionCatalog.resonanceRecipe,
                      discovered: true,
                    );
                  }
                  final r = ReactionCatalog.namedReactions[i];
                  return _ReactionCard(
                    recipe: r,
                    discovered: progress.isReactionDiscovered(r.type),
                  );
                },
              ),
              // 2. 12 Alchemy Items
              ListView.separated(
                padding: const EdgeInsets.all(14),
                itemCount: ItemCatalog.all.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) => _ItemCard(spec: ItemCatalog.all[i]),
              ),
              // 3. 8 Relics
              ListView.separated(
                padding: const EdgeInsets.all(14),
                itemCount: RelicCatalog.all.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) => _RelicCard(relic: RelicCatalog.all[i]),
              ),
              // 4. 12 Enemies
              ListView.separated(
                padding: const EdgeInsets.all(14),
                itemCount: EnemyCatalog.all.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) => _EnemyCard(spec: EnemyCatalog.all[i]),
              ),
            ],
          ),
        ),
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
        color: GrimoireColors.slate,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: discovered
              ? recipe.color.withValues(alpha: 0.78)
              : GrimoireColors.slateLight,
          width: 1.6,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _ElemTag(element: recipe.first),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  '+',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: GrimoireColors.brassHi,
                  ),
                ),
              ),
              _ElemTag(element: recipe.second),
              const Spacer(),
              if (discovered)
                const Icon(
                  Icons.auto_awesome_rounded,
                  size: 16,
                  color: GrimoireColors.brassHi,
                ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            recipe.nameTr,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: recipe.color,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            recipe.effectTr,
            style: const TextStyle(
              fontSize: 12.5,
              color: GrimoireColors.parchment,
            ),
          ),
        ],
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
        element.labelTr,
        style: TextStyle(
          fontSize: 11,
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
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: GrimoireColors.slate,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: spec.element.color.withValues(alpha: 0.6),
          width: 1.4,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: GrimoireColors.ink,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: GrimoireColors.brassDark, width: 1.2),
            ),
            child: SpriteSheetFrame(
              flameImageName: spec.flameImageName,
              fallbackColor: spec.element.color,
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
                        spec.name,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w900,
                          color: GrimoireColors.parchment,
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
                    fontSize: 12,
                    color: GrimoireColors.parchmentMuted,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'İletken: ${spec.conduits.shortLabel} • Değer: ${spec.basePrice} Altın',
                  style: const TextStyle(
                    fontSize: 11,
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
        children: [
          Container(
            width: 62,
            height: 62,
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
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  spec.nameTr,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                    color: GrimoireColors.parchment,
                  ),
                ),
                Text(
                  '${spec.titleTr} • Temel Can ${spec.baseHp}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: spec.isBoss
                        ? GrimoireColors.danger
                        : GrimoireColors.brass,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  spec.loreTr,
                  style: const TextStyle(
                    fontSize: 11.5,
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
