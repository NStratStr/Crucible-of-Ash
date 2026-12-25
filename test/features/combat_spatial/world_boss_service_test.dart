import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:ashen_crucible/features/combat_spatial/world_boss_service.dart';
import 'package:ashen_crucible/shared/models/relic_entity.dart';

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
      expect(WorldBossService.tierForDamage(1999).id, 'bronze');
      expect(WorldBossService.tierForDamage(2000).id, 'silver');
      expect(WorldBossService.tierForDamage(4999).id, 'silver');
      expect(WorldBossService.tierForDamage(5000).id, 'gold');
      expect(WorldBossService.tierForDamage(9999).id, 'gold');
      expect(WorldBossService.tierForDamage(10000).id, 'obsidian');
      expect(WorldBossService.tierForDamage(19999).id, 'obsidian');
      expect(WorldBossService.tierForDamage(20000).id, 'mythic');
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

      final first = svc.resolveAttempt(3500, rng: _FixedRandom(nextDoubleVal: 0.99));
      expect(first.isPracticeRun, isFalse);
      expect(first.isNewBest, isTrue);
      expect(svc.attemptsRemaining, 1);
      expect(svc.bestDamage, 3500);

      final second = svc.resolveAttempt(2200, rng: _FixedRandom(nextDoubleVal: 0.99));
      expect(second.isPracticeRun, isFalse);
      expect(second.isNewBest, isFalse);
      expect(svc.attemptsRemaining, 0);
      expect(svc.bestDamage, 3500);

      final third = svc.resolveAttempt(12500, rng: _FixedRandom(nextDoubleVal: 0.0));
      expect(third.isPracticeRun, isTrue);
      expect(third.isNewBest, isTrue);
      expect(third.tier.id, 'obsidian');
      expect(third.gold, 0);
      expect(third.ore, 0);
      expect(third.sigils, 0);
      expect(third.catalysts, 0);
      expect(third.familiarCores, 0);
      expect(third.bonusRelicRarity, isNull);
      expect(svc.bestDamage, 12500);
      expect(svc.dailyDamage, 18200);
    });

    test('Mythic tier always rolls a bonus pool reward (Cores or Legendary Relic)', () {
      final svc = WorldBossService();
      final coresWin = svc.resolveAttempt(25000, rng: _FixedRandom(nextDoubleVal: 0.99, nextIntVal: 0));
      expect(coresWin.tier.id, 'mythic');
      expect(coresWin.gold, 1000);
      expect(coresWin.ore, 150);
      expect(coresWin.sigils, 2);
      expect(coresWin.catalysts, 2);
      expect(coresWin.familiarCores, 3);
      expect(coresWin.bonusRelicRarity, isNull);
      expect(coresWin.bonusItemLabel, contains('Familiar Cores'));

      final relicWin = svc.resolveAttempt(25000, rng: _FixedRandom(nextDoubleVal: 0.99, nextIntVal: 1));
      expect(relicWin.bonusRelicRarity, RelicRarity.legendary);
      expect(relicWin.bonusItemLabel, contains('Legendary Relic'));
    });

    test('buildWorldBossEnemy spawns 500,000 HP raid boss scaled by sculptor level', () {
      final lowBoss = WorldBossService.buildWorldBossEnemy(sculptorLevel: 1);
      final highBoss = WorldBossService.buildWorldBossEnemy(sculptorLevel: 20);
      expect(lowBoss.speciesId, 'gorgoroth_flayed');
      expect(lowBoss.maxHp, WorldBossService.bossMaxHp);
      expect(lowBoss.currentHp, WorldBossService.bossMaxHp);
      expect(lowBoss.name, WorldBossService.bossName);
      expect(highBoss.attack, greaterThan(lowBoss.attack));
      expect(highBoss.defense, greaterThan(lowBoss.defense));
      expect(highBoss.level, greaterThan(lowBoss.level));
    });
  });
}
