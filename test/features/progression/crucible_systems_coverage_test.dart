import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ashen_crucible/features/campaign/endgame_gauntlet_dialog.dart';
import 'package:ashen_crucible/features/combat_spatial/models/crucible_skill_tree_models.dart';
import 'package:ashen_crucible/features/combat_spatial/spatial_combat_engine.dart';
import 'package:ashen_crucible/features/home/sanctuary_bounty_dialog.dart';
import 'package:ashen_crucible/features/relics/relic_forge_screen.dart';
import 'package:ashen_crucible/features/relics/relic_service.dart';
import 'package:ashen_crucible/shared/data/starter_brigades.dart';
import 'package:ashen_crucible/shared/models/relic_entity.dart';

void main() {
  group('Crucible Attribute Points & Paid Respec Tests', () {
    test('Leveling to Lv.4 grants 9 attribute points, allocates cleanly, and supports stat reset & full respec', () {
      final tree = CrucibleSkillTreeState();
      expect(tree.sculptorLevel, equals(1));
      expect(tree.availableStatPoints, equals(0));

      final levelsGained = tree.syncSculptorLevelWithUnit(4);
      expect(levelsGained, equals(3));
      expect(tree.sculptorLevel, equals(4));
      expect(tree.totalEarnedStatPoints, equals(9));
      expect(tree.availableStatPoints, equals(9));

      // Allocate across all 4 attributes (3 VIT, 3 MGT, 2 BLK, 1 AGI)
      expect(tree.allocateStatPoint('vitality'), isTrue);
      expect(tree.allocateStatPoint('vitality'), isTrue);
      expect(tree.allocateStatPoint('vitality'), isTrue);
      expect(tree.allocateStatPoint('might'), isTrue);
      expect(tree.allocateStatPoint('might'), isTrue);
      expect(tree.allocateStatPoint('might'), isTrue);
      expect(tree.allocateStatPoint('bulwark'), isTrue);
      expect(tree.allocateStatPoint('bulwark'), isTrue);
      expect(tree.allocateStatPoint('agility'), isTrue);
      expect(tree.availableStatPoints, equals(0));
      expect(tree.allocateStatPoint('might'), isFalse);

      expect(tree.allocatedBonusHp, equals(3 * 35));
      expect(tree.allocatedBonusAtk, equals(3 * 8));
      expect(tree.allocatedBonusDef, equals(2 * 6));
      expect(tree.allocatedBonusSpeed, equals(1 * 3));
      expect(tree.allocatedBonusCritRate, closeTo(0.01, 0.0001));

      // Upgrade a skill so we verify resetStatPoints preserves skills while respecAllPoints refunds both
      final int spBeforeSkill = tree.availableSkillPoints;
      expect(tree.upgradeSkill('ash_brand'), isTrue);
      expect(tree.allSkills['ash_brand']!.rank, equals(1));

      tree.resetStatPoints();
      expect(tree.totalAllocatedStatPoints, equals(0));
      expect(tree.availableStatPoints, equals(9));
      expect(tree.allSkills['ash_brand']!.rank, equals(1));

      // Re-allocate then run full respecAllPoints
      expect(tree.allocateStatPoint('vitality'), isTrue);
      tree.respecAllPoints();
      expect(tree.totalAllocatedStatPoints, equals(0));
      expect(tree.availableStatPoints, equals(9));
      expect(tree.allSkills['ash_cleave']!.rank, equals(1)); // Starter skill kept
      expect(tree.allSkills['ash_brand']!.rank, equals(0));
      expect(tree.availableSkillPoints, equals(spBeforeSkill));

      // Re-allocate & test JSON persistence round-trip
      expect(tree.allocateStatPoint('might'), isTrue);
      expect(tree.allocateStatPoint('agility'), isTrue);
      final serialized = tree.toJson();
      final restored = CrucibleSkillTreeState()..loadFromJson(serialized);
      expect(restored.sculptorLevel, equals(4));
      expect(restored.statMight, equals(1));
      expect(restored.statAgility, equals(1));
      expect(restored.availableStatPoints, equals(7));
    });
  });

  group('Cinderforged, Pyrebound & Sanctified Relic Sets Tests', () {
    test('2-pc and 4-pc Cinderforged, Pyrebound, and Sanctified sets compute exact bonuses', () {
      List<RelicEntity> makeSet(RelicSetType setType, int count) {
        const slots = RelicSlotArmature.activeSlots;
        return List.generate(count, (i) {
          return RelicEntity(
            id: '${setType.name}_$i',
            name: '${setType.name} Piece $i',
            slot: slots[i % slots.length],
            rarity: RelicRarity.epic,
            setType: setType,
            bonusAttack: 10,
            description: 'Test piece',
          );
        });
      }

      final svc = RelicService(initialRelics: []);

      final cinder2 = svc.calculateBonusesForRelics(makeSet(RelicSetType.cinderforged, 2));
      expect(cinder2.activeSetBonuses, contains(RelicSetType.cinderforged));
      expect(cinder2.bonusCinderPerAttack, equals(4));
      expect(cinder2.bonusStartingCinders, equals(0));

      final cinder4 = svc.calculateBonusesForRelics(makeSet(RelicSetType.cinderforged, 4));
      expect(cinder4.bonusCinderPerAttack, equals(10));
      expect(cinder4.bonusStartingCinders, equals(15));

      final pyre2 = svc.calculateBonusesForRelics(makeSet(RelicSetType.pyrebound, 2));
      expect(pyre2.activeSetBonuses, contains(RelicSetType.pyrebound));
      expect(pyre2.bonusAoeDamage, closeTo(0.20, 0.001));

      final pyre4 = svc.calculateBonusesForRelics(makeSet(RelicSetType.pyrebound, 4));
      expect(pyre4.bonusAoeDamage, closeTo(0.45, 0.001));

      final sanc2 = svc.calculateBonusesForRelics(makeSet(RelicSetType.sanctified, 2));
      expect(sanc2.activeSetBonuses, contains(RelicSetType.sanctified));
      expect(sanc2.bonusHealShieldPotency, closeTo(0.25, 0.001));

      final sanc4 = svc.calculateBonusesForRelics(makeSet(RelicSetType.sanctified, 4));
      expect(sanc4.bonusHealShieldPotency, closeTo(0.50, 0.001));
    });

    test('SpatialCombatEngine applies 4-pc Cinderforged starting cinders and attack cinder generation on Ash Sculptor', () {
      // Exclude Grave Duelist so Stalker Keen Edge (+4 Cinder on 15% RNG crit) never introduces test flakiness
      final squad = StarterBrigades.createSculptorStarterSquad().take(2).toList();
      final sculptorEntity = squad.first;
      const slots = RelicSlotArmature.activeSlots;
      final relics = List.generate(4, (i) {
        return RelicEntity(
          id: 'cinder_set_$i',
          name: 'Cinderforged Piece $i',
          slot: slots[i],
          rarity: RelicRarity.epic,
          setType: RelicSetType.cinderforged,
          bonusAttack: 12,
          description: 'Cinder set test',
          equippedUnitId: sculptorEntity.id,
        );
      });

      final relicService = RelicService(initialRelics: relics);
      final engine = SpatialCombatEngine(
        initialPlayerEntities: squad,
        initialEnemyEntities: StarterBrigades.createFtueEncounter1Enemies(),
        relicService: relicService,
        spindleTier: 1,
      );

      final sculptor = engine.playerUnits.firstWhere((u) => u.isAshSculptor);
      // Base 5 + 0 spindle + 0 passive + 15 (4-pc Cinderforged) = 20 starting Cinders
      expect(sculptor.crucibleCinders, equals(20));
      expect(sculptor.bonusCinderPerAttack, equals(10));

      // Execute Slot 1 generator (Forge Cleave Rank 1 = 10 base + 10 Cinderforged = +20 -> 40 total)
      engine.executeUnitAction(sculptor, actionType: 'forge_cleave');
      expect(sculptor.crucibleCinders, equals(40));
    });

    testWidgets('RelicForgeScreen gates Tier II (Lv.5) and Tier III (Lv.10) Role Crafting tiers by Sculptor level', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final units = StarterBrigades.createSculptorStarterSquad();

      await tester.pumpWidget(
        MaterialApp(
          home: RelicForgeScreen(
            relicService: RelicService(),
            brigadeUnits: units,
            totalIchor: 1000,
            cursedOre: 300,
            sculptorLevel: 1,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('CRAFTING ANVIL'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('TIER II • EPIC (Lv.5)'));
      await tester.pumpAndSettle();
      expect(find.textContaining('unlocks at Ash Sculptor Lv. 5'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: RelicForgeScreen(
            relicService: RelicService(),
            brigadeUnits: units,
            totalIchor: 1000,
            cursedOre: 300,
            sculptorLevel: 10,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('CRAFTING ANVIL'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('TIER III • LEGENDARY (Lv.10)'));
      await tester.pumpAndSettle();
      expect(find.textContaining('unlocks at Ash Sculptor Lv. 10'), findsNothing);
    });
  });

  group('Dungeon Gating & Sanctuary Bounties Tests', () {
    test('DungeonDifficultyTier & EndgameTrialDefinition enforce level, stage, and chapter prerequisites', () {
      expect(
        DungeonDifficultyTier.initiate.isUnlocked(sculptorLevel: 1, completedStages: 0, maxUnlockedChapter: 1),
        isTrue,
      );
      expect(
        DungeonDifficultyTier.standard.isUnlocked(sculptorLevel: 2, completedStages: 4, maxUnlockedChapter: 1),
        isFalse,
      );
      expect(
        DungeonDifficultyTier.standard.isUnlocked(sculptorLevel: 3, completedStages: 3, maxUnlockedChapter: 1),
        isFalse,
      );
      expect(
        DungeonDifficultyTier.standard.isUnlocked(sculptorLevel: 3, completedStages: 4, maxUnlockedChapter: 1),
        isTrue,
      );
      expect(
        DungeonDifficultyTier.tormentII.isUnlocked(sculptorLevel: 8, completedStages: 10, maxUnlockedChapter: 1),
        isFalse,
      );
      expect(
        DungeonDifficultyTier.tormentII.isUnlocked(sculptorLevel: 8, completedStages: 10, maxUnlockedChapter: 2),
        isTrue,
      );
      expect(
        DungeonDifficultyTier.tormentIII.isUnlocked(sculptorLevel: 12, completedStages: 10, maxUnlockedChapter: 2),
        isFalse,
      );
      expect(
        DungeonDifficultyTier.tormentIII.isUnlocked(sculptorLevel: 12, completedStages: 10, maxUnlockedChapter: 3),
        isTrue,
      );

      final worldTitan = EndgameGauntletDialog.trials.firstWhere((t) => t.type == EndgameTrialType.worldTitan);
      expect(worldTitan.isUnlocked(sculptorLevel: 4, completedStages: 6, maxUnlockedChapter: 1), isFalse);
      expect(worldTitan.isUnlocked(sculptorLevel: 4, completedStages: 7, maxUnlockedChapter: 1), isTrue);

      final lineageCrypt = EndgameGauntletDialog.trials.firstWhere((t) => t.type == EndgameTrialType.lineageCrypt);
      expect(lineageCrypt.isUnlocked(sculptorLevel: 2, completedStages: 2, maxUnlockedChapter: 1), isFalse);
      expect(lineageCrypt.isUnlocked(sculptorLevel: 2, completedStages: 3, maxUnlockedChapter: 1), isTrue);
    });

    test('SanctuaryBountyDialog.buildBounties toggles completion accurately for all 4 bounties', () {
      final baseline = SanctuaryBountyDialog.buildBounties(
        completedStages: 0,
        sculptorLevel: 1,
        refinedRelicCount: 0,
        hasTier2Building: false,
      );
      expect(baseline.length, equals(4));
      expect(baseline.every((b) => !b.isCompleted), isTrue);

      final unlocked = SanctuaryBountyDialog.buildBounties(
        completedStages: 5,
        sculptorLevel: 4,
        refinedRelicCount: 1,
        hasTier2Building: true,
      );
      expect(unlocked.every((b) => b.isCompleted), isTrue);

      // Verify OR triggers on Forgemaster & Catacomb bounties
      final byRefine = SanctuaryBountyDialog.buildBounties(
        completedStages: 0,
        sculptorLevel: 1,
        refinedRelicCount: 1,
        hasTier2Building: true,
      );
      expect(byRefine.firstWhere((b) => b.id == 'bounty_forgemaster_discipline').isCompleted, isTrue);
      expect(byRefine.firstWhere((b) => b.id == 'bounty_catacomb_expedition').isCompleted, isTrue);
      expect(byRefine.firstWhere((b) => b.id == 'bounty_vanguard_march').isCompleted, isFalse);
    });
  });
}
