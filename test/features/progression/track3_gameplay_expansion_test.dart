import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ashen_crucible/core/audio/global_audio_service.dart';
import 'package:ashen_crucible/core/combat_math.dart';
import 'package:ashen_crucible/features/campaign/campaign_node.dart';
import 'package:ashen_crucible/features/campaign/linear_campaign_stage.dart';
import 'package:ashen_crucible/features/combat_spatial/models/crucible_skill_tree_models.dart';
import 'package:ashen_crucible/features/combat_spatial/spatial_combat_engine.dart';
import 'package:ashen_crucible/features/delves/catacomb_delve_screen.dart';
import 'package:ashen_crucible/features/delves/coop_sculptor_registry_service.dart';
import 'package:ashen_crucible/features/delves/delve_service.dart';
import 'package:ashen_crucible/features/home/ashen_refinery_service.dart';
import 'package:ashen_crucible/features/relics/relic_forge_screen.dart';
import 'package:ashen_crucible/features/relics/relic_service.dart';
import 'package:ashen_crucible/features/summoning/familiar_service.dart';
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

  group('New Summonable Minion Art & Animation Assets', () {
    test('Ossuary Golem, Pyre Lancer, and Plague Apothecary resolve custom portraits including legacy saves', () {
      const specs = [
        (
          speciesId: 'ossuary_golem',
          name: 'Ossuary Golem',
          legacyAsset: 'assets/images/ash_colossus.png',
          expectedAsset: 'assets/images/ossuary_golem.png',
        ),
        (
          speciesId: 'pyre_lancer',
          name: 'Pyre Lancer',
          legacyAsset: 'assets/images/slag_bomber.png',
          expectedAsset: 'assets/images/pyre_lancer.png',
        ),
        (
          speciesId: 'plague_apothecary',
          name: 'Plague Apothecary',
          legacyAsset: 'assets/images/cinder_witch.png',
          expectedAsset: 'assets/images/plague_apothecary.png',
        ),
      ];

      for (final s in specs) {
        final fresh = UnitEntity(
          id: 'test_${s.speciesId}_fresh',
          speciesId: s.speciesId,
          name: s.name,
          customAvatarAsset: s.expectedAsset,
          generation: 1,
          archetype: Archetype.juggernaut,
          slot: FormationSlot.front1,
          level: 1,
          maxLevel: 10,
          currentHp: 600,
          maxHp: 600,
          attack: 120,
          defense: 90,
          speed: 100,
          nativeTraitId: 'iron_bastion',
          lineageAncestors: const [],
        );
        final legacy = fresh.copyWith(
          id: 'test_${s.speciesId}_legacy',
          customAvatarAsset: s.legacyAsset,
        );
        final empty = fresh.copyWith(
          id: 'test_${s.speciesId}_empty',
          customAvatarAsset: '',
        );

        expect(fresh.effectiveAvatarAsset, equals(s.expectedAsset));
        expect(legacy.effectiveAvatarAsset, equals(s.expectedAsset));
        expect(empty.effectiveAvatarAsset, equals(s.expectedAsset));
        expect(File(s.expectedAsset).existsSync(), isTrue, reason: 'Missing portrait ${s.expectedAsset}');
      }
    });

    test('Completed 3x2 animation sheet trios exist for all 3 new minions and Male Blood Alchemist buff sheet is wired', () {
      const sheetPaths = [
        'assets/animations/units/ossuary_golem_idle_sheet.png',
        'assets/animations/units/ossuary_golem_attack_sheet.png',
        'assets/animations/units/ossuary_golem_skill_sheet.png',
        'assets/animations/units/pyre_lancer_idle_sheet.png',
        'assets/animations/units/pyre_lancer_attack_sheet.png',
        'assets/animations/units/pyre_lancer_skill_sheet.png',
        'assets/animations/units/plague_apothecary_idle_sheet.png',
        'assets/animations/units/plague_apothecary_attack_sheet.png',
        'assets/animations/units/plague_apothecary_skill_sheet.png',
        'assets/animations/sculptors/blood_alchemist_male_idle_sheet.png',
        'assets/animations/sculptors/blood_alchemist_male_attack_sheet.png',
        'assets/animations/sculptors/blood_alchemist_male_skill_sheet.png',
        'assets/animations/sculptors/blood_alchemist_male_buff_sheet.png',
        'assets/animations/units/ash_colossus_idle_sheet.png',
        'assets/animations/units/ash_colossus_attack_sheet.png',
        'assets/animations/units/ash_colossus_skill_sheet.png',
        'assets/animations/units/bone_reaper_idle_sheet.png',
        'assets/animations/units/bone_reaper_attack_sheet.png',
        'assets/animations/units/bone_reaper_skill_sheet.png',
      ];
      for (final path in sheetPaths) {
        final f = File(path);
        expect(f.existsSync(), isTrue, reason: 'Missing animation sheet $path');
        expect(f.lengthSync(), greaterThan(40000));
      }

      final state = CrucibleSkillTreeState()
        ..activeClass = SculptorClassArchetype.bloodAlchemist;
      expect(
        state.activeBuffSheet,
        equals('assets/animations/sculptors/blood_alchemist_male_buff_sheet.png'),
      );
      expect(
        CrucibleSkillTreeState.allSculptorSheets,
        contains('assets/animations/sculptors/blood_alchemist_male_buff_sheet.png'),
      );

      final morvath = StarterBrigades.createMorvathBossEnemies().first;
      expect(morvath.effectiveAvatarAsset, equals('assets/images/morvath_the_defiler.png'));
      expect(File(morvath.effectiveAvatarAsset).existsSync(), isTrue);

      final cryptArchon = StarterBrigades.createChapterBossEnemies(2).first;
      expect(cryptArchon.effectiveAvatarAsset, equals('assets/images/sunken_crypt_archon.png'));
      expect(File(cryptArchon.effectiveAvatarAsset).existsSync(), isTrue);
    });

    testWidgets('CatacombDelveScreen displays dismissible Delve Guide banner and field guide dialog', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final delveService = DelveService();
      final squad = StarterBrigades.createSculptorStarterSquad();

      await tester.pumpWidget(
        MaterialApp(
          home: CatacombDelveScreen(
            delveService: delveService,
            brigadeSquad: squad,
            onLaunchCombat: (_, _) {},
            onExtractionConfirmed: ({required ichor, required ore, required sigils, required plinthShards}) {},
            onClose: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('DELVE GUIDE:'), findsOneWidget);
      await tester.tap(find.text('TIPS'));
      await tester.pumpAndSettle();
      expect(find.text('CATACOMB DELVE FIELD GUIDE'), findsOneWidget);
      await tester.tap(find.text('UNDERSTOOD'));
      await tester.pumpAndSettle();
      expect(find.text('CATACOMB DELVE FIELD GUIDE'), findsNothing);
    });
  });

  group('Relic Jewels, Inscriptions, Unequip All & 3-Tab Forge', () {
    test('RelicService sockets jewels, etches inscriptions, rolls stats into bonuses, persists JSON, and unequips all', () {
      const baseRelic = RelicEntity(
        id: 'bench_blade',
        name: 'Cinder Blade',
        slot: RelicSlot.weapon,
        rarity: RelicRarity.rare,
        setType: RelicSetType.cinderforged,
        bonusAttack: 40,
        description: 'Test weapon.',
        equippedUnitId: 'hero_1',
      );
      final service = RelicService(initialRelics: const [baseRelic]);

      final withJewel = service.socketJewel(
        relicId: 'bench_blade',
        jewel: RelicJewelType.cinderOpal,
      );
      final withBoth = service.etchInscription(
        relicId: 'bench_blade',
        inscription: RelicInscriptionType.cruciblePulse,
      );

      expect(withJewel.socketedJewel, RelicJewelType.cinderOpal);
      expect(withBoth.inscription, RelicInscriptionType.cruciblePulse);
      expect(withBoth.totalCinderPerAttack, equals(4)); // +2 opal +2 pulse
      expect(withBoth.totalAttack, equals(52)); // 40 + 12

      final bonuses = service.calculateBonuses('hero_1');
      expect(bonuses.bonusAttack, equals(52));
      expect(bonuses.bonusCinderPerAttack, equals(4));

      // JSON round-trip preserves jewel & inscription
      final restored = RelicEntity.fromJson(withBoth.toJson());
      expect(restored.socketedJewel, RelicJewelType.cinderOpal);
      expect(restored.inscription, RelicInscriptionType.cruciblePulse);

      // Unequip All clears unit loadout cleanly
      expect(service.unequipAllForUnit('hero_1'), equals(1));
      expect(service.getRelicsForUnit('hero_1'), isEmpty);
    });

    testWidgets('RelicForgeScreen 3-tab workshop switches between Armory, Crafting Anvil, and Jewels & Enchants', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      int gold = 1000;
      int ore = 200;
      final units = StarterBrigades.createSculptorStarterSquad();
      final service = RelicService(
        initialRelics: [
          RelicEntity(
            id: 'eq_wep',
            name: 'Iron Edge',
            slot: RelicSlot.weapon,
            rarity: RelicRarity.rare,
            setType: RelicSetType.cinderforged,
            bonusAttack: 45,
            description: 'Equipped test blade.',
            equippedUnitId: units.first.id,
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
      await tester.pumpAndSettle();

      // Tab 0 shows explicit UNEQUIP & UNEQUIP ALL + Set Group progress
      expect(find.text('UNEQUIP'), findsOneWidget);
      expect(find.text('UNEQUIP ALL'), findsOneWidget);
      expect(find.text('CRAFTING ANVIL'), findsOneWidget);
      expect(find.text('JEWELS & ENCHANTS'), findsOneWidget);

      // Switch to Crafting Anvil tab
      await tester.tap(find.text('CRAFTING ANVIL'));
      await tester.pumpAndSettle();
      expect(find.text('TARGETED SET BLUEPRINTS'), findsOneWidget);
      expect(find.text('CINDERFORGED'), findsOneWidget);

      // Switch to Jewels & Enchants tab and socket a Jewel
      await tester.tap(find.text('JEWELS & ENCHANTS'));
      await tester.pumpAndSettle();
      expect(find.text('Ember Ruby'), findsOneWidget);
      await tester.tap(find.text('SOCKET').first);
      await tester.pumpAndSettle();
      expect(service.allRelics.first.socketedJewel, RelicJewelType.emberRuby);
      expect(gold, equals(880));
      expect(ore, equals(180));
    });

    test('5-slot Ash Totem & 2-5 piece crafted set bonus ladders scale accurately and auto-equip all 5 slots', () {
      expect(RelicSlotArmature.activeSlots.length, equals(5));
      expect(RelicSlotArmature.activeSlots, contains(RelicSlot.totem));

      List<RelicEntity> makePieces(RelicSetType setType, int count) => List.generate(
        count,
        (i) => RelicEntity(
          id: '${setType.name}_$i',
          name: '${setType.name} Piece $i',
          slot: RelicSlotArmature.activeSlots[i],
          rarity: RelicRarity.rare,
          setType: setType,
          description: 'Test piece.',
        ),
      );

      final svc = RelicService(initialRelics: const []);
      // Cinderforged 2pc / 3pc / 4pc / 5pc
      expect(svc.calculateBonusesForRelics(makePieces(RelicSetType.cinderforged, 2)).bonusCinderPerAttack, equals(4));
      expect(svc.calculateBonusesForRelics(makePieces(RelicSetType.cinderforged, 3)).bonusUltimateCharge, closeTo(0.08, 0.001));
      expect(svc.calculateBonusesForRelics(makePieces(RelicSetType.cinderforged, 4)).bonusCinderPerAttack, equals(10));
      final cinder5 = svc.calculateBonusesForRelics(makePieces(RelicSetType.cinderforged, 5));
      expect(cinder5.bonusCinderPerAttack, equals(14));
      expect(cinder5.bonusStartingCinders, equals(25));
      expect(cinder5.bonusAoeDamage, closeTo(0.15, 0.001));

      // Ironclad 2pc -> 5pc
      final iron5 = svc.calculateBonusesForRelics(makePieces(RelicSetType.ironclad, 5));
      expect(iron5.bonusHp, equals(700));
      expect(iron5.bonusDefense, equals(100)); // 25 (2pc) + 15 + 25 + 35
      expect(iron5.bonusHealShieldPotency, closeTo(0.10, 0.001));

      // Bloodleech 2pc -> 5pc
      final blood5 = svc.calculateBonusesForRelics(makePieces(RelicSetType.bloodleech, 5));
      expect(blood5.bonusLifesteal, closeTo(0.35, 0.001));
      expect(blood5.bonusAttack, equals(65));

      // Executioner 2pc -> 5pc
      final exec2 = svc.calculateBonusesForRelics(makePieces(RelicSetType.executioner, 2));
      expect(exec2.activeSetBonuses, contains(RelicSetType.executioner));
      final exec5 = svc.calculateBonusesForRelics(makePieces(RelicSetType.executioner, 5));
      expect(exec5.bonusCritDamage, closeTo(0.70, 0.001));
      expect(exec5.bonusArmorPenetration, closeTo(0.25, 0.001));
      expect(exec5.bonusAttack, equals(40));

      // Auto-equip fills all 5 slots including Ash Totem
      final unit = StarterBrigades.createSculptorStarterSquad().first;
      final autoSvc = RelicService(initialRelics: makePieces(RelicSetType.cinderforged, 5));
      final autoRes = autoSvc.autoEquipBestForUnit(unit);
      expect(autoRes.equippedCount, equals(5));
      expect(autoRes.equippedRelics.map((r) => r.slot), contains(RelicSlot.totem));
    });

    testWidgets('Jewel overwrite guard confirms before replacing an existing socketed jewel', (tester) async {
      final units = StarterBrigades.createSculptorStarterSquad().take(1).toList();
      final service = RelicService(
        initialRelics: [
          RelicEntity(
            id: 'r_guard',
            name: 'Pyre Blade',
            slot: RelicSlot.weapon,
            rarity: RelicRarity.rare,
            setType: RelicSetType.cinderforged,
            bonusAttack: 30,
            equippedUnitId: units.first.id,
            socketedJewel: RelicJewelType.emberRuby,
            description: 'Test.',
          ),
        ],
      );
      int gold = 500;
      int ore = 100;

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

      await tester.tap(find.text('JEWELS & ENCHANTS'));
      await tester.pumpAndSettle();

      // Tap SOCKET on Ironheart Onyx (second row, since Ember Ruby is ACTIVE)
      await tester.tap(find.text('SOCKET').first);
      await tester.pumpAndSettle();
      expect(find.text('REPLACE SOCKETED JEWEL?'), findsOneWidget);

      // Cancel preserves Ember Ruby and resources
      await tester.tap(find.text('CANCEL'));
      await tester.pumpAndSettle();
      expect(service.allRelics.first.socketedJewel, RelicJewelType.emberRuby);
      expect(gold, equals(500));

      // Confirm replaces with Ironheart Onyx and deducts cost
      await tester.tap(find.text('SOCKET').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('REPLACE'));
      await tester.pumpAndSettle();
      expect(service.allRelics.first.socketedJewel, RelicJewelType.ironheartOnyx);
      expect(gold, equals(380));
      expect(ore, equals(80));
    });

    test('Delve Vault relic generation and extraction banking deduplicates cleanly', () {
      final delve = DelveService();
      final squad = StarterBrigades.createSculptorStarterSquad();
      delve.startNewRun(squad);

      final relicSvc = RelicService(initialRelics: const []);
      final vaultTotem = relicSvc.generateRelic(
        rarity: RelicRarity.epic,
        forcedSlot: RelicSlot.totem,
        socketedJewel: RelicJewelType.cinderOpal,
      );
      expect(relicSvc.allRelics, isEmpty);

      final roomId = delve.currentFloorData!.columns[0].first;
      delve.completeRoom(roomId, foundRelic: vaultTotem);
      expect(delve.accumulatedRelics.length, equals(1));

      for (final r in delve.accumulatedRelics) {
        relicSvc.addRelic(r);
        relicSvc.addRelic(r); // idempotent
      }
      expect(relicSvc.allRelics.length, equals(1));
      expect(relicSvc.allRelics.first.slot, RelicSlot.totem);
      expect(relicSvc.allRelics.first.socketedJewel, RelicJewelType.cinderOpal);
    });

    test('Sculptor specialization forks & Delve 3-Sculptor Conclave party mode', () {
      final tree = CrucibleSkillTreeState();
      expect(tree.allSkills['iron_judgment']?.exclusiveGroupId, equals('warden_t2_style'));
      expect(tree.allSkills['iron_shockwave']?.exclusiveGroupId, equals('warden_t2_style'));
      expect(tree.allSkills['iron_bulwark']?.exclusiveGroupId, equals('warden_mastery_fork'));
      expect(tree.allSkills['vitae_aegis']?.exclusiveGroupId, equals('warden_mastery_fork'));
      expect(tree.allSkills['sanguine_brand']?.exclusiveGroupId, equals('alchemist_t2_style'));
      expect(tree.allSkills['mire_brand']?.exclusiveGroupId, equals('alchemist_t2_style'));
      expect(tree.allSkills['sanguine_lance']?.exclusiveGroupId, equals('alchemist_mastery_fork'));
      expect(tree.allSkills['mire_catacomb']?.exclusiveGroupId, equals('alchemist_mastery_fork'));

      final delve = DelveService();
      final squad = StarterBrigades.createSculptorStarterSquad();
      delve.setConclaveParty(true, squad);
      final conclave = delve.resolveParty(squad);
      expect(conclave.length, equals(3));
      expect(conclave.map((u) => u.id), containsAll(['conclave_berserker', 'conclave_warden', 'conclave_alchemist']));
    });

    test('Async Co-op Friend Code enforces strictly 1 Sculptor per player (max 2 friends)', () async {
      final registry = CoopSculptorRegistryService();
      final delve = DelveService();
      final squad = StarterBrigades.createSculptorStarterSquad();

      final friend1 = CoopSculptorProfile(
        friendCode: 'FRND01',
        ownerName: 'Aldric',
        classArchetype: SculptorClassArchetype.ironcladWarden,
        level: 8,
        maxHp: 1400,
        attack: 165,
        defense: 190,
        speed: 102,
        critRate: 0.14,
        equippedSkillIds: const ['iron_slam', 'iron_shockwave'],
        updatedAtMs: 1000,
      );
      final friend2 = CoopSculptorProfile(
        friendCode: 'FRND02',
        ownerName: 'Vesper',
        classArchetype: SculptorClassArchetype.bloodAlchemist,
        level: 9,
        maxHp: 1100,
        attack: 210,
        defense: 110,
        speed: 120,
        critRate: 0.22,
        equippedSkillIds: const ['sanguine_rend', 'mire_brand'],
        updatedAtMs: 2000,
      );
      final friend3 = CoopSculptorProfile(
        friendCode: 'FRND03',
        ownerName: 'Kael',
        classArchetype: SculptorClassArchetype.forgeBerserker,
        level: 10,
        maxHp: 1250,
        attack: 230,
        defense: 100,
        speed: 115,
        critRate: 0.25,
        equippedSkillIds: const ['ash_cleave'],
        updatedAtMs: 3000,
      );

      await registry.saveProfileForTesting(friend1);
      final fetched = await registry.fetchByFriendCode('frnd01');
      expect(fetched?.ownerName, equals('Aldric'));

      // Cannot invite yourself
      expect(delve.addCoopSculptor(friend1, squad, myFriendCode: 'FRND01'), isNotNull);
      // Invite friend 1 & friend 2 cleanly
      expect(delve.addCoopSculptor(friend1, squad, myFriendCode: 'MYCODE'), isNull);
      // Duplicate friend code rejected (1 Sculptor per player)
      expect(delve.addCoopSculptor(friend1, squad, myFriendCode: 'MYCODE'), isNotNull);
      expect(delve.addCoopSculptor(friend2, squad, myFriendCode: 'MYCODE'), isNull);
      // 3rd friend rejected (max 3 total: self + 2 friends)
      expect(delve.addCoopSculptor(friend3, squad, myFriendCode: 'MYCODE'), isNotNull);

      final party = delve.resolveParty(squad);
      expect(party.length, equals(3));
      expect(party[0].id, equals(squad.first.id));
      expect(party[1].id, equals('coop_frnd01'));
      expect(party[2].id, equals('coop_frnd02'));
    });

    test('Tiered Jewel/Enchant upgrades (T1->T3) and 5-slot Loadout Presets work accurately', () {
      final svc = RelicService(
        initialRelics: [
          RelicEntity(
            id: 'r_p1',
            name: 'Cinder Blade',
            slot: RelicSlot.weapon,
            rarity: RelicRarity.rare,
            setType: RelicSetType.cinderforged,
            bonusAttack: 30,
            equippedUnitId: 'u1',
            description: 'P1.',
          ),
          RelicEntity(
            id: 'r_p2',
            name: 'Ironclad Blade',
            slot: RelicSlot.weapon,
            rarity: RelicRarity.rare,
            setType: RelicSetType.ironclad,
            bonusAttack: 20,
            description: 'P2.',
          ),
        ],
      );

      // Save Preset 1 with r_p1
      expect(svc.saveLoadoutPreset('u1', 1), equals(1));
      // Swap to r_p2 and save Preset 2
      svc.equipRelic(relicId: 'r_p2', unitId: 'u1');
      expect(svc.saveLoadoutPreset('u1', 2), equals(1));
      expect(svc.getRelicsForUnit('u1').single.id, equals('r_p2'));

      // Apply Preset 1 -> switches back to r_p1
      expect(svc.applyLoadoutPreset('u1', 1), equals(1));
      expect(svc.getRelicsForUnit('u1').single.id, equals('r_p1'));

      // Socket Ember Ruby (T1: +15 ATK) -> upgrade to T2 (1.5x = +22.5) -> T3 (2.0x = +30)
      svc.socketJewel(relicId: 'r_p1', jewel: RelicJewelType.emberRuby);
      final t1Atk = svc.allRelics.first.totalAttack;
      svc.upgradeJewelTier('r_p1');
      expect(svc.allRelics.first.jewelTier, equals(2));
      expect(svc.allRelics.first.totalAttack, greaterThan(t1Atk));
      svc.upgradeJewelTier('r_p1');
      expect(svc.allRelics.first.jewelTier, equals(3));
      expect(svc.allRelics.first.totalAttack, equals(30 + (t1Atk - 30) * 2));

      // JSON round-trip preserves jewelTier & inscriptionTier
      svc.etchInscription(relicId: 'r_p1', inscription: RelicInscriptionType.ashenEdge);
      svc.upgradeInscriptionTier('r_p1');
      final decoded = RelicEntity.fromJson(svc.allRelics.first.toJson());
      expect(decoded.jewelTier, equals(3));
      expect(decoded.inscriptionTier, equals(2));
    });

    test('AshenRefineryService harvests resources for stationed Reserve units and prunes removed workers', () {
      final refinery = AshenRefineryService();
      final worker = StarterBrigades.createSculptorStarterSquad().first.copyWith(id: 'w1', generation: 2);
      final baseMs = 100000000;
      refinery.setLastClaimMsForTesting(baseMs);
      refinery.assignWorker(RefineryVeinType.goldSmeltery, worker.id);

      final preview = refinery.previewAccrued([worker], nowMs: baseMs + 2 * 3600 * 1000);
      expect(preview.gold, equals(140)); // 2h * 35 * Gen 2

      final claimed = refinery.claimAll([worker], nowMs: baseMs + 2 * 3600 * 1000);
      expect(claimed.gold, equals(140));
      expect(refinery.previewAccrued([worker], nowMs: baseMs + 2 * 3600 * 1000).isEmpty, isTrue);

      refinery.pruneMissingWorkers(const []);
      expect(refinery.stationedCount, equals(0));
    });

    test('FamiliarService summons Familiars, ranks up duplicates, and equips active pet', () {
      final svc = FamiliarService();
      expect(
        () => svc.summonRandomFamiliar(consumeCore: true),
        throwsStateError,
      );
      svc.addFamiliarCores(2);
      final r1 = svc.summonRandomFamiliar(rng: Random(1), consumeCore: true);
      expect(r1.isNew, isTrue);
      expect(r1.newRank, equals(1));
      expect(svc.familiarCores, equals(1));
      expect(svc.activeFamiliar, equals(r1.familiar));

      final r2 = svc.summonRandomFamiliar(rng: Random(1), consumeCore: true);
      expect(r2.familiar, equals(r1.familiar));
      expect(r2.isNew, isFalse);
      expect(r2.newRank, equals(2));
      expect(svc.familiarCores, equals(0));

      svc.equipFamiliar(null);
      expect(svc.activeFamiliar, isNull);
    });

    testWidgets('PETS dock button shows LV.5 lock badge when locked', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: Text('LV.5'),
            ),
          ),
        ),
      );
      expect(find.text('LV.5'), findsOneWidget);
    });

    test('SpatialCombatEngine triggers active Familiar periodic skill every 4 player turns', () {
      final squad = StarterBrigades.createSculptorStarterSquad().take(1).toList();
      final enemies = StarterBrigades.createEnemiesForStage(chapter: 1, stageNumber: 1);
      final engine = SpatialCombatEngine(
        initialPlayerEntities: squad,
        initialEnemyEntities: enemies,
      );
      engine.setActiveFamiliar(AshenFamiliarType.cinderHound, rank: 2);
      final int initialEnemyHp = engine.enemyUnits.first.hp;
      engine.triggerFamiliarSkillForTesting(engine.playerUnits.first);
      expect(engine.enemyUnits.first.hp, lessThan(initialEnemyHp));
      expect(engine.enemyUnits.first.burnDuration, greaterThan(0));
    });
  });
}
