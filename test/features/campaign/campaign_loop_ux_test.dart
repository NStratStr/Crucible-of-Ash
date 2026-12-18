import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ashen_crucible/features/campaign/campaign_map_generator.dart';
import 'package:ashen_crucible/features/campaign/campaign_map_screen.dart';
import 'package:ashen_crucible/features/campaign/campaign_node.dart';
import 'package:ashen_crucible/features/campaign/linear_campaign_stage.dart';
import 'package:ashen_crucible/features/combat_spatial/spatial_battle_screen.dart';
import 'package:ashen_crucible/shared/data/starter_brigades.dart';

void main() {
  group('Campaign & Pre-Battle Loop UX Tests', () {
    testWidgets('Displays chapter star tally, SP badge, and PLAY next frontier CTA', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final nodes = CampaignMapGenerator.generateCampaignForChapter(1);
      CampaignNode? launchedNode;

      await tester.pumpWidget(
        MaterialApp(
          home: CampaignMapScreen(
            nodes: nodes,
            onSelectNode: (node) => launchedNode = node,
            onOpenSculptorStatus: () {},
            currentChapter: 1,
            maxUnlockedChapter: 1,
            completedLinearStages: 2,
            stageStars: const {'1-1': 3, '1-2': 2},
            availableSkillPoints: 2,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('2/10 CLEARED'), findsOneWidget);
      expect(find.text('★ 5/30'), findsOneWidget);
      expect(find.text('SKILLS (2★)'), findsOneWidget);
      expect(find.text('PLAY 1-3'), findsOneWidget);

      await tester.tap(find.text('PLAY 1-3'));
      await tester.pump();

      expect(launchedNode, isNotNull);
      expect(launchedNode!.id, equals('linear_1-3'));
    });

    testWidgets('Shows Instant Extraction only on 3-star cleared stages and invokes onSweepStage', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final nodes = CampaignMapGenerator.generateCampaignForChapter(1);
      LinearCampaignStage? sweptStage;

      await tester.pumpWidget(
        MaterialApp(
          home: CampaignMapScreen(
            nodes: nodes,
            onSelectNode: (_) {},
            currentChapter: 1,
            maxUnlockedChapter: 1,
            completedLinearStages: 2,
            stageStars: const {'1-1': 3, '1-2': 2},
            onSweepStage: (stage) => sweptStage = stage,
          ),
        ),
      );
      await tester.pump();

      // Stage 1-1 (3★) has EXTRACT; Stage 1-2 (2★) does not; Stage 1-3+ are locked -> only 1 EXTRACT button visible
      final extractFinder = find.text('⚡ EXTRACT');
      expect(extractFinder, findsOneWidget);

      await tester.ensureVisible(extractFinder);
      await tester.pumpAndSettle();
      await tester.tap(extractFinder);
      await tester.pump();

      expect(sweptStage, isNotNull);
      expect(sweptStage!.stageCode, equals('1-1'));
    });

    testWidgets('Renders hazard chips in standard layout and fits compact landscape without overflow', (tester) async {
      final nodes = CampaignMapGenerator.generateCampaignForChapter(1);

      // Standard desktop viewport
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(
        MaterialApp(
          home: CampaignMapScreen(
            nodes: nodes,
            onSelectNode: (_) {},
            currentChapter: 1,
            completedLinearStages: 1,
            stageStars: const {'1-1': 3},
            onSweepStage: (_) {},
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Ashen Emberstorm'), findsWidgets);
      expect(tester.takeException(), isNull);

      // Compact mobile landscape viewport (844x390)
      tester.view.physicalSize = const Size(844, 390);
      await tester.pump();
      expect(tester.takeException(), isNull);

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    testWidgets('SpatialBattleScreen shows Pre-Battle Intel strip and gates Boss Trial Switcher', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final bossEnemies = StarterBrigades.createGorgorothBossEnemies();

      // 1. Story boss encounter (onVictory provided, allowBossTrialSwitcher: false): switcher chips hidden
      await tester.pumpWidget(
        MaterialApp(
          home: SpatialBattleScreen(
            key: const ValueKey('story_boss'),
            initialEnemyUnits: bossEnemies,
            isBossEncounter: true,
            allowBossTrialSwitcher: false,
            onVictory: () {},
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.textContaining('GORGOROTH'), findsWidgets); // Boss Intel banner shows Boss name
      expect(find.text('🗿 GORGOROTH'), findsNothing); // Sandbox switcher chip hidden
      expect(find.text('✓ FORMATION READY'), findsOneWidget);

      // 2. Boss Trial mode (allowBossTrialSwitcher: true): switcher chips visible
      await tester.pumpWidget(
        MaterialApp(
          home: SpatialBattleScreen(
            key: const ValueKey('trial_boss'),
            initialEnemyUnits: bossEnemies,
            isBossEncounter: true,
            allowBossTrialSwitcher: true,
            onVictory: () {},
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('🗿 GORGOROTH'), findsOneWidget);
      expect(find.text('🛡️ MALAKOR'), findsOneWidget);
      expect(find.text('☣️ MORVATH'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
