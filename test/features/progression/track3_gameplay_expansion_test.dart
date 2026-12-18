import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ashen_crucible/core/audio/global_audio_service.dart';
import 'package:ashen_crucible/core/combat_math.dart';
import 'package:ashen_crucible/features/campaign/campaign_node.dart';
import 'package:ashen_crucible/features/campaign/linear_campaign_stage.dart';
import 'package:ashen_crucible/features/combat_spatial/spatial_combat_engine.dart';
import 'package:ashen_crucible/features/relics/relic_forge_screen.dart';
import 'package:ashen_crucible/features/relics/relic_service.dart';
import 'package:ashen_crucible/shared/data/starter_brigades.dart';
import 'package:ashen_crucible/shared/models/relic_entity.dart';
import 'package:ashen_crucible/shared/models/unit_entity.dart';

void main() {
  group('Track 3 Step 1: Post-Battle Combat Breakdown Telemetry', () {
    test('SpatialCombatEngine tracks per-unit damage, healing, shielding, and Cinder generation', () {
      // Exclude Grave Duelist (random Stalker Keen Edge proc) for 100% deterministic metrics
      final squad = StarterBrigades.createSculptorStarterSquad().take(2).toList();
      final enemies = StarterBrigades.createEnemiesForStage(
        chapter: 1,
        stageNumber: 1,
      );

      final engine = SpatialCombatEngine(
        initialPlayerEntities: squad,
        initialEnemyEntities: enemies,
      );

      final sculptor = engine.playerUnits.firstWhere((u) => u.isAshSculptor);
      final companion = engine.playerUnits.firstWhere((u) => !u.isAshSculptor);

      // Simulate missing HP so Forge Cleave self-heal records actual restored HP
      sculptor.hp = (sculptor.maxHp * 0.7).round();

      // Strike with Forge Cleave (+10 Cinders, damage + self-heal) three times to fund Obsidian Bastion (25 Cinders)
      engine.executeUnitAction(sculptor, actionType: 'forge_cleave');
      engine.skillTreeState.resetAllCooldowns();
      engine.executeUnitAction(sculptor, actionType: 'forge_cleave');
      engine.skillTreeState.resetAllCooldowns();
      engine.executeUnitAction(sculptor, actionType: 'forge_cleave');
      engine.executeUnitAction(sculptor, actionType: 'obsidian_bastion');

      // Vanguard Shield Bash grants Aegis Shield and deals damage
      engine.executeUnitAction(companion, actionType: 'auto');

      final report = engine.buildPerformanceSummary();
      expect(report.totalDamageDealt, greaterThan(0));
      expect(report.totalHealingDone, greaterThan(0));
      expect(report.totalShieldingDone, greaterThan(0));
      expect(report.totalCinderGenerated, greaterThanOrEqualTo(30));

      final sculptorPerf = report.unitStats.firstWhere((s) => s.unitId == sculptor.id);
      expect(sculptorPerf.isCommander, isTrue);
      expect(sculptorPerf.damageDealt, equals(engine.unitDamageDealt[sculptor.id]));
      expect(sculptorPerf.healingDone, greaterThan(0));
      expect(sculptorPerf.shieldingDone, greaterThan(0));
      expect(sculptorPerf.cinderGenerated, greaterThanOrEqualTo(30));

      final companionPerf = report.unitStats.firstWhere((s) => s.unitId == companion.id);
      expect(companionPerf.damageDealt, greaterThan(0));
      expect(companionPerf.shieldingDone, greaterThan(0));
    });
  });

  group('Track 3 Step 2: Relic Forge Batch Salvage & Smart Auto-Equip', () {
    test('RelicService salvageRelic, batchSalvageUnequipped, and previewSalvageValue behave cleanly', () {
      const equippedCommon = RelicEntity(
        id: 'eq_common',
        name: 'Equipped Guard Blade',
        slot: RelicSlot.weapon,
        rarity: RelicRarity.common,
        setType: RelicSetType.ironclad,
        bonusAttack: 20,
        description: 'Currently equipped.',
        equippedUnitId: 'hero_1',
      );
      const unequippedCommon = RelicEntity(
        id: 'un_common',
        name: 'Rusty Shard',
        slot: RelicSlot.weapon,
        rarity: RelicRarity.common,
        setType: RelicSetType.cinderforged,
        bonusAttack: 18,
        description: 'Spare common relic.',
      );
      const refinedCommon = RelicEntity(
        id: 'un_common_refined',
        name: 'Tempered Shard',
        slot: RelicSlot.armor,
        rarity: RelicRarity.common,
        setType: RelicSetType.cinderforged,
        bonusHp: 120,
        upgradeLevel: 2,
        description: 'Refined common relic.',
      );
      const unequippedRare = RelicEntity(
        id: 'un_rare',
        name: 'Ash Pendant',
        slot: RelicSlot.talisman,
        rarity: RelicRarity.rare,
        setType: RelicSetType.pyrebound,
        bonusAttack: 30,
        description: 'Spare rare relic.',
      );

      final service = RelicService(
        initialRelics: [equippedCommon, unequippedCommon, refinedCommon, unequippedRare],
      );

      // Cannot salvage equipped relic
      final blocked = service.salvageRelic('eq_common');
      expect(blocked.salvagedCount, equals(0));
      expect(service.allRelics.length, equals(4));

      // Preview accounts for rarity + refinement refund (+20G/+5O per level)
      expect(RelicService.previewSalvageValue(refinedCommon), equals((gold: 65, ore: 16)));

      // Batch salvage Common with excludeRefined: true skips refinedCommon and equippedCommon
      final batch = service.batchSalvageUnequipped(
        rarities: {RelicRarity.common},
        excludeRefined: true,
      );
      expect(batch.salvagedCount, equals(1));
      expect(batch.goldYield, equals(25));
      expect(batch.oreYield, equals(6));
      expect(service.allRelics.any((r) => r.id == 'un_common'), isFalse);
      expect(service.allRelics.any((r) => r.id == 'un_common_refined'), isTrue);
      expect(service.allRelics.any((r) => r.id == 'eq_common'), isTrue);
    });

    test('RelicService.autoEquipBestForUnit optimizes 4 slots & sets without stealing other units gear', () {
      const sculptor = UnitEntity(
        id: 'ash_sculptor',
        speciesId: 'ash_sculptor',
        name: 'The Ash Sculptor',
        generation: 1,
        archetype: Archetype.juggernaut,
        slot: FormationSlot.front1,
        level: 5,
        maxLevel: 10,
        currentHp: 1100,
        maxHp: 1100,
        attack: 150,
        defense: 90,
        speed: 100,
        nativeTraitId: 'ash_sculptor_core',
        lineageAncestors: [],
      );

      const otherUnitLegend = RelicEntity(
        id: 'other_unit_sword',
        name: 'Companion Legend Blade',
        slot: RelicSlot.weapon,
        rarity: RelicRarity.legendary,
        setType: RelicSetType.cinderforged,
        bonusAttack: 120,
        description: 'Belongs to companion.',
        equippedUnitId: 'iron_footman_1',
      );
      const cinderWeapon = RelicEntity(
        id: 'cinder_wep',
        name: 'Cinder Blade',
        slot: RelicSlot.weapon,
        rarity: RelicRarity.epic,
        setType: RelicSetType.cinderforged,
        bonusAttack: 65,
        subStats: [RelicSubStat(type: RelicSubStatType.cinderPerAttack, value: 2)],
        description: 'Cinder weapon.',
      );
      const cinderArmor = RelicEntity(
        id: 'cinder_arm',
        name: 'Cinder Cuirass',
        slot: RelicSlot.armor,
        rarity: RelicRarity.epic,
        setType: RelicSetType.cinderforged,
        bonusHp: 380,
        description: 'Cinder armor.',
      );
      const pyreTalisman = RelicEntity(
        id: 'pyre_tal',
        name: 'Pyre Talisman',
        slot: RelicSlot.talisman,
        rarity: RelicRarity.rare,
        setType: RelicSetType.pyrebound,
        bonusAttack: 35,
        description: 'Pyre talisman.',
      );
      const pyreSigil = RelicEntity(
        id: 'pyre_sig',
        name: 'Pyre Sigil',
        slot: RelicSlot.sigil,
        rarity: RelicRarity.rare,
        setType: RelicSetType.pyrebound,
        bonusAttack: 30,
        description: 'Pyre sigil.',
      );

      final service = RelicService(
        initialRelics: [otherUnitLegend, cinderWeapon, cinderArmor, pyreTalisman, pyreSigil],
      );

      final res = service.autoEquipBestForUnit(sculptor);
      expect(res.equippedCount, equals(4));
      expect(res.activeSets, containsAll([RelicSetType.cinderforged, RelicSetType.pyrebound]));
      // Must NOT steal companion's relic
      expect(
        service.allRelics.firstWhere((r) => r.id == 'other_unit_sword').equippedUnitId,
        equals('iron_footman_1'),
      );
    });

    testWidgets('RelicForgeScreen Auto-Equip & Batch Salvage UI update gear and refund Gold/Ore', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      int gold = 100;
      int ore = 10;
      final units = StarterBrigades.createSculptorStarterSquad();
      final service = RelicService(
        initialRelics: const [
          RelicEntity(
            id: 'free_wep',
            name: 'Free Common Edge',
            slot: RelicSlot.weapon,
            rarity: RelicRarity.common,
            setType: RelicSetType.cinderforged,
            bonusAttack: 25,
            description: 'Common blade.',
          ),
          RelicEntity(
            id: 'free_arm',
            name: 'Free Common Plate',
            slot: RelicSlot.armor,
            rarity: RelicRarity.common,
            setType: RelicSetType.cinderforged,
            bonusHp: 140,
            description: 'Common armor.',
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: RelicForgeScreen(
            relicService: service,
            brigadeUnits: units,
            totalIchor: gold,
            cursedOre: ore,
            onIchorChanged: (v) => gold = v,
            onOreChanged: (v) => ore = v,
          ),
        ),
      );

      // Tap BATCH SALVAGE first and confirm salvaging the 2 unequipped Common relics
      await tester.tap(find.textContaining('BATCH SALVAGE'));
      await tester.pumpAndSettle();

      expect(find.text('BATCH SALVAGE ARMORY'), findsOneWidget);
      expect(find.text('2 Relics → +50 Gold • +12 Cursed Ore'), findsOneWidget);

      await tester.tap(find.text('SALVAGE 2 RELICS'));
      await tester.pumpAndSettle();

      expect(gold, equals(150));
      expect(ore, equals(22));
      expect(service.unequippedRelics, isEmpty);

      // Forge 1 new relic and tap AUTO-EQUIP
      service.forgeRandomRelic(forcedSetType: RelicSetType.cinderforged);
      await tester.pump();

      await tester.tap(find.textContaining('AUTO-EQUIP'));
      await tester.pumpAndSettle();

      expect(service.getRelicsForUnit(units.first.id).length, equals(1));
    });
  });

  group('Track 3 Step 3: Hand-Crafted Chapter 2 (2-1 to 2-10)', () {
    test('All 10 Chapter 2 stages are uniquely named and reference existing image assets', () {
      final stages = LinearCampaignStage.getStagesForChapter(2);
      expect(stages.length, equals(10));

      final names = stages.map((s) => s.name).toSet();
      expect(names.length, equals(10));

      for (int i = 0; i < stages.length; i++) {
        final s = stages[i];
        expect(s.stageNumber, equals(i + 1));
        expect(s.stageCode, equals('2-${i + 1}'));
        expect(s.name, isNot(contains('Sector ')));
        expect(s.name, isNot(contains('Vanguard Elite')));
        expect(File(s.backgroundAsset).existsSync(), isTrue, reason: 'Missing bg ${s.backgroundAsset}');
        expect(File(s.thumbnailAsset).existsSync(), isTrue, reason: 'Missing thumb ${s.thumbnailAsset}');
      }
      expect(stages.last.isBoss, isTrue);
      expect(stages.last.name, equals('Archon of the Sunken Crypt'));
    });

    test('StarterBrigades generates hand-crafted escalating Chapter 2 squads with valid sprites', () {
      final allIds = <String>{};
      int prevMaxLevel = 0;

      for (int s = 1; s <= 10; s++) {
        final squad = StarterBrigades.createEnemiesForStage(
          chapter: 2,
          stageNumber: s,
          type: s == 10
              ? CampaignNodeType.boss
              : ((s == 5 || s == 9) ? CampaignNodeType.elite : CampaignNodeType.skirmish),
        );
        expect(squad, isNotEmpty);

        final maxLvl = squad.map((u) => u.level).reduce((a, b) => a > b ? a : b);
        expect(maxLvl, greaterThanOrEqualTo(prevMaxLevel));
        prevMaxLevel = maxLvl;

        for (final u in squad) {
          allIds.add(u.id);
          expect(u.customAvatarAsset, isNotNull);
          expect(File(u.customAvatarAsset!).existsSync(), isTrue, reason: 'Missing sprite ${u.customAvatarAsset}');
        }
      }
      expect(allIds.length, greaterThanOrEqualTo(28));

      final eliteWaves = StarterBrigades.createWavesForStage(
        chapter: 2,
        stageNumber: 5,
        type: CampaignNodeType.elite,
      );
      expect(eliteWaves.length, equals(2));
      expect(eliteWaves[0].first.id, startsWith('ch2_scout_'));
      expect(eliteWaves[1].first.id, equals('s2_5_dreadnought'));
    });
  });

  group('Track 3 Step 4: Distinct Sanctuary, Combat, and Boss/Delve BGM Assets', () {
    test('GlobalAudioService defines 3 distinct bundled BGM tracks registered in pubspec.yaml', () {
      const tracks = [
        GlobalAudioService.bgmSanctuary,
        GlobalAudioService.bgmCombat,
        GlobalAudioService.bgmBoss,
      ];

      expect(tracks.toSet().length, equals(3));

      final pubspecContent = File('pubspec.yaml').readAsStringSync();
      for (final t in tracks) {
        final assetPath = 'assets/$t';
        expect(File(assetPath).existsSync(), isTrue, reason: 'Missing audio asset $assetPath');
        expect(File(assetPath).lengthSync(), greaterThan(100000));
        expect(pubspecContent, contains(assetPath));
      }
    });
  });
}
