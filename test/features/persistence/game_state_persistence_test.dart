import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ashen_crucible/core/combat_math.dart';
import 'package:ashen_crucible/features/campaign/endgame_gauntlet_dialog.dart';
import 'package:ashen_crucible/features/generals/general_command_service.dart';
import 'package:ashen_crucible/features/persistence/game_state_persistence_service.dart';
import 'package:ashen_crucible/shared/models/relic_entity.dart';
import 'package:ashen_crucible/shared/models/unit_entity.dart';

void main() {
  group('Game State Persistence & Serialization Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('UnitEntity serializes to JSON and deserializes identically', () {
      const original = UnitEntity(
        id: 'unit_test_99',
        speciesId: 'feral_hound',
        name: 'Cerberus Dreadspawn',
        generation: 3,
        archetype: Archetype.skirmisher,
        slot: FormationSlot.front3,
        level: 25,
        maxLevel: 45,
        currentHp: 820,
        maxHp: 1100,
        attack: 260,
        defense: 175,
        speed: 130,
        critRate: 0.22,
        critDamage: 1.70,
        nativeTraitId: 'pack_instinct',
        graftedTraitId: 'rend_flesh',
        lineageAncestors: ['bloodline_beast', 'feral_hound', 'unit_parent_1'],
        currentXp: 350,
      );

      final json = original.toJson();
      final restored = UnitEntity.fromJson(json);

      expect(restored.id, equals(original.id));
      expect(restored.speciesId, equals(original.speciesId));
      expect(restored.name, equals(original.name));
      expect(restored.generation, equals(3));
      expect(restored.archetype, equals(Archetype.skirmisher));
      expect(restored.slot, equals(FormationSlot.front3));
      expect(restored.level, equals(25));
      expect(restored.maxHp, equals(1100));
      expect(restored.attack, equals(260));
      expect(restored.nativeTraitId, equals('pack_instinct'));
      expect(restored.graftedTraitId, equals('rend_flesh'));
      expect(restored.lineageAncestors, contains('bloodline_beast'));
      expect(restored.currentXp, equals(350));
    });

    test('RelicEntity serializes to JSON and deserializes identically', () {
      const original = RelicEntity(
        id: 'relic_blade_01',
        name: 'Bloodforged Cleaver',
        slot: RelicSlot.weapon,
        rarity: RelicRarity.epic,
        setType: RelicSetType.bloodleech,
        bonusAttack: 45,
        bonusHp: 150,
        bonusCritRate: 0.08,
        description: 'Vampiric edge hungry for arterial spray.',
        equippedUnitId: 'unit_test_99',
        upgradeLevel: 3,
      );

      final json = original.toJson();
      final restored = RelicEntity.fromJson(json);

      expect(restored.id, equals(original.id));
      expect(restored.name, equals(original.name));
      expect(restored.slot, equals(RelicSlot.weapon));
      expect(restored.rarity, equals(RelicRarity.epic));
      expect(restored.setType, equals(RelicSetType.bloodleech));
      expect(restored.bonusAttack, equals(45));
      expect(restored.equippedUnitId, equals('unit_test_99'));
      expect(restored.upgradeLevel, equals(3));
      expect(restored.displayName, equals('Bloodforged Cleaver +3'));
    });

    test('GameStatePersistenceService saves and loads player progress', () async {
      const hero = UnitEntity(
        id: 'hero_persisted_1',
        speciesId: 'rusted_footman',
        name: 'Iron Juggernaut',
        generation: 2,
        archetype: Archetype.juggernaut,
        slot: FormationSlot.front1,
        level: 15,
        maxLevel: 35,
        currentHp: 1200,
        maxHp: 1200,
        attack: 190,
        defense: 210,
        speed: 95,
        nativeTraitId: 'shield_bash',
        lineageAncestors: ['rusted_footman'],
      );

      const relic = RelicEntity(
        id: 'relic_persisted_1',
        name: 'Iron Wall Armor',
        slot: RelicSlot.armor,
        rarity: RelicRarity.rare,
        setType: RelicSetType.ironclad,
        bonusDefense: 50,
        description: 'Heavy armor plating.',
        upgradeLevel: 2,
      );

      final saveData = GameSaveData(
        totalIchor: 1450,
        cursedOre: 220,
        bloodlineSigils: 8,
        activeGeneralType: GeneralType.valeria,
        phylacteryRanks: {
          GeneralType.vladislav: 2,
          GeneralType.valeria: 3,
          GeneralType.malakor: 1,
          GeneralType.morrigan: 1,
        },
        currentChapter: 2,
        maxUnlockedChapter: 3,
        allies: [hero],
        reserveInventory: [],
        relics: [relic],
        clearedGauntletTrials: {EndgameTrialType.worldTitan, EndgameTrialType.lineageCrypt},
        lastSavedTimestamp: 1728345600000,
      );

      final saveSuccess = await GameStatePersistenceService.save(saveData);
      expect(saveSuccess, isTrue);

      final loaded = await GameStatePersistenceService.load();
      expect(loaded, isNotNull);
      expect(loaded!.totalIchor, equals(1450));
      expect(loaded.cursedOre, equals(220));
      expect(loaded.bloodlineSigils, equals(8));
      expect(loaded.activeGeneralType, equals(GeneralType.valeria));
      expect(loaded.phylacteryRanks[GeneralType.valeria], equals(3));
      expect(loaded.currentChapter, equals(2));
      expect(loaded.maxUnlockedChapter, equals(3));
      expect(loaded.allies.length, equals(1));
      expect(loaded.allies.first.name, equals('Iron Juggernaut'));
      expect(loaded.relics.length, equals(1));
      expect(loaded.clearedGauntletTrials, contains(EndgameTrialType.worldTitan));
      expect(loaded.clearedGauntletTrials, contains(EndgameTrialType.lineageCrypt));
    });

    test('v1 saves migrate cleanly to v2 on load and reconcile stale starter stats without altering leveled units', () async {
      final legacyV1Json = <String, dynamic>{
        'version': 1,
        'totalIchor': 320,
        'cursedOre': 40,
        'bloodlineSigils': 1,
        'activeGeneralType': 'vladislav',
        'phylacteryRanks': {'vladislav': 1, 'valeria': 1, 'malakor': 1, 'morrigan': 1},
        'currentChapter': 1,
        'maxUnlockedChapter': 1,
        'completedLinearStages': 2,
        'hasCompletedAwakening': true,
        'allies': [
          {
            'id': 'ash_sculptor',
            'speciesId': 'ash_sculptor',
            'name': 'The Ash Sculptor',
            'generation': 1,
            'archetype': 'juggernaut',
            'slot': 'front1',
            'level': 1,
            'maxLevel': 10,
            'currentHp': 900,
            'maxHp': 900,
            'attack': 110,
            'defense': 60,
            'speed': 112,
            'nativeTraitId': 'crucible_cinder_core',
            'lineageAncestors': <String>[],
          },
          {
            'id': 'iron_footman_starter',
            'speciesId': 'iron_footman',
            'name': 'Iron Footman',
            'generation': 1,
            'archetype': 'juggernaut',
            'slot': 'front2',
            'level': 1,
            'maxLevel': 10,
            'currentHp': 500,
            'maxHp': 500,
            'attack': 90,
            'defense': 70,
            'speed': 92,
            'nativeTraitId': 'iron_bastion',
            'lineageAncestors': <String>[],
          },
          {
            'id': 'summon_mrk_legacy',
            'speciesId': 'iron_arbalest',
            'name': 'Iron Arbalest',
            'customAvatarAsset': 'assets/images/iron_arbalest.png',
            'generation': 1,
            'archetype': 'marksman',
            'slot': 'back1',
            'level': 2,
            'maxLevel': 10,
            'currentHp': 610,
            'maxHp': 610,
            'attack': 170,
            'defense': 70,
            'speed': 111,
            'nativeTraitId': 'piercing_bolt',
            'lineageAncestors': <String>[],
          },
        ],
        'reserveInventory': [
          {
            'id': 'grave_duelist_starter',
            'speciesId': 'grave_duelist',
            'name': 'Grave Duelist',
            'generation': 1,
            'archetype': 'skirmisher',
            'slot': 'front3',
            'level': 3, // Leveled past Lv.1: must NOT be overwritten
            'maxLevel': 10,
            'currentHp': 700,
            'maxHp': 700,
            'attack': 160,
            'defense': 58,
            'speed': 123,
            'nativeTraitId': 'stalker_edge',
            'lineageAncestors': <String>[],
          },
        ],
        'relics': <dynamic>[],
        'clearedGauntletTrials': <dynamic>[],
        'skillTreeJson': <String, dynamic>{
          'sculptorLevel': 1,
          'availableSkillPoints': 2,
        },
      };

      // migrateJson must be pure and never mutate caller map
      final migratedPreview = GameSaveData.migrateJson(legacyV1Json);
      expect(legacyV1Json['version'], equals(1));
      expect(migratedPreview['version'], equals(GameSaveData.currentSchemaVersion));

      // Populate SharedPreferences with raw v1 JSON and trigger load()
      SharedPreferences.setMockInitialValues({
        'ashen_crucible_save_v1': jsonEncode(legacyV1Json),
      });
      final loaded = await GameStatePersistenceService.load();
      expect(loaded, isNotNull);
      expect(loaded!.schemaVersion, equals(2));
      expect(loaded.brimSlagCores, equals(2));
      expect(loaded.solarIron, equals(2));
      expect(loaded.quicksilver, equals(2));
      expect(loaded.claimedBountyIds, isEmpty);

      // Reconciled Lv.1 starters & sanitized removed avatar
      expect(loaded.allies[0].maxHp, equals(820));
      expect(loaded.allies[0].attack, equals(135));
      expect(loaded.allies[0].defense, equals(68));
      expect(loaded.allies[1].maxHp, equals(620));
      expect(loaded.allies[1].attack, equals(100));
      expect(loaded.allies[1].defense, equals(85));
      expect(loaded.allies[2].customAvatarAsset, equals('assets/images/marksman_base.png'));

      // Leveled reserve unit keeps its grown stats untouched
      expect(loaded.reserveInventory.first.level, equals(3));
      expect(loaded.reserveInventory.first.maxHp, equals(700));

      // skillTreeJson attribute fields defaulted cleanly
      expect(loaded.skillTreeJson!['statVitality'], equals(0));
      expect(loaded.skillTreeJson!['statAgility'], equals(0));

      // load() auto-rewrote storage with version 2
      final prefs = await SharedPreferences.getInstance();
      final reEncoded = jsonDecode(prefs.getString('ashen_crucible_save_v1')!) as Map<String, dynamic>;
      expect(reEncoded['version'], equals(2));
    });

    test('migrateJson is idempotent on v2 saves and preserves claimed bounties and attribute allocations', () {
      final v2Json = <String, dynamic>{
        'version': 2,
        'totalIchor': 900,
        'cursedOre': 120,
        'bloodlineSigils': 4,
        'brimSlagCores': 5,
        'solarIron': 3,
        'quicksilver': 7,
        'activeGeneralType': 'malakor',
        'phylacteryRanks': {'vladislav': 1, 'valeria': 1, 'malakor': 1, 'morrigan': 1},
        'currentChapter': 2,
        'maxUnlockedChapter': 2,
        'allies': <dynamic>[],
        'reserveInventory': <dynamic>[],
        'relics': <dynamic>[],
        'clearedGauntletTrials': <dynamic>[],
        'claimedBountyIds': ['bounty_vanguard_march', 'bounty_forgemaster_discipline'],
        'skillTreeJson': {
          'sculptorLevel': 4,
          'statVitality': 2,
          'statMight': 3,
          'statBulwark': 1,
          'statAgility': 3,
        },
        'lastSavedTimestamp': 1790000000000,
      };

      final once = GameSaveData.migrateJson(v2Json);
      final twice = GameSaveData.migrateJson(once);
      final parsed = GameSaveData.fromJson(twice);

      expect(parsed.schemaVersion, equals(2));
      expect(parsed.brimSlagCores, equals(5));
      expect(parsed.claimedBountyIds, equals({'bounty_vanguard_march', 'bounty_forgemaster_discipline'}));
      expect(parsed.skillTreeJson!['statMight'], equals(3));
      expect(parsed.skillTreeJson!['statAgility'], equals(3));
    });
  });
}
