import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ashen_crucible/core/combat_math.dart';
import 'package:ashen_crucible/core/services/boss_loot_pity_service.dart';
import 'package:ashen_crucible/core/services/daily_reward_limits_service.dart';
import 'package:ashen_crucible/features/combat_spatial/models/spatial_combat_models.dart';
import 'package:ashen_crucible/features/combat_spatial/spatial_combat_engine.dart';
import 'package:ashen_crucible/features/combat_spatial/world_boss_result_dialog.dart';
import 'package:ashen_crucible/features/combat_spatial/world_boss_service.dart';
import 'package:ashen_crucible/shared/models/relic_entity.dart';
import 'package:ashen_crucible/shared/models/unit_entity.dart';

class _FixedRandom implements Random {
  final double nextDoubleVal;
  final int nextIntVal;

  _FixedRandom({this.nextDoubleVal = 0.0, this.nextIntVal = 0});

  @override
  bool nextBool() => nextDoubleVal < 0.5;

  @override
  double nextDouble() => nextDoubleVal;

  @override
  int nextInt(int max) => nextIntVal % max;
}

void main() {
  setUp(() {
    WorldBossService().resetForTesting();
  });

  group('WorldBossService', () {
    test('tierForDamage maps thresholds accurately with Bronze floor', () {
      expect(WorldBossService.tierForDamage(-100).id, 'bronze');
      expect(WorldBossService.tierForDamage(0).id, 'bronze');
      expect(WorldBossService.tierForDamage(3499).id, 'bronze');
      expect(WorldBossService.tierForDamage(3500).id, 'silver');
      expect(WorldBossService.tierForDamage(8499).id, 'silver');
      expect(WorldBossService.tierForDamage(8500).id, 'gold');
      expect(WorldBossService.tierForDamage(17999).id, 'gold');
      expect(WorldBossService.tierForDamage(18000).id, 'obsidian');
      expect(WorldBossService.tierForDamage(34999).id, 'obsidian');
      expect(WorldBossService.tierForDamage(35000).id, 'mythic');
      expect(WorldBossService.tierForDamage(150000).id, 'mythic');
    });

    test('even 0 damage guarantees Bronze base payout', () {
      final svc = WorldBossService();
      final payout = svc.resolveAttempt(0, rng: _FixedRandom(nextDoubleVal: 0.99));
      expect(payout.isPracticeRun, isFalse);
      expect(payout.tier.id, 'bronze');
      expect(payout.gold, 120);
      expect(payout.ore, 20);
      expect(payout.bonusRelicRarity, isNull);
      expect(payout.bonusItemLabel, isEmpty);
      expect(svc.attemptsRemaining, 1);
    });

    test('caps rewarded attempts at 2 per day then switches to practice mode', () {
      final svc = WorldBossService();
      expect(svc.attemptsRemaining, WorldBossService.maxDailyRewards);

      final first = svc.resolveAttempt(4500, rng: _FixedRandom(nextDoubleVal: 0.99));
      expect(first.isPracticeRun, isFalse);
      expect(first.isNewBest, isTrue);
      expect(svc.attemptsRemaining, 1);
      expect(svc.bestDamage, 4500);

      final second = svc.resolveAttempt(2200, rng: _FixedRandom(nextDoubleVal: 0.99));
      expect(second.isPracticeRun, isFalse);
      expect(second.isNewBest, isFalse);
      expect(svc.attemptsRemaining, 0);
      expect(svc.bestDamage, 4500);

      final third = svc.resolveAttempt(19500, rng: _FixedRandom(nextDoubleVal: 0.0));
      expect(third.isPracticeRun, isTrue);
      expect(third.isNewBest, isTrue);
      expect(third.tier.id, 'obsidian');
      expect(third.gold, 0);
      expect(third.ore, 0);
      expect(third.sigils, 0);
      expect(third.catalysts, 0);
      expect(third.familiarCores, 0);
      expect(third.bonusRelicRarity, isNull);
      expect(svc.bestDamage, 19500);
      expect(svc.dailyDamage, 26200);
    });

    test('Mythic tier always rolls a bonus pool reward (Cores or Legendary Relic)', () {
      final svc = WorldBossService();
      final coresWin = svc.resolveAttempt(40000, rng: _FixedRandom(nextDoubleVal: 0.99, nextIntVal: 0));
      expect(coresWin.tier.id, 'mythic');
      expect(coresWin.gold, 1000);
      expect(coresWin.ore, 150);
      expect(coresWin.sigils, 2);
      expect(coresWin.catalysts, 2);
      expect(coresWin.familiarCores, 3);
      expect(coresWin.bonusRelicRarity, isNull);
      expect(coresWin.bonusItemLabel, contains('Familiar Cores'));

      final relicWin = svc.resolveAttempt(40000, rng: _FixedRandom(nextDoubleVal: 0.99, nextIntVal: 1));
      expect(relicWin.bonusRelicRarity, RelicRarity.legendary);
      expect(relicWin.bonusItemLabel, contains('Legendary Relic'));
    });

    test('buildWorldBossEnemy spawns 500,000 HP raid boss scaled by sculptor level', () {
      final active = WorldBossService.activeBoss;
      final lowBoss = WorldBossService.buildWorldBossEnemy(sculptorLevel: 1);
      final highBoss = WorldBossService.buildWorldBossEnemy(sculptorLevel: 20);
      expect(lowBoss.speciesId, active.speciesId);
      expect(lowBoss.maxHp, WorldBossService.bossMaxHp);
      expect(lowBoss.currentHp, WorldBossService.bossMaxHp);
      expect(lowBoss.name, active.name);
      expect(highBoss.attack, greaterThan(lowBoss.attack));
      expect(highBoss.defense, greaterThan(lowBoss.defense));
      expect(highBoss.level, greaterThan(lowBoss.level));
    });

    test('bossForDate rotates through all 3 World Bosses across consecutive days', () {
      final d0 = DateTime.utc(2026, 12, 25);
      final d1 = d0.add(const Duration(days: 1));
      final d2 = d0.add(const Duration(days: 2));
      final d3 = d0.add(const Duration(days: 3));
      final ids = {
        WorldBossService.bossForDate(d0).id,
        WorldBossService.bossForDate(d1).id,
        WorldBossService.bossForDate(d2).id,
      };
      expect(ids, equals({'ashen_pyre', 'blighted_marrow', 'abyssal_eclipse'}));
      expect(WorldBossService.bossForDate(d3).id, WorldBossService.bossForDate(d0).id);

      final marrow = WorldBossService.buildWorldBossEnemy(
        sculptorLevel: 10,
        boss: WorldBossService.rotation[1],
      );
      expect(marrow.speciesId, 'ashen_world_titan');
      expect(marrow.customAvatarAsset, contains('ashen_world_titan.png'));

      for (final p in [
        'assets/images/ashen_world_titan.png',
        'assets/animations/units/ashen_world_titan_idle_sheet.png',
        'assets/animations/units/ashen_world_titan_attack_sheet.png',
        'assets/animations/units/ashen_world_titan_skill_sheet.png',
      ]) {
        expect(File(p).existsSync(), isTrue, reason: 'Missing World Titan asset $p');
      }

      const hero = UnitEntity(
        id: 'hero_titan_test',
        speciesId: 'iron_footman',
        name: 'Test Vanguard',
        generation: 1,
        archetype: Archetype.juggernaut,
        slot: FormationSlot.front1,
        level: 10,
        maxLevel: 50,
        currentHp: 2000,
        maxHp: 2000,
        attack: 80,
        defense: 80,
        speed: 100,
        nativeTraitId: 'iron_skin',
        lineageAncestors: [],
      );
      final titanEngine = SpatialCombatEngine(
        initialPlayerEntities: [hero],
        initialEnemyEntities: [marrow],
        isBossEncounter: true,
      );
      final spawned = titanEngine.enemyUnits.first;
      expect(spawned.footprint, UnitFootprint.worldTitan3x2);
      expect(spawned.occupiedNodes.length, 6);
    });

    test('offline leaderboard safely falls back to local best score', () async {
      final svc = WorldBossService();
      svc.resolveAttempt(9000, rng: _FixedRandom(nextDoubleVal: 0.99));
      final submitted = await svc.submitLeaderboardScore(damage: 9000);
      expect(submitted, isFalse);
      final top = await svc.fetchTopScores();
      expect(top.length, 1);
      expect(top.first.damage, 9000);
      expect(top.first.tierLabel, 'GOLD');
      expect(top.first.isCurrentUser, isTrue);
    });

    test('World Boss gains escalating Rage stacks every 15s (450 ticks)', () {
      final hero = const UnitEntity(
        id: 'hero_test',
        speciesId: 'iron_footman',
        name: 'Test Vanguard',
        generation: 1,
        archetype: Archetype.juggernaut,
        slot: FormationSlot.front1,
        level: 5,
        maxLevel: 10,
        currentHp: 1000,
        maxHp: 1000,
        attack: 50,
        defense: 50,
        speed: 100,
        nativeTraitId: 'iron_skin',
        lineageAncestors: [],
      );
      final bossEntity = WorldBossService.buildWorldBossEnemy(sculptorLevel: 5);
      final engine = SpatialCombatEngine(
        initialPlayerEntities: [hero],
        initialEnemyEntities: [bossEntity],
        isBossEncounter: true,
      );
      engine.isPreBattlePhase = false;
      engine.isRunning = true;
      engine.isTurnExecutionPaused = false;
      final wb = engine.enemyUnits.first;
      final baseAtk = wb.attack;
      final baseArmor = wb.armor;
      final baseSpd = wb.speed;

      engine.currentTick = 449;
      engine.isActionPauseEnabled = false;
      engine.stepTick(); // tick becomes 450 -> Rage x1!

      expect(engine.worldBossRageStacks, 1);
      expect(wb.attack, greaterThan(baseAtk));
      expect(wb.armor, greaterThan(baseArmor));
      expect(wb.speed, greaterThan(baseSpd));

      final atkAfter1 = wb.attack;
      engine.currentTick = 899;
      engine.stepTick(); // tick becomes 900 -> Rage x2!
      expect(engine.worldBossRageStacks, 2);
      expect(wb.attack, greaterThan(atkAfter1));
    });

    test('World Boss unleashes a heavy AoE signature skill on every 3rd attack', () {
      const sculptor = UnitEntity(
        id: 'ash_sculptor',
        speciesId: 'ash_sculptor',
        name: 'Ash Sculptor',
        generation: 1,
        archetype: Archetype.occultist,
        slot: FormationSlot.back1,
        level: 7,
        maxLevel: 50,
        currentHp: 5000,
        maxHp: 5000,
        attack: 80,
        defense: 150,
        speed: 80,
        nativeTraitId: 'iron_skin',
        lineageAncestors: [],
      );
      const vanguard = UnitEntity(
        id: 'hero_vanguard',
        speciesId: 'iron_footman',
        name: 'Iron Vanguard',
        generation: 1,
        archetype: Archetype.juggernaut,
        slot: FormationSlot.front1,
        level: 7,
        maxLevel: 50,
        currentHp: 5000,
        maxHp: 5000,
        attack: 60,
        defense: 150,
        speed: 70,
        nativeTraitId: 'iron_skin',
        lineageAncestors: [],
      );
      // Archon of the Sunken Crypt (rotation[2]) -> Abyssal Soul Rift on 3rd hit
      final archonDef = WorldBossService.rotation[2];
      final bossEntity = WorldBossService.buildWorldBossEnemy(sculptorLevel: 7, boss: archonDef);
      expect(bossEntity.attack, ((340 + 7 * 48) * archonDef.atkScale).round());

      final engine = SpatialCombatEngine(
        initialPlayerEntities: [sculptor, vanguard],
        initialEnemyEntities: [bossEntity],
        isBossEncounter: true,
      );
      engine.isPreBattlePhase = false;
      engine.isRunning = true;
      engine.isTurnExecutionPaused = false;
      engine.isActionPauseEnabled = false;

      final wb = engine.enemyUnits.first;

      final sculptorUnit = engine.playerUnits.firstWhere((u) => u.id == 'ash_sculptor');
      final vanguardUnit = engine.playerUnits.firstWhere((u) => u.id == 'hero_vanguard');
      sculptorUnit.crucibleCinders = 50;

      // Hit 1: World-Eater Crush
      final hpBeforeHit1 = vanguardUnit.hp + sculptorUnit.hp;
      wb.currentAp = SpatialCombatEngine.tickThreshold;
      engine.stepTick();
      expect(wb.actionCycleCount, 1);
      final hit1Dmg = hpBeforeHit1 - (vanguardUnit.hp + sculptorUnit.hp);
      expect(hit1Dmg, greaterThan(200));

      // Hit 2: World-Eater Crush
      final hpBeforeHit2 = vanguardUnit.hp + sculptorUnit.hp;
      wb.currentAp = SpatialCombatEngine.tickThreshold;
      engine.stepTick();
      expect(wb.actionCycleCount, 2);
      final hit2Dmg = hpBeforeHit2 - (vanguardUnit.hp + sculptorUnit.hp);
      expect(hit2Dmg, greaterThan(200));

      // Hit 3: Abyssal Soul Rift (hits ALL living allies + Vulnerable + Cinder drain)
      final sHpBefore3 = sculptorUnit.hp;
      final vHpBefore3 = vanguardUnit.hp;
      final cindersBefore3 = sculptorUnit.crucibleCinders;
      wb.currentAp = SpatialCombatEngine.tickThreshold;
      engine.stepTick();
      expect(wb.actionCycleCount, 3);
      expect(sculptorUnit.hp, lessThan(sHpBefore3));
      expect(vanguardUnit.hp, lessThan(vHpBefore3));
      final hit3TotalDmg = (sHpBefore3 - sculptorUnit.hp) + (vHpBefore3 - vanguardUnit.hp);
      expect(hit3TotalDmg, greaterThan(hit1Dmg * 2));
      expect(sculptorUnit.vulnerableDuration, greaterThan(0));
      expect(vanguardUnit.vulnerableDuration, greaterThan(0));
      // Vanguard's Tempered Anvil grants +3 when hit; Archon drains 15 (net -12)
      expect(sculptorUnit.crucibleCinders, cindersBefore3 + 3 - 15);
      expect(engine.lastBannerMessage, contains('ABYSSAL SOUL RIFT'));
    });
  });

  group('BossLootPityService & Reset Countdown', () {
    setUp(() {
      BossLootPityService().resetForTesting();
    });

    test('guarantees Epic+ bonus on 5th consecutive miss and resets on win', () {
      final pity = BossLootPityService();
      expect(pity.recordBossAttempt(wonBonusRelic: false), isFalse);
      expect(pity.clearsWithoutRare, 1);
      expect(pity.recordBossAttempt(wonBonusRelic: true), isFalse);
      expect(pity.clearsWithoutRare, 0);

      for (int i = 0; i < BossLootPityService.pityThreshold - 1; i++) {
        expect(pity.recordBossAttempt(wonBonusRelic: false), isFalse);
      }
      expect(pity.isGuaranteeActive, isTrue);
      expect(pity.recordBossAttempt(wonBonusRelic: false), isTrue);
      expect(pity.clearsWithoutRare, 0);
    });

    test('formattedTimeUntilReset formats hours and minutes cleanly', () {
      expect(
        DailyRewardLimitsService.formattedTimeUntilReset(now: DateTime(2026, 12, 25, 20, 15)),
        '3h 45m',
      );
      expect(
        DailyRewardLimitsService.formattedTimeUntilReset(now: DateTime(2026, 12, 25, 23, 20)),
        '40m',
      );
    });
  });

  group('WorldBossResultDialog Widget Tests', () {
    testWidgets('renders cleanly at 852x393 landscape and triggers Challenge Again', (tester) async {
      tester.view.physicalSize = const Size(852, 393);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      bool challengedAgain = false;
      final boss = WorldBossService.rotation.first;
      final tier = WorldBossService.tierForDamage(12400);
      final payout = WorldBossPayout(
        tier: tier,
        damageDealt: 12400,
        isNewBest: true,
        isPracticeRun: false,
        gold: tier.guaranteedGold,
        ore: tier.guaranteedOre,
        sigils: tier.guaranteedSigils,
        catalysts: 1,
        familiarCores: 0,
        bonusRelicRarity: RelicRarity.epic,
        bonusItemLabel: 'Epic Relic (Pool)',
      );
      const relic = RelicEntity(
        id: 'test_wb_relic',
        name: 'Cinderforged Edge',
        slot: RelicSlot.weapon,
        rarity: RelicRarity.epic,
        setType: RelicSetType.pyrebound,
        bonusAttack: 42,
        description: 'Test World Boss reward relic.',
      );
      const report = BattlePerformanceSummary(
        totalDamageDealt: 12400,
        totalDamageTaken: 3200,
        totalHealingDone: 640,
        totalShieldingDone: 300,
        totalCinderGenerated: 140,
        durationSeconds: 90,
        casualties: 0,
        unitStats: [
          CombatUnitPerformance(
            unitId: 'ash_sculptor',
            unitName: 'Blood Alchemist',
            damageDealt: 8400,
            damageTaken: 1200,
            healingDone: 400,
            shieldingDone: 0,
            cinderGenerated: 90,
            hpRemaining: 1200,
            maxHp: 2400,
            isCommander: true,
          ),
          CombatUnitPerformance(
            unitId: 'vanguard_1',
            unitName: 'Iron Vanguard',
            damageDealt: 4000,
            damageTaken: 2000,
            healingDone: 240,
            shieldingDone: 300,
            cinderGenerated: 50,
            hpRemaining: 900,
            maxHp: 2800,
            isCommander: false,
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  onPressed: () {
                    WorldBossResultDialog.show(
                      ctx,
                      boss: boss,
                      payout: payout,
                      forgedRelic: relic,
                      triggeredPity: true,
                      pityClears: 0,
                      attemptsRemaining: 1,
                      rageStacksReached: 5,
                      endedByTimer: true,
                      bossDefeated: false,
                      report: report,
                      onChallengeAgain: () => challengedAgain = true,
                    );
                  },
                  child: const Text('OPEN RESULT'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN RESULT'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('RAID TIMER COMPLETE'), findsOneWidget);
      expect(find.text('GOLD'), findsOneWidget);
      expect(find.text('12,400 DMG'), findsOneWidget);
      expect(find.text('★ NEW BEST!'), findsOneWidget);
      expect(find.text('★ PITY 5/5 GUARANTEE'), findsOneWidget);
      expect(find.text('Cinderforged Edge'), findsOneWidget);
      expect(find.text('Blood Alchemist'), findsOneWidget);
      expect(find.text('Iron Vanguard'), findsOneWidget);
      expect(find.text('CHALLENGE AGAIN (1/2)'), findsOneWidget);
      expect(find.text('CLAIM & CONTINUE'), findsOneWidget);

      await tester.tap(find.text('CHALLENGE AGAIN (1/2)'));
      await tester.pumpAndSettle();
      expect(challengedAgain, isTrue);
    });
  });
}
