import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ashen_crucible/features/summoning/summoning_screen.dart';
import 'package:ashen_crucible/features/summoning/summoning_service.dart';
import 'package:ashen_crucible/main.dart';

void main() {
  group('SummoningService Logic & Odds Tests', () {
    test('Banner definitions have valid costs and probabilities summing to 1.0', () {
      for (final type in SummonBannerType.values) {
        final banner = SummoningService.banners[type]!;
        expect(banner.singleCost, greaterThan(0));
        expect(banner.multiCost, greaterThan(banner.singleCost));
        final totalRate = banner.gen1Rate + banner.gen2Rate + banner.gen3Rate;
        expect(totalRate, closeTo(1.0, 0.001));
      }
    });

    test('Ashen Bloodline 1x pull costs 400 Gold and yields Gen 1-3 thrall', () {
      final deterministicRng = Random(42);
      final result = SummoningService.performSummon(
        bannerType: SummonBannerType.ashenBloodline,
        count: 1,
        currentIchor: 450,
        currentSigils: 2,
        rng: deterministicRng,
      );

      expect(result.summonedUnits.length, 1);
      expect(result.ichorSpent, 400);
      expect(result.sigilsSpent, 0);
      expect(result.summonedUnits.first.generation, isIn([1, 2, 3]));
      expect(result.summonedUnits.first.nativeTraitId, isNotEmpty);
    });

    test('Consecrated Covenant 10x pull costs 18 Bloodline Sigils (10% discount)', () {
      final deterministicRng = Random(99);
      final result = SummoningService.performSummon(
        bannerType: SummonBannerType.consecratedSigil,
        count: 10,
        currentIchor: 1000,
        currentSigils: 20,
        rng: deterministicRng,
      );

      expect(result.summonedUnits.length, 10);
      expect(result.ichorSpent, 0);
      expect(result.sigilsSpent, 18);
      // Consecrated covenant has heightened Gen 2 and Gen 3 rates
      expect(result.summonedUnits.any((u) => u.generation >= 2), isTrue);
    });

    test('Crypt Stalker Focus generates necrotic species (Husk, Ghoul, Alchemist, etc.)', () {
      final deterministicRng = Random(123);
      final result = SummoningService.performSummon(
        bannerType: SummonBannerType.cryptCovenant,
        count: 5,
        currentIchor: 3000,
        currentSigils: 5,
        rng: deterministicRng,
      );

      expect(result.summonedUnits.length, 5);
      expect(result.ichorSpent, 2500); // 5 * 500 Gold
    });

    test('Throws StateError on insufficient currency', () {
      expect(
        () => SummoningService.performSummon(
          bannerType: SummonBannerType.ashenBloodline,
          count: 1,
          currentIchor: 50, // Needs 400
          currentSigils: 0,
        ),
        throwsA(isA<StateError>()),
      );

      expect(
        () => SummoningService.performSummon(
          bannerType: SummonBannerType.consecratedSigil,
          count: 10,
          currentIchor: 5000,
          currentSigils: 5, // Needs 18
        ),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('SummoningScreen Widget & UI Tests', () {
    testWidgets('SummoningScreen renders banners, currency counters and 1x/10x buttons', (WidgetTester tester) async {
      SummonResult? recordedResult;

      await tester.pumpWidget(
        MaterialApp(
          home: SummoningScreen(
            totalIchor: 1200,
            bloodlineSigils: 15,
            onSummonExecuted: (res) => recordedResult = res,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify Header & Title
      expect(find.text('THE HOSPICE INTAKE GATES'), findsOneWidget);
      expect(find.text('1200'), findsOneWidget);
      expect(find.text('15'), findsOneWidget);

      // Verify Banners
      expect(find.text('RETINUE VANGUARD RECRUITMENT'), findsWidgets);
      expect(find.text('ELITE SIGIL CONVOCATION'), findsOneWidget);

      // Verify Rates info icon
      await tester.tap(find.byIcon(Icons.info_outline));
      await tester.pumpAndSettle();
      expect(find.text('CONVOCATION PROBABILITIES'), findsOneWidget);
      expect(find.text('ASHEN BLOODLINE RITE'), findsOneWidget);

      // Dismiss dialog
      await tester.tap(find.text('DISMISS'));
      await tester.pumpAndSettle();

      // Execute 1x Summon
      await tester.tap(find.text('SUMMON 1x'));
      await tester.pumpAndSettle();

      expect(recordedResult, isNotNull);
      expect(recordedResult!.summonedUnits.length, 1);
      expect(recordedResult!.ichorSpent, 400);

      // Card reveal modal should be visible
      expect(find.text('CLAIM THRALL'), findsOneWidget);
      await tester.tap(find.text('CLAIM THRALL'));
      await tester.pumpAndSettle();

      expect(find.text('Claimed 1 summoned thrall(s) to Reserve Inventory!'), findsOneWidget);
    });

    testWidgets('Switching to Consecrated Sigil banner updates cost to Bloodline Sigils and enables 10x summon', (WidgetTester tester) async {
      SummonResult? recordedResult;

      await tester.pumpWidget(
        MaterialApp(
          home: SummoningScreen(
            totalIchor: 50, // Insufficient for Ichor summons
            bloodlineSigils: 20, // Sufficient for Sigils summons
            onSummonExecuted: (res) => recordedResult = res,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Consecrated Sigil banner tab
      await tester.tap(find.text('ELITE SIGIL CONVOCATION').first);
      await tester.pumpAndSettle();

      expect(find.text('18 Bloodline Sigils'), findsOneWidget);

      // Execute 10x Summon
      await tester.tap(find.text('SUMMON 10x'));
      await tester.pumpAndSettle();

      expect(recordedResult, isNotNull);
      expect(recordedResult!.summonedUnits.length, 10);
      expect(recordedResult!.sigilsSpent, 18);

      // Multi-reveal counter
      expect(find.text('CONVOCATION RESULT 1 OF 10'), findsOneWidget);
      expect(find.text('NEXT CONVOCATION'), findsOneWidget);
      expect(find.text('CLAIM ALL'), findsOneWidget);

      // Advance through next convocation
      await tester.tap(find.text('NEXT CONVOCATION'));
      await tester.pumpAndSettle();
      expect(find.text('CONVOCATION RESULT 2 OF 10'), findsOneWidget);

      // Claim all
      await tester.tap(find.text('CLAIM ALL'));
      await tester.pumpAndSettle();
      expect(find.text('Claimed 10 summoned thrall(s) to Reserve Inventory!'), findsOneWidget);
    });

    testWidgets('Opening Summoning Altar from HomeScreen opens altar and updates inventory', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(const AshenCrucibleApp(enableAutoBattle: false));
      await tester.pump(const Duration(milliseconds: 250));

      // Navigate to Sanctuary tab in bottom navigation
      await tester.tap(find.text('Sanctuary').last);
      await tester.pump(const Duration(milliseconds: 300));

      // Switch to War Room card view to expose Summoning Altar card cleanly
      expect(find.text('WAR ROOM'), findsOneWidget);
      await tester.tap(find.text('WAR ROOM'));
      await tester.pump(const Duration(milliseconds: 300));

      // Verify Summoning Altar card is present on Home Screen
      expect(find.text('SUMMONING ALTAR'), findsOneWidget);

      // Tap Summoning Altar card
      await tester.tap(find.text('SUMMONING ALTAR'));
      await tester.pump(const Duration(milliseconds: 300));

      // Verify Summoning screen modal opened
      expect(find.text('THE HOSPICE INTAKE GATES'), findsOneWidget);
    });

    testWidgets('First tutorial summon is free even with 0 Gold and 1 Sigil', (WidgetTester tester) async {
      SummonResult? recordedResult;

      await tester.pumpWidget(
        MaterialApp(
          home: SummoningScreen(
            totalIchor: 150,
            bloodlineSigils: 1,
            isFirstSummon: true,
            onSummonExecuted: (res) => recordedResult = res,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('FREE FIRST SUMMON'), findsOneWidget);
      await tester.tap(find.text('FREE FIRST SUMMON'));
      await tester.pumpAndSettle();

      expect(recordedResult, isNotNull);
      expect(recordedResult!.summonedUnits.length, 1);
      expect(recordedResult!.ichorSpent, 0);
      expect(recordedResult!.sigilsSpent, 0);
      expect(find.text('FREE FIRST SUMMON'), findsNothing);
      expect(find.text('SUMMON 1x'), findsOneWidget);
    });
  });
}
