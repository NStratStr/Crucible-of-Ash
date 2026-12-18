import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ashen_crucible/features/combat_spatial/crucible_retinue_squad_dialog.dart';
import 'package:ashen_crucible/features/combat_spatial/spatial_combat_engine.dart';
import 'package:ashen_crucible/shared/data/starter_brigades.dart';
import 'package:ashen_crucible/shared/models/unit_entity.dart';

void main() {
  group('Brigade Roster & Thrall Deployment Tests', () {
    testWidgets('Slot 3 shows Hospice lock notice at cap 2 and tapping reserve companion swaps Slot 2', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final starter = StarterBrigades.createSculptorStarterSquad();
      final sculptor = starter[0];
      final footman = starter[1];
      final reserveDuelist = starter[2];
      final engine = SpatialCombatEngine(
        initialPlayerEntities: [sculptor, footman],
        initialEnemyEntities: StarterBrigades.createFtueEncounter1Enemies(),
        maxDeployableUnits: 2,
      );

      List<UnitEntity>? updatedSquad;
      List<UnitEntity>? updatedReserves;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CrucibleRetinueSquadDialog(
              engine: engine,
              currentSquadUnits: [sculptor, footman],
              reserveUnits: [reserveDuelist],
              onSquadUpdated: (squad, reserves) {
                updatedSquad = squad;
                updatedReserves = reserves;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('SQUAD CAP: 2/2 UNITS'), findsOneWidget);
      expect(find.text('🔒 SLOT 3 LOCKED (HOSPICE T2)'), findsOneWidget);
      expect(find.text('LOCKED (2/2 CAP)'), findsOneWidget);

      // Tapping locked Slot 3 explains Hospice Tier II requirement
      await tester.tap(find.text('LOCKED (2/2 CAP)'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Slot 3 Locked (2/2 Cap)!'), findsOneWidget);

      // Tapping reserve companion swaps it into selected Companion Slot 2
      await tester.tap(find.text(reserveDuelist.name).last);
      await tester.pumpAndSettle();

      expect(updatedSquad, isNotNull);
      expect(updatedSquad!.length, equals(2));
      expect(updatedSquad![1].id, equals(reserveDuelist.id));
      expect(updatedReserves!.map((u) => u.id), contains(footman.id));
    });

    testWidgets('Slot 3 unlocks at Hospice Tier II (cap 3) and allows deploying a 2nd companion', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final starter = StarterBrigades.createSculptorStarterSquad();
      final sculptor = starter[0];
      final footman = starter[1];
      final reserveDuelist = starter[2];
      final engine = SpatialCombatEngine(
        initialPlayerEntities: [sculptor, footman],
        initialEnemyEntities: StarterBrigades.createFtueEncounter1Enemies(),
        maxDeployableUnits: 3,
      );

      List<UnitEntity>? updatedSquad;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CrucibleRetinueSquadDialog(
              engine: engine,
              currentSquadUnits: [sculptor, footman],
              reserveUnits: [reserveDuelist],
              onSquadUpdated: (squad, _) {
                updatedSquad = squad;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('SLOT 3 • RETINUE COMPANION B'), findsOneWidget);
      await tester.tap(find.text('SLOT 3 • RETINUE COMPANION B'));
      await tester.pumpAndSettle();

      await tester.tap(find.text(reserveDuelist.name).last);
      await tester.pumpAndSettle();

      expect(updatedSquad, isNotNull);
      expect(updatedSquad!.length, equals(3));
      expect(updatedSquad![2].id, equals(reserveDuelist.id));
    });
  });
}
