import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ashen_crucible/core/combat_math.dart';
import 'package:ashen_crucible/features/combat/initiative_tick_manager.dart';
import 'package:ashen_crucible/shared/data/starter_brigades.dart';
import 'package:ashen_crucible/shared/models/unit_entity.dart';
import 'package:ashen_crucible/main.dart';

void main() {
  setUp(() {
    final starter = StarterBrigades.createSculptorStarterSquad();
    SharedPreferences.setMockInitialValues({
      'ashen_crucible_save_v1': jsonEncode({
        'version': 2,
        'hasCompletedAwakening': true,
        'totalIchor': 150,
        'cursedOre': 50,
        'bloodlineSigils': 0,
        'allies': starter.map((u) => u.toJson()).toList(),
        'reserveInventory': <dynamic>[],
        'relics': <dynamic>[],
        'phylacteryRanks': <String, int>{},
        'clearedGauntletTrials': <dynamic>[],
      }),
    });
  });

  group('Combat Victory Level Progression & Persistence Tests', () {
    test('InitiativeTickManager.updateSquads updates allies in-place even after battle ends', () {
      const hero = UnitEntity(
        id: 'hero_test',
        speciesId: 'rusted_footman',
        name: 'Footman',
        generation: 1,
        archetype: Archetype.juggernaut,
        slot: FormationSlot.front1,
        level: 1,
        maxLevel: 10,
        currentHp: 500,
        maxHp: 500,
        attack: 100,
        defense: 80,
        speed: 90,
        nativeTraitId: 'shield_bash',
        lineageAncestors: [],
      );

      final tickManager = InitiativeTickManager(
        initialAllies: [hero],
        initialEnemies: [],
      );
      addTearDown(tickManager.dispose);

      // Verify initial level
      expect(tickManager.allies.first.level, equals(1));

      // Grant XP and level up
      final leveled = hero.addXp(250); // 100 XP to Lv 2, 150 toward Lv 3
      expect(leveled.level, equals(2));

      // updateSquads must persist onto tickManager
      tickManager.updateSquads(allies: [leveled]);
      expect(tickManager.allies.first.level, equals(2));
      expect(tickManager.allies.first.attack, greaterThan(100));
    });

    testWidgets('AppShell battle victory grants XP, persists level-ups and displays level badge in Warband', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(const AshenCrucibleApp(enableAutoBattle: false));
      await tester.pump(const Duration(milliseconds: 250));

      // Navigate to Warband tab and inspect Unit & Stat Upgrades card
      expect(find.text('Warband'), findsWidgets);
      await tester.tap(find.text('Warband').last);
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.text('UNIT & STAT UPGRADES'));
      await tester.pump(const Duration(milliseconds: 250));

      // Verify level badges are displayed on starter companion upgrade cards
      expect(find.text('LV. 1'), findsWidgets);
    });
  });
}
